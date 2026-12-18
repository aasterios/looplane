import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:looplane/data/database.dart';
import 'package:looplane/player/listen_tracker.dart';

void main() {
  late AppDatabase db;
  late DateTime now;
  late ListenTracker tracker;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    now = DateTime(2026, 12, 10, 20);
    tracker = ListenTracker(db, clock: () => now)..device = 'dev';
  });

  tearDown(() => db.close());

  /// Play for [seconds], with a position tick every second like the player gives.
  Future<void> listen(int seconds) async {
    for (var i = 0; i < seconds; i++) {
      now = now.add(const Duration(seconds: 1));
      await tracker.tick();
    }
  }

  Future<List<HistoryEntry>> rows() => db.watchAllListens().first;

  test('a track counts as a play after 30 s of listening, and the time adds up', () async {
    await tracker.item('q1', 'yt_a', 200000);
    await tracker.playing(true);
    await listen(20);
    await tracker.playing(false);
    expect((await rows()).single.counted, isFalse);

    now = now.add(const Duration(minutes: 5)); // paused: does not count
    await tracker.playing(true);
    await listen(15);
    await tracker.playing(false);
    final row = (await rows()).single;
    expect(row.counted, isTrue);
    expect(row.listenedMs, 35000);
    expect(row.playedAtMs, DateTime(2026, 12, 10, 20).millisecondsSinceEpoch);
  });

  test('a short track counts after half of it; skipped ones do not', () async {
    await tracker.item('q1', 'yt_short', 20000);
    await tracker.playing(true);
    await listen(10);
    await tracker.item('q2', 'yt_b', 200000);
    await listen(5);
    await tracker.item('q3', 'yt_c', 200000);
    await tracker.playing(false);
    final byTrack = {for (final r in await rows()) r.trackId: r};
    expect(byTrack['yt_short']!.counted, isTrue);
    expect(byTrack['yt_b']!.counted, isFalse);
    expect(await db.watchPlayCounts().first, {'yt_short': 1});
  });

  test('a track on repeat counts once per time round', () async {
    await tracker.item('q1', 'yt_a', 160000);
    await tracker.playing(true);
    for (var round = 0; round < 4; round++) {
      await listen(160);
      await tracker.startedAgain();
    }
    await listen(10); // the fifth time round is too short to count yet
    await tracker.playing(false);
    expect(await db.watchPlayCounts().first, {'yt_a': 4});
    final listened = (await rows()).fold<int>(0, (sum, r) => sum + r.listenedMs);
    expect(listened, 4 * 160000 + 10000);
  });

  test('long listening is split into 30-minute stretches, counted once', () async {
    await tracker.item('q1', 'pod_x', 3 * 3600 * 1000);
    await tracker.playing(true);
    await listen(70 * 60);
    await tracker.playing(false);
    final all = await rows();
    expect(all.length, 3);
    expect(all.where((r) => r.counted).length, 1);
    expect(all.fold<int>(0, (sum, r) => sum + r.listenedMs), 70 * 60 * 1000);
  });

  test('the item restored from the last session is not counted again', () async {
    await tracker.item('q1', 'yt_a', 200000, alreadyCounted: true);
    await tracker.playing(true);
    await listen(60);
    await tracker.playing(false);
    final row = (await rows()).single;
    expect((row.counted, row.listenedMs), (false, 60000));
  });

  test('a long gap (computer asleep) adds nothing', () async {
    await tracker.item('q1', 'yt_a', 200000);
    await tracker.playing(true);
    await listen(5);
    now = now.add(const Duration(hours: 2));
    await tracker.tick();
    await tracker.playing(false);
    expect((await rows()).single.listenedMs, 5000);
  });

  test('saveNow writes the listening in progress without waiting for the next save', () async {
    await tracker.item('q1', 'yt_a', 200000);
    await tracker.playing(true);
    await listen(12); // saved after the first second, then not again for 30 s
    expect((await rows()).single.listenedMs, lessThan(12000));
    now = now.add(const Duration(milliseconds: 500));
    await tracker.saveNow();
    expect((await rows()).single.listenedMs, 12500);
  });
}
