import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import '../data/database.dart';
import '../logic/collections.dart';
import '../l10n/l10n.dart';
import 'listen_tracker.dart';
import 'play_queue.dart';

/// The sleep timer: either a moment to stop at, or "after this track".
class SleepTimer {
  const SleepTimer({this.endsAt, this.endOfTrack = false});

  final DateTime? endsAt;
  final bool endOfTrack;

  Duration? get remaining {
    if (endsAt == null) return null;
    final left = endsAt!.difference(DateTime.now());
    return left.isNegative ? Duration.zero : left;
  }
}

/// Player volume factor for a track's loudness gain in dB (the server levels tracks to
/// -14 LUFS). A player can only turn down, so tracks quieter than that play at full volume.
double gainFactor(double? gainDb) => gainDb == null || gainDb >= 0 ? 1.0 : pow(10, gainDb / 20).toDouble();

/// The one audio player of the app.
///
/// audio_service exposes it to the system: the Android media notification, lock
/// screen and Bluetooth buttons, and (via audio_service_win) the Windows media
/// overlay and keyboard media keys. The UI calls the same methods.
class LooplaneAudioHandler extends BaseAudioHandler with SeekHandler {
  LooplaneAudioHandler(this._db, {AudioPlayer? player, this._configureSession = true})
    : _player = player ?? AudioPlayer() {
    _ready = _init();
  }

  static const _stateKey = 'queue_state';

  final AppDatabase _db;
  final AudioPlayer _player;
  final bool _configureSession;
  final PlayQueue _queue = PlayQueue();
  final Map<String, Track> _tracks = {};
  late final Future<void> _ready;
  Future<void> _serial = Future.value();
  Timer? _saveTimer;
  Timer? _periodicSave;
  int _uidCounter = 0;

  /// While edits are applied the player reports intermediate indexes; the queue
  /// model is already final then, so those reports are ignored.
  bool _applying = false;

  /// Where the song is, four times a second while anything listens: the time under the
  /// player's slider. One stream for every listener, so a rebuilt slider keeps its place.
  late final Stream<Duration> positionStream = _livePositions();
  Duration get position => _player.position;

  /// The player's own position stream counts on from the last report only while the
  /// Windows player calls itself "ready", and restarts its timer only on a new report:
  /// a song that played on while either went wrong stood at 0:00. Here the time counts on
  /// from the last report whenever the player says it is playing.
  Duration get livePosition {
    final event = _player.playbackEvent;
    final state = event.processingState;
    if (!_player.playing || state == ProcessingState.idle || state == ProcessingState.completed) {
      return _player.position;
    }
    final played = DateTime.now().difference(event.updateTime) * _player.speed;
    final at = event.updatePosition + (played.isNegative ? Duration.zero : played);
    final length = _player.duration;
    return length != null && length > Duration.zero && at > length ? length : at;
  }

  Stream<Duration> _livePositions() {
    Timer? timer;
    Duration? last;
    late final StreamController<Duration> out;
    void tick() {
      final now = livePosition;
      if (now == last) return; // paused: nothing new to draw
      last = now;
      out.add(now);
    }

    out = StreamController<Duration>.broadcast(
      onListen: () {
        last = null;
        tick();
        timer = Timer.periodic(const Duration(milliseconds: 250), (_) => tick());
      },
      onCancel: () => timer?.cancel(),
    );
    return out.stream;
  }
  QueueRepeat get repeatMode => _queue.repeat;
  bool get shuffled => _queue.shuffled;
  int get queueLength => _queue.length;

  /// The volume the user set; the player itself runs at this times the sleep-timer
  /// fade times the current track's loudness gain (see [_applyVolume]).
  Stream<double> get volumeStream => _volumeChanges.stream;
  double get volume => _volume;
  double _volume = 1.0;
  double _fade = 1.0;
  final _volumeChanges = StreamController<double>.broadcast();
  Timer? _volumeSave;

  /// App volume 0..1 (on top of the system volume). Remembered between runs.
  Future<void> setVolume(double value) async {
    final v = value.clamp(0.0, 1.0);
    _volume = v;
    _volumeChanges.add(v);
    await _applyVolume();
    _volumeSave?.cancel();
    _volumeSave = Timer(const Duration(milliseconds: 500), () => _db.putSetting(_volumeKey, v.toString()));
  }

