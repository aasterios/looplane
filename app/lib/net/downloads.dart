import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../data/database.dart';
import '../data/library_scanner.dart';
import '../data/storage.dart';
import 'server_api.dart';
import 'server_connection.dart';
import '../l10n/l10n.dart';

enum DownloadPhase { starting, queued, downloading, converting, toDevice, done, failed }

class DownloadTask {
  DownloadTask({required this.key, required this.title, this.artist, this.thumbnail, this.quiet = false});

  /// Track id when known (search results), otherwise the pasted link until the server names the track.
  String key;
  String title;
  String? artist;
  String? thumbnail;

  /// Part of a bigger import: no "Dodano" message for each track.
  final bool quiet;
  DownloadPhase phase = DownloadPhase.starting;
  double progress = 0;
  /// Why it failed, worded when shown, so it follows the language.
  String Function()? errorText;
  String? get error => errorText?.call();
  String? jobId;
  String? trackId;

  /// The playlist the track goes to once it is on this device, if the user chose one.
  PlaylistTarget? playlist;

  bool get isActive => phase != DownloadPhase.done && phase != DownloadPhase.failed;

  String get label => switch (phase) {
    DownloadPhase.starting => l10n.dlStarting,
    DownloadPhase.queued => l10n.dlQueued,
    DownloadPhase.downloading => l10n.dlServer((progress * 100).round()),
    DownloadPhase.converting => l10n.dlConverting((progress * 100).round()),
    DownloadPhase.toDevice => l10n.dlToDevice((progress * 100).round()),
    DownloadPhase.done => l10n.dlDone,
    DownloadPhase.failed => error ?? l10n.dlFailed,
  };
}

/// One bar for the whole way: server download + conversion (0..0.85), then to this device.
double overallProgress(DownloadTask task) => switch (task.phase) {
  DownloadPhase.toDevice => 0.85 + 0.15 * task.progress,
  DownloadPhase.done => 1,
  _ => 0.85 * task.progress,
};

/// One line for the downloads panel header, e.g. "Pobieram 5 utworów (2 w kolejce) · 1 nie udało się".
/// Empty when there is nothing to show.
String downloadsSummary(Iterable<DownloadTask> tasks) {
  final active = tasks.where((t) => t.isActive).toList();
  final waiting = active.where((t) => t.phase == DownloadPhase.starting || t.phase == DownloadPhase.queued).length;
  final failed = tasks.where((t) => t.phase == DownloadPhase.failed).length;
  final parts = <String>[
    if (active.isNotEmpty)
      '${l10n.dlSummary(active.length)}'
          '${waiting > 0 && waiting < active.length ? l10n.dlSummaryQueued(waiting) : ''}',
    if (failed > 0) l10n.dlSummaryFailed(failed),
  ];
  return parts.join(' · ');
}

/// A playlist that downloaded tracks are added to.
typedef PlaylistTarget = ({String id, String name});

/// Asks the server to download tracks, follows the jobs, then copies the finished
/// MP3 (and cover) to this device so it plays offline.
class DownloadManager extends ChangeNotifier {
  DownloadManager(this._connection, this._storage, this._scanner);

  final ServerConnection _connection;
  final MusicStorage _storage;
  final LibraryScanner _scanner;
  final Map<String, DownloadTask> _tasks = {};
  final _notices = StreamController<String>.broadcast();
  Timer? _poll;
  bool _polling = false;

  /// Called after a track lands in the library (sync then records it).
  VoidCallback? onTrackAdded;

  /// Adds a downloaded track to a playlist; gives the playlist's name and whether the
  /// track was added (false: it was already there), or null when the playlist is gone.
  Future<({String name, bool added})?> Function(String playlistId, String trackId)? addToPlaylist;

  PlaylistTarget? _target;

  /// The playlist chosen in Szukaj for "Pobierz do playlisty"; kept while the app runs.
  PlaylistTarget? get target => _target;

  set target(PlaylistTarget? value) {
    _target = value;
    notifyListeners();
  }

