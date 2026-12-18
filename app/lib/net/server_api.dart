import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import '../l10n/l10n.dart';

/// A failure with a message for the user, in the app's language.
class ApiException implements Exception {
  const ApiException(this.message, {this.code, this.status});

  final String message;
  final String? code;
  final int? status;

  @override
  String toString() => message;
}

/// Any failure as one plain sentence (no stack traces or class names).
String friendlyError(Object error) {
  if (error is ApiException) return error.message;
  if (error is SocketException || error is TimeoutException || error is http.ClientException) {
    return l10n.noServerConnection;
  }
  if (error is FileSystemException) {
    final os = error.osError?.errorCode;
    // ENOSPC (28) on Android, ERROR_DISK_FULL (112) / ERROR_HANDLE_DISK_FULL (39) on Windows
    if (os == 28 || os == 112 || os == 39) return l10n.errNoSpace;
    return l10n.errWrite;
  }
  if (error is FormatException) return l10n.errBadResponse;
  return l10n.errGeneric;
}

/// The server could not be reached at all.
class OfflineException extends ApiException {
  const OfflineException() : super('');

  @override
  String get message => l10n.noServerConnection;
}

/// "192.168.1.5" -> "http://192.168.1.5:5000"; keeps an explicit scheme and port; drops "/api".
String? normalizeServerUrl(String input) {
  var text = input.trim();
  if (text.isEmpty) return null;
  if (!text.contains('://')) text = 'http://$text';
  final uri = Uri.tryParse(text);
  if (uri == null || uri.host.isEmpty || !(uri.scheme == 'http' || uri.scheme == 'https')) return null;
  final port = uri.hasPort ? uri.port : (uri.scheme == 'https' ? 443 : 5000);
  final defaultPort = (uri.scheme == 'http' && port == 80) || (uri.scheme == 'https' && port == 443);
  final host = uri.host.contains(':') ? '[${uri.host}]' : uri.host;
  return '${uri.scheme}://$host${defaultPort ? '' : ':$port'}';
}

/// What the PC shows as a QR code and the phone scans: looplane://pair?url=...&token=...
class PairingCode {
  const PairingCode(this.url, this.token, {this.alternatives = const []});

  final String url;
  final String token;

  /// Other addresses of the same server, e.g. its Tailscale address for use away from home.
  final List<String> alternatives;

  String encode() => Uri(scheme: 'looplane', host: 'pair', queryParameters: {
        'url': url,
        'token': token,
        if (alternatives.isNotEmpty) 'alt': alternatives.join(','),
      }).toString();

  static PairingCode? parse(String text) {
    final uri = Uri.tryParse(text.trim());
    // looplane:// is the app's old name, on codes shown by servers not yet updated
    if (uri == null || !const {'looplane'}.contains(uri.scheme) || uri.host != 'pair') return null;
    final url = normalizeServerUrl(uri.queryParameters['url'] ?? '');
    final token = uri.queryParameters['token'] ?? '';
    if (url == null || token.length < 16) return null;
    final alternatives = [
      for (final a in (uri.queryParameters['alt'] ?? '').split(','))
        if (normalizeServerUrl(a) case final alt? when alt != url) alt,
    ];
    return PairingCode(url, token, alternatives: alternatives);
  }
}

bool looksLikeLink(String text) {
  final t = text.trim().toLowerCase();
  return t.startsWith('http://') ||
      t.startsWith('https://') ||
      t.startsWith('spotify:') ||
      RegExp(r'^(www\.|m\.|music\.)?(youtube\.com|youtu\.be|soundcloud\.com|on\.soundcloud\.com|open\.spotify\.com)/')
          .hasMatch(t);
}

/// A Spotify playlist or album link (imported track by track).
bool isSpotifyCollectionLink(String text) => RegExp(
      r'^((https?://)?open\.spotify\.com/(intl-[a-z-]+/)?(embed/)?(playlist|album)/|spotify:(playlist|album):)',
      caseSensitive: false,
    ).hasMatch(text.trim());

