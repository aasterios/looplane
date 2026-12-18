import '../data/database.dart';
import '../l10n/l10n.dart';

/// Calendar granularity of the listening calendar.
enum StatsPeriod {
  years,
  months,
  weeks,
  days,
  hours;

  String get label => switch (this) {
    StatsPeriod.years => l10n.statsYears,
    StatsPeriod.months => l10n.statsMonths,
    StatsPeriod.weeks => l10n.statsWeeks,
    StatsPeriod.days => l10n.statsDays,
    StatsPeriod.hours => l10n.statsHours,
  };
}

/// Plays and listening time of one track.
class TrackStats {
  int plays = 0;
  int listenedMs = 0;
  int? lastPlayedMs;
}

/// One bucket of the listening calendar.
class PeriodStats {
  PeriodStats(this.start);

  /// Local start of the period (1 Jan, 1st of the month, Monday, midnight, full hour).
  final DateTime start;
  int listenedMs = 0;
  int plays = 0;

  /// What was listened to in this period.
  final tracks = <String, TrackStats>{};

  TrackStats track(String id) => tracks.putIfAbsent(id, TrackStats.new);
}

/// Everything the Statystyki screen shows, computed from the listening history.
///
/// Listening time is split at hour boundaries, so a stretch from 21:50 to 22:20
/// puts 10 minutes into 21:00 and 20 into 22:00 (and the right day, week...).
class ListenStats {
  ListenStats(List<HistoryEntry> listens) {
    for (final l in listens) {
      final track = perTrack.putIfAbsent(l.trackId, TrackStats.new);
      track.listenedMs += l.listenedMs;
      totalMs += l.listenedMs;
      if (l.counted) {
        plays++;
        track.plays++;
        final start = DateTime.fromMillisecondsSinceEpoch(l.playedAtMs);
        for (final period in StatsPeriod.values) {
          final bucket = _bucket(period, start);
          bucket.plays++;
          bucket.track(l.trackId).plays++;
        }
      }
      if (track.lastPlayedMs == null || l.playedAtMs > track.lastPlayedMs!) track.lastPlayedMs = l.playedAtMs;
      if (firstMs == null || l.playedAtMs < firstMs!) firstMs = l.playedAtMs;
      _spread(l.trackId, l.playedAtMs, l.listenedMs);
    }
  }

  int totalMs = 0;
  int plays = 0;
  int? firstMs;
  final perTrack = <String, TrackStats>{};

  /// Listening time by weekday (0 = Monday) and hour of the day.
  final heat = List.generate(7, (_) => List.filled(24, 0));

  final _periods = {for (final p in StatsPeriod.values) p: <DateTime, PeriodStats>{}};

  /// Tracks that were played at least once.
  int get distinctTracks => perTrack.values.where((t) => t.plays > 0).length;

  /// Buckets with any listening, newest first.
  List<PeriodStats> periods(StatsPeriod period) =>
      _periods[period]!.values.where((p) => p.listenedMs > 0 || p.plays > 0).toList()
        ..sort((a, b) => b.start.compareTo(a.start));

  /// Track ids by plays (then listening time), most played first; all time, or
  /// [within] one calendar period.
  List<String> topTracks(int limit, {PeriodStats? within}) {
    final source = within?.tracks ?? perTrack;
    final ids = source.keys.where((id) => source[id]!.plays > 0).toList()
      ..sort((a, b) {
        final c = source[b]!.plays.compareTo(source[a]!.plays);
        return c != 0 ? c : source[b]!.listenedMs.compareTo(source[a]!.listenedMs);
      });
    return ids.take(limit).toList();
  }

  /// The period that starts at [start] (see [periodStart]), if anything was played in it.
  PeriodStats? bucket(StatsPeriod period, DateTime start) => _periods[period]![start];

  /// Listening time in the period starting at [start].
  int listenedIn(StatsPeriod period, DateTime start) => bucket(period, start)?.listenedMs ?? 0;

  /// Years with any listening, oldest first.
  List<int> get years => [for (final p in periods(StatsPeriod.years).reversed) p.start.year];