  /// Short messages for the user ("Dodano: …").
  Stream<String> get notices => _notices.stream;

  List<DownloadTask> get tasks => _tasks.values.toList().reversed.toList();

  DownloadTask? taskFor(String key) => _tasks[key];

  bool get hasActive => _tasks.values.any((t) => t.isActive);

  ServerApi get _api {
    final api = _connection.api;
    if (api == null || !_connection.isOnline) throw const OfflineException();
    return api;
  }

  /// A search result. SoundCloud ids are passed along so the server needn't look them up.
  Future<void> addHit(SearchHit hit, {PlaylistTarget? playlist}) => _add(
    DownloadTask(key: hit.trackId, title: hit.title, artist: hit.artist, thumbnail: hit.thumbnail)..playlist = playlist,
    hit.url,
    _hitDetails(hit),
  );

  static Map<String, Object?> _hitDetails(SearchHit hit) => {
    'source': hit.source,
    'source_id': hit.sourceId,
    'title': hit.title,
    'artist': hit.artist,
    'album': hit.album,
    'duration_s': hit.durationS,
    'thumbnail': hit.thumbnail,
  };

  // -- listening online ---------------------------------------------------------------

  /// Brings tracks the server just added into the library here (a sync).
  Future<void> Function()? refreshLibrary;

  /// Add search results to the library without downloading them (listened to online),
  /// and to [playlist] if given. Reports the outcome in [notices].
  Future<void> addHitsOnline(List<SearchHit> hits, {PlaylistTarget? playlist}) =>
      _addOnline([for (final hit in hits) (key: hit.trackId, url: hit.url, details: _hitDetails(hit))], playlist);

  final Set<String> _addingOnline = {};

  /// A search result (by track id) is being added to the library online right now.
  bool isAddingOnline(String trackId) => _addingOnline.contains(trackId);

  /// Add the search result playing now (see [previewTrack]) to the library, online.
  Future<void> addPlayingOnline(Track track, String url) => _addOnline([
    (
      key: track.id,
      url: url,
      details: {
        'title': track.title,
        'artist': track.artist,
        'album': track.album,
        'duration_s': track.durationMs == null ? null : track.durationMs! ~/ 1000,
      },
    ),
  ], null);

  /// Download the search result playing now into the library.
  Future<void> downloadPlaying(Track track, String url) => _add(
    DownloadTask(key: track.id, title: track.title, artist: track.artist),
    url,
    {
      'title': track.title,
      'artist': track.artist,
      'album': track.album,
      'duration_s': track.durationMs == null ? null : track.durationMs! ~/ 1000,
    },
  );

  Future<void> _addOnline(
    List<({String key, String url, Map<String, Object?> details})> items,
    PlaylistTarget? playlist,
  ) async {
    final keys = {for (final item in items) item.key};
    _addingOnline.addAll(keys);
    notifyListeners();
    try {
      final api = _api;
      final added = [for (final item in items) await api.addOnline(item.url, extra: item.details)];
      await refreshLibrary?.call();
      if (added.isEmpty) return;
      final what = added.length == 1 ? added.first.title : l10n.trackCount(added.length);
      if (playlist == null) {
        _notices.add(l10n.dlAddedOnline(what));
        return;
      }
      var fresh = 0;
      String? name;
      for (final track in added) {
        final result = await addToPlaylist?.call(playlist.id, track.id);
        if (result == null) {
          _notices.add(l10n.dlAddedOnlineGone(what, playlist.name));
          return;
        }
        name = result.name;
        if (result.added) fresh++;
      }
      _notices.add(
        fresh == 0
            ? (added.length == 1 ? l10n.songAlreadyOn('$name') : l10n.allAlreadyOn('$name'))
            : l10n.dlAddedToOnline('$name', what),
      );
    } catch (e) {
      _notices.add(friendlyError(e));
    } finally {
      _addingOnline.removeAll(keys);
      notifyListeners();
    }
  }

