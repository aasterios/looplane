import 'package:flutter_test/flutter_test.dart';
import 'package:looplane/l10n/l10n.dart';
import 'package:looplane/data/database.dart';
import 'package:looplane/logic/stats.dart';

HistoryEntry listen(String track, DateTime start, Duration listened, {bool counted = true}) => HistoryEntry(
  id: 0,
  trackId: track,
  playedAtMs: start.millisecondsSinceEpoch,
  uid: '$track-${start.millisecondsSinceEpoch}',
  listenedMs: listened.inMilliseconds,
  counted: counted,
  synced: true,
);

void main() {
  // Thursday 10 Dec 2026.
  final evening = DateTime(2026, 12, 10, 21, 50);

  test('totals, plays and per-track numbers', () {
    final stats = ListenStats([
      listen('a', evening, const Duration(minutes: 3)),
      listen('a', evening.add(const Duration(hours: 1)), const Duration(minutes: 2)),
      listen('b', evening, const Duration(seconds: 10), counted: false),
    ]);
    expect(stats.totalMs, const Duration(minutes: 5, seconds: 10).inMilliseconds);
    expect(stats.plays, 2);
    expect(stats.distinctTracks, 1);
    expect(stats.perTrack['a']!.plays, 2);
    expect(stats.perTrack['a']!.listenedMs, const Duration(minutes: 5).inMilliseconds);
    expect(stats.perTrack['b']!.plays, 0);
    expect(stats.topTracks(10), ['a']);
    expect(stats.firstMs, evening.millisecondsSinceEpoch);
  });

  test('listening across an hour goes into both hours of the right weekday', () {
    final stats = ListenStats([listen('a', evening, const Duration(minutes: 30))]);
    expect(stats.heat[3][21], const Duration(minutes: 10).inMilliseconds); // Thursday
    expect(stats.heat[3][22], const Duration(minutes: 20).inMilliseconds);
    final hours = stats.periods(StatsPeriod.hours);
    expect([for (final h in hours) h.start.hour], [22, 21]);
  });

  test('calendar buckets: year, month, Monday-based week, day', () {
    final stats = ListenStats([
      listen('a', DateTime(2025, 12, 31, 23, 30), const Duration(hours: 1)), // into 2026
      listen('a', evening, const Duration(minutes: 5)),
    ]);
    expect([for (final y in stats.periods(StatsPeriod.years)) y.start.year], [2026, 2025]);
    expect(stats.periods(StatsPeriod.years).last.listenedMs, const Duration(minutes: 30).inMilliseconds);
    expect(stats.periods(StatsPeriod.weeks).first.start, DateTime(2026, 12, 7)); // Monday
    expect(stats.periods(StatsPeriod.days).first.plays, 1);
    expect(stats.periods(StatsPeriod.months).first.start, DateTime(2026, 12));
  });

  test('English labels and times', () {
    expect(formatDate(evening), 'December 10, 2026');
    expect(periodLabel(StatsPeriod.weeks, DateTime(2026, 12, 7)), 'December 7–13, 2026');
    expect(periodLabel(StatsPeriod.weeks, DateTime(2026, 11, 30)), 'November 30 – December 6, 2026');
    expect(periodLabel(StatsPeriod.hours, DateTime(2026, 12, 10, 23)), 'Thu, December 10, 23:00–00:00');
    expect([1, 3].map(timesPlayed), ['1 play', '3 plays']);
    final from = DateTime(2025, 10, 9, 8);
    expect(formatElapsed(from, DateTime(2026, 12, 10, 12, 5, 6)), '1 year 2 months 1 day 4 h 05 min 06 s');
  });

  test('Spanish labels and times', () {
    appLanguage.value = AppLanguage.es;
    addTearDown(() => appLanguage.value = AppLanguage.en);
    expect(formatDate(evening), '10 de diciembre de 2026');
    expect(periodLabel(StatsPeriod.weeks, DateTime(2026, 11, 30)), '30 de noviembre – 6 de diciembre de 2026');
    expect([1, 3].map(timesPlayed), ['1 reproducción', '3 reproducciones']);
  });

  test('Polish labels and times', () {
    appLanguage.value = AppLanguage.pl;
    addTearDown(() => appLanguage.value = AppLanguage.en);
    expect(formatListening(const Duration(hours: 12, minutes: 4, seconds: 5).inMilliseconds), '12 h 04 min 05 s');
    expect(formatListening(const Duration(minutes: 3, seconds: 20).inMilliseconds), '3 min 20 s');
    expect(formatListening(45000), '45 s');
    expect(formatDate(evening), '10 grudnia 2026');
    expect(periodLabel(StatsPeriod.weeks, DateTime(2026, 12, 7)), '7–13 grudnia 2026');
    expect(periodLabel(StatsPeriod.weeks, DateTime(2026, 11, 30)), '30 listopada – 6 grudnia 2026');
    expect(periodLabel(StatsPeriod.hours, DateTime(2026, 12, 10, 23)), 'czw, 10 grudnia, 23:00–00:00');
    expect(timesPlayed(1), '1 odtworzenie');
    expect(timesPlayed(3), '3 odtworzenia');
    expect(timesPlayed(12), '12 odtworzeń');
  });

  test('elapsed time since installing', () {
    appLanguage.value = AppLanguage.pl;
    addTearDown(() => appLanguage.value = AppLanguage.en);
    final from = DateTime(2025, 10, 9, 8, 0, 0);
    expect(formatElapsed(from, DateTime(2026, 12, 10, 12, 5, 6)), '1 rok 2 miesiące 1 dzień 4 h 05 min 06 s');
    expect(formatElapsed(from, DateTime(2025, 10, 9, 9, 30)), '1 h 30 min 00 s');
    expect(formatElapsed(from, DateTime(2025, 11, 8, 8)), '30 dni 0 h 00 min 00 s');
  });

  test('rough elapsed time keeps only the largest units', () {
    final from = DateTime(2025, 10, 9, 8, 0, 0);
    expect(formatElapsed(from, DateTime(2026, 12, 10, 12, 5, 6), rough: true), '1 year 2 months 1 day');
    expect(formatElapsed(from, DateTime(2025, 10, 12, 11, 5), rough: true), '3 days 3 h');
    expect(formatElapsed(from, DateTime(2025, 10, 9, 9, 30, 40), rough: true), '1 h 30 min');
    expect(formatElapsed(from, DateTime(2025, 10, 9, 8, 7), rough: true), '7 min');
  });

  test('most played within a year, month, week and day', () {
    final stats = ListenStats([
      listen('a', DateTime(2025, 6, 1, 12), const Duration(minutes: 3)),
      listen('a', DateTime(2025, 6, 2, 12), const Duration(minutes: 3)),
      listen('b', evening, const Duration(minutes: 3)),
      listen('b', evening.add(const Duration(minutes: 5)), const Duration(minutes: 3)),
      listen('a', evening.add(const Duration(minutes: 10)), const Duration(minutes: 3)),
    ]);
    expect(stats.topTracks(10), ['a', 'b']); // 3 plays against 2
    final y2026 = stats.bucket(StatsPeriod.years, DateTime(2026))!;
    expect(stats.topTracks(10, within: y2026), ['b', 'a']);
    expect(y2026.tracks['b']!.listenedMs, const Duration(minutes: 6).inMilliseconds);
    final june = stats.bucket(StatsPeriod.months, DateTime(2025, 6))!;
    expect(stats.topTracks(10, within: june), ['a']);
    final day = stats.bucket(StatsPeriod.days, DateTime(2025, 6, 2))!;
    expect(day.tracks['a']!.plays, 1);
    expect(stats.years, [2025, 2026]);
    expect(stats.listenedIn(StatsPeriod.days, DateTime(2025, 6, 1)), const Duration(minutes: 3).inMilliseconds);
    expect(stats.listenedIn(StatsPeriod.days, DateTime(2025, 6, 3)), 0);
  });

  test('short times for calendar cells', () {
    expect(formatShort(45000), '45 s');
    expect(formatShort(const Duration(minutes: 12, seconds: 40).inMilliseconds), '12 min');
    expect(formatShort(const Duration(hours: 1, minutes: 12).inMilliseconds), '1 h 12 min');
    expect(formatShort(const Duration(hours: 2).inMilliseconds), '2 h');
  });

  test('most played artists sum their tracks', () {
    final stats = ListenStats([
      listen('a1', evening, const Duration(minutes: 3)),
      listen('a2', evening, const Duration(minutes: 3)),
      listen('b1', evening, const Duration(minutes: 3)),
      listen('b1', evening, const Duration(minutes: 3)),
      listen('b1', evening, const Duration(minutes: 3)),
      listen('gone', evening, const Duration(minutes: 3)),
      listen('x', evening, const Duration(minutes: 3)),
    ]);
    final artists = {'a1': 'aespa', 'a2': 'aespa ', 'b1': 'BLACKPINK', 'x': ''};
    final top = topArtists(stats.perTrack, (id) => artists[id], 10);
    expect([for (final a in top) (a.name, a.plays)], [('BLACKPINK', 3), ('aespa', 2), ('Unknown artist', 1)]);
    expect(top[1].trackIds.toSet(), {'a1', 'a2'});
    expect(top[1].listenedMs, const Duration(minutes: 6).inMilliseconds);
  });
}
