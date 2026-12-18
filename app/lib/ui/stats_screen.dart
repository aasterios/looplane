import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../logic/online_names.dart';
import '../logic/stats.dart';
import '../services.dart';
import 'list_parts.dart';
import 'search_screen.dart' show playHitOnline;
import 'theme.dart';
import 'track_actions.dart';
import '../l10n/l10n.dart';
import 'top_bar.dart';

/// Statystyki: listening time, plays, the listening calendar and the weekday × hour
/// map, from the history of every device (synced through the server).
class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  Stream<List<HistoryEntry>>? _listens;

  /// The same listens for the line under the name (a stream of its own).
  Stream<List<HistoryEntry>>? _summary;
  Stream<List<Track>>? _tracks;
  Future<int>? _installedAt;

  /// Where the calendar is: all years (null), or one month with perhaps a picked day.
  DateTime? _calMonth;
  DateTime? _calDay;

  /// Most played: all time, or one period of [_topPeriods].
  int _topKind = 0;
  static const _topPeriods = [StatsPeriod.years, StatsPeriod.months, StatsPeriod.weeks, StatsPeriod.days];

  /// Which period of that kind: 0 = the newest with listening, 1 = the one before...
  int _topOffset = 0;

  /// Most played tracks, or artists.
  bool _topArtists = false;

  /// How many of the most played are shown: 20, then 20 more per "Pokaż więcej", up to 100.
  static const _topStep = 20;
  static const _topMax = 100;
  int _topLimit = _topStep;

  /// The artist whose tracks are shown in place of the artists, if one was tapped.
  String? _openArtist;

  List<HistoryEntry>? _statsFor;
  ListenStats? _stats;

  /// Names of tracks listened to online that are not in the library (kept in a setting, filled
  /// from the server), and the ids already asked for this time.
  static const _namesKey = 'online_names';
  Map<String, (String, String?)> _names = {};
  final _askedNames = <String>{};
  bool _namesLoaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final db = Services.of(context).db;
    _listens ??= db.watchAllListens();
    // the same stream as the page, so the bar's subtitle reuses the page's counts (_statsOf)
    _summary ??= _listens;
    _tracks ??= db.watchTracks();
    _installedAt ??= db.installedAtMs();
    if (!_namesLoaded) {
      _namesLoaded = true;
      db.getSetting(_namesKey).then((json) {
        if (mounted) setState(() => _names = {...decodeOnlineNames(json), ..._names});
      });
    }
  }

  /// Asks the server for the names of listened tracks the library doesn't have.
  void _askNames(ListenStats stats, Map<String, Track> library) {
    final services = Services.of(context);
    final api = services.connection.api;
    if (api == null || !services.connection.isOnline) return;
    final missing = [
      for (final id in stats.perTrack.keys)
        if (!library.containsKey(id) && !_names.containsKey(id) && _askedNames.add(id)) id,
    ];
    if (missing.isEmpty) return;
    api
        .trackNames(missing)
        .then((found) async {
          if (found.isEmpty || !mounted) return;
          setState(() => _names = {..._names, ...found});
          await services.db.putSetting(_namesKey, encodeOnlineNames(_names));
        })
        .catchError((Object e) {
          debugPrint('track names failed: $e');
        });
  }

  /// Stand-in tracks (name only) for tracks listened to online, then the library's own.
  Map<String, Track> _withNames(List<Track> library) => {
    for (final MapEntry(:key, :value) in _names.entries) key: onlineOnlyTrack(key, value.$1, value.$2),
    for (final t in library) t.id: t,
  };

  /// A stand-in track: listened to online, not in the library.
  bool _standIn(Track t) => t.filePath.isEmpty && t.addedAtMs == 0 && _names.containsKey(t.id);

  ListenStats _statsOf(List<HistoryEntry> listens) {
    if (!identical(listens, _statsFor)) {
      _statsFor = listens;
      _stats = ListenStats(listens);
    }
    return _stats!;
  }

  @override
  Widget build(BuildContext context) {
    return PageFrame(
      child: Scaffold(
        body: HidingTopBar(
          bar: AppTopBar(
            icon: Icons.insights,
            title: Text(l10n.navStats),
            // All time: how often and how long.
            subtitle: StreamBuilder<List<HistoryEntry>>(
              stream: _summary,
              builder: (context, snap) {
                final listens = snap.data;
                if (listens == null) return const Text('');
                final stats = _statsOf(listens);
                return Text(
                  stats.plays == 0
                      ? l10n.noListening
                      : '${l10n.timesPlayed(stats.plays)} · ${formatListening(stats.totalMs)}',
                );
              },
            ),
            actions: const [SyncButton()],
          ),
          child: StreamBuilder<List<HistoryEntry>>(
            stream: _listens,
            builder: (context, listensSnap) => StreamBuilder<List<Track>>(
              stream: _tracks,
              builder: (context, tracksSnap) {
                final listens = listensSnap.data;
                final tracks = tracksSnap.data;
                if (listens == null || tracks == null) return const SkeletonList(rows: 6, cover: false);
                final stats = _statsOf(listens);
                final library = {for (final t in tracks) t.id: t};
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) _askNames(stats, library);
                });
                return _body(context, stats, _withNames(tracks));
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, ListenStats stats, Map<String, Track> tracks) {
    return ListView(
      padding: EdgeInsets.fromLTRB(
        AppSpace.md,
        AppSpace.xxs + MediaQuery.paddingOf(context).top,
        AppSpace.md,
        AppSpace.endOf(context),
      ),
      children: [
        FutureBuilder<int>(
          future: _installedAt,
          builder: (context, snap) => _Summary(stats: stats, libraryCount: tracks.length, installedAtMs: snap.data),
        ),
        if (stats.totalMs == 0)
          Padding(
            padding: EdgeInsets.only(top: AppSpace.lg),
            child: EmptyState(icon: Icons.insights_outlined, text: l10n.noHistory, detail: l10n.noHistoryDetail),
          )
        else ...[
          _SectionTitle(l10n.timeByWeekday, detail: l10n.timeByWeekdayDetail),
          _GridCard(child: _weekHourGrid(stats)),
          ..._calendar(context, stats),
          ..._mostPlayed(context, stats, tracks),
        ],
      ],
    );
  }

  void _openCalendar({DateTime? month, DateTime? day}) => setState(() {
    _calMonth = month;
    _calDay = day;
  });

  /// One calendar: years × months; a month opens into an ordinary calendar, and a day
  /// (in place of the calendar) shows its hours and what was played.
  List<Widget> _calendar(BuildContext context, ListenStats stats) {
    final theme = Theme.of(context).textTheme;
    final now = DateTime.now();
    final month = _calMonth;
    final day = month == null ? null : _calDay;
    String numbers(PeriodStats? p) =>
        p == null ? l10n.noListening : '${timesPlayed(p.plays)} · ${formatListening(p.listenedMs)}';

    final String title;
    final String summary;
    final Widget table;
    String? back;
    VoidCallback? onBack, previous, next;
    String previousTip = '', nextTip = '';
    if (day != null) {
      final days = stats.periods(StatsPeriod.days);
      final today = DateTime(now.year, now.month, now.day);
      final dayStats = stats.bucket(StatsPeriod.days, day);
      title = '${_capital(weekdayNames[day.weekday - 1])}, ${formatDate(day)}';
      summary = dayStats == null ? l10n.nothingThatDay : numbers(dayStats);
      table = _dayHourTiles(stats, day);
      back = '${_capital(monthNames[day.month - 1])} ${day.year}';
      onBack = () => _openCalendar(month: DateTime(day.year, day.month));
      void goTo(DateTime d) => _openCalendar(month: DateTime(d.year, d.month), day: d);
      if (days.isNotEmpty && day.isAfter(days.last.start)) {
        previous = () => goTo(DateTime(day.year, day.month, day.day - 1));
      }
      if (day.isBefore(today) || (days.isNotEmpty && day.isBefore(days.first.start))) {
        next = () => goTo(DateTime(day.year, day.month, day.day + 1));
      }
      previousTip = l10n.previousDay;
      nextTip = l10n.nextDay;
    } else if (month != null) {
      final months = stats.periods(StatsPeriod.months);
      final thisMonth = DateTime(now.year, now.month);
      title = '${_capital(monthNames[month.month - 1])} ${month.year}';
      summary = numbers(stats.bucket(StatsPeriod.months, month));
      table = _monthGrid(context, stats, month, now);
      back = l10n.allYears;
      onBack = () => _openCalendar();
      if (months.isNotEmpty && month.isAfter(months.last.start)) {
        previous = () => _openCalendar(month: DateTime(month.year, month.month - 1));
      }
      if (month.isBefore(thisMonth) || (months.isNotEmpty && month.isBefore(months.first.start))) {
        next = () => _openCalendar(month: DateTime(month.year, month.month + 1));
      }
      previousTip = l10n.previousMonth;
      nextTip = l10n.nextMonth;
    } else {
      title = l10n.allYears;
      summary = '${timesPlayed(stats.plays)} · ${formatListening(stats.totalMs)}';
      table = _yearMonthTiles(context, stats, now, onMonth: (m) => _openCalendar(month: m));
    }
    final hint = day != null
        ? l10n.hoursOfDay
        : month != null
        ? l10n.clickDay
        : l10n.clickMonth;

    return [
      _SectionTitle(l10n.calendar, detail: hint),
      _GridCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (back != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(onPressed: onBack, icon: const Icon(Icons.arrow_back), label: Text(back)),
              ),
            Row(
              children: [
                if (back != null)
                  IconButton(tooltip: previousTip, icon: const Icon(Icons.chevron_left), onPressed: previous),
                Expanded(
                  child: Column(
                    children: [
                      Text(title, style: theme.titleMedium, textAlign: TextAlign.center),
                      Text(summary, style: theme.bodySmall, textAlign: TextAlign.center),
                    ],
                  ),
                ),
                if (back != null) IconButton(tooltip: nextTip, icon: const Icon(Icons.chevron_right), onPressed: next),
              ],
            ),
            const SizedBox(height: AppSpace.sm),
            table,
          ],
        ),
      ),
    ];
  }

  /// An ordinary month calendar, Monday to Sunday, with listening time in every day.
  Widget _monthGrid(BuildContext context, ListenStats stats, DateTime month, DateTime now) {
    final theme = Theme.of(context).textTheme;
    final days = DateTime(month.year, month.month + 1, 0).day;
    final lead = DateTime(month.year, month.month).weekday - 1; // empty cells before the 1st
    var most = 0;
    for (var d = 1; d <= days; d++) {
      most = max(most, stats.listenedIn(StatsPeriod.days, DateTime(month.year, month.month, d)));
    }
    final today = DateTime(now.year, now.month, now.day);
    return LayoutBuilder(
      builder: (context, box) {
        final size = _tileSize(box.maxWidth);
        final small = theme.labelSmall?.copyWith(color: AppColors.textMuted);
        return Wrap(
          spacing: _tileGap,
          runSpacing: _tileGap,
          children: [
            for (final name in weekdayShort)
              SizedBox(
                width: size.width,
                child: Text(name, style: small, textAlign: TextAlign.center),
              ),
            for (var i = 0; i < lead; i++) SizedBox(width: size.width, height: size.height),
            for (var d = 1; d <= days; d++)
              () {
                final day = DateTime(month.year, month.month, d);
                final ms = stats.listenedIn(StatsPeriod.days, day);
                return _Tile(
                  size: size,
                  ms: ms,
                  most: most,
                  main: '$d',
                  bottom: ms > 0 ? formatShort(ms) : null,
                  ring: day == today,
                  tooltip: '${weekdayShort[day.weekday - 1]}, ${formatDate(day)}',
                  onTap: () => setState(() => _calDay = day),
                );
              }(),
          ],
        );
      },
    );
  }

  static String _capital(String s) => '${s[0].toUpperCase()}${s.substring(1)}';

  /// "Najczęściej słuchane": all time, or in one year, month, week or day.
  List<Widget> _mostPlayed(BuildContext context, ListenStats stats, Map<String, Track> tracks) {
    final period = _topKind == 0 ? null : _topPeriods[_topKind - 1];
    final periods = period == null ? const <PeriodStats>[] : stats.periods(period);
    final offset = periods.isEmpty ? 0 : _topOffset.clamp(0, periods.length - 1);
    final within = periods.isEmpty ? null : periods[offset];
    final top = period == null
        ? stats.topTracks(_topLimit + 1)
        : (within == null ? const <String>[] : stats.topTracks(_topLimit + 1, within: within));
    final source = within?.tracks ?? stats.perTrack;
    final allArtists = period != null && within == null
        ? const <ArtistStats>[]
        : topArtists(source, (id) => tracks[id] == null ? null : tracks[id]!.artist ?? '', 1 << 30);
    final artists = allArtists.take(_topLimit + 1).toList();
    // The tapped artist's tracks in this period, top 20.
    final artist = !_topArtists || _openArtist == null
        ? null
        : allArtists.where((a) => a.name == _openArtist).firstOrNull;
    final artistTop = artist == null ? const <String>[] : artist.trackIds.take(_topStep).toList();
    // One more than shown tells whether there is more to show.
    final more = _topLimit < _topMax && _openArtist == null && (_topArtists ? artists.length : top.length) > _topLimit;
    final shownTop = top.take(_topLimit).toList();
    final shownArtists = artists.take(_topLimit).toList();
    final theme = Theme.of(context).textTheme;
    return [
      _SectionTitle(l10n.mostPlayed),
      LayoutBuilder(
        builder: (context, box) => Wrap(
          spacing: AppSpace.sm,
          runSpacing: AppSpace.xs,
          children: [
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: false, label: Text(l10n.songsTab), icon: Icon(Icons.music_note_outlined)),
                ButtonSegment(value: true, label: Text(l10n.artistsTab), icon: Icon(Icons.person_outline)),
              ],
              selected: {_topArtists},
              onSelectionChanged: (s) => setState(() {
                _topArtists = s.first;
                _topLimit = _topStep;
                _openArtist = null;
              }),
            ),
            // Scrolls sideways when the periods don't fit (the Wrap alone gave it any width,
            // so the last ones were cut off).
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: box.maxWidth),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(value: 0, label: Text(l10n.allTime)),
                    for (final (i, p) in _topPeriods.indexed) ButtonSegment(value: i + 1, label: Text(p.label)),
                  ],
                  selected: {_topKind},
                  onSelectionChanged: (s) => setState(() {
                    _topKind = s.first;
                    _topOffset = 0;
                    _topLimit = _topStep;
                  }),
                ),
              ),
            ),
          ],
        ),
      ),
      if (period != null && within != null)
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.xs),
          child: Row(
            children: [
              IconButton(
                tooltip: l10n.earlier,
                icon: const Icon(Icons.chevron_left),
                onPressed: offset < periods.length - 1
                    ? () => setState(() {
                        _topOffset = offset + 1;
                        _topLimit = _topStep;
                      })
                    : null,
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(periodLabel(period, within.start), style: theme.titleSmall, textAlign: TextAlign.center),
                    Text(
                      '${timesPlayed(within.plays)} · ${formatListening(within.listenedMs)}',
                      style: theme.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: l10n.later,
                icon: const Icon(Icons.chevron_right),
                onPressed: offset > 0
                    ? () => setState(() {
                        _topOffset = offset - 1;
                        _topLimit = _topStep;
                      })
                    : null,
              ),
            ],
          ),
        ),
      const SizedBox(height: AppSpace.xs),
      if (_topArtists && _openArtist != null) ...[
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            icon: const Icon(Icons.arrow_back),
            label: Text(l10n.allArtists),
            onPressed: () => setState(() => _openArtist = null),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xxs),
          child: Text.rich(
            TextSpan(
              text: _openArtist,
              style: theme.titleSmall,
              children: [
                if (artist != null)
                  TextSpan(
                    text: '   ${timesPlayed(artist.plays)} · ${formatListening(artist.listenedMs)}',
                    style: theme.bodySmall,
                  ),
              ],
            ),
          ),
        ),
        if (artistTop.isEmpty)
          Padding(
            padding: const EdgeInsets.all(AppSpace.md),
            child: Text(l10n.artistNothing, style: theme.bodyMedium?.copyWith(color: AppColors.textMuted)),
          )
        else
          for (final (i, id) in artistTop.indexed) _topRow(context, i, id, artistTop, source[id]!, tracks),
      ] else if (_topArtists ? artists.isEmpty : top.isEmpty)
        Padding(
          padding: const EdgeInsets.all(AppSpace.md),
          child: Text(l10n.nothingCounted, style: theme.bodyMedium?.copyWith(color: AppColors.textMuted)),
        )
      else if (_topArtists)
        for (final (i, a) in shownArtists.indexed) _artistRow(context, i, a, tracks)
      else
        for (final (i, id) in shownTop.indexed) _topRow(context, i, id, shownTop, source[id]!, tracks),
      if (more)
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.xs),
          child: Center(
            child: TextButton.icon(
              icon: const Icon(Icons.expand_more),
              label: Text(l10n.showMore),
              onPressed: () => setState(() => _topLimit = min(_topLimit + _topStep, _topMax)),
            ),
          ),
        ),
    ];
  }

  /// One artist: their most played track's cover, plays and time; a tap shows their
  /// most played tracks.
  Widget _artistRow(BuildContext context, int i, ArtistStats a, Map<String, Track> tracks) {
    final theme = Theme.of(context).textTheme;
    final own = [
      for (final id in a.trackIds)
        if (tracks[id] case final t? when !_standIn(t)) t,
    ];
    final cover = [for (final id in a.trackIds) ?tracks[id]];
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
      leading: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 28,
            child: Text('${i + 1}', style: theme.labelLarge?.copyWith(color: AppColors.textMuted)),
          ),
          cover.isEmpty
              ? const IconTile(icon: Icons.person_outline, size: AppSize.coverSm)
              : TrackCover(path: cover.first.coverPath, title: a.name, seed: a.name),
        ],
      ),
      title: Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '${timesPlayed(a.plays)} · ${formatListening(a.listenedMs)} · ${tracksCount(a.trackIds.length)}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: own.isEmpty
          ? null
          : IconButton(
              tooltip: l10n.playArtist,
              icon: const Icon(Icons.play_arrow_rounded),
              onPressed: () => playList(context, own),
            ),
      onTap: () => setState(() => _openArtist = a.name),
    );
  }

  Widget _topRow(BuildContext context, int i, String id, List<String> top, TrackStats s, Map<String, Track> tracks) {
    final track = tracks[id];
    final numbers = '${timesPlayed(s.plays)} · ${formatListening(s.listenedMs)}';
    if (track == null) {
      return ListTile(
        leading: const SizedBox(width: AppSize.coverSm, child: Icon(Icons.music_off_outlined)),
        title: Text(l10n.songDeleted),
        subtitle: Text(numbers),
      );
    }
    if (_standIn(track)) {
      // Listened to online, not in the library: shown by name, played again from its source.
      final hit = onlineOnlyHit(track);
      return ListTile(
        leading: SizedBox(
          width: 28,
          child: Text('${i + 1}', style: Theme.of(context).textTheme.labelLarge?.copyWith(color: AppColors.textMuted)),
        ),
        title: Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          [if ((track.artist ?? '').isNotEmpty) track.artist!, 'online', numbers].join(' · '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: const Icon(Icons.cloud_outlined, size: 18, color: AppColors.online),
        onTap: hit == null ? null : () => playHitOnline(context, hit),
      );
    }
    final playable = [
      for (final t in top)
        if (tracks[t] case final x? when !_standIn(x)) x,
    ];
    return TrackTile(
      track: track,
      isPlaying: false,
      subtitleExtra: numbers,
      leadingExtra: SizedBox(
        width: 28,
        child: Text('${i + 1}', style: Theme.of(context).textTheme.labelLarge?.copyWith(color: AppColors.textMuted)),
      ),
      onTap: () => playList(context, playable, start: playable.indexOf(track)),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text, {this.detail});

  final String text;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.xxs, AppSpace.lg, AppSpace.xxs, AppSpace.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(header: true, child: Text(text, style: theme.titleMedium)),
          if (detail != null) Text(detail!, style: theme.bodySmall),
        ],
      ),
    );
  }
}