  Future<void> _applyVolume() => _player.setVolume(_volume * _fade * gainFactor(_currentTrack?.gainDb));

  static const _volumeKey = 'volume';

  static const _endlessKey = 'endless';
  static const _speedKey = 'podcast_speed';

  /// "Graj bez końca": when the queue is about to end, more tracks are added from
  /// the playlist the queue came from (or the whole library).
  final endless = ValueNotifier<bool>(false);

  /// Playlist the current queue was started from; null = library.
  String? _context;

  /// Track ids "Graj bez końca" may add, for a playlist (or null: the library).
  /// Set by the app so it can leave out tracks that can't play offline.
  Future<List<String>> Function(String? playlistId)? endlessPool;
  bool _toppingUp = false;
  final _random = Random();

  /// Playback speed for long recordings (podcasts); music always plays at 1x.
  final podcastSpeed = ValueNotifier<double>(1.0);

  final sleepTimer = ValueNotifier<SleepTimer?>(null);
  Timer? _sleepTick;

  late final ListenTracker _listens = ListenTracker(_db);
  String? _positionFor; // trackId of the long recording being followed
  Duration _lastPosition = Duration.zero;

  /// Where to stream a track from when its file isn't on this device (null: offline).
  Uri? Function(String trackId)? streamUri;

  /// Have the server fetch a track listened to online ([wait]: until it can play).
  /// [url] is the source of a search result that isn't in the library.
  Future<void> Function(String trackId, {String? url, bool wait})? prepareStream;

  /// Links of search results played without adding them to the library.
  final Map<String, String> _sourceUrls = {};

  /// Search results playing without being in the library (no heart, no ⋮ menu for them).
  final notInLibrary = ValueNotifier<Set<String>>(const {});

  /// The link of a search result playing without being in the library, or null.
  String? sourceUrlOf(String trackId) => notInLibrary.value.contains(trackId) ? _sourceUrls[trackId] : null;

  /// A track the queue knows (also a search result played without adding it).
  Track? trackOf(String trackId) => _tracks[trackId];

  /// The search result is now in the library.
  void markInLibrary(String trackId) => notInLibrary.value = {...notInLibrary.value}..remove(trackId);

  /// Played from the server's online cache, which may first have to fetch it.
  static bool _online(Track? t) => t != null && t.online && !t.downloaded;

  /// Get the first track ready before playing it: the player gives up on a stream that
  /// takes long to start, and the server may need a few seconds to fetch it.
  Future<void> _prepareFirst(Track track) async {
    final prepare = prepareStream;
    if (!_online(track) || prepare == null) return;
    playbackState.add(playbackState.value.copyWith(processingState: AudioProcessingState.loading, playing: true));
    try {
      await prepare(track.id, url: _sourceUrls[track.id], wait: true);
    } catch (e) {
      debugPrint('preparing ${track.id} failed: $e'); // the player tries anyway and reports the error
    }
  }

  /// Start fetching the next online track while this one plays, so it starts at once.
  void _prepareNext() {
    final prepare = prepareStream;
    if (prepare == null || _queue.isEmpty) return;
    var next = _queue.index + 1;
    if (next >= _queue.length) {
      if (_queue.repeat != QueueRepeat.all) return;
      next = 0;
    }
    final track = _tracks[_queue.items[next].trackId];
    if (!_online(track)) return;
    unawaited(
      prepare(track!.id, url: _sourceUrls[track.id]).catchError((Object e) {
        debugPrint('preloading ${track.id} failed: $e');
      }),
    );
  }

  /// Play a search result online without adding it to the library.
  Future<void> playOnline(Track track, String url, {bool next = false}) async {
    _sourceUrls[track.id] = url;
    notInLibrary.value = {...notInLibrary.value, track.id};
    if (next && !_queue.isEmpty) {
      unawaited(prepareStream?.call(track.id, url: url).catchError((Object e) => debugPrint('preloading failed: $e')));
    }
    if (next && !_queue.isEmpty) return playNextTracks([track]);
    return playTracks([track]);
  }

