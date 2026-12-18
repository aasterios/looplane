import 'dart:ui' show Color;

import 'server_api.dart';

/// Towers of EToH and TEA with the music of each floor, copied from the wikis by the server.

/// "#rrggbb" as a colour; null for anything else.
Color? hexColour(String value) {
  final m = RegExp(r'^#([0-9a-fA-F]{6})$').firstMatch(value.trim());
  return m == null ? null : Color(0xFF000000 | int.parse(m.group(1)!, radix: 16));
}

/// The wiki's floor colours, floor 1 first; a floor split into parts A and B has two, a floor with a
/// fill and an edge has its fill. A floor whose colour cannot be read is left out.
List<List<Color>>? _floorColours(Object? value) {
  if (value is! List) return null;
  final out = <List<Color>>[];
  for (var floor in value) {
    if (floor is Map) floor = floor['fill'];
    final parts = [
      for (final c in floor is List ? floor : [floor])
        if (c is String && hexColour(c) != null) hexColour(c)!,
    ];
    if (parts.isNotEmpty) out.add(parts);
  }
  return out.isEmpty ? null : out;
}

/// The edge colour of the first floor that has one: the lines over the walls (Ukraine Tower's yellow).
Color? _floorEdge(Object? value) {
  if (value is! List) return null;
  for (final floor in value) {
    if (floor is Map && floor['edge'] is String) return hexColour(floor['edge'] as String);
  }
  return null;
}

/// The floors (1 first) the wiki says flash through the colours of the rainbow (CoV's 22, CoIV's 12).
Set<int> _rainbowFloors(Object? value) => {
      if (value is List)
        for (final (i, floor) in value.indexed)
          if (floor is Map && floor['rainbow'] == true) i + 1,
    };

DateTime? _time(Object? ms) => ms == null ? null : DateTime.fromMillisecondsSinceEpoch((ms as num).toInt());

class TowerGame {
  const TowerGame({required this.id, required this.name, required this.towerCount, this.refreshedAt, this.lastError});

  factory TowerGame.fromJson(Map<String, dynamic> json) => TowerGame(
        id: json['id'] as String,
        name: json['name'] as String? ?? json['id'] as String,
        towerCount: (json['tower_count'] as num?)?.toInt() ?? 0,
        refreshedAt: _time(json['refreshed_at']),
        lastError: json['last_error'] as String?,
      );

  final String id;
  final String name;
  final int towerCount;
  final DateTime? refreshedAt;
  final String? lastError;
}

/// How a tower is climbed: up (most), down (floor 1 at the top), sideways, or a mix of these.
enum Progression { ascending, descending, horizontal, mixed }

class TowerSummary {
  const TowerSummary({
    required this.id,
    required this.game,
    required this.title,
    this.acronym,
    this.towerType,
    this.difficultyName,
    this.difficultyNum,
    this.difficultyDivision,
    this.floors,
    this.hasMusic = false,
    this.removedFromWiki = false,
    this.creators = const [],
    this.floorColours,
    this.floorEdge,
    this.rainbowFloors = const {},
    this.descending = false,
    this.featured = false,
    Progression? progression,
    this.wacky = false,
  }) : progression = progression ?? (descending ? Progression.descending : Progression.ascending);

  factory TowerSummary.fromJson(Map<String, dynamic> json) => TowerSummary(
        id: json['id'] as String,
        game: json['game'] as String? ?? '',
        title: json['title'] as String? ?? '',
        acronym: json['acronym'] as String?,
        towerType: json['tower_type'] as String?,
        difficultyName: json['difficulty_name'] as String?,
        difficultyNum: (json['difficulty_num'] as num?)?.toDouble(),
        difficultyDivision: json['difficulty_division'] as String?,
        floors: (json['floors'] as num?)?.toInt(),
        hasMusic: json['has_music'] == true,
        removedFromWiki: json['removed_from_wiki'] == true,
        creators: [for (final c in json['creators'] as List? ?? const []) c as String],
        floorColours: _floorColours(json['floor_colours']),
        floorEdge: _floorEdge(json['floor_colours']),
        rainbowFloors: _rainbowFloors(json['floor_colours']),
        descending: json['descending'] == true,
        featured: json['featured'] == true,
        progression: Progression.values.asNameMap()[json['progression']],
        wacky: json['wacky'] == true,
      );

  final String id;
  final String game;
  final String title;
  final String? acronym;
  final String? towerType;
  final String? difficultyName;
  final double? difficultyNum;
  final String? difficultyDivision;
  final int? floors;
  final bool hasMusic;
  final bool removedFromWiki;
  final List<String> creators;

  /// Floor 1 first; each floor one colour, or two for parts A and B. Null when the wiki has none.
  final List<List<Color>>? floorColours;