bool isSpotifyLink(String text) {
  final t = text.trim().toLowerCase();
  return t.startsWith('spotify:') || RegExp(r'^(https?://)?open\.spotify\.com/').hasMatch(t);
}

class ServerHealth {
  const ServerHealth({required this.isLooplane, required this.authenticated, this.tracks});

  final bool isLooplane;
  final bool authenticated;
  final int? tracks;
}

class SearchHit {
  const SearchHit({
    required this.source,
    required this.sourceId,
    required this.url,
    required this.title,
    required this.trackId,
    this.artist,
    this.album,
    this.durationS,
    this.thumbnail,
    this.kind = 'song',
    this.inLibrary = false,
    this.score,
  });

  factory SearchHit.fromJson(Map<String, dynamic> json) => SearchHit(
        source: json['source'] as String,
        sourceId: json['source_id'] as String,
        url: json['url'] as String,
        title: json['title'] as String? ?? '',
        trackId: json['track_id'] as String,
        artist: json['artist'] as String?,
        album: json['album'] as String?,
        durationS: (json['duration_s'] as num?)?.toInt(),
        thumbnail: json['thumbnail'] as String?,
        kind: json['kind'] as String? ?? 'song',
        inLibrary: json['in_library'] == true,
        score: (json['score'] as num?)?.toDouble(),
      );

  final String source;
  final String sourceId;
  final String url;
  final String title;
  final String trackId;
  final String? artist;
  final String? album;
  final int? durationS;
  final String? thumbnail;
  final String kind;
  final bool inLibrary;
  final double? score;

  Duration? get duration => durationS == null ? null : Duration(seconds: durationS!);
}

class SpotifyInfo {
  const SpotifyInfo({required this.title, this.artist, this.album, this.durationS, this.thumbnail});

  factory SpotifyInfo.fromJson(Map<String, dynamic> json) => SpotifyInfo(
        title: json['title'] as String? ?? '',
        artist: json['artist'] as String?,
        album: json['album'] as String?,
        durationS: (json['duration_s'] as num?)?.toInt(),
        thumbnail: json['thumbnail'] as String?,
      );

  final String title;
  final String? artist;
  final String? album;
  final int? durationS;
  final String? thumbnail;

  Duration? get duration => durationS == null ? null : Duration(seconds: durationS!);
}

class SpotifyMatch {
  const SpotifyMatch(this.spotify, this.candidates);

  final SpotifyInfo spotify;
  final List<SearchHit> candidates;
}

/// A public Spotify playlist or album: only names, artists and lengths.
class SpotifyCollection {
  const SpotifyCollection({required this.type, required this.name, required this.tracks, this.owner, this.image});

  factory SpotifyCollection.fromJson(Map<String, dynamic> json) => SpotifyCollection(
        type: json['type'] as String? ?? 'playlist',
        name: json['name'] as String? ?? '',
        owner: json['owner'] as String?,
        image: json['image'] as String?,
        tracks: [for (final t in json['tracks'] as List? ?? const []) t as Map<String, dynamic>],
      );

  final String type;
  final String name;
  final String? owner;
  final String? image;

  /// Raw track data, sent back as is to /spotify/match.
  final List<Map<String, dynamic>> tracks;

  bool get isAlbum => type == 'album';
}

class Podcast {
  const Podcast({
    required this.id,
    required this.title,
    required this.feedUrl,
    this.author,
    this.imageUrl,
    this.description,
    this.autoDownload = true,
    this.episodes = 0,
    this.downloaded = 0,
    this.latestAtMs,
    this.lastError,
  });

  factory Podcast.fromJson(Map<String, dynamic> json) => Podcast(
        id: json['id'] as String,
        title: json['title'] as String? ?? '',
        feedUrl: json['feed_url'] as String? ?? '',
        author: json['author'] as String?,
        imageUrl: json['image_url'] as String?,
        description: json['description'] as String?,
        autoDownload: json['auto_download'] != false,
        episodes: (json['episodes'] as num?)?.toInt() ?? 0,
        downloaded: (json['downloaded'] as num?)?.toInt() ?? 0,
        latestAtMs: (json['latest_at'] as num?)?.toInt(),
        lastError: json['last_error'] as String?,
      );

