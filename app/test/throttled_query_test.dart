import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:looplane/data/database.dart';
import 'package:looplane/data/throttled_query.dart';

void main() {
  group('ThrottledQuery', () {
    late StreamController<void> changes;
    late int runs;
    late ThrottledQuery<int> query;

    setUp(() {
      changes = StreamController<void>.broadcast();
      runs = 0;
      query = ThrottledQuery<int>(
        changes: () => changes.stream,
        load: () async => ++runs,
        gap: const Duration(milliseconds: 200),
      );
    });

    tearDown(() => changes.close());

    test('runs once when listened to, and a new listener gets the latest result at once', () async {
      final first = <int>[];
      final a = query.stream.listen(first.add);
      await pumpEventQueue();
      expect(first, [1]);
      final second = <int>[];
      final b = query.stream.listen(second.add);
      await pumpEventQueue();
      expect(second, [1]);
      expect(runs, 1);
      await a.cancel();
      await b.cancel();
    });

    test('changes soon after a run make one run when the gap is over', () async {
      final seen = <int>[];
      final sub = query.stream.listen(seen.add);
      await pumpEventQueue();
      for (var i = 0; i < 5; i++) {
        changes.add(null);
      }
      await pumpEventQueue();
      expect(seen, [1]); // still waiting
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(seen, [1, 2]);
      await sub.cancel();
    });

    test('a change long after the last run runs at once', () async {
      final seen = <int>[];
      final sub = query.stream.listen(seen.add);
      await Future<void>.delayed(const Duration(milliseconds: 250));
      changes.add(null);
      await pumpEventQueue();
      expect(seen, [1, 2]);
      await sub.cancel();
    });

    test('stops watching when nobody listens', () async {
      final sub = query.stream.listen((_) {});
      await pumpEventQueue();
      await sub.cancel();
      expect(changes.hasListener, isFalse);
    });
  });

  test('the database has indexes for history and playlist lookups', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final rows = await db.customSelect("SELECT name FROM sqlite_master WHERE type = 'index'").get();
    final names = {for (final r in rows) r.read<String>('name')};
    expect(
      names,
      containsAll([
        'play_history_uid',
        'play_history_track',
        'play_history_counted_track',
        'play_history_counted_played',
        'play_history_unsynced',
        'playlist_items_track',
      ]),
    );
  });
}