  /// The colour that outlines every floor, when the wiki gives the tower one (null for most).
  final Color? floorEdge;

  /// Floors, 1 first, whose colour shifts through the rainbow, red to red.
  final Set<int> rainbowFloors;

  /// Climbed downwards: floor 1 at the top.
  final bool descending;

  /// How the tower is climbed, from the wiki's categories (a server without them: from [descending]).
  final Progression progression;

  /// Wacky-Framed on the wiki: its floors are not plain stacked squares in the game.
  final bool wacky;

  /// Shown on the Ring Select in the game.
  final bool featured;
}

class TowerGroup {
  const TowerGroup({required this.name, required this.kind, required this.towers, this.musicId});

  factory TowerGroup.fromJson(Map<String, dynamic> json) => TowerGroup(
        name: json['name'] as String,
        kind: json['kind'] as String? ?? 'other',
        towers: [for (final t in json['towers'] as List? ?? const []) TowerSummary.fromJson(t as Map<String, dynamic>)],
        musicId: json['music_id'] as String?,
      );

  final String name;
  final String kind;
  final List<TowerSummary> towers;

  /// The realm's own music (lobby, winroom, special rooms), opened like a tower; null when none.
  final String? musicId;
}

enum TowerMatch { wiki, search, replaced, none, dead }

TowerMatch _match(Object? value) =>
    TowerMatch.values.firstWhere((m) => m.name == value, orElse: () => TowerMatch.none);

class TowerRow {
  const TowerRow({
    required this.label,
    required this.section,
    required this.position,
    required this.text,
    required this.match,
    this.hit,
  });

  factory TowerRow.fromJson(Map<String, dynamic> json) {
    final trackId = json['track_id'] as String? ?? '';
    return TowerRow(
      label: json['label'] as String? ?? '',
      section: json['section'] as String? ?? 'current',
      position: (json['position'] as num?)?.toInt() ?? 0,
      text: json['wiki_text'] as String? ?? json['title'] as String? ?? '',
      match: _match(json['match']),
      hit: trackId.isEmpty ? null : SearchHit.fromJson(json),
    );
  }

  /// Null when the wiki gives no link and no song was found for it yet.
  final SearchHit? hit;
  final String label;
  final String section;
  final int position;
  final String text;
  final TowerMatch match;
}

class TowerDetail {
  const TowerDetail(
      {required this.tower, required this.gameName, required this.groups, required this.rows, this.winroomId});

  factory TowerDetail.fromJson(Map<String, dynamic> json) => TowerDetail(
        tower: TowerSummary.fromJson(json),
        gameName: json['game_name'] as String? ?? json['game'] as String? ?? '',
        groups: [for (final g in json['groups'] as List? ?? const []) g as String],
        rows: [for (final r in json['rows'] as List? ?? const []) TowerRow.fromJson(r as Map<String, dynamic>)],
        winroomId: json['winroom_id'] as String?,
      );

  final TowerSummary tower;

  /// A Soul Crushing tower's own winroom music, opened like a tower; null when it has none.
  final String? winroomId;
  final String gameName;
  final List<String> groups;
  final List<TowerRow> rows;

  List<TowerRow> get current => rows.where((r) => r.section == 'current').toList();

  /// Earlier music listed on the wiki ("previously", "temporarily", old tabs), in page order.
  Map<String, List<TowerRow>> get archive {
    final out = <String, List<TowerRow>>{};
    for (final row in rows) {
      if (row.section != 'current') out.putIfAbsent(row.section, () => []).add(row);
    }
    return out;
  }
}

class TowerSpan {
  const TowerSpan({required this.from, this.to, this.hit, required this.text});

  factory TowerSpan.fromJson(Map<String, dynamic> json) {
    final videoId = json['video_id'] as String?;
    final title = json['title'] as String? ?? json['text'] as String? ?? '';
    return TowerSpan(
      from: _time(json['from'])!,
      to: _time(json['to']),
      text: json['text'] as String? ?? title,
      hit: videoId == null
          ? null
          : SearchHit(
              source: 'yt',
              sourceId: videoId,
              url: 'https://www.youtube.com/watch?v=$videoId',
              title: title,
              trackId: 'yt_$videoId',
              artist: json['artist'] as String?,
              thumbnail: 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg',
              kind: 'video',
            ),
    );
  }

  final DateTime from;
  final DateTime? to;
  final SearchHit? hit;
  final String text;
}

class TowerHistory {
  const TowerHistory({required this.status, this.floors = const [], this.message, this.done});