  final String id;
  final String title;
  final String feedUrl;
  final String? author;
  final String? imageUrl;
  final String? description;
  final bool autoDownload;
  final int episodes;
  final int downloaded;
  final int? latestAtMs;
  final String? lastError;
}

class PodcastEpisode {
  const PodcastEpisode({
    required this.id,
    required this.trackId,
    required this.title,
    this.publishedAtMs,
    this.durationS,
    this.imageUrl,
    this.inLibrary = false,
    this.jobId,
  });

  factory PodcastEpisode.fromJson(Map<String, dynamic> json) => PodcastEpisode(
        id: json['id'] as String,
        trackId: json['track_id'] as String,
        title: json['title'] as String? ?? '',
        publishedAtMs: (json['published_at'] as num?)?.toInt(),
        durationS: (json['duration_s'] as num?)?.toInt(),
        imageUrl: json['image_url'] as String?,
        inLibrary: json['in_library'] == true,
        jobId: json['job_id'] as String?,
      );

  final String id;
  final String trackId;
  final String title;
  final int? publishedAtMs;
  final int? durationS;
  final String? imageUrl;
  final bool inLibrary;
  final String? jobId;
}

/// A podcast found by name in the Apple Podcasts directory.
class PodcastHit {
  const PodcastHit({required this.title, required this.feedUrl, this.author, this.imageUrl, this.episodes, this.genre});

  factory PodcastHit.fromJson(Map<String, dynamic> json) => PodcastHit(
        title: json['title'] as String? ?? '',
        feedUrl: json['feed_url'] as String,
        author: json['author'] as String?,
        imageUrl: json['image_url'] as String?,
        episodes: (json['episodes'] as num?)?.toInt(),
        genre: json['genre'] as String?,
      );

  final String title;
  final String feedUrl;
  final String? author;
  final String? imageUrl;
  final int? episodes;
  final String? genre;
}

class ToolsStatus {
  const ToolsStatus({required this.versions, this.lastCheckMs, this.lastResult});

  factory ToolsStatus.fromJson(Map<String, dynamic> json) => ToolsStatus(
        versions: {
          for (final e in (json['versions'] as Map<String, dynamic>? ?? const {}).entries) e.key: e.value as String?,
        },
        lastCheckMs: (json['last_check'] as num?)?.toInt(),
        lastResult: json['last_result'] as String?,
      );

  final Map<String, String?> versions;
  final int? lastCheckMs;
  final String? lastResult;
}

class JobInfo {
  const JobInfo({required this.id, required this.status, required this.progress, this.error, this.trackId, this.title});

  factory JobInfo.fromJson(Map<String, dynamic> json) => JobInfo(
        id: json['id'] as String,
        status: json['status'] as String,
        progress: (json['progress'] as num?)?.toDouble() ?? 0,
        error: json['error'] as String?,
        trackId: json['track_id'] as String?,
        title: json['title'] as String?,
      );

  final String id;
  final String status; // queued, downloading, converting, done, error
  final double progress;
  final String? error;
  final String? trackId;
  final String? title;

  bool get isDone => status == 'done';
  bool get isFailed => status == 'error';
}

class RemoteTrack {
  const RemoteTrack({
    required this.id,
    required this.title,
    required this.sizeBytes,
    this.artist,
    this.album,
    this.durationS,
    this.sha256,
    this.hasCover = false,
    this.deleted = false,
    this.addedAtMs,
    this.seq = 0,
    this.format = 'mp3',
    this.gainDb,
    this.online = false,
  });

  factory RemoteTrack.fromJson(Map<String, dynamic> json) => RemoteTrack(
        id: json['id'] as String,
        title: json['title'] as String? ?? '',
        artist: json['artist'] as String?,
        album: json['album'] as String?,
        durationS: (json['duration_s'] as num?)?.toInt(),
        sizeBytes: (json['size_bytes'] as num?)?.toInt() ?? 0,
        sha256: json['sha256'] as String?,
        hasCover: json['has_cover'] == true,
        deleted: json['deleted'] == true,
        addedAtMs: (json['added_at'] as num?)?.toInt(),
        seq: (json['seq'] as num?)?.toInt() ?? 0,
        format: json['format'] as String? ?? 'mp3',
        gainDb: (json['gain_db'] as num?)?.toDouble(),
        online: json['online'] == true,
      );