  /// Play a list at once (a whole tower): items with a url play online without joining the library,
  /// items with null are library tracks.
  Future<void> playOnlineMany(List<(Track, String?)> items) async {
    if (items.isEmpty) return;
    for (final (track, url) in items) {
      if (url != null) _sourceUrls[track.id] = url;
    }
    notInLibrary.value = {
      ...notInLibrary.value,
      for (final (track, url) in items)
        if (url != null) track.id,
    };
    return playTracks([for (final (track, _) in items) track]);
  }

  /// Add a list after the queue's end, as [playOnlineMany] plays it (the rest of a tower).
  Future<void> addOnlineMany(List<(Track, String?)> items) async {
    if (items.isEmpty) return;
    for (final (track, url) in items) {
      if (url != null) _sourceUrls[track.id] = url;
    }
    notInLibrary.value = {
      ...notInLibrary.value,
      for (final (track, url) in items)
        if (url != null) track.id,
    };
    return addTracks([for (final (track, _) in items) track]);
  }

  /// Whether a track is anywhere in the play queue (its file must not be freed).
  bool isQueued(String trackId) => _queue.items.any((e) => e.trackId == trackId);

  /// Drop every occurrence of a track from the queue (it was deleted from the library).
  /// If it is the one playing, playback moves on to the next track first.
  Future<void> removeTrack(String trackId) => _run(() async {
    final current = _queue.current;
    if (current != null && current.trackId == trackId) {
      final next = [for (var i = _queue.index + 1; i < _queue.length; i++) i]
          .followedBy([for (var i = 0; i < _queue.index; i++) i])
          .where((i) => _queue.items[i].trackId != trackId)
          .firstOrNull;
      if (next == null) {
        await _player.stop();
        await _apply(_queue.load(const []));
        _tracks.remove(trackId);
        return;
      }
      _unpin();
      _applying = true;
      try {
        await _player.seek(Duration.zero, index: next);
        _queue.syncIndex(next);
      } finally {
        _applying = false;
      }
      _publishCurrent();
    }
    for (var i = _queue.length - 1; i >= 0; i--) {
      if (_queue.items[i].trackId == trackId) await _apply(_queue.removeAt(i));
    }
    _tracks.remove(trackId);
  });

  // -- endless play ---------------------------------------------------------------------

  Future<void> setEndless(bool on) async {
    endless.value = on;
    await _db.putSetting(_endlessKey, '$on');
    if (on) unawaited(_run(_topUp));
  }

  /// Keep at least two tracks ahead while "Graj bez końca" is on.
  Future<void> _topUp() async {
    if (!endless.value || _toppingUp || _queue.isEmpty || _queue.repeat != QueueRepeat.off) return;
    if (_queue.length - 1 - _queue.index >= 2) return;
    final pool = endlessPool;
    if (pool == null) return;
    _toppingUp = true;
    try {
      var ids = await pool(_context);
      if (ids.isEmpty && _context != null) ids = await pool(null); // playlist emptied: use the library
      final recent = [
        for (var i = _queue.index; i >= 0 && i > _queue.index - 50; i--) _queue.items[i].trackId,
        ...await _db.recentlyPlayed(50),
      ];
      final picked = pickEndless(ids, recent, 10, _random);
      final tracks = await _db.tracksById(picked);
      final list = [
        for (final id in picked)
          if (tracks[id] != null) tracks[id]!,
      ];
      if (list.isEmpty) return;
      _remember(list);
      await _apply(_queue.add(_entries(list)));
    } finally {
      _toppingUp = false;
    }
  }

  // -- sleep timer ----------------------------------------------------------------------

  /// Stop after [duration] (fading out over the last 10 seconds); null cancels.
  void setSleepTimer(Duration? duration) {
    _cancelSleep();
    if (duration == null) return;
    sleepTimer.value = SleepTimer(endsAt: DateTime.now().add(duration));
    _sleepTick = Timer.periodic(const Duration(milliseconds: 500), (_) => _onSleepTick());
  }

  void sleepAfterThisTrack() {
    _cancelSleep();
    sleepTimer.value = const SleepTimer(endOfTrack: true);
  }

  void _cancelSleep() {
    _sleepTick?.cancel();
    _sleepTick = null;
    if (_fade != 1.0) {
      _fade = 1.0;
      unawaited(_applyVolume());
    }
    sleepTimer.value = null;
  }