  /// Download a track that is in the library for listening online.
  Future<void> downloadOnline(Track track) => _start(
    DownloadTask(key: track.id, title: track.title, artist: track.artist),
    (api) => api.downloadOnline(track.id),
  );

  /// A search result as a track the player can stream without it being in the library.
  /// Its cover is fetched into a temporary file.
  Future<Track> previewTrack(SearchHit hit) async {
    String? coverPath;
    final thumbnail = hit.thumbnail;
    if (thumbnail != null) {
      try {
        final response = await http.get(Uri.parse(thumbnail)).timeout(const Duration(seconds: 5));
        if (response.statusCode == 200) {
          final file = File('${(await getTemporaryDirectory()).path}/looplane-online-${hit.trackId}.jpg');
          await file.writeAsBytes(response.bodyBytes);
          coverPath = file.path;
        }
      } catch (_) {
        // plays fine without a cover
      }
    }
    return Track(
      id: hit.trackId,
      title: hit.title,
      artist: hit.artist,
      album: hit.album,
      durationMs: hit.durationS == null ? null : hit.durationS! * 1000,
      filePath: '',
      coverPath: coverPath,
      sizeBytes: 0,
      fileModifiedMs: 0,
      addedAtMs: DateTime.now().millisecondsSinceEpoch,
      searchKey: '',
      downloaded: false,
      online: true,
    );
  }

  /// A Spotify track the user matched to a YouTube Music song: Spotify's tags, YouTube's audio.
  Future<void> addSpotifyChoice(
    SpotifyInfo spotify,
    SearchHit candidate, {
    bool quiet = false,
    PlaylistTarget? playlist,
  }) => _add(
    DownloadTask(
      key: candidate.trackId,
      title: spotify.title,
      artist: spotify.artist,
      thumbnail: spotify.thumbnail,
      quiet: quiet,
    )..playlist = playlist,
    candidate.url,
    {
      'title': spotify.title,
      'artist': spotify.artist,
      'album': spotify.album ?? candidate.album,
      'duration_s': spotify.durationS ?? candidate.durationS,
      'thumbnail': spotify.thumbnail ?? candidate.thumbnail,
    },
  );

  /// A pasted link (YouTube, SoundCloud or another site yt-dlp supports).
  Future<void> addLink(String url, {PlaylistTarget? playlist}) =>
      _add(DownloadTask(key: url.trim(), title: url.trim())..playlist = playlist, url.trim(), const {});

  /// A podcast episode (the server knows its audio address from the feed).
  Future<void> addEpisode(Podcast podcast, PodcastEpisode episode) => _start(
    DownloadTask(
      key: episode.trackId,
      title: episode.title,
      artist: podcast.title,
      thumbnail: episode.imageUrl ?? podcast.imageUrl,
    ),
    (api) => api.downloadEpisode(podcast.id, episode.id),
  );

  void dismiss(String key) {
    if (_tasks[key]?.isActive == false) {
      _tasks.remove(key);
      notifyListeners();
    }
  }

  /// Hide every failed download from the list.
  void dismissFailed() {
    final before = _tasks.length;
    _tasks.removeWhere((_, t) => t.phase == DownloadPhase.failed);
    if (_tasks.length != before) notifyListeners();
  }

  Future<void> _add(DownloadTask task, String url, Map<String, Object?> extra) =>
      _start(task, (api) => api.addTrack(url, extra: extra));

  Future<void> _start(DownloadTask task, Future<AddResult> Function(ServerApi api) request) async {
    final existing = _tasks[task.key];
    if (existing != null && existing.isActive) {
      // Already on its way: it can still be sent on to a playlist.
      existing.playlist ??= task.playlist;
      return;
    }
    _tasks[task.key] = task;
    notifyListeners();
    try {
      final result = await request(_api);
      if (result.track != null) {
        task.trackId = result.track!.id;
        _moveKey(task);
        await _toDevice(task, result.track!);
      } else {
        final job = result.job!;
        task.jobId = job.id;
        _apply(task, job);
        _ensurePolling();
      }
    } catch (e) {
      _fail(task, e);
    }
  }

