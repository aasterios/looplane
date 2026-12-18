import 'dart:ui';

import '../net/server_api.dart';
import '../net/towers_api.dart';
import '../l10n/l10n.dart';

/// Plain logic behind the tower pages: which songs a whole-tower action takes, sizes, names, colours.

/// A floor without a song to play: no link on the wiki, or a link that no longer works.
final _unknownSong = RegExp(r'^\W*(\?+|unknown|tba|tbd|n/?a|none)\W*$', caseSensitive: false);

/// The wiki marks the song of this floor as not known yet ("?", "Unknown", "TBA"...):
/// there is nothing to play or search for.
bool isUnknownSong(TowerRow row) => row.hit == null && _unknownSong.hasMatch(row.text.trim());

bool needsSong(TowerRow row) => !isUnknownSong(row) && (row.hit == null || row.match == TowerMatch.dead);

/// Songs for "play all / playlist / download all": rows without a working song are counted as
/// skipped, a song used on several floors is taken once.
({List<SearchHit> hits, int skipped}) towerActionHits(List<TowerRow> rows) {
  final hits = <SearchHit>[];
  final seen = <String>{};
  var skipped = 0;
  for (final row in rows) {
    final hit = row.hit;
    if (isUnknownSong(row)) {
      continue; // nothing to find, so not offered as skipped either
    } else if (hit == null || needsSong(row)) {
      skipped++;
    } else if (seen.add(hit.trackId)) {
      hits.add(hit);
    }
  }
  return (hits: hits, skipped: skipped);
}

/// About 1 MB per minute of audio; null when no song has a known length.
double? estimateMb(List<SearchHit> hits) {
  final known = hits.where((h) => h.durationS != null).toList();
  if (known.isEmpty) return null;
  return known.fold<int>(0, (sum, h) => sum + h.durationS!) / 60;
}

String towerPlaylistName(String gameName, String towerTitle) => '$gameName · $towerTitle';

String skippedMessage(int skipped) => l10n.skippedFloors(skipped);

/// Colours of the difficulty scale, from jtoh.fandom.com/wiki/Difficulty.
const _difficultyColors = {
  'effortless': Color(0xFF00CE00),
  'easy': Color(0xFF76F447),
  'medium': Color(0xFFFFFF00),
  'hard': Color(0xFFFE7C00),
  'difficult': Color(0xFFFF3232),
  'challenging': Color(0xFFA00000),
  'intense': Color(0xFF19222D),
  'remorseless': Color(0xFFC900C8),
  'insane': Color(0xFF0000FF),
  'extreme': Color(0xFF028AFF),
  'terrifying': Color(0xFF00FFFF),
  'catastrophic': Color(0xFFFFFFFF),
  'horrific': Color(0xFF9691FF),
  'unreal': Color(0xFF4B00C8),
  'nil': Color(0xFF65666D),
};

Color? difficultyColor(String? name) => name == null ? null : _difficultyColors[name.trim().toLowerCase()];

/// Intense (#19222D) is nearly the colour of the background, so its names get a thin white outline.
bool needsOutline(String? name) => name?.trim().toLowerCase() == 'intense';

/// "Baseline Unreal (13.00)", "Bottom Insane", "Hard" — the way the wiki writes it.
String? difficultyLine(String? name, String? division, double? number) {
  if (name == null) return null;
  final words = [?division, name].join(' ');
  return number == null ? words : '$words (${number.toStringAsFixed(2)})';
}

/// "EToH · Tower of Hecc · Floor 6", with "(earlier)" for music the floor had before.
String placeLine(TowerPlace place, String gameName) =>
    '$gameName · ${place.towerTitle} · ${place.label}${place.section == 'current' ? '' : ' ${l10n.earlierMark}'}';

/// The floors of one tower that play a track.
class TowerPlaces {
  TowerPlaces(this.game, this.towerId, this.towerTitle);

  final String game;
  final String towerId;
  final String towerTitle;
  final List<String> floors = [];
}

/// Places of a track grouped by tower, in the order the server gives them.
List<TowerPlaces> groupPlaces(List<TowerPlace> places) {
  final byTower = <String, TowerPlaces>{};
  for (final place in places) {
    final group = byTower.putIfAbsent(place.towerId, () => TowerPlaces(place.game, place.towerId, place.towerTitle));
    group.floors.add(place.section == 'current' ? place.label : '${place.label} (${sectionWord(place.section)})');
  }
  return byTower.values.toList();
}

/// "3 floors in 2 towers".
String placesCount(List<TowerPlace> places) {
  final towers = {for (final p in places) p.towerId}.length;
  return l10n.floorsInTowers(places.length, towers);
}

/// The word shown before an earlier song under its floor ("Previously: ...").
String sectionWord(String section) {
  final s = section.toLowerCase();
  if (s.contains('altern')) return l10n.sectionAlternative;
  if (s.contains('temp')) return l10n.sectionTemporarily;
  if (s.contains('prev') || s.contains('old') || s.contains('orig') || s.contains('pre-')) return l10n.sectionPreviously;
  return section.isEmpty ? section : section[0].toUpperCase() + section.substring(1);
}

/// One floor of the current music with the earlier songs the wiki lists for it.
class TowerFloor {
  TowerFloor(this.label);

  final String label;
  final List<TowerRow> current = [];
  final List<TowerRow> earlier = [];
}

String _floorKey(String label) => label
    .toLowerCase()
    .replaceAll(RegExp('[–—‐-]'), '-')
    .replaceAll(RegExp(r'\s*-\s*'), '-')
    .replaceAll(RegExp(r'\bfloors\b'), 'floor')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// Current floors in page order, each with its earlier songs (matched by floor name). Earlier songs
/// whose floor has no current music stay [apart], by section.
({List<TowerFloor> floors, Map<String, List<TowerRow>> apart}) towerFloors(List<TowerRow> rows) {
  final floors = <TowerFloor>[];
  final byKey = <String, TowerFloor>{};
  for (final row in rows.where((r) => r.section == 'current')) {
    final floor = byKey.putIfAbsent(_floorKey(row.label), () {
      final f = TowerFloor(row.label);
      floors.add(f);
      return f;
    });
    floor.current.add(row);
  }
  final apart = <String, List<TowerRow>>{};
  for (final row in rows.where((r) => r.section != 'current')) {
    final floor = byKey[_floorKey(row.label)];
    if (floor != null) {
      floor.earlier.add(row);
    } else {
      apart.putIfAbsent(row.section, () => []).add(row);
    }
  }
  return (floors: floors, apart: apart);
}

/// Every song of the tower for "play all / playlist / download all": floor by floor, the current song
/// first and its earlier ones after it, then the earlier songs of floors that are gone.
List<TowerRow> towerPlayOrder(List<TowerRow> rows) {
  final (:floors, :apart) = towerFloors(rows);
  return [
    for (final floor in floors) ...[...floor.current, ...floor.earlier],
    for (final list in apart.values) ...list,
  ];
}

/// True when a floor's song was found on YouTube (by search or by hand), not taken from the wiki.
bool isFromYouTube(TowerRow row) =>
    row.hit != null && (row.match == TowerMatch.search || row.match == TowerMatch.replaced);
