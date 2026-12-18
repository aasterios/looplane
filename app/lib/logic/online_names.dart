import 'dart:convert';

import '../data/database.dart';
import '../net/server_api.dart';

/// Names of tracks listened to online without joining the library, so statistics can show
/// them. Kept in a setting as JSON: {"yt_x": ["Title", "Artist or null"], ...}.
Map<String, (String, String?)> decodeOnlineNames(String? json) {
  if (json == null || json.isEmpty) return {};
  try {
    final map = jsonDecode(json) as Map<String, dynamic>;
    return {
      for (final MapEntry(:key, :value) in map.entries)
        if (value is List && value.isNotEmpty && value[0] is String)
          key: (value[0] as String, value.length > 1 ? value[1] as String? : null),
    };
  } catch (_) {
    return {};
  }
}

String encodeOnlineNames(Map<String, (String, String?)> names) => jsonEncode({
  for (final MapEntry(:key, :value) in names.entries) key: [value.$1, value.$2],
});

/// A stand-in track for statistics: name only, no file.
Track onlineOnlyTrack(String id, String title, String? artist) => Track(
  id: id,
  title: title,
  artist: artist,
  filePath: '',
  sizeBytes: 0,
  fileModifiedMs: 0,
  addedAtMs: 0,
  searchKey: '',
  downloaded: false,
  online: true,
);

/// The search result to stream a stand-in track again, or null when its source can't be told.
SearchHit? onlineOnlyHit(Track track) {
  if (!track.id.startsWith('yt_')) return null;
  final videoId = track.id.substring(3);
  return SearchHit(
    source: 'yt',
    sourceId: videoId,
    url: 'https://www.youtube.com/watch?v=$videoId',
    title: track.title,
    artist: track.artist,
    trackId: track.id,
    thumbnail: 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg',
  );
}