// -- summary -------------------------------------------------------------------------------

class _Summary extends StatelessWidget {
  const _Summary({required this.stats, required this.libraryCount, required this.installedAtMs});

  final ListenStats stats;
  final int libraryCount;
  final int? installedAtMs;

  @override
  Widget build(BuildContext context) {
    final installed = installedAtMs == null ? null : DateTime.fromMillisecondsSinceEpoch(installedAtMs!);
    final tiles = [
      _StatTile(icon: Icons.headphones_outlined, label: l10n.listenTime, value: formatListening(stats.totalMs)),
      _StatTile(
        icon: Icons.play_circle_outline,
        label: l10n.playsLabel,
        value: '${stats.plays}',
        detail: l10n.distinctSongs(stats.distinctTracks),
      ),
      _StatTile(icon: Icons.library_music_outlined, label: l10n.librarySongs, value: '$libraryCount'),
      _StatTile(
        icon: Icons.event_outlined,
        label: l10n.withAppFor,
        value: installed == null ? '…' : formatDate(installed),
        detailWidget: installed == null ? null : _Elapsed(since: installed),
      ),
    ];
    return LayoutBuilder(
      builder: (context, c) {
        final columns = c.maxWidth >= 720 ? 4 : 2;
        final width = (c.maxWidth - (columns - 1) * AppSpace.xs) / columns;
        return Wrap(
          spacing: AppSpace.xs,
          runSpacing: AppSpace.xs,
          children: [for (final t in tiles) SizedBox(width: width, child: t)],
        );
      },
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.icon, required this.label, required this.value, this.detail, this.detailWidget});