  final String id;

  /// File type on the server: m4a or mp3 (older servers send nothing: mp3).
  final String format;

  /// Loudness correction in dB (null: play as is).
  final double? gainDb;
  final String title;
  final String? artist;
  final String? album;
  final int? durationS;
  final int sizeBytes;
  final String? sha256;
  final bool hasCover;
  final bool deleted;
  final int? addedAtMs;
  final int seq;

  /// In the library for listening online: no file on the server.
  final bool online;
}

class RemotePlaylist {
  const RemotePlaylist({
    required this.id,
    required this.name,
    required this.trackIds,
    required this.updatedAtMs,
    this.deleted = false,
    this.seq = 0,
    this.addedAt = const {},
  });

  factory RemotePlaylist.fromJson(Map<String, dynamic> json) => RemotePlaylist(
        id: json['id'] as String,
        name: json['name'] as String? ?? '',
        trackIds: [for (final t in json['track_ids'] as List? ?? const []) t as String],
        updatedAtMs: (json['updated_at'] as num?)?.toInt() ?? 0,
        deleted: json['deleted'] == true,
        seq: (json['seq'] as num?)?.toInt() ?? 0,
        addedAt: {
          for (final e in (json['added_at'] as Map<String, dynamic>? ?? const {}).entries)
            if (e.value is num) e.key: (e.value as num).toInt(),
        },
      );

  final String id;
  final String name;
  final List<String> trackIds;

  /// When each track was put on the playlist (ms since epoch).
  final Map<String, int> addedAt;
  final int updatedAtMs;
  final bool deleted;
  final int seq;
}

class ChangesPage {
  const ChangesPage({required this.tracks, required this.playlists, required this.seq, required this.hasMore});

  final List<RemoteTrack> tracks;
  final List<RemotePlaylist> playlists;
  final int seq;
  final bool hasMore;
}

/// One stretch of listening from any device (see PlayHistory).
class RemotePlay {
  const RemotePlay({
    required this.id,
    required this.trackId,
    required this.startedAtMs,
    required this.listenedMs,
    required this.counted,
  });

  factory RemotePlay.fromJson(Map<String, dynamic> json) => RemotePlay(
        id: json['id'] as String,
        trackId: json['track_id'] as String,
        startedAtMs: (json['started_at'] as num).toInt(),
        listenedMs: (json['listened_ms'] as num).toInt(),
        counted: json['counted'] == true,
      );

  Map<String, Object> toJson() =>
      {'id': id, 'track_id': trackId, 'started_at': startedAtMs, 'listened_ms': listenedMs, 'counted': counted};

  final String id;
  final String trackId;
  final int startedAtMs;
  final int listenedMs;
  final bool counted;
}

class PlaysPage {
  const PlaysPage({required this.plays, required this.num, required this.hasMore});

  final List<RemotePlay> plays;
  final int num;
  final bool hasMore;
}

/// The server keeps a newer version of a playlist (last write wins).
class PlaylistConflictException extends ApiException {
  const PlaylistConflictException(this.current)
      : super('', code: 'conflict', status: 409);

  @override
  String get message => l10n.errConflict;

  final RemotePlaylist current;
}

/// What sync needs from the server; the tests replace it with a fake.
abstract class SyncBackend {
  Future<ChangesPage> changes(int since, {int limit = 500});
  Future<void> deleteTrack(String id);
  Future<RemotePlaylist> putPlaylist(String id, String name, List<String> trackIds, int updatedAtMs,
      {Map<String, int> addedAt = const {}});
  Future<void> deletePlaylist(String id, int updatedAtMs);
  Future<void> savePlays(List<RemotePlay> plays);
  Future<PlaysPage> plays(int since, {int limit = 1000});
  Future<void> download(String path, File dest,
      {int? expectedSize, String? expectedSha256, void Function(double)? onProgress, bool resume = false});
}