  factory TowerHistory.fromJson(Map<String, dynamic> json) => TowerHistory(
        status: json['status'] as String? ?? 'failed',
        message: json['message'] as String?,
        done: (json['done'] as num?)?.toInt(),
        floors: [
          for (final f in json['timeline'] as List? ?? const [])
            (
              label: (f as Map<String, dynamic>)['label'] as String? ?? '',
              spans: [for (final s in f['spans'] as List? ?? const []) TowerSpan.fromJson(s as Map<String, dynamic>)],
            )
        ],
      );

  /// running | ready | failed | missing
  final String status;
  final List<({String label, List<TowerSpan> spans})> floors;
  final String? message;

  /// Page versions read so far while running.
  final int? done;
}

class TowerPlace {
  const TowerPlace(
      {required this.game, required this.towerId, required this.towerTitle, required this.label, required this.section});

  factory TowerPlace.fromJson(Map<String, dynamic> json) => TowerPlace(
        game: json['game'] as String? ?? '',
        towerId: json['tower_id'] as String,
        towerTitle: json['tower_title'] as String? ?? '',
        label: json['label'] as String? ?? '',
        section: json['section'] as String? ?? 'current',
      );

  final String game;
  final String towerId;
  final String towerTitle;
  final String label;
  final String section;
}

class TowerSearchResult {
  const TowerSearchResult({required this.towers, required this.music});

  factory TowerSearchResult.fromJson(Map<String, dynamic> json) => TowerSearchResult(
        towers: [for (final t in json['towers'] as List? ?? const []) TowerSummary.fromJson(t as Map<String, dynamic>)],
        music: [
          for (final m in json['music'] as List? ?? const [])
            (
              tower: TowerSummary.fromJson((m as Map<String, dynamic>)['tower'] as Map<String, dynamic>),
              rows: [for (final r in m['rows'] as List? ?? const []) TowerRow.fromJson(r as Map<String, dynamic>)],
            )
        ],
      );

  final List<TowerSummary> towers;
  final List<({TowerSummary tower, List<TowerRow> rows})> music;
}

String _id(String towerId) => Uri.encodeComponent(towerId);

extension TowersApi on ServerApi {
  Future<List<TowerGame>> towerGames() async {
    final body = await getJson('/towers/games');
    return [for (final g in body['games'] as List? ?? const []) TowerGame.fromJson(g as Map<String, dynamic>)];
  }

  Future<List<TowerGroup>> towerGroups(String game) async {
    final body = await getJson('/towers/games/${Uri.encodeComponent(game)}', timeout: const Duration(seconds: 30));
    return [for (final g in body['groups'] as List? ?? const []) TowerGroup.fromJson(g as Map<String, dynamic>)];
  }

  /// "started" or "fresh".
  Future<String> refreshTowers(String game) async =>
      (await postJson('/towers/games/${Uri.encodeComponent(game)}/refresh', const {}))['status'] as String? ??
      'started';

  Future<TowerDetail> tower(String id) async => TowerDetail.fromJson(await getJson('/towers/${_id(id)}'));

  /// The best search match for a floor; nothing is kept on the server until [keepTowerSong].
  Future<TowerRow> suggestTowerSong(String towerId, String section, int position) async => TowerRow.fromJson(
      await postJson('/towers/${_id(towerId)}/rows/resolve', {'section': section, 'position': position},
          timeout: const Duration(seconds: 30)));

  /// Keeps a suggested song for its floor.
  Future<TowerRow> keepTowerSong(String towerId, TowerRow suggested) =>
      keepTowerHit(towerId, suggested.section, suggested.position, suggested.hit!);

  /// Keeps any YouTube song for a floor (one the user picked by hand, too).
  Future<TowerRow> keepTowerHit(String towerId, String section, int position, SearchHit hit) async {
    return TowerRow.fromJson(await postJson('/towers/${_id(towerId)}/rows/resolution', {
      'section': section,
      'position': position,
      'video_id': hit.sourceId,
      'title': hit.title,
      'artist': hit.artist,
    }));
  }

  Future<TowerHistory> startTowerHistory(String id) async =>
      TowerHistory.fromJson(await postJson('/towers/${_id(id)}/history', const {}));

  Future<TowerHistory> towerHistory(String id) async =>
      TowerHistory.fromJson(await getJson('/towers/${_id(id)}/history'));

  Future<TowerSearchResult> searchTowers(String query) async =>
      TowerSearchResult.fromJson(await getJson('/towers/search', query: {'q': query}));

  Future<List<TowerPlace>> towersForTrack(String trackId) async {
    final body = await getJson('/towers/by-track/${Uri.encodeComponent(trackId)}');
    return [for (final p in body['places'] as List? ?? const []) TowerPlace.fromJson(p as Map<String, dynamic>)];
  }
}