  final IconData icon;
  final String label;
  final String value;
  final String? detail;
  final Widget? detailWidget;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: AppSize.iconSm, color: AppColors.accent),
                const SizedBox(width: AppSpace.xs),
                Expanded(
                  child: Text(label, style: theme.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.xs),
            Text(value, style: theme.titleLarge, maxLines: 2),
            if (detail != null) Text(detail!, style: theme.bodySmall),
            ?detailWidget,
          ],
        ),
      ),
    );
  }
}

/// "1 month 27 days ago": rounded, updated once a minute.
class _Elapsed extends StatefulWidget {
  const _Elapsed({required this.since});

  final DateTime since;

  @override
  State<_Elapsed> createState() => _ElapsedState();
}

class _ElapsedState extends State<_Elapsed> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(minutes: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Text(
    l10n.elapsedAgo(formatElapsed(widget.since, DateTime.now(), rough: true)),
    style: Theme.of(context).textTheme.bodySmall,
  );
}

// -- heat grids ---------------------------------------------------------------------------

/// A table of listening time like weekday × hour: the darker the cell, the less listening.
class _HeatGrid extends StatelessWidget {
  const _HeatGrid({required this.rows, required this.columns, required this.value, required this.tooltip});

  final List<String> rows;
  final List<String> columns;