/// Either the track is already on the server, or a download job was started.
class AddResult {
  const AddResult({this.track, this.job});

  final RemoteTrack? track;
  final JobInfo? job;
}

/// The home server's HTTP API (see README).
class ServerApi implements SyncBackend {
  ServerApi(this.baseUrl, this.token, {http.Client? client}) : _client = client ?? http.Client();

  final String baseUrl;
  final String token;
  final http.Client _client;

  static const _short = Duration(seconds: 10);
  static const _long = Duration(seconds: 60);

  /// Accept-Language: the server words its messages in the app's language.
  Map<String, String> get _headers => {
    'X-Auth-Token': token,
    'Accept': 'application/json',
    'Accept-Language': appLanguage.value.name,
  };

  Uri _uri(String path, [Map<String, String>? query]) =>
      Uri.parse('$baseUrl/api$path').replace(queryParameters: query);

  Future<Map<String, dynamic>> _send(Future<http.Response> Function() request, Duration timeout) async {
    http.Response response;
    try {
      response = await request().timeout(timeout);
    } on TimeoutException {
      throw const OfflineException();
    } on SocketException {
      throw const OfflineException();
    } on http.ClientException {
      throw const OfflineException();
    }
    Map<String, dynamic>? body;
    try {
      body = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      body = null;
    }
    if (response.statusCode >= 400 || body == null) {
      if (response.statusCode == 401) {
        throw ApiException(l10n.errToken,
            code: 'unauthorized', status: 401);
      }
      if (response.statusCode == 409 && body?['playlist'] is Map<String, dynamic>) {
        throw PlaylistConflictException(RemotePlaylist.fromJson(body!['playlist'] as Map<String, dynamic>));
      }
      throw ApiException(body?['error'] as String? ?? l10n.errStatus(response.statusCode),
          code: body?['code'] as String?, status: response.statusCode);
    }
    return body;
  }

  Future<Map<String, dynamic>> _get(String path, {Map<String, String>? query, Duration timeout = _short}) =>
      _send(() => _client.get(_uri(path, query), headers: _headers), timeout);

  Future<ServerHealth> health() async {
    final body = await _get('/health', timeout: const Duration(seconds: 5));
    return ServerHealth(
      // 'looplane': a server from before the app was renamed
      isLooplane: const {'looplane'}.contains(body['app']),
      authenticated: body['authenticated'] == true,
      tracks: (body['tracks'] as num?)?.toInt(),
    );
  }

  /// type: songs, videos, soundcloud
  Future<List<SearchHit>> search(String query, String type, {int limit = 20}) async {
    final body = await _get('/search', query: {'q': query, 'type': type, 'limit': '$limit'}, timeout: _long);
    return [for (final item in body['results'] as List) SearchHit.fromJson(item as Map<String, dynamic>)];
  }

  /// Songs similar to a library track (YouTube Music radio).
  Future<List<SearchHit>> radio(String trackId, {int limit = 25}) async {
    final body = await _get('/radio', query: {'track_id': trackId, 'limit': '$limit'}, timeout: _long);
    return [for (final item in body['results'] as List) SearchHit.fromJson(item as Map<String, dynamic>)];
  }

  Future<AddResult> addTrack(String url, {Map<String, Object?> extra = const {}}) async {
    final body = await _send(
      () => _client.post(_uri('/tracks'),
          headers: {..._headers, 'Content-Type': 'application/json'},
          body: jsonEncode({'url': url, ...extra}..removeWhere((_, v) => v == null))),
      const Duration(seconds: 30),
    );
    if (body['status'] == 'exists') {
      return AddResult(track: RemoteTrack.fromJson(body['track'] as Map<String, dynamic>));
    }
    return AddResult(job: JobInfo.fromJson(body['job'] as Map<String, dynamic>));
  }

  /// Add a track to the library without downloading it: it is listened to online.
  /// Title and artist of tracks not in the library (listened to online), by id; unknown ids are left out.
  Future<Map<String, (String, String?)>> trackNames(List<String> ids) async {
    final body = await _post('/tracks/names', {'ids': ids}, timeout: _long);
    return {
      for (final MapEntry(:key, :value) in (body['names'] as Map<String, dynamic>).entries)
        key: ((value as Map<String, dynamic>)['title'] as String, value['artist'] as String?),
    };
  }