  Future<void> _onSleepTick() async {
    final left = sleepTimer.value?.remaining;
    if (left == null) return;
    if (!_player.playing) return; // paused by hand: the timer keeps counting
    const fade = Duration(seconds: 10);
    if (left <= Duration.zero) {
      await _player.pause();
      _cancelSleep();
      return;
    }
    if (left < fade) {
      _fade = left.inMilliseconds / fade.inMilliseconds;
      await _applyVolume();
    }
    sleepTimer.value = SleepTimer(endsAt: sleepTimer.value?.endsAt); // new object: listeners redraw the countdown
  }

  // -- long recordings --------------------------------------------------------------------

  Future<void> setPodcastSpeed(double speed) async {
    podcastSpeed.value = speed;
    await _db.putSetting(_speedKey, '$speed');
    final t = _currentTrack;
    if (t != null && isLong(t.durationMs)) await _player.setSpeed(speed);
  }

  Track? get _currentTrack {
    final current = _queue.current;
    return current == null ? null : _tracks[current.trackId];
  }

  bool get currentIsLong => isLong(_currentTrack?.durationMs);

  /// The current item changed: count it in history later, remember where the last
  /// long recording stopped, and continue this one where it was left.
  Future<void> _onItemChanged() async {
    final previous = _positionFor;
    if (previous != null) {
      final prevTrack = _tracks[previous];
      final keep = resumePosition(_lastPosition.inMilliseconds, prevTrack?.durationMs);
      if (keep == null) {
        await _db.clearPosition(previous);
      } else {
        await _db.savePosition(previous, keep.inMilliseconds);
      }
    }
    final current = _queue.current;
    final track = _currentTrack;
    await _applyVolume(); // each track has its own loudness gain
    await _listens.item(current?.uid, track?.id, track?.durationMs);
    _prepareNext();
    if (track != null && isLong(track.durationMs)) {
      _positionFor = track.id;
      await _player.setSpeed(podcastSpeed.value);
      final resume = resumePosition(await _db.savedPosition(track.id), track.durationMs);
      if (resume != null && _player.position < const Duration(seconds: 5)) await _player.seek(resume);
    } else {
      _positionFor = null;
      if (_player.speed != 1.0) await _player.setSpeed(1.0);
    }
  }

  void _onPosition(Duration position) {
    _lastPosition = position;
    final track = _currentTrack;
    if (track == null) return;
    final duration = track.durationMs != null ? Duration(milliseconds: track.durationMs!) : _player.duration;
    if (_player.playing) unawaited(_listens.tick());
    final sleep = sleepTimer.value;
    if (sleep != null &&
        sleep.endOfTrack &&
        duration != null &&
        _player.playing &&
        position >= duration - const Duration(milliseconds: 400)) {
      unawaited(_player.pause());
      _cancelSleep();
    }
  }