  /// Listening ms in a cell.
  final int Function(int row, int column) value;
  final String Function(int row, int column) tooltip;

  static const _labelWidth = 40.0;

  @override
  Widget build(BuildContext context) {
    var most = 0;
    for (var r = 0; r < rows.length; r++) {
      for (var c = 0; c < columns.length; c++) {
        most = max(most, value(r, c));
      }
    }
    final small = Theme.of(context).textTheme.labelSmall?.copyWith(color: AppColors.textMuted);
    return LayoutBuilder(
      builder: (context, box) {
        final cell = min((box.maxWidth - _labelWidth) / columns.length, 40.0);
        final height = (cell * 0.8).clamp(10.0, 28.0);
        final every = ((columns.map((c) => c.length).reduce(max) * 7 + 4) / cell).ceil(); // labels that fit
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const SizedBox(width: _labelWidth),
                for (var c = 0; c < columns.length; c++)
                  SizedBox(
                    width: cell,
                    child: c % every == 0
                        ? Text(
                            columns[c],
                            style: small,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.visible,
                          )
                        : null,
                  ),
              ],
            ),
            const SizedBox(height: AppSpace.xxs),
            for (var r = 0; r < rows.length; r++)
              Row(
                children: [
                  SizedBox(
                    width: _labelWidth,
                    child: Text(rows[r], style: small),
                  ),
                  for (var c = 0; c < columns.length; c++) _cell(r, c, cell, height, most),
                ],
              ),
          ],
        );
      },
    );
  }

  Widget _cell(int row, int column, double width, double height, int most) {
    final ms = value(row, column);
    // Square root: a few long evenings don't wash out everything else.
    final t = most == 0 || ms == 0 ? 0.0 : 0.15 + 0.85 * sqrt(ms / most);
    final color = ms == 0 ? AppColors.emptyCell : Color.lerp(AppColors.accentContainer, AppColors.accent, t)!;
    return Tooltip(
      message: '${tooltip(row, column)} · ${ms == 0 ? l10n.noListening : formatListening(ms)}',
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: color,
          border: Border.all(color: AppColors.cellGap, width: 1),
          borderRadius: AppRadius.smAll / 2,
        ),
      ),
    );
  }
}