  Future<RemoteTrack> addOnline(String url, {Map<String, Object?> extra = const {}}) async {
    final body = await _post('/tracks/online', {'url': url, ...extra}..removeWhere((_, v) => v == null),
        timeout: const Duration(seconds: 30));
    return RemoteTrack.fromJson(body['track'] as Map<String, dynamic>);
  }

  /// Download a track added for listening online.
  Future<AddResult> downloadOnline(String trackId) async {
    final body = await _post('/tracks/$trackId/download', const {}, timeout: const Duration(seconds: 30));
    if (body['status'] == 'exists') {
      return AddResult(track: RemoteTrack.fromJson(body['track'] as Map<String, dynamic>));
    }
    return AddResult(job: JobInfo.fromJson(body['job'] as Map<String, dynamic>));
  }

  /// Have the server fetch a track for listening online. With [wait] this returns once it
  /// can be played; [url] is needed for a search result that isn't in the library.
  Future<void> prepareStream(String trackId, {String? url, bool wait = false}) => _send(
        () => _client.post(_uri('/tracks/$trackId/prepare', wait ? {'wait': '1'} : null),
            headers: {..._headers, 'Content-Type': 'application/json'}, body: jsonEncode({'url': ?url})),
        wait ? const Duration(seconds: 100) : _short,
      );

  Future<JobInfo> job(String id) async => JobInfo.fromJson(await _get('/jobs/$id'));

  Future<RemoteTrack> track(String id) async => RemoteTrack.fromJson(await _get('/tracks/$id'));

  Future<SpotifyMatch> spotifyMatch(String url) async {
    final body = await _get('/spotify/match', query: {'url': url.trim()}, timeout: _long);
    return SpotifyMatch(
      SpotifyInfo.fromJson(body['spotify'] as Map<String, dynamic>),
      [for (final item in body['candidates'] as List) SearchHit.fromJson(item as Map<String, dynamic>)],
    );
  }

  Future<SpotifyCollection> spotifyCollection(String url) async =>
      SpotifyCollection.fromJson(await _get('/spotify/collection', query: {'url': url.trim()}, timeout: _long));

  /// YouTube Music candidates for up to 10 tracks of a [SpotifyCollection].
  Future<List<SpotifyMatch>> spotifyMatchMany(List<Map<String, dynamic>> tracks) async {
    final body = await _post('/spotify/match', {'tracks': tracks}, timeout: const Duration(seconds: 120));
    return [
      for (final r in body['results'] as List)
        SpotifyMatch(
          SpotifyInfo.fromJson((r as Map<String, dynamic>)['spotify'] as Map<String, dynamic>),
          [for (final c in r['candidates'] as List) SearchHit.fromJson(c as Map<String, dynamic>)],
        ),
    ];
  }

  Future<List<Podcast>> podcasts() async =>
      [for (final p in (await _get('/podcasts'))['podcasts'] as List) Podcast.fromJson(p as Map<String, dynamic>)];

  Future<List<PodcastHit>> searchPodcasts(String query) async {
    final body = await _get('/podcasts/search', query: {'q': query}, timeout: _long);
    return [for (final p in body['results'] as List) PodcastHit.fromJson(p as Map<String, dynamic>)];
  }

  Future<Podcast> subscribe(String feedUrl, {bool autoDownload = true}) async =>
      Podcast.fromJson(await _post('/podcasts', {'url': feedUrl, 'auto_download': autoDownload}, timeout: _long));

  Future<Podcast> setAutoDownload(String podcastId, bool on) async => Podcast.fromJson(await _send(
      () => _client.patch(_uri('/podcasts/$podcastId'),
          headers: {..._headers, 'Content-Type': 'application/json'}, body: jsonEncode({'auto_download': on})),
      _short));

  Future<void> unsubscribe(String podcastId) =>
      _send(() => _client.delete(_uri('/podcasts/$podcastId'), headers: _headers), _short);