  Future<void> _init() async {
    _listens.device = await _db.deviceId();
    endless.value = await _db.getSetting(_endlessKey) == 'true';
    podcastSpeed.value = double.tryParse(await _db.getSetting(_speedKey) ?? '') ?? 1.0;
    _player.positionStream.listen(_onPosition);
    _player.durationStream.listen(_onDuration);
    _player.positionDiscontinuityStream.listen((jump) {
      // The player looped the same item back to its start.
      final same = jump.previousEvent.currentIndex == jump.event.currentIndex;
      if (jump.reason == PositionDiscontinuityReason.autoAdvance && same) unawaited(_listens.startedAgain());
    });
    final savedVolume = double.tryParse(await _db.getSetting(_volumeKey) ?? '');
    if (savedVolume != null) _volume = savedVolume.clamp(0.0, 1.0);
    await _applyVolume();
    if (_configureSession) {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
      // Headphones unplugged / Bluetooth disconnected: pause instead of blasting the speaker.
      session.becomingNoisyEventStream.listen((_) => pause());
    }

    _player.playbackEventStream.listen(
      (_) => _broadcastState(),
      onError: (Object e, StackTrace st) {
        debugPrint('playback error: $e');
      },
    );
    _player.playingStream.listen((playing) {
      unawaited(_listens.playing(playing));
      _broadcastState();
      _scheduleSave();
      _periodicSave?.cancel();
      if (playing) {
        _periodicSave = Timer.periodic(const Duration(seconds: 20), (_) => _saveState());
      }
    });
    _player.currentIndexStream.listen((index) {
      if (_applying) return;
      if (_pinnedIndex != null && index != _pinnedIndex) return; // a jump back being undone (see _pinIndex)
      _queue.syncIndex(index);
      unawaited(_onItemChanged());
      unawaited(_run(_topUp));
      _publishCurrent();
      _broadcastState();
      _scheduleSave();
    });
    _player.processingStateStream.listen((state) {
      // Safety net for "Graj bez końca": if the queue ran out anyway, add more and go on.
      if (state == ProcessingState.completed && endless.value && _queue.repeat == QueueRepeat.off) {
        unawaited(
          _run(() async {
            final before = _queue.length;
            await _topUp();
            if (_queue.length > before) {
              await _player.seek(Duration.zero, index: before);
              _startPlaying();
            }
          }),
        );
      }
    });
    _player.errorStream.listen((error) {
      // A missing or broken file must not stop an all-night session: skip it.
      debugPrint('player error at ${_queue.index}: ${error.message}');
      if (_queue.index + 1 < _queue.length || _queue.repeat != QueueRepeat.off || endless.value) {
        unawaited(skipToNext());
      }
    });
  }

  // -- public API used by the UI -----------------------------------------------------

  /// Replace the queue with [tracks] and start playing at [start].
  /// [playlistId] says where the tracks come from, for "Graj bez końca" (null: library).
  Future<void> playTracks(List<Track> tracks, {int start = 0, bool shuffle = false, String? playlistId}) async {
    if (!shuffle && start >= 0 && start < tracks.length) await _prepareFirst(tracks[start]);
    return _run(() async {
      if (tracks.isEmpty) return;
      _remember(tracks);
      _context = playlistId;
      await _apply(_queue.load(_entries(tracks), start: start, shuffle: shuffle));
      await _onItemChanged();
      _startPlaying();
      await _topUp();
    });
  }

  /// Add many tracks to the queue at once, keeping the order.
  Future<void> addTracksToQueue(List<Track> tracks, {bool next = false}) =>
      next ? playNextTracks(tracks) : addTracks(tracks);

  Future<void> playNextTracks(List<Track> tracks) => _run(() async {
    final wasEmpty = _queue.isEmpty;
    _remember(tracks);
    await _apply(_queue.playNext(_entries(tracks)));
    if (wasEmpty) _startPlaying();
  });

  Future<void> addTracks(List<Track> tracks) => _run(() async {
    final wasEmpty = _queue.isEmpty;
    _remember(tracks);
    await _apply(_queue.add(_entries(tracks)));
    if (wasEmpty) _startPlaying();
  });

  Future<void> moveQueueItem(int from, int to) => _run(() => _apply(_queue.move(from, to)));

  @override
  Future<void> removeQueueItemAt(int index) => _run(() => _apply(_queue.removeAt(index)));

  Future<void> cycleRepeatMode() {
    final next = QueueRepeat.values[(_queue.repeat.index + 1) % QueueRepeat.values.length];
    return setRepeatMode(_toServiceRepeat(next));
  }

  Future<void> toggleShuffle() =>
      setShuffleMode(_queue.shuffled ? AudioServiceShuffleMode.none : AudioServiceShuffleMode.all);

  // -- AudioHandler (system controls end up here too) -------------------------------

  @override
  Future<void> play() async {
    if (_queue.isEmpty) return;
    if (_player.processingState == ProcessingState.completed) {
      await _player.seek(Duration.zero, index: 0);
    }
    _startPlaying();
  }

  @override
  Future<void> pause() => _player.pause();

  /// Save the listening in progress now, so statistics and history include it.
  Future<void> saveListening() => _listens.saveNow();

  @override
  Future<void> stop() async {
    await _listens.flush();
    await _saveState();
    await _player.stop();
    await super.stop();
  }

  @override
  Future<void> seek(Duration position) {
    _unpin();
    return _player.seek(position);
  }

