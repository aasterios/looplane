import 'dart:math' as math;
import 'dart:ui' show Color;

import '../net/towers_api.dart';
import 'realms.dart';

/// Which floors a song is on, and how big the tiles are, for the realm map and the zoomed tower.

final _floors = RegExp(r'Floors?\s+(\d+)(?:\s*(?:-|–|&|and|to)\s*(\d+))?', caseSensitive: false);

/// The first and last floor a wiki label names ("Floors 4–5" → (4, 5)); null without a floor number.
(int, int)? floorRange(String label) {
  final m = _floors.firstMatch(label);
  if (m == null) return null;
  final first = int.parse(m.group(1)!);
  return (first, int.tryParse(m.group(2) ?? '') ?? first);
}

/// Floors [from]..[to] of the zoomed tower with their songs: the first of [songs] stands on the band,
/// the rest and the [earlier] ones open under "+N".
class TowerBand {
  TowerBand(this.from, this.to);

  final int from;
  int to;
  final List<TowerRow> songs = [];
  final List<TowerRow> earlier = [];

  int get more => math.max(0, songs.length - 1) + earlier.length;

  /// The songs under "+N", in order: the other current songs, then the earlier ones.
  List<TowerRow> get extras => [...songs.skip(1), ...earlier];

  /// How many songs stand side by side on a band [width] wide: one per [songTile] px, at most
  /// [maxSongTiles], and never more than the floor has; the rest stay under "+N" on the last one.
  int tiles(double width) {
    if (songs.isEmpty) return 1;
    final room = (width / songTile).floor().clamp(1, maxSongTiles);
    return math.min(room, 1 + extras.length);
  }
}

/// The width one song needs on a band.
const songTile = 320.0;

/// A band holds at most this many songs side by side.
const maxSongTiles = 4;

/// Every floor 1..[floors] in exactly one band. A current song whose first floor already has a band
/// joins that band; an earlier song joins the band of its first floor. Songs without a floor, on
/// floor 0 or above the top go to [other].
({List<TowerBand> bands, List<TowerRow> other}) towerBands(List<TowerRow> rows, int floors) {
  final bands = <TowerBand>[];
  final other = <TowerRow>[];
  final taken = List<bool>.filled(floors + 1, false);
  TowerBand? bandAt(int floor) => bands.where((b) => floor >= b.from && floor <= b.to).firstOrNull;
  for (final row in rows.where((r) => r.section == 'current')) {
    final range = floorRange(row.label);
    if (range == null || range.$1 < 1 || range.$1 > floors) {
      other.add(row);
      continue;
    }
    var band = bandAt(range.$1);
    if (band == null) {
      final last = math.max(range.$1, math.min(floors, range.$2));
      band = TowerBand(range.$1, last);
      for (var f = range.$1; f <= last; f++) {
        if (taken[f]) {
          band.to = f - 1;
          break;
        }
        taken[f] = true;
      }
      bands.add(band);
    }
    band.songs.add(row);
  }
  for (var f = 1; f <= floors; f++) {
    if (!taken[f]) bands.add(TowerBand(f, f));
  }
  bands.sort((a, b) => a.from.compareTo(b.from));
  for (final row in rows.where((r) => r.section != 'current')) {
    final range = floorRange(row.label);
    final band = range == null ? null : bandAt(range.$1);
    if (band != null) {
      band.earlier.add(row);
    } else {
      other.add(row);
    }
  }
  return (bands: bands, other: other);
}

/// The tile of the zoomed tower: the whole tower fits [height], at most 96, three quarters for mini
/// towers, never under 8.
double zoomTile({required double height, required int floors, required bool mini}) {
  final full = math.min(96.0, height / math.max(1, floors));
  return math.max(8.0, (full * (mini ? 0.75 : 1)).floorToDouble());
}

/// The largest tile of a tower on the realm map.
const mapMaxTile = 27.0;

/// The tile on the realm map: the tallest tower fits the height and every tower fits the width.
double mapTile({required double width, required double height, required int towers, required int tallest}) =>
    [mapMaxTile, height / math.max(1, tallest), width / math.max(1, towers) * 0.68].reduce(math.min).clamp(8.0, mapMaxTile);