  Future<(Podcast, List<PodcastEpisode>)> episodes(String podcastId) async {
    final body = await _get('/podcasts/$podcastId/episodes');
    return (
      Podcast.fromJson(body['podcast'] as Map<String, dynamic>),
      [for (final e in body['episodes'] as List) PodcastEpisode.fromJson(e as Map<String, dynamic>)],
    );
  }

  Future<int> refreshPodcast(String podcastId) async =>
      ((await _post('/podcasts/$podcastId/refresh', const {}, timeout: _long))['new'] as num).toInt();

  Future<AddResult> downloadEpisode(String podcastId, String episodeId) async =>
      _addResult(await _post('/podcasts/$podcastId/episodes/$episodeId/download', const {}, timeout: _short));

  Future<ToolsStatus> toolsStatus() async => ToolsStatus.fromJson(await _get('/tools'));

  Future<void> updateTools() => _post('/tools/update', const {}, timeout: _short);

  /// The newest app version for Android on the server, or null when it has none
  /// (or is older and doesn't know this endpoint).
  Future<Map<String, dynamic>?> androidRelease() async {
    try {
      // The first call hashes an ~80 MB file on the server: allow a little longer.
      return await _get('/app/android', timeout: _long);
    } on ApiException catch (e) {
      if (e.status == 404) return null;
      rethrow;
    }
  }

  Future<Map<String, dynamic>> _post(String path, Object body, {Duration timeout = _short}) => _send(
      () => _client.post(_uri(path), headers: {..._headers, 'Content-Type': 'application/json'}, body: jsonEncode(body)),
      timeout);

  /// For feature files that extend ServerApi (e.g. towers_api.dart).
  Future<Map<String, dynamic>> getJson(String path, {Map<String, String>? query, Duration timeout = _short}) =>
      _get(path, query: query, timeout: timeout);

  Future<Map<String, dynamic>> postJson(String path, Object body, {Duration timeout = _short}) =>
      _post(path, body, timeout: timeout);

  AddResult _addResult(Map<String, dynamic> body) {
    if (body['status'] == 'exists') {
      return AddResult(track: RemoteTrack.fromJson(body['track'] as Map<String, dynamic>));
    }
    return AddResult(job: JobInfo.fromJson(body['job'] as Map<String, dynamic>));
  }

  @override
  Future<ChangesPage> changes(int since, {int limit = 500}) async {
    final body = await _get('/changes', query: {'since': '$since', 'limit': '$limit'}, timeout: _long);
    return ChangesPage(
      tracks: [for (final t in body['tracks'] as List) RemoteTrack.fromJson(t as Map<String, dynamic>)],
      playlists: [for (final p in body['playlists'] as List) RemotePlaylist.fromJson(p as Map<String, dynamic>)],
      seq: (body['seq'] as num).toInt(),
      hasMore: body['has_more'] == true,
    );
  }

  @override
  Future<void> deleteTrack(String id) async {
    try {
      await _send(() => _client.delete(_uri('/tracks/$id'), headers: _headers), _short);
    } on ApiException catch (e) {
      if (e.status != 404) rethrow; // already gone: fine
    }
  }

  @override
  Future<RemotePlaylist> putPlaylist(String id, String name, List<String> trackIds, int updatedAtMs,
      {Map<String, int> addedAt = const {}}) async {
    final body = await _send(
      () => _client.put(_uri('/playlists/$id'),
          headers: {..._headers, 'Content-Type': 'application/json'},
          body: jsonEncode({'name': name, 'track_ids': trackIds, 'updated_at': updatedAtMs, 'added_at': addedAt})),
      _short,
    );
    return RemotePlaylist.fromJson(body);
  }

  @override
  Future<void> savePlays(List<RemotePlay> plays) async {
    await _post('/plays', {'plays': [for (final p in plays) p.toJson()]}, timeout: _long);
  }

  @override
  Future<PlaysPage> plays(int since, {int limit = 1000}) async {
    final body = await _get('/plays', query: {'since': '$since', 'limit': '$limit'}, timeout: _long);
    return PlaysPage(
      plays: [for (final p in body['plays'] as List) RemotePlay.fromJson(p as Map<String, dynamic>)],
      num: (body['num'] as num).toInt(),
      hasMore: body['has_more'] == true,
    );
  }