  @override
  Future<void> skipToNext() => _run(() async {
    _unpin();
    if (_queue.isEmpty) return;
    var target = _queue.index + 1;
    if (target >= _queue.length) {
      if (_queue.repeat == QueueRepeat.off) return;
      target = 0;
    }
    await _player.seek(Duration.zero, index: target);
    if (!_player.playing) _startPlaying(); // next / previous always play, even from pause
  });

  @override
  Future<void> skipToPrevious() => _run(() async {
    _unpin();
    if (_queue.isEmpty) return;
    if (_player.position > const Duration(seconds: 3)) {
      await _player.seek(Duration.zero);
    } else {
      var target = _queue.index - 1;
      if (target < 0) target = _queue.repeat == QueueRepeat.off ? 0 : _queue.length - 1;
      await _player.seek(Duration.zero, index: target);
    }
    if (!_player.playing) _startPlaying();
  });

  @override
  Future<void> skipToQueueItem(int index) => _run(() async {
    _unpin();
    if (index < 0 || index >= _queue.length) return;
    await _player.seek(Duration.zero, index: index);
    if (!_player.playing) _startPlaying();
  });

  @override
  Future<void> setShuffleMode(AudioServiceShuffleMode shuffleMode) => _run(() async {
    await _apply(_queue.setShuffle(shuffleMode != AudioServiceShuffleMode.none));
  });

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode repeatMode) => _run(() async {
    final mode = switch (repeatMode) {
      AudioServiceRepeatMode.none => QueueRepeat.off,
      AudioServiceRepeatMode.one => QueueRepeat.one,
      _ => QueueRepeat.all,
    };
    _queue.repeat = mode;
    await _player.setLoopMode(switch (mode) {
      QueueRepeat.off => LoopMode.off,
      QueueRepeat.all => LoopMode.all,
      QueueRepeat.one => LoopMode.one,
    });
    _broadcastState();
    _scheduleSave();
  });

  @override
  Future<void> onTaskRemoved() async {
    // Android: swiping the app away keeps the music playing; only save the queue.
    await _saveState();
  }

  // -- restoring the last session ------------------------------------------------------

  /// Bring back the queue from the last run (paused, at the saved position).
  Future<void> restore() => _run(() async {
    await _ready;
    final raw = await _db.getSetting(_stateKey);
    if (raw == null) return;
    try {
      final state = jsonDecode(raw) as Map<String, dynamic>;
      List<QueueEntry> parse(Object? list) => [
        for (final item in (list as List? ?? const [])) QueueEntry((item as List)[0] as String, item[1] as String),
      ];
      final items = parse(state['items']);
      final original = parse(state['original']);
      final tracks = await _db.tracksById(items.map((e) => e.trackId));
      final available = items.where((e) => tracks.containsKey(e.trackId)).toList();
      if (available.isEmpty) return;
      final savedIndex = state['index'] as int? ?? 0;
      final currentUid = savedIndex < items.length ? items[savedIndex].uid : null;
      var index = available.indexWhere((e) => e.uid == currentUid);
      final keepPosition = index >= 0;
      if (index < 0) index = 0;
      _tracks.addAll(tracks);
      _context = state['context'] as String?;
      _queue.restore(
        items: available,
        original: original.where((e) => tracks.containsKey(e.trackId)).toList(),
        index: index,
        shuffled: state['shuffled'] == true,
        repeat: QueueRepeat.values.byName(state['repeat'] as String? ?? 'off'),
      );
      await _player.setLoopMode(switch (_queue.repeat) {
        QueueRepeat.off => LoopMode.off,
        QueueRepeat.all => LoopMode.all,
        QueueRepeat.one => LoopMode.one,
      });
      final position = keepPosition ? Duration(milliseconds: state['positionMs'] as int? ?? 0) : Duration.zero;
      // Windows loads now and is held on the saved item (see _pinIndex): loaded
      // lazily at the first play it started from the first track instead.
      final windows = defaultTargetPlatform == TargetPlatform.windows;
      await _player.setAudioSources(
        [for (final e in available) _source(e)],
        initialIndex: index,
        initialPosition: position,
        preload: windows,
      );
      if (windows && index > 0) {
        await _player.seek(position, index: index);
        _pinIndex(index, position: position);
      }
      _publishQueue();
      _publishCurrent();
      _broadcastState();
      final track = _currentTrack;
      // It was counted (or not) in the last session: listening time still adds up.
      await _listens.item(_queue.current?.uid, track?.id, track?.durationMs, alreadyCounted: true);
      if (track != null && isLong(track.durationMs)) {
        _positionFor = track.id;
        await _player.setSpeed(podcastSpeed.value);
      }
    } catch (e) {
      debugPrint('could not restore queue: $e');
    }
  });

  // -- internals ------------------------------------------------------------------------

  int _pinGeneration = 0;
  int? _pinnedIndex;

  /// Windows (just_audio_windows) may ignore the item a new list should start at, or
  /// jump back to the first item a moment after the jump, while the list opens:
  /// tapping a track then played the top one. For a few seconds after loading, put
  /// the player back on [index] whenever it reports another item. Anything the user
  /// does next (another track, next, previous, seek) ends this through [_unpin].
  void _pinIndex(int index, {Duration position = Duration.zero}) {
    final generation = ++_pinGeneration;
    _pinnedIndex = index;
    var fixes = 0;
    late final StreamSubscription<int?> sub;
    void end() {
      if (generation == _pinGeneration) _pinnedIndex = null;
      unawaited(sub.cancel());
    }

    sub = _player.currentIndexStream.listen((i) {
      if (generation != _pinGeneration) return end();
      if (i != null && i != index && fixes < 5) {
        fixes++;
        unawaited(_player.seek(position, index: index).catchError((Object e) => debugPrint('re-seek failed: $e')));
      }
    });
    Timer(const Duration(seconds: 4), end);
  }

  void _unpin() {
    _pinGeneration++;
    _pinnedIndex = null;
  }

  /// Run queue operations one at a time so the player's playlist never diverges.
  Future<void> _run(Future<void> Function() action) {
    final result = _serial.then((_) => _ready).then((_) => action());
    _serial = result.catchError((Object e) => debugPrint('queue operation failed: $e'));
    return result;
  }

  /// Start playback without waiting for it. just_audio's play() completes only when
  /// playback is paused or stops, so awaiting it inside [_run] held every later queue
  /// operation (next, previous, tapping a track) until the user pressed pause.
  void _startPlaying() {
    unawaited(_player.play().catchError((Object e) => debugPrint('play failed: $e')));
  }

  void _remember(List<Track> tracks) {
    for (final t in tracks) {
      _tracks[t.id] = t;
    }
  }

  List<QueueEntry> _entries(List<Track> tracks) => [
    for (final t in tracks) QueueEntry('${DateTime.now().microsecondsSinceEpoch}-${_uidCounter++}', t.id),
  ];

  /// Lengths the player found for tracks that came without one (e.g. tower songs played online).
  final Map<String, Duration> _foundDurations = {};

  void _onDuration(Duration? duration) {
    final current = _queue.current;
    if (duration == null || duration <= Duration.zero || current == null) return;
    if (_tracks[current.trackId]?.durationMs != null || _foundDurations[current.trackId] == duration) return;
    _foundDurations[current.trackId] = duration;
    _publishCurrent();
    _publishQueue();
  }

  MediaItem _mediaItem(QueueEntry e) {
    final t = _tracks[e.trackId];
    return MediaItem(
      id: e.uid,
      title: t?.title ?? e.trackId,
      artist: t?.artist,
      album: t?.album,
      duration: t?.durationMs != null ? Duration(milliseconds: t!.durationMs!) : _foundDurations[e.trackId],
      artUri: t?.coverPath != null ? Uri.file(t!.coverPath!) : null,
      extras: {'trackId': e.trackId},
    );
  }

  AudioSource _source(QueueEntry e) {
    final track = _tracks[e.trackId]!;
    if (!track.downloaded) {
      final uri = streamUri?.call(track.id);
      if (uri != null) return AudioSource.uri(uri, tag: _mediaItem(e));
    }
    return AudioSource.file(track.filePath, tag: _mediaItem(e));
  }

  Future<void> _apply(List<QueueEdit> edits) async {
    _applying = true;
    try {
      await _applyEdits(edits);
    } finally {
      _applying = false;
    }
    _publishQueue();
    _publishCurrent();
    _broadcastState();
    _scheduleSave();
  }

  Future<void> _applyEdits(List<QueueEdit> edits) async {
    for (final edit in edits) {
      switch (edit) {
        case ReplaceEdit(:final entries, :final index):
          // On Windows (just_audio_windows) the list often starts from its first
          // item whatever initialIndex says (the system refuses the jump while the
          // list is still opening, more so when loaded during playback): tapping a
          // track in the library played the top one. Load while paused, then jump
          // to the item the same way "next"/"previous" do. The callers start
          // playback again afterwards.
          _unpin();
          if (_player.playing) await _player.pause();
          await _player.setAudioSources([for (final e in entries) _source(e)], initialIndex: index);
          if (index > 0) {
            await _player.seek(Duration.zero, index: index);
            _pinIndex(index);
          }
        case InsertEdit(:final at, :final entries):
          await _player.insertAudioSources(at, [for (final e in entries) _source(e)]);
        case RemoveRangeEdit(:final start, :final end):
          await _player.removeAudioSourceRange(start, end);
        case MoveEdit(:final from, :final to):
          await _player.moveAudioSource(from, to);
      }
    }
  }

  void _publishQueue() => queue.add([for (final e in _queue.items) _mediaItem(e)]);

  void _publishCurrent() {
    final current = _queue.current;
    mediaItem.add(current == null ? null : _mediaItem(current));
  }

  static AudioServiceRepeatMode _toServiceRepeat(QueueRepeat mode) => switch (mode) {
    QueueRepeat.off => AudioServiceRepeatMode.none,
    QueueRepeat.all => AudioServiceRepeatMode.all,
    QueueRepeat.one => AudioServiceRepeatMode.one,
  };

  /// [control] with its spoken label in the app's language.
  static MediaControl _control(MediaControl control, String label) =>
      MediaControl(androidIcon: control.androidIcon, label: label, action: control.action);

  /// Words the notification again after a language change.
  void relabel() => _broadcastState();

  void _broadcastState() {
    final playing = _player.playing;
    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          _control(MediaControl.skipToPrevious, l10n.previous),
          playing ? _control(MediaControl.pause, l10n.pause) : _control(MediaControl.play, l10n.playAction),
          _control(MediaControl.skipToNext, l10n.next),
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
          MediaAction.skipToQueueItem,
          MediaAction.setShuffleMode,
          MediaAction.setRepeatMode,
        },
        androidCompactActionIndices: const [0, 1, 2],
        processingState: switch (_player.processingState) {
          ProcessingState.idle => AudioProcessingState.idle,
          ProcessingState.loading => AudioProcessingState.loading,
          ProcessingState.buffering => AudioProcessingState.buffering,
          ProcessingState.ready => AudioProcessingState.ready,
          ProcessingState.completed => AudioProcessingState.completed,
        },
        playing: playing,
        updatePosition: _player.position,
        bufferedPosition: _player.bufferedPosition,
        speed: _player.speed,
        queueIndex: _queue.index >= 0 ? _queue.index : null,
        shuffleMode: _queue.shuffled ? AudioServiceShuffleMode.all : AudioServiceShuffleMode.none,
        repeatMode: _toServiceRepeat(_queue.repeat),
      ),
    );
  }

  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(seconds: 2), _saveState);
  }

  Future<void> _saveState() async {
    final longId = _positionFor;
    if (longId != null) {
      final keep = resumePosition(_player.position.inMilliseconds, _tracks[longId]?.durationMs);
      if (keep != null) await _db.savePosition(longId, keep.inMilliseconds);
    }
    final state = {
      'items': [
        for (final e in _queue.items) [e.uid, e.trackId],
      ],
      'original': [
        for (final e in _queue.originalOrder) [e.uid, e.trackId],
      ],
      'index': _queue.index,
      'positionMs': _player.position.inMilliseconds,
      'shuffled': _queue.shuffled,
      'repeat': _queue.repeat.name,
      'context': _context,
    };
    try {
      await _db.putSetting(_stateKey, jsonEncode(state));
    } catch (e) {
      debugPrint('could not save queue: $e');
    }
  }
}
