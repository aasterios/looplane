import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:looplane/data/database.dart';
import 'package:looplane/player/audio_handler.dart';

/// Behaves like just_audio where it matters here: play() completes only when
/// playback is paused or stopped.
class FakePlayer implements AudioPlayer {
  final _playing = StreamController<bool>.broadcast();
  final _index = StreamController<int?>.broadcast();
  final _events = StreamController<PlaybackEvent>.broadcast();
  final durations = StreamController<Duration?>.broadcast();
  Completer<void>? _playCall;

  bool _isPlaying = false;
  int? _current;
  int sources = 0;
  final seeks = <int?>[];

  @override
  bool get playing => _isPlaying;
  @override
  PlaybackEvent get playbackEvent => PlaybackEvent();
  @override
  Duration? get duration => null;

  @override
  int? get currentIndex => _current;

  @override
  Future<void> play() {
    if (_isPlaying) return Future.value();
    _isPlaying = true;
    _playing.add(true);
    _playCall = Completer<void>();
    return _playCall!.future; // like just_audio: done only once paused
  }

  @override
  Future<void> pause() async {
    _isPlaying = false;
    _playing.add(false);
    _playCall?.complete();
    _playCall = null;
  }

  @override
  Future<Duration?> setAudioSources(List<AudioSource> children,
      {bool preload = true, int? initialIndex, Duration? initialPosition, ShuffleOrder? shuffleOrder}) async {
    sources = children.length;
    _setIndex(initialIndex ?? 0);
    return null;
  }

  @override
  Future<void> seek(Duration? position, {int? index}) async {
    seeks.add(index);
    if (index != null) _setIndex(index);
  }

  void _setIndex(int index) {
    _current = index;
    _index.add(index);
  }

  @override
  Stream<bool> get playingStream => _playing.stream;
  @override
  Stream<int?> get currentIndexStream => _index.stream;
  @override
  Stream<PlaybackEvent> get playbackEventStream => _events.stream;

  @override
  Stream<Duration?> get durationStream => durations.stream;
  @override
  Stream<Duration> get positionStream => const Stream.empty();
  @override
  Stream<ProcessingState> get processingStateStream => const Stream.empty();
  @override
  Stream<PlayerException> get errorStream => const Stream.empty();
  @override
  Stream<PositionDiscontinuity> get positionDiscontinuityStream => const Stream.empty();
  @override
  ProcessingState get processingState => ProcessingState.ready;
  @override
  Duration get position => Duration.zero;
  @override
  Duration get bufferedPosition => Duration.zero;
  @override
  double get speed => 1.0;
  @override
  double volume = 1.0;
  @override
  Future<void> setVolume(double volume) async => this.volume = volume;
  @override
  Future<void> setSpeed(double speed) async {}
  @override
  Future<void> setLoopMode(LoopMode mode) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Track track(String id, {double? gainDb}) => Track(
      online: false,
      id: id,
      gainDb: gainDb,
      title: 'Utwór $id',
      filePath: '/music/$id.mp3',
      sizeBytes: 1,
      fileModifiedMs: 0,
      addedAtMs: 0,
      searchKey: id,
      downloaded: true,
    );

void main() {
  late AppDatabase db;
  late FakePlayer player;
  late LooplaneAudioHandler handler;
  const wait = Duration(seconds: 2);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    player = FakePlayer();
    handler = LooplaneAudioHandler(db, player: player, configureSession: false);
  });

  tearDown(() => db.close());

  test('next, previous and tapping a track work while music is playing', () async {
    final tracks = [track('a'), track('b'), track('c'), track('d')];
    await handler.playTracks(tracks).timeout(wait);
    expect(player.playing, isTrue);

    await handler.skipToNext().timeout(wait);
    expect(player.currentIndex, 1);
    await handler.skipToNext().timeout(wait);
    expect(player.currentIndex, 2);
    await handler.skipToPrevious().timeout(wait);
    expect(player.currentIndex, 1);

    // Tapping another track in the list while one plays.
    await handler.playTracks(tracks, start: 3).timeout(wait);
    expect(player.currentIndex, 3);
    expect(player.playing, isTrue);

    await handler.skipToQueueItem(0).timeout(wait);
    expect(player.currentIndex, 0);
  });

  test('pause stays paused: earlier taps are not replayed afterwards', () async {
    final tracks = [track('a'), track('b'), track('c')];
    await handler.playTracks(tracks).timeout(wait);
    await handler.skipToNext().timeout(wait);
    await handler.pause();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(player.playing, isFalse);
    expect(player.currentIndex, 1);

    await handler.play();
    expect(player.playing, isTrue);
  });

  test('the player volume is the user volume times the track loudness gain', () async {
    expect(gainFactor(null), 1.0);
    expect(gainFactor(2.5), 1.0); // never louder than full volume
    expect(gainFactor(-6.0206), closeTo(0.5, 0.001));

    await handler.playTracks([track('a', gainDb: -6.0206), track('b')]).timeout(wait);
    await handler.setVolume(0.8);
    expect(handler.volume, 0.8);
    expect(player.volume, closeTo(0.4, 0.001));

    await handler.skipToNext().timeout(wait);
    expect(player.volume, closeTo(0.8, 0.001));
    expect(handler.volume, 0.8);
  });

  test('playOnlineMany queues every track; only the online ones are marked as not in the library', () async {
    await handler.playOnlineMany([(track('a'), 'https://www.youtube.com/watch?v=a'), (track('b'), null),
      (track('c'), 'https://www.youtube.com/watch?v=c')]).timeout(wait);
    expect(player.sources, 3);
    expect(handler.notInLibrary.value, {'a', 'c'});
    expect(handler.sourceUrlOf('c'), 'https://www.youtube.com/watch?v=c');
  });

  test('a track without a known length takes the length the player finds', () async {
    await handler.playTracks([track('a')]).timeout(wait);
    expect(handler.mediaItem.value?.duration, isNull);
    player.durations.add(const Duration(seconds: 200));
    await Future<void>.delayed(Duration.zero);
    expect(handler.mediaItem.value?.duration, const Duration(seconds: 200));
  });

  test('next and previous start playing when paused', () async {
    await handler.playTracks([track('a'), track('b'), track('c')]).timeout(wait);
    await handler.pause();
    expect(player.playing, isFalse);

    await handler.skipToNext().timeout(wait);
    expect(player.currentIndex, 1);
    expect(player.playing, isTrue);

    await handler.pause();
    await handler.skipToPrevious().timeout(wait);
    expect(player.currentIndex, 0);
    expect(player.playing, isTrue);
  });
}