  void _spread(String trackId, int startMs, int listenedMs) {
    var at = DateTime.fromMillisecondsSinceEpoch(startMs);
    var left = listenedMs;
    while (left > 0) {
      final nextHour = DateTime(at.year, at.month, at.day, at.hour + 1);
      final part = nextHour.difference(at).inMilliseconds.clamp(1, left);
      heat[at.weekday - 1][at.hour] += part;
      for (final period in StatsPeriod.values) {
        final bucket = _bucket(period, at);
        bucket.listenedMs += part;
        bucket.track(trackId).listenedMs += part;
      }
      left -= part;
      at = nextHour;
    }
  }

  PeriodStats _bucket(StatsPeriod period, DateTime at) {
    final start = periodStart(period, at);
    return _periods[period]!.putIfAbsent(start, () => PeriodStats(start));
  }
}

/// One artist's plays and listening time, summed over their tracks.
class ArtistStats {
  ArtistStats(this.name);

  final String name;
  int plays = 0;
  int listenedMs = 0;

  /// Their tracks, most played first.
  final trackIds = <String>[];
}

/// Artists by plays (then listening time), most played first. [artistOf] gives a
/// track's artist as the library has it, or null for a track no longer there
/// (those are left out); an empty artist counts as "Nieznany wykonawca".
List<ArtistStats> topArtists(Map<String, TrackStats> tracks, String? Function(String trackId) artistOf, int limit) {
  final byName = <String, ArtistStats>{};
  final ids = tracks.keys.toList()
    ..sort((a, b) {
      final c = tracks[b]!.plays.compareTo(tracks[a]!.plays);
      return c != 0 ? c : tracks[b]!.listenedMs.compareTo(tracks[a]!.listenedMs);
    });
  for (final id in ids) {
    final artist = artistOf(id);
    if (artist == null) continue;
    final name = artist.trim().isEmpty ? l10n.unknownArtist : artist.trim();
    final a = byName.putIfAbsent(name, () => ArtistStats(name));
    a.plays += tracks[id]!.plays;
    a.listenedMs += tracks[id]!.listenedMs;
    a.trackIds.add(id);
  }
  final list = byName.values.where((a) => a.plays > 0).toList()
    ..sort((a, b) {
      final c = b.plays.compareTo(a.plays);
      return c != 0 ? c : b.listenedMs.compareTo(a.listenedMs);
    });
  return list.take(limit).toList();
}

DateTime periodStart(StatsPeriod period, DateTime at) => switch (period) {
  StatsPeriod.years => DateTime(at.year),
  StatsPeriod.months => DateTime(at.year, at.month),
  StatsPeriod.weeks => DateTime(at.year, at.month, at.day - (at.weekday - 1)),
  StatsPeriod.days => DateTime(at.year, at.month, at.day),
  StatsPeriod.hours => DateTime(at.year, at.month, at.day, at.hour),
};

// -- names and dates in the chosen language -------------------------------------------------

List<String> get monthNames => l10n.monthNames.split(',');

/// The month as it stands inside a date ("14 grudnia").
List<String> get _monthsOf => l10n.monthNamesInDate.split(',');
List<String> get weekdayShort => l10n.weekdayShort.split(',');
List<String> get weekdayNames => l10n.weekdayNames.split(',');
List<String> get monthShort => l10n.monthShort.split(',');

String _two(int n) => n.toString().padLeft(2, '0');

/// "December 10, 2026", "10 grudnia 2026"
String formatDate(DateTime d) => l10n.dateLong(d.day, _monthsOf[d.month - 1], d.year);

/// "10 grudnia 2026, 21:05"
String formatDateTime(DateTime d) => '${formatDate(d)}, ${d.hour}:${_two(d.minute)}';