  @override
  Future<void> deletePlaylist(String id, int updatedAtMs) async {
    try {
      await _send(
          () => _client.delete(_uri('/playlists/$id', {'updated_at': '$updatedAtMs'}), headers: _headers), _short);
    } on PlaylistConflictException {
      rethrow;
    } on ApiException catch (e) {
      if (e.status != 404) rethrow;
    }
  }

  /// Address the player can stream a track from (the file endpoint accepts ?token=).
  /// For playing without the file here: the library file, or the track listened to online.
  Uri streamUri(String trackId) => _uri('/tracks/$trackId/stream', {'token': token});

  /// Streams a file to [dest] through a temporary ".part" file, checks size and
  /// sha256 when given, then moves it into place. With [resume], a ".part" left by an
  /// interrupted download is continued with an HTTP Range request.
  @override
  Future<void> download(String path, File dest,
      {int? expectedSize, String? expectedSha256, void Function(double)? onProgress, bool resume = false}) async {
    final part = File('${dest.path}.part');
    var offset = resume && await part.exists() ? await part.length() : 0;
    if (expectedSize != null && expectedSize > 0 && offset > expectedSize) {
      await part.delete();
      offset = 0;
    }
    final request = http.Request('GET', _uri(path))..headers.addAll(_headers);
    if (offset > 0) request.headers['Range'] = 'bytes=$offset-';
    http.StreamedResponse response;
    try {
      response = await _client.send(request).timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw const OfflineException();
    } on SocketException {
      throw const OfflineException();
    } on http.ClientException {
      throw const OfflineException();
    }
    if (response.statusCode == 416 && offset > 0) {
      // The part is already complete (or stale): start over.
      await response.stream.drain<void>();
      await part.delete();
      return download(path, dest,
          expectedSize: expectedSize, expectedSha256: expectedSha256, onProgress: onProgress, resume: false);
    }
    if (response.statusCode != 200 && response.statusCode != 206) {
      await response.stream.drain<void>();
      throw ApiException(l10n.errFileStatus(response.statusCode), status: response.statusCode);
    }
    if (response.statusCode == 200) offset = 0; // server ignored the range: whole file again

    final digest = _DigestSink();
    final hasher = expectedSha256 == null ? null : sha256.startChunkedConversion(digest);
    if (offset > 0 && hasher != null) {
      await for (final chunk in part.openRead(0, offset)) {
        hasher.add(chunk);
      }
    }
    final total = offset + (response.contentLength ?? ((expectedSize ?? 0) - offset));
    final sink = part.openWrite(mode: offset > 0 ? FileMode.append : FileMode.write);
    var received = offset;
    try {
      await for (final chunk in response.stream.timeout(const Duration(seconds: 30))) {
        sink.add(chunk);
        hasher?.add(chunk);
        received += chunk.length;
        if (total > 0) onProgress?.call((received / total).clamp(0.0, 1.0));
      }
      await sink.flush();
    } on TimeoutException {
      throw const OfflineException();
    } on SocketException {
      throw const OfflineException();
    } on http.ClientException {
      throw const OfflineException();
    } finally {
      await sink.close();
    }
    hasher?.close();
    if (expectedSize != null && expectedSize > 0 && received != expectedSize) {
      if (resume && received < expectedSize) {
        throw const OfflineException(); // connection dropped: the .part is kept for next time
      }
      await part.delete().catchError((_) => part);
      throw ApiException(l10n.errIncomplete);
    }
    if (expectedSha256 != null && digest.value.toString() != expectedSha256) {
      await part.delete().catchError((_) => part);
      throw ApiException(l10n.errChecksum);
    }
    if (await dest.exists()) await dest.delete();
    await part.rename(dest.path);
  }

  void close() => _client.close();
}

class _DigestSink implements Sink<Digest> {
  Digest? _value;
  Digest get value => _value!;

  @override
  void add(Digest data) => _value = data;

  @override
  void close() {}
}