/// Every strip of the realm select is this tall (a subrealm's 20 less), so all tiles are [tile].
double stripHeight(int tallestFloors, {required bool sub, double tile = 15}) =>
    tallestFloors * tile + 78 - (sub ? 20 : 0);

/// The free space kept between two towers standing side by side on a strip.
const stripSpace = 3.0;

/// The one tile of every single-line strip: at most [maxTile], and small enough that on each strip
/// (its [spans] wide, holding [counts] towers spread from end to end) neighbours keep [stripSpace].
double stripTile({required List<double> spans, required List<int> counts, double maxTile = 15}) {
  var tile = maxTile;
  for (var i = 0; i < spans.length; i++) {
    if (counts[i] < 2) continue;
    tile = math.min(tile, (spans[i] / (counts[i] - 1) - stripSpace).floorToDouble());
  }
  return math.max(6.0, tile);
}

/// A map tower's short name shows only where each tower has this much width, at [mapLabelSize].
const mapLabelRoom = 28.0;
const mapLabelSize = 11.0;

// -- terraces (TEA) ---------------------------------------------------------------------

/// The free space between two neighbouring towers, in px, wherever the width allows it (the tile is
/// at least 4 px; below that the space is what is left).
const terraceSpace = 10.0;

/// The least room a tower standing aside (a TEA citadel) takes, so its name below fits beside the next.
const asideSlot = 52.0;

/// The room a citadel standing aside takes for its name (bold, [mapLabelSize]), at least [asideSlot].
double asideRoom(TowerSummary tower) => math.max(asideSlot, (tower.acronym ?? '?').length * mapLabelSize * .72 + 12);

/// The free space between a tower and the one right behind it (two rows further), in px.
const terraceClearance = 40.0;

/// One ground line (row) of a terraced area.
class TerraceLine {
  const TerraceLine({required this.towers, required this.ground, required this.xs});

  /// Easiest first, then in the server's order.
  final List<TowerSummary> towers;

  /// y of this line's ground, from the top of the area.
  final double ground;

  /// The centre of each tower, in the order of [towers].
  final List<double> xs;
}

/// How much higher each line stands than the one in front of it: half of the tallest tower and half
/// of [clearance]. A line's towers share their columns with the line two in front, so a tower then
/// starts [clearance] above the top of the one in front of it.
double terraceRise({required double tile, required int tallest, double clearance = terraceClearance}) =>
    (tallest * tile + clearance) / 2;

/// A tower standing on the front line beside the rows, on its own [tile].
typedef AsideTower = ({TowerSummary tower, double x, double tile});

/// Where [terraces] puts every tower: the rows, the one [tile] they share, and the towers [aside].
typedef TerraceLayout = ({double tile, List<TerraceLine> lines, List<AsideTower> aside});