/// How a calendar bucket is named in the list.
String periodLabel(StatsPeriod period, DateTime start) => switch (period) {
  StatsPeriod.years => '${start.year}',
  StatsPeriod.months => '${monthNames[start.month - 1]} ${start.year}',
  StatsPeriod.weeks => () {
    final end = start.add(const Duration(days: 6));
    return start.month == end.month
        ? l10n.weekInMonth(start.day, end.day, _monthsOf[end.month - 1], end.year)
        : l10n.weekAcrossMonths(l10n.dayAndMonth(start.day, _monthsOf[start.month - 1]), formatDate(end));
  }(),
  StatsPeriod.days => '${weekdayShort[start.weekday - 1]}, ${formatDate(start)}',
  StatsPeriod.hours =>
    '${weekdayShort[start.weekday - 1]}, ${l10n.dayAndMonth(start.day, _monthsOf[start.month - 1])}, '
        '${_two(start.hour)}:00–${_two(start.hour + 1 == 24 ? 0 : start.hour + 1)}:00',
};

/// Listening time in hours, minutes and seconds: "12 h 04 min 05 s", "3 min 20 s", "45 s".
String formatListening(int ms) {
  final total = ms ~/ 1000;
  final h = total ~/ 3600, m = (total % 3600) ~/ 60, s = total % 60;
  if (h > 0) return '$h h ${_two(m)} min ${_two(s)} s';
  if (m > 0) return '$m min ${_two(s)} s';
  return '$s s';
}

/// Short listening time for a calendar cell: "45 s", "12 min", "1 h 12 min".
String formatShort(int ms) {
  final total = ms ~/ 1000;
  final h = total ~/ 3600, m = (total % 3600) ~/ 60;
  if (h > 0) return m == 0 ? '$h h' : '$h h $m min';
  if (m > 0) return '$m min';
  return '$total s';
}

/// Time between two moments in years, months, days, hours, minutes and seconds:
/// "1 rok 2 miesiące 3 dni 4 h 05 min 06 s" (leading zero units left out).
///
/// [rough]: only the largest units, "1 month 27 days" or "3 h 05 min", for a line people read
/// at a glance.
String formatElapsed(DateTime from, DateTime to, {bool rough = false}) {
  if (!to.isAfter(from)) return rough ? '0 min' : '0 s';
  DateTime plus(int months) => DateTime(from.year, from.month + months, from.day, from.hour, from.minute, from.second);
  var totalMonths = (to.year - from.year) * 12 + to.month - from.month;
  while (totalMonths > 0 && plus(totalMonths).isAfter(to)) {
    totalMonths--;
  }
  final anchor = plus(totalMonths);
  final years = totalMonths ~/ 12, months = totalMonths % 12;
  // Whole calendar days (a day with a clock change still counts as one day).
  DateTime plusDays(int d) =>
      DateTime(anchor.year, anchor.month, anchor.day + d, anchor.hour, anchor.minute, anchor.second);
  var days = to.difference(anchor).inDays;
  while (days > 0 && plusDays(days).isAfter(to)) {
    days--;
  }
  while (!plusDays(days + 1).isAfter(to)) {
    days++;
  }
  final rest = to.difference(plusDays(days));
  final h = rest.inHours, m = rest.inMinutes % 60, s = rest.inSeconds % 60;
  if (rough) {
    if (years > 0 || months > 0) {
      return [
        if (years > 0) l10n.elapsedYears(years),
        if (months > 0) l10n.elapsedMonths(months),
        if (days > 0) l10n.elapsedDays(days),
      ].join(' ');
    }
    if (days > 0) return [l10n.elapsedDays(days), if (h > 0) '$h h'].join(' ');
    return h > 0 ? '$h h ${_two(m)} min' : '$m min';
  }
  return [
    if (years > 0) l10n.elapsedYears(years),
    if (years > 0 || months > 0) l10n.elapsedMonths(months),
    if (years > 0 || months > 0 || days > 0) l10n.elapsedDays(days),
    '$h h ${_two(m)} min ${_two(s)} s',
  ].join(' ');
}

/// "1 play", "3 plays" (in Polish "1 odtworzenie", "3 odtworzenia", "12 odtworzeń").
String timesPlayed(int n) => l10n.timesPlayed(n);