/// Weekday × hour.
Widget _weekHourGrid(ListenStats stats) => _HeatGrid(
  rows: weekdayShort,
  columns: [for (var h = 0; h < 24; h++) '$h'],
  value: (d, h) => stats.heat[d][h],
  tooltip: (d, h) => '${weekdayShort[d]}, $h:00–${h == 23 ? 0 : h + 1}:00',
);

// -- calendar tiles ------------------------------------------------------------------------

/// Every calendar tile has one size: a seventh of the width, like a day in the month.
const _tileGap = AppSpace.xxs;

({double width, double height}) _tileSize(double maxWidth) {
  final width = (maxWidth - 6 * _tileGap) / 7;
  return (width: width, height: (width * 0.75).clamp(44.0, 76.0));
}

/// Tiles filling the width: six a row on a phone, twelve when there is room.
Widget _tileRows(List<Widget> Function(({double width, double height}) size) tiles) => LayoutBuilder(
  builder: (context, box) {
    final perRow = box.maxWidth >= 720 ? 12 : 6;
    final width = (box.maxWidth - (perRow - 1) * _tileGap) / perRow;
    final size = (width: width, height: (width * 0.75).clamp(52.0, 76.0));
    return Align(
      alignment: Alignment.centerLeft,
      child: SizedBox(
        width: perRow * size.width + (perRow - 1) * _tileGap,
        child: Wrap(spacing: _tileGap, runSpacing: _tileGap, children: tiles(size)),
      ),
    );
  },
);