  /// A pasted link becomes keyed by its track id once the server knows it.
  void _moveKey(DownloadTask task) {
    final id = task.trackId;
    if (id == null || id == task.key) return;
    _tasks.remove(task.key);
    task.key = id;
    _tasks[id] = task;
  }

  void _apply(DownloadTask task, JobInfo job) {
    if (job.title != null && task.title == task.key) task.title = job.title!;
    task.progress = job.progress;
    task.phase = switch (job.status) {
      'queued' => DownloadPhase.queued,
      'downloading' => DownloadPhase.downloading,
      'converting' => DownloadPhase.converting,
      'done' => DownloadPhase.toDevice,
      _ => DownloadPhase.failed,
    };
    if (job.isFailed) {
      final reason = job.error;
      task.errorText = () => reason ?? l10n.dlCouldNot;
    }
    notifyListeners();
  }

  void _ensurePolling() {
    _poll ??= Timer.periodic(const Duration(seconds: 1), (_) => _pollOnce());
  }

  Future<void> _pollOnce() async {
    if (_polling) return;
    _polling = true;
    try {
      final waiting = _tasks.values.where((t) => t.jobId != null && t.isActive && t.phase != DownloadPhase.toDevice);
      if (waiting.isEmpty) {
        _poll?.cancel();
        _poll = null;
        return;
      }
      for (final task in waiting.toList()) {
        try {
          final job = await _api.job(task.jobId!);
          _apply(task, job);
          if (job.isDone && job.trackId != null) {
            task.trackId = job.trackId;
            _moveKey(task);
            final track = await _api.track(job.trackId!);
            unawaited(_toDevice(task, track));
          }
        } on OfflineException {
          // keep waiting; the server finishes the job anyway
        } catch (e) {
          _fail(task, e);
        }
      }
    } finally {
      _polling = false;
    }
  }

  Future<void> _toDevice(DownloadTask task, RemoteTrack track) async {
    task
      ..phase = DownloadPhase.toDevice
      ..progress = 0
      ..title = track.title
      ..artist = track.artist ?? task.artist;
    notifyListeners();
    try {
      final file = _storage.trackFile(track.id, track.format);
      // On the PC the server already wrote the file into this very folder.
      final present = await file.exists() && await file.length() == track.sizeBytes;
      if (!present) {
        await _api.download(
          '/tracks/${track.id}/file',
          file,
          expectedSize: track.sizeBytes,
          expectedSha256: track.sha256,
          onProgress: (f) {
            task.progress = f;
            notifyListeners();
          },
        );
      }
      final cover = _storage.coverFile(track.id);
      if (track.hasCover && !await cover.exists()) {
        try {
          await _api.download('/tracks/${track.id}/cover', cover);
        } catch (_) {
          // the song plays fine without its cover
        }
      }
      await _scanner.scan();
      final playlist = task.playlist;
      final inPlaylist = playlist == null ? null : await addToPlaylist?.call(playlist.id, track.id);
      task
        ..phase = DownloadPhase.done
        ..progress = 1;
      notifyListeners();
      if (playlist != null) {
        _notices.add(
          inPlaylist == null
              ? l10n.dlAddedGone(track.title, playlist.name)
              : inPlaylist.added
              ? l10n.dlAddedTo(inPlaylist.name, track.title)
              : l10n.dlSongAlready(inPlaylist.name, track.title),
        );
      } else if (!task.quiet) {
        _notices.add(l10n.dlAddedLibrary(track.title));
      }
      onTrackAdded?.call();
    } catch (e) {
      _fail(task, e);
    }
  }

  void _fail(DownloadTask task, Object error) {
    task
      ..phase = DownloadPhase.failed
      ..errorText = () => friendlyError(error);
    notifyListeners();
    _notices.add('${task.title}: ${task.error}');
  }

  @override
  void dispose() {
    _poll?.cancel();
    _notices.close();
    super.dispose();
  }
}
