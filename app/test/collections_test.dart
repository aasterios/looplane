import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:looplane/logic/collections.dart';

void main() {
  group('playlist edits', () {
    test('adding skips tracks already there and repeats in the selection', () {
      final r = addToPlaylist(['a', 'b'], ['b', 'c', 'c', 'd']);
      expect(r.trackIds, ['a', 'b', 'c', 'd']);
      expect((r.added, r.skipped), (2, 2));
    });

    test('removing by position removes only that copy', () {
      expect(removeAtIndexes(['a', 'b', 'a', 'c'], {2, 3}), ['a', 'b']);
      expect(removeAtIndexes(['a'], {5}), ['a']);
      expect(removeIds(['a', 'b', 'a'], {'a'}), ['b']);
    });

    test('reorder moves an item to its final index', () {
      expect(reorder(['a', 'b', 'c', 'd'], 0, 2), ['b', 'c', 'a', 'd']);
      expect(reorder(['a', 'b', 'c', 'd'], 0, 3), ['b', 'c', 'd', 'a']);
      expect(reorder(['a', 'b', 'c', 'd'], 3, 0), ['d', 'a', 'b', 'c']);
      expect(reorder(['a', 'b', 'c', 'd'], 0, 9), ['b', 'c', 'd', 'a']);
      expect(reorder(['a', 'b'], 1, 1), ['a', 'b']);
    });
  });

  group('endless play', () {
    final pool = [for (var i = 0; i < 20; i++) 't$i'];

    test('avoids recently heard tracks while there is enough else', () {
      final recent = [for (var i = 0; i < 8; i++) 't$i'];
      for (var seed = 0; seed < 50; seed++) {
        final picked = pickEndless(pool, recent, 10, Random(seed));
        expect(picked, hasLength(10));
        expect(picked.toSet(), hasLength(10), reason: 'no repeats within a batch');
        expect(picked.where(recent.contains), isEmpty);
      }
    });

    test('a long recent list still leaves half the pool to choose from', () {
      final picked = pickEndless(pool, pool, 10, Random(1));
      expect(picked.toSet(), hasLength(10));
    });

    test('a small pool repeats, never the same track twice in a row', () {
      for (var seed = 0; seed < 100; seed++) {
        final picked = pickEndless(['a', 'b', 'c'], ['a'], 12, Random(seed));
        expect(picked, hasLength(12));
        for (var i = 1; i < picked.length; i++) {
          expect(picked[i], isNot(picked[i - 1]), reason: 'seed $seed: $picked');
        }
        expect(picked.first, isNot('a'));
      }
    });

    test('one track or none', () {
      expect(pickEndless(['a'], ['a'], 3, Random(0)), ['a', 'a', 'a']);
      expect(pickEndless([], [], 3, Random(0)), isEmpty);
    });
  });

  group('long recordings', () {
    test('resume only from a meaningful position', () {
      const hour = 3600000;
      expect(resumePosition(null, hour), isNull);
      expect(resumePosition(5000, hour), isNull, reason: 'barely started');
      expect(resumePosition(hour - 10000, hour), isNull, reason: 'practically finished');
      expect(resumePosition(1800000, hour), const Duration(minutes: 30));
      expect(isLong(19 * 60000), isFalse);
      expect(isLong(20 * 60000), isTrue);
      expect(isLong(null), isFalse);
    });
  });

  group('importing a playlist', () {
    const desired = ['a', 'b', 'c', 'd'];

    test('tracks land in the original order whenever they arrive', () {
      var list = placeArrived([], desired, ['c']);
      expect(list, ['c']);
      list = placeArrived(list, desired, ['a']);
      expect(list, ['a', 'c']);
      list = placeArrived(list, desired, ['d', 'b']);
      expect(list, ['a', 'b', 'c', 'd']);
    });

    test('keeps what the user changed meanwhile', () {
      final list = placeArrived(['c', 'x'], desired, ['d', 'c']);
      expect(list, ['c', 'd', 'x'], reason: 'c is not added twice; d goes right after c');
      expect(placeArrived(['x'], desired, ['a']), ['a', 'x']);
      expect(placeArrived(['a'], desired, ['zzz']), ['a'], reason: 'tracks from elsewhere are ignored');
    });
  });
}