/// One month, day or hour: its colour shows how much was listened compared with the
/// busiest tile next to it.
class _Tile extends StatelessWidget {
  const _Tile({
    required this.size,
    required this.ms,
    required this.most,
    required this.main,
    required this.tooltip,
    this.bottom,
    this.ring = false,
    this.star = false,
    this.onTap,
  });

  final ({double width, double height}) size;
  final int ms;
  final int most;
  final String main;
  final String tooltip;
  final String? bottom;

  /// Today (green ring) and the busiest month of a year (star).
  final bool ring;
  final bool star;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final t = most == 0 || ms == 0 ? 0.0 : 0.15 + 0.85 * sqrt(ms / most);
    final color = ms == 0 ? AppColors.emptyCell : Color.lerp(AppColors.accentContainer, AppColors.accent, t)!;
    final onColor = t > 0.6 ? AppColors.onAccent : AppColors.text;
    return Tooltip(
      message: '$tooltip · ${ms == 0 ? l10n.noListening : formatListening(ms)}${star ? l10n.noListeningYear : ''}',
      child: Material(
        color: color,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.smAll,
          side: ring ? const BorderSide(color: AppColors.text, width: 1.5) : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: size.width,
            height: size.height,
            child: Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.all(AppSpace.xxs + 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        main,
                        style: theme.labelLarge?.copyWith(color: onColor),
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.fade,
                      ),
                      const Spacer(),
                      Row(
                        children: [
                          if (bottom != null)
                            Flexible(
                              child: Text(
                                bottom!,
                                style: theme.labelSmall?.copyWith(color: onColor),
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.fade,
                              ),
                            ),
                          if (star) ...[
                            const SizedBox(width: AppSpace.xxs),
                            Icon(Icons.star_rounded, size: 12, color: t > 0.6 ? AppColors.onAccent : AppColors.accent),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Years, newest first, each as twelve month tiles in two rows of six.
Widget _yearMonthTiles(
  BuildContext context,
  ListenStats stats,
  DateTime now, {
  required void Function(DateTime month) onMonth,
}) {
  final theme = Theme.of(context).textTheme;
  final thisMonth = DateTime(now.year, now.month);
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final year in stats.years.reversed) ...[
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.xs, bottom: AppSpace.xs),
          child: Text.rich(
            TextSpan(
              text: '$year',
              style: theme.titleSmall,
              children: [
                TextSpan(
                  text: () {
                    final y = stats.bucket(StatsPeriod.years, DateTime(year));
                    return y == null ? '' : '   ${timesPlayed(y.plays)} · ${formatListening(y.listenedMs)}';
                  }(),
                  style: theme.bodySmall,
                ),
              ],
            ),
          ),
        ),
        _tileRows((size) {
          final months = [for (var m = 1; m <= 12; m++) DateTime(year, m)];
          final ms = [for (final m in months) stats.listenedIn(StatsPeriod.months, m)];
          final most = ms.reduce(max);
          return [
            for (final (i, m) in months.indexed)
              _Tile(
                size: size,
                ms: ms[i],
                most: most,
                main: '${monthShort[i][0].toUpperCase()}${monthShort[i].substring(1)}',
                bottom: ms[i] > 0 ? formatShort(ms[i]) : null,
                ring: m == thisMonth,
                star: most > 0 && ms[i] == most,
                tooltip: '${monthNames[i]} $year',
                onTap: m.isAfter(thisMonth) ? null : () => onMonth(m),
              ),
          ];
        }),
      ],
    ],
  );
}

/// The 24 hours of one day, in rows of six.
Widget _dayHourTiles(ListenStats stats, DateTime day) => _tileRows((size) {
  final ms = [
    for (var h = 0; h < 24; h++) stats.listenedIn(StatsPeriod.hours, DateTime(day.year, day.month, day.day, h)),
  ];
  final most = ms.reduce(max);
  return [
    for (var h = 0; h < 24; h++)
      _Tile(
        size: size,
        ms: ms[h],
        most: most,
        main: '$h:00',
        bottom: ms[h] > 0 ? formatShort(ms[h]) : null,
        tooltip: '$h:00–${h == 23 ? 0 : h + 1}:00',
      ),
  ];
});

class _GridCard extends StatelessWidget {
  const _GridCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Padding(padding: const EdgeInsets.all(AppSpace.sm), child: child),
  );
}

