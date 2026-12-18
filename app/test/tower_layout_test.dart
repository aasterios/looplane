import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:looplane/logic/realms.dart';
import 'package:looplane/logic/tower_layout.dart';
import 'package:looplane/net/towers_api.dart';

TowerRow row(String label, String text, {String section = 'current', int position = 0}) =>
    TowerRow(label: label, section: section, position: position, text: text, match: TowerMatch.none);

var _id = 0;

TowerSummary tt(String? difficulty, {String type = 'Tower', int floors = 10}) => TowerSummary(
    id: 'tea:${_id++}', game: 'tea', title: 'T$_id', towerType: type, floors: floors, difficultyName: difficulty);

bool teaSizes(TowerSummary t) => !isCitadel(t) && !isObelisk(t);

void main() {
  test('floor ranges', () {
    expect(floorRange('Floor 3'), (3, 3));
    expect(floorRange('Floors 1-3'), (1, 3));
    expect(floorRange('Floors 4–5 (Purple & Red Spirits)'), (4, 5));
    expect(floorRange('Floor 1 · Intro'), (1, 1));
    expect(floorRange('Ending'), isNull);
  });

  test('overlapping ranges keep one band per floor', () {
    final (:bands, :other) = towerBands([
      row('Floors 2-9', 'A'),
      row('Floor 2', 'B'),
      row('Floor 3', 'C'),
      row('Floor 1', 'D'),
    ], 10);
    expect([for (final b in bands) (b.from, b.to)], [(1, 1), (2, 9), (10, 10)]);
    expect([for (final b in bands) b.songs.map((s) => s.text).join()], ['D', 'ABC', '']);
    expect(bands[1].more, 2);
    expect(other, isEmpty);
    final covered = [for (final b in bands) for (var f = b.from; f <= b.to; f++) f];
    expect(covered, [for (var f = 1; f <= 10; f++) f]);
  });

  test('earlier songs follow their first floor, the rest is other', () {
    final (:bands, :other) = towerBands([
      row('Floor 5', 'Now'),
      row('Floor 5', 'Before', section: 'Previously'),
      row('Final Stretch', 'X'),
      row('Floor 0', 'Y'),
      row('Floor 30', 'Z', section: 'Old'),
    ], 10);
    final five = bands.firstWhere((b) => b.from == 5);
    expect(five.earlier.single.text, 'Before');
    expect(five.more, 1);
    expect(other.map((r) => r.text).toList(), ['X', 'Y', 'Z']);
  });

  test('a 25 floor citadel fits a 600 px window', () {
    final tile = zoomTile(height: 600 - 118 - 54, floors: 25, mini: false);
    expect(tile * 25, lessThanOrEqualTo(428));
    expect(tile, greaterThanOrEqualTo(8));
  });

  test('mini towers are three quarters', () {
    expect(zoomTile(height: 480, floors: 5, mini: true), 72);
    expect(zoomTile(height: 480, floors: 5, mini: false), 96);
  });

  test('map tiles stay between 8 and mapMaxTile (27)', () {
    expect(mapTile(width: 2000, height: 1000, towers: 3, tallest: 10), mapMaxTile);
    expect(mapTile(width: 300, height: 300, towers: 40, tallest: 25), 8);
  });

  test('strip height', () {
    expect(stripHeight(13, sub: false), 273);
    expect(stripHeight(13, sub: true), 253);
  });

  group('terraces', () {
    List<List<String?>> rows(TerraceLayout layout) =>
        [for (final l in layout.lines) [for (final t in l.towers) t.difficultyName]];

    test('rows go from easiest at the front to hardest at the back', () {
      final layout = terraces([tt('Easy'), tt('Insane'), tt('Insane'), tt('Extreme'), tt('Extreme')],
          width: 600, height: 400, maxTile: 24, sizes: teaSizes);
      // three difficulties, three rows of two (the back one short)
      expect(rows(layout), [['Easy', 'Insane'], ['Insane', 'Extreme'], ['Extreme']]);
      expect(layout.lines[0].ground, 400);
      expect(layout.lines[1].ground, lessThan(layout.lines[0].ground));
      expect(layout.lines[2].ground, lessThan(layout.lines[1].ground));
      // each line half a tower (10 floors) and half the clearance higher
      expect(layout.lines[1].ground, closeTo(400 - (10 * layout.tile + terraceClearance) / 2, 1e-9));
    });

    test('towers of one line never overlap', () {
      final layout = terraces([for (var i = 0; i < 15; i++) tt('Insane')],
          width: 380, height: 400, maxTile: 24, sizes: teaSizes);
      final xs = layout.lines.single.xs;
      for (var i = 1; i < xs.length; i++) {
        expect(xs[i] - xs[i - 1], greaterThanOrEqualTo(layout.tile));
      }
      expect(xs.every((x) => x >= 0 && x <= 380), isTrue);
    });

    test('a further line stands half a gap over, like a checkerboard', () {
      // gap: 400 / (2 + .5) = 160
      final layout = terraces([tt('Easy'), tt('Easy'), tt('Insane'), tt('Insane'), tt('Extreme'), tt('Extreme')],
          width: 400, height: 400, maxTile: 24, sizes: teaSizes);
      expect(layout.lines[0].xs, [80, 240]);
      expect(layout.lines[1].xs, [160, 320]);
      expect(layout.lines[2].xs, [80, 240]);
    });

    test('every row but the back one is full, so the front corners are not empty', () {
      // like an area: one easy, a few medium, many hard; 7 difficulties, 49 towers, 7 a row
      final counts = {'Easy': 1, 'Medium': 3, 'Hard': 4, 'Difficult': 9, 'Challenging': 12, 'Intense': 13, 'Remorseless': 7};
      final layout = terraces([
        for (final e in counts.entries)
          for (var i = 0; i < e.value; i++) tt(e.key),
      ], width: 860, height: 600, maxTile: 24, sizes: teaSizes);
      expect(layout.lines.map((l) => l.towers.length), [7, 7, 7, 7, 7, 7, 7]);
      expect(layout.lines.first.towers.first.difficultyName, 'Easy');
      expect(layout.lines.last.towers.last.difficultyName, 'Remorseless');
      // the gap comes from 7 a row, not from the 13 Intense ones
      expect(layout.lines.first.xs[1] - layout.lines.first.xs[0], closeTo(860 / 7.5, 1e-9));
    });

    test('a short back row stays on its own columns of the checkerboard', () {
      // 5 towers in 3 rows: 2, 2, 1; gap 500 / 2.5 = 200
      final layout = terraces([tt('Easy'), tt('Insane'), tt('Insane'), tt('Extreme'), tt('Extreme')],
          width: 500, height: 400, maxTile: 24, sizes: teaSizes);
      expect(layout.lines[0].xs, [100, 300]);
      expect(layout.lines[1].xs, [200, 400]);
      // the middle (200) is the column of the row just in front: too close above it
      expect(layout.lines[2].xs, [100]);
    });

    test('a checkerboard of many lines stays inside the width', () {
      final layout = terraces([
        for (final d in ['Easy', 'Insane', 'Extreme', 'Terrifying', 'Catastrophic'])
          for (var i = 0; i < (d == 'Insane' ? 9 : 4); i++) tt(d),
      ], width: 380, height: 400, maxTile: 24, sizes: teaSizes);
      final gaps = <double>{};
      for (final line in layout.lines) {
        expect(line.xs.every((x) => x > 0 && x < 380), isTrue);
        for (var j = 1; j < line.xs.length; j++) {
          gaps.add((line.xs[j] - line.xs[j - 1]).roundToDouble());
        }
      }
      expect(gaps.length, 1);
    });

    test('tall citadels and obelisks do not shrink the tile', () {
      final plain = [for (var i = 0; i < 4; i++) tt('Insane')];
      final without = terraces(plain, width: 600, height: 200, maxTile: 24, sizes: teaSizes);
      final withTall = terraces([...plain, tt('Insane', type: 'Great Citadel', floors: 100),
          tt('Insane', type: 'Obelisk', floors: 39)], width: 600, height: 200, maxTile: 24, sizes: teaSizes);
      expect(withTall.tile, without.tile);
    });

    test('tile stays between 4 and maxTile', () {
      expect(terraces([tt('Easy')], width: 1000, height: 1000, maxTile: 24, sizes: teaSizes).tile, 24);
      expect(terraces([for (var i = 0; i < 200; i++) tt('Easy')], width: 380, height: 400, maxTile: 24,
          sizes: teaSizes).tile, 4);
    });

    test('a single tower stands inside the width', () {
      final layout = terraces([tt('Easy')], width: 300, height: 300, maxTile: 15, sizes: teaSizes);
      expect(layout.lines.single.xs.single, inInclusiveRange(0, 300));
    });

    test('towers without a difficulty go last', () {
      final layout = terraces([tt(null), tt('Easy'), tt('Insane')], width: 600, height: 400, maxTile: 24,
          sizes: teaSizes);
      expect(rows(layout), [['Easy'], ['Insane'], [null]]);
    });

    test('no towers, no lines', () {
      final layout = terraces(const [], width: 600, height: 400, maxTile: 24, sizes: teaSizes);
      expect(layout.lines, isEmpty);
      expect(layout.tile, 24);
    });

    test('terrace strip height', () {
      // 130 for the tallest tower, 2 rises of (130 + 40) / 2, 78 for the name
      expect(terraceStripHeight(tile: 10, tallest: 13, lines: 3), 378);
    });
  
    test('neighbouring towers keep at least 10 px of space between them', () {
      for (final width in [320.0, 600.0, 860.0]) {
        final layout = terraces([
          for (var i = 0; i < 12; i++) tt('Easy'),
          for (var i = 0; i < 12; i++) tt('Insane'),
          for (var i = 0; i < 5; i++) tt('Extreme'),
        ], width: width, height: 600, maxTile: 24, sizes: teaSizes);
        final xs = [for (final line in layout.lines) ...line.xs]..sort();
        for (var i = 1; i < xs.length; i++) {
          final space = xs[i] - xs[i - 1] - layout.tile;
          if (xs[i] - xs[i - 1] < 1e-6) continue; // same column, lines two apart: one behind the other
          // where 10 px do not fit, the tile is at its smallest and the space as wide as it can be
          final want = layout.tile > 4 ? terraceSpace : (xs[i] - xs[i - 1]) - 4;
          expect(space, greaterThanOrEqualTo(want - 1e-9), reason: 'width $width, between ${xs[i - 1]} and ${xs[i]}');
        }
        expect(layout.tile, greaterThan(4));
      }
    });
  
    test('a tower clears the base of the tower two lines behind it, in the same column', () {
      for (final clearance in [terraceSpace, 24.0]) {
        final towers = [
          for (final d in ['Easy', 'Insane', 'Extreme', 'Terrifying', 'Catastrophic', 'Horrific', 'Unreal'])
            for (var i = 0; i < 6; i++) tt(d, floors: d == 'Insane' ? 13 : 10),
        ];
        final layout = terraces(towers, width: 860, height: 610, maxTile: 24, sizes: teaSizes, clearance: clearance);
        expect(layout.lines.length, 7);
        for (var i = 0; i + 2 < layout.lines.length; i++) {
          final front = layout.lines[i], back = layout.lines[i + 2];
          expect(front.xs, back.xs); // same columns
          final top = front.ground - 13 * layout.tile; // the tallest tower anywhere
          expect(top - back.ground, greaterThanOrEqualTo(clearance - 1e-9), reason: 'lines $i and ${i + 2}');
        }
        expect(layout.lines.last.ground - 13 * layout.tile, greaterThanOrEqualTo(-1e-9)); // still fits the height
        expect(layout.tile, greaterThan(4));
      }
    });
  
    test('citadels stand whole at the front left, each on its own smaller tile', () {
      bool citadel(TowerSummary t) => t.towerType!.contains('Citadel');
      final towers = [
        for (var i = 0; i < 12; i++) tt(i < 6 ? 'Easy' : 'Insane'),
        tt('Insane', type: 'Great Citadel', floors: 100),
        tt('Easy', type: 'Citadel', floors: 22),
      ];
      final layout = terraces(towers, width: 800, height: 500, maxTile: 24, sizes: teaSizes, aside: citadel);
      expect(layout.lines.expand((l) => l.towers).where(citadel), isEmpty);
      expect(layout.aside.map((a) => a.tower.floors), [100, 22]); // tallest first, from the left
      for (final a in layout.aside) {
        expect(a.tower.floors! * a.tile, lessThanOrEqualTo(500 + 1e-9)); // whole, front line to the top
        expect(a.tile, lessThanOrEqualTo(layout.tile));
      }
      final first = layout.aside.first, second = layout.aside.last;
      expect(first.x - first.tile / 2, greaterThanOrEqualTo(0));
      expect(second.x - second.tile / 2 - (first.x + first.tile / 2), greaterThanOrEqualTo(terraceSpace - 1e-9));
      // the rows start right of the citadels, with the usual space
      final leftmost = layout.lines.expand((l) => l.xs).reduce(math.min);
      expect(leftmost - layout.tile / 2 - (second.x + second.tile / 2), greaterThanOrEqualTo(terraceSpace - 1e-9));
      expect(layout.lines.expand((l) => l.xs).every((x) => x + layout.tile / 2 <= 800 + 1e-9), isTrue);
    });

    test('without aside nothing stands aside', () {
      final layout = terraces([tt('Easy'), tt('Insane', type: 'Citadel', floors: 22)],
          width: 600, height: 400, maxTile: 24, sizes: teaSizes);
      expect(layout.aside, isEmpty);
      expect(layout.lines.expand((l) => l.towers).length, 2);
    });
  });

  test('floor slots count from the bottom, or from the top on a descending tower', () {
    expect([for (var f = 1; f <= 3; f++) floorSlot(f, 3, descending: false)], [1, 2, 3]);
    expect([for (var f = 1; f <= 3; f++) floorSlot(f, 3, descending: true)], [3, 2, 1]);
  });

  group('tower shapes', () {
    test('the server says how a tower is climbed; an older one only whether it is descending', () {
      TowerSummary of(Map<String, dynamic> extra) => TowerSummary.fromJson({'id': 'tea:1', ...extra});
      expect(of({'progression': 'horizontal', 'wacky': true}).progression, Progression.horizontal);
      expect(of({'descending': true}).progression, Progression.descending);
      expect(of({}).progression, Progression.ascending);
      expect(shapeWords(of({'progression': 'mixed', 'wacky': true})), 'Mixed Progression · Wacky-Framed');
      expect(shapeWords(of({})), isNull);
    });
  });

  test('TEA citadels stand apart, each with room for its name', () {
    final citadels = [
      for (final (i, f) in [100, 25, 22, 12].indexed)
        TowerSummary(id: 'tea:c$i', game: 'tea', title: 'C$i', floors: f, towerType: 'Citadel'),
    ];
    final layout = terraces(citadels, width: 900, height: 400, maxTile: 24, sizes: (_) => true, aside: isCitadel);
    final xs = [for (final a in layout.aside) a.x];
    for (var k = 1; k < xs.length; k++) {
      expect(xs[k] - xs[k - 1], greaterThanOrEqualTo(asideSlot));
    }
  });
}
