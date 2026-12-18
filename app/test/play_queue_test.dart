import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:looplane/player/play_queue.dart';

List<QueueEntry> entries(String ids) => [for (final id in ids.split('')) QueueEntry('u$id', id)];

String ids(List<QueueEntry> list) => list.map((e) => e.trackId).join();

/// Plays the edits onto a fake player playlist and checks it matches the queue.
class Mirror {
  Mirror(this.queue);
  final PlayQueue queue;
  List<QueueEntry> player = [];

  void apply(List<QueueEdit> edits) {
    player = applyEdits(player, edits, (e) => e);
    expect(player, queue.items, reason: 'player playlist must mirror the queue');
  }
}

void main() {
  late PlayQueue q;
  late Mirror m;

  setUp(() {
    q = PlayQueue(random: Random(42));
    m = Mirror(q);
  });

  test('load plays from the chosen item', () {
    m.apply(q.load(entries('abcde'), start: 2));
    expect(q.index, 2);
    expect(q.current!.trackId, 'c');
  });

  test('load with shuffle starts with the chosen item and keeps every item once', () {
    m.apply(q.load(entries('abcdefgh'), start: 3, shuffle: true));
    expect(q.index, 0);
    expect(q.current!.trackId, 'd');
    expect(ids(q.items).split('')..sort(), 'abcdefgh'.split(''));
    expect(q.shuffled, isTrue);
  });

  test('empty load', () {
    m.apply(q.load([]));
    expect(q.index, -1);
    expect(q.current, isNull);
  });

  test('shuffle on reorders only upcoming items', () {
    m.apply(q.load(entries('abcdefgh'), start: 2));
    m.apply(q.setShuffle(true));
    expect(ids(q.items).substring(0, 3), 'abc');
    expect(q.index, 2);
    expect(ids(q.items).split('')..sort(), 'abcdefgh'.split(''));
  });

  test('shuffle off restores the original order around the current item', () {
    m.apply(q.load(entries('abcdefgh'), start: 0, shuffle: true));
    q.syncIndex(3); // the player went forward three times
    final playing = q.current!;
    m.apply(q.setShuffle(false));
    expect(ids(q.items), 'abcdefgh');
    expect(q.current, playing);
    expect(q.shuffled, isFalse);
  });

  test('shuffle on and off is a no-op on the order', () {
    m.apply(q.load(entries('abcdef'), start: 1));
    m.apply(q.setShuffle(true));
    m.apply(q.setShuffle(false));
    expect(ids(q.items), 'abcdef');
    expect(q.current!.trackId, 'b');
  });

  test('setting the same shuffle mode twice changes nothing', () {
    m.apply(q.load(entries('abc')));
    expect(q.setShuffle(false), isEmpty);
  });

  test('play next inserts right after current, also when shuffled', () {
    m.apply(q.load(entries('abcdef'), start: 1, shuffle: true));
    m.apply(q.playNext(entries('x')));
    expect(q.items[q.index + 1].trackId, 'x');
    m.apply(q.setShuffle(false));
    // In the restored order x follows the item that was playing when it was added.
    final i = ids(q.items).indexOf('x');
    expect(ids(q.items)[i - 1], 'b');
  });

  test('play next on an empty queue starts it', () {
    m.apply(q.playNext(entries('xy')));
    expect(ids(q.items), 'xy');
    expect(q.index, 0);
  });

  test('add appends and survives unshuffle', () {
    m.apply(q.load(entries('abc'), shuffle: true));
    m.apply(q.add(entries('z')));
    expect(ids(q.items).endsWith('z'), isTrue);
    m.apply(q.setShuffle(false));
    expect(ids(q.items), 'abcz');
  });

  test('the same track can be queued twice', () {
    m.apply(q.load(entries('ab')));
    m.apply(q.add([const QueueEntry('u-again', 'a')]));
    expect(ids(q.items), 'aba');
    m.apply(q.removeAt(2));
    expect(ids(q.items), 'ab');
  });

  group('move keeps the current item', () {
    setUp(() => m.apply(q.load(entries('abcde'), start: 2))); // current: c

    test('moving an earlier item after current', () {
      m.apply(q.move(0, 4));
      expect(ids(q.items), 'bcdea');
      expect(q.current!.trackId, 'c');
    });

    test('moving a later item before current', () {
      m.apply(q.move(4, 0));
      expect(ids(q.items), 'eabcd');
      expect(q.current!.trackId, 'c');
    });

    test('moving the current item', () {
      m.apply(q.move(2, 0));
      expect(ids(q.items), 'cabde');
      expect(q.index, 0);
    });

    test('moving around without crossing current', () {
      m.apply(q.move(3, 4));
      expect(ids(q.items), 'abced');
      expect(q.index, 2);
    });

    test('invalid moves are ignored', () {
      expect(q.move(1, 1), isEmpty);
      expect(q.move(-1, 2), isEmpty);
      expect(q.move(0, 9), isEmpty);
    });
  });

  test('remove before current shifts the index; current cannot be removed', () {
    m.apply(q.load(entries('abcde'), start: 3));
    m.apply(q.removeAt(0));
    expect(ids(q.items), 'bcde');
    expect(q.current!.trackId, 'd');
    expect(q.removeAt(q.index), isEmpty);
    m.apply(q.removeAt(3));
    expect(ids(q.items), 'bcd');
  });

  test('removed items do not come back on unshuffle', () {
    m.apply(q.load(entries('abcdef'), shuffle: true));
    final victim = q.items[3].trackId;
    m.apply(q.removeAt(3));
    m.apply(q.setShuffle(false));
    expect(ids(q.items).contains(victim), isFalse);
    expect(q.length, 5);
  });

  test('syncIndex ignores out-of-range values', () {
    m.apply(q.load(entries('abc')));
    q.syncIndex(9);
    q.syncIndex(null);
    expect(q.index, 0);
    q.syncIndex(2);
    expect(q.current!.trackId, 'c');
  });

  test('restore brings back a saved queue exactly', () {
    q.restore(items: entries('cab'), original: entries('abc'), index: 1, shuffled: true, repeat: QueueRepeat.all);
    expect(ids(q.items), 'cab');
    expect(q.current!.trackId, 'a');
    expect(q.repeat, QueueRepeat.all);
    q.setShuffle(false);
    expect(ids(q.items), 'abc');
    expect(q.current!.trackId, 'a');
  });

  test('random mutation sequences always keep the player in sync', () {
    final rnd = Random(7);
    var counter = 0;
    QueueEntry fresh() => QueueEntry('n${counter++}', 't${rnd.nextInt(5)}');
    m.apply(q.load(List.generate(6, (_) => fresh()), start: 2, shuffle: true));
    for (var step = 0; step < 500; step++) {
      switch (rnd.nextInt(6)) {
        case 0:
          m.apply(q.setShuffle(!q.shuffled));
        case 1:
          m.apply(q.playNext([fresh()]));
        case 2:
          m.apply(q.add([fresh(), fresh()]));
        case 3:
          if (q.length > 1) m.apply(q.move(rnd.nextInt(q.length), rnd.nextInt(q.length)));
        case 4:
          if (q.length > 3) m.apply(q.removeAt(rnd.nextInt(q.length)));
        case 5:
          q.syncIndex(rnd.nextInt(q.length));
      }
      expect(q.items.map((e) => e.uid).toSet().length, q.length, reason: 'no duplicated slots');
      expect(q.current, isNotNull);
    }
  });
}