/// Towers in rows, as many rows as there are difficulties and as many towers in each row (only the
/// back one may be short). They fill the rows by difficulty, easiest at the front left (lowest,
/// [height]); each further row stands [terraceRise] higher. Like a checkerboard: every row keeps the
/// same gap, every other row stands half a gap over so its towers show between the nearer ones, and
/// the short back row stands in the middle of that grid. No two towers touch: side by side they keep
/// [terraceSpace], one behind the other [clearance].
/// One square tile for all: at most [maxTile], at least 4, and small enough for that spacing with the
/// tallest of the towers [sizes] picks on every line inside [height].
/// The towers [aside] picks (TEA's citadels) stand whole at the front left instead, tallest first, each
/// on a tile small enough for all its floors to fit [height]; the rows start right of them.
TerraceLayout terraces(
  List<TowerSummary> towers, {
  required double width,
  required double height,
  required double maxTile,
  required bool Function(TowerSummary) sizes,
  double clearance = terraceClearance,
  bool Function(TowerSummary)? aside,
}) {
  final apart = [for (final t in towers) if (aside != null && aside(t)) t]
    ..sort((a, b) => towerFloorColours(b).length.compareTo(towerFloorColours(a).length));
  final asideTiles = [
    for (final t in apart) math.min(maxTile, height / math.max(1, towerFloorColours(t).length)),
  ];
  // each citadel in a slot as wide as its tile and its space, or as its name needs
  double slotOf(int k) => math.max(asideTiles[k] + terraceSpace, asideRoom(apart[k]));
  var left = 0.0;
  for (var k = 0; k < apart.length; k++) {
    left += slotOf(k);
  }
  width -= left;

  final byDifficulty = <String, List<TowerSummary>>{};
  for (final t in towers) {
    if (apart.contains(t)) continue;
    final name = (t.difficultyName ?? '').trim().toLowerCase();
    byDifficulty.putIfAbsent(name.isEmpty ? 'unknown' : name, () => []).add(t);
  }
  final unknown = byDifficulty.remove('unknown');
  if (unknown != null) byDifficulty['unknown'] = unknown;
  List<AsideTower> placeAside(double tile) {
    var x = 0.0;
    return [
      for (final (k, t) in apart.indexed)
        (tower: t, tile: math.min(asideTiles[k], tile), x: (x += slotOf(k)) - slotOf(k) / 2),
    ];
  }

  if (byDifficulty.isEmpty) return (tile: maxTile, lines: const [], aside: placeAside(maxTile));

  final ordered = [for (final line in byDifficulty.values) ...line];
  final fullest = (ordered.length / byDifficulty.length).ceil();
  final rows = [
    for (var r = 0; r < ordered.length; r += fullest) ordered.sublist(r, math.min(r + fullest, ordered.length)),
  ];
  final tallest = [for (final t in towers) if (sizes(t)) towerFloorColours(t).length].fold(10, math.max);
  final n = rows.length;
  // the fullest line plus the half gap of a shifted line fill the width
  final gap = width / (fullest + .5);
  // tallest tower + (n - 1) rises fill the height
  final byHeight = (height - (n - 1) * clearance / 2) / (tallest * (1 + (n - 1) / 2));
  final tile = [maxTile, .5 * gap - terraceSpace, byHeight]
      .reduce(math.min)
      .clamp(4.0, math.max(4.0, maxTile))
      .toDouble();

  var i = 0;
  final lines = <TerraceLine>[];
  for (final line in rows) {
    final first = (fullest - line.length) ~/ 2;
    final shift = i.isOdd ? 1.0 : .5;
    lines.add(TerraceLine(
      towers: line,
      ground: height - i * terraceRise(tile: tile, tallest: tallest, clearance: clearance),
      xs: [for (var j = 0; j < line.length; j++) left + (first + j + shift) * gap],
    ));
    i++;
  }
  return (tile: tile, lines: lines, aside: placeAside(tile));
}

/// Where floor [f] of [floors] stands, counted in tiles from the ground: floor 1 lowest, or on a
/// [descending] tower highest.
int floorSlot(int f, int floors, {required bool descending}) => descending ? floors - f + 1 : f;

/// What sets a tower apart from a plain column climbed up, in the wiki's words: "Horizontal",
/// "Mixed Progression · Wacky-Framed"; null for a plain one.
String? shapeWords(TowerSummary tower) {
  final words = [
    ?switch (tower.progression) {
      Progression.ascending => null,
      Progression.descending => 'Descending',
      Progression.horizontal => 'Horizontal',
      Progression.mixed => 'Mixed Progression',
    },
    if (tower.wacky) 'Wacky-Framed',
  ];
  return words.isEmpty ? null : words.join(' · ');
}

/// A terraced strip: the tallest tower on the furthest of [lines] fits under the strip's name.
double terraceStripHeight({required double tile, required int tallest, required int lines}) =>
    tile * tallest + terraceRise(tile: tile, tallest: tallest) * math.max(0, lines - 1) + 78;

/// The colour of the floor a song is on (its first floor), for its row on the tower page; null when
/// the wiki gives the tower no colours or the label names no floor of it.
Color? rowTint(TowerSummary tower, TowerRow row) {
  if (tower.floorColours == null) return null;
  final range = floorRange(row.label);
  final colours = towerFloorColours(tower);
  if (range == null || range.$1 < 1 || range.$1 > colours.length) return null;
  return colours[range.$1 - 1].first;
}