// -- one track -----------------------------------------------------------------------------

/// Bottom sheet with one track's numbers: added, plays, listening time, playlists.
Future<void> showTrackStats(BuildContext context, Track track) {
  final db = Services.of(context).db;
  Future<(List<HistoryEntry>, List<(PlaylistRow, int?)>)> load() async =>
      (await db.listensOf(track.id), await db.playlistsWith(track.id));
  final loading = load();
  return showModalBottomSheet<void>(
    useRootNavigator: true,
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => FutureBuilder<(List<HistoryEntry>, List<(PlaylistRow, int?)>)>(
      future: loading,
      builder: (context, snap) {
        final data = snap.data;
        if (data == null) return const SizedBox(height: 200, child: Center(child: CircularProgressIndicator()));
        final (listens, playlists) = data;
        final stats = ListenStats(listens);
        final mine = stats.perTrack[track.id];
        final theme = Theme.of(context).textTheme;
        String date(int? ms) => ms == null ? l10n.unknownDate : formatDateTime(DateTime.fromMillisecondsSinceEpoch(ms));
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.lg, 0, AppSpace.lg, AppSpace.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(track.title, style: theme.titleLarge),
                if (track.artist != null) Text(track.artist!, style: theme.bodyMedium),
                const SizedBox(height: AppSpace.md),
                _InfoRow(
                  icon: Icons.library_add_outlined,
                  label: l10n.addedToLibraryLabel,
                  value: date(track.addedAtMs),
                ),
                _InfoRow(icon: Icons.play_circle_outline, label: l10n.playsRow, value: '${mine?.plays ?? 0}'),
                _InfoRow(
                  icon: Icons.headphones_outlined,
                  label: l10n.listenTime,
                  value: formatListening(mine?.listenedMs ?? 0),
                ),
                _InfoRow(
                  icon: Icons.history,
                  label: l10n.lastPlayed,
                  value: mine?.lastPlayedMs == null ? l10n.notYet : date(mine!.lastPlayedMs),
                ),
                if (playlists.isNotEmpty) ...[
                  const SizedBox(height: AppSpace.sm),
                  Text(l10n.inPlaylists, style: theme.titleSmall),
                  for (final (playlist, added) in playlists)
                    _InfoRow(
                      icon: playlist.id == kFavoritesId ? Icons.favorite_border : Icons.queue_music,
                      label: playlistName(playlist.id, playlist.name),
                      value: l10n.addedValue(date(added)),
                    ),
                ],
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
      child: Row(
        children: [
          Icon(icon, size: AppSize.iconSm, color: AppColors.textMuted),
          const SizedBox(width: AppSpace.sm),
          Expanded(child: Text(label, style: theme.bodyMedium)),
          Flexible(
            child: Text(value, style: theme.bodyMedium, textAlign: TextAlign.end),
          ),
        ],
      ),
    );
  }
}
