import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../services.dart';
import 'track_actions.dart';
import 'drag_select.dart';
import 'list_parts.dart';
import 'theme.dart';
import '../l10n/l10n.dart';
import 'top_bar.dart';

/// What was played on this device: the latest plays and the most played tracks.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  static Route<void> route() => MaterialPageRoute(builder: (_) => const PageFrame(child: HistoryScreen()));

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _selection = Selection();
  List<Track> _shown = const [];
  int _tab = 0;

  @override
  void dispose() {
    _selection.dispose();
    super.dispose();
  }

  Future<void> _clear() async {
    final db = Services.of(context).db;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.clearHistoryTitle),
        content: Text(
          l10n.clearHistoryText,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cancel)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(l10n.clear)),
        ],
      ),
    );
    if (ok == true) await db.clearHistory();
  }

  @override
  Widget build(BuildContext context) {
    final services = Services.of(context);
    return ListenableBuilder(
      listenable: _selection,
      builder: (context, _) => PopScope(
        canPop: !_selection.active,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _selection.clear();
        },
        child: Scaffold(
          appBar: _selection.active
              ? selectionAppBar(
                  context,
                  selection: _selection,
                  total: _shown.length,
                  selectedTracks: () => [
                    for (final i in _selection.rows)
                      if (i < _shown.length) _shown[i],
                  ],
                )
              : AppTopBar(
                  title: Text(l10n.listeningHistory),
                  actions: [
                    const SyncButton(),
                    IconButton(
                      tooltip: l10n.selectSeveral,
                      icon: const Icon(Icons.checklist),
                      onPressed: _selection.begin,
                    ),
                    IconButton(
                      tooltip: l10n.clearHistory,
                      icon: const Icon(Icons.delete_sweep_outlined),
                      onPressed: _clear,
                    ),
                  ],
                ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xxs, AppSpace.md, AppSpace.xs),
                child: SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(value: 0, label: Text(l10n.recentTab), icon: Icon(Icons.schedule)),
                    ButtonSegment(value: 1, label: Text(l10n.mostTab), icon: Icon(Icons.trending_up)),
                  ],
                  selected: {_tab},
                  onSelectionChanged: (s) => setState(() {
                    _tab = s.first;
                    _selection.clear();
                  }),
                ),
              ),
              Expanded(
                child: StreamBuilder<List<Track>>(
                  stream: services.db.watchTracks(),
                  builder: (context, tracksSnap) {
                    final byId = {for (final t in tracksSnap.data ?? const <Track>[]) t.id: t};
                    return _tab == 0 ? _recent(context, byId) : _most(context, byId);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _recent(BuildContext context, Map<String, Track> byId) => StreamBuilder<List<HistoryEntry>>(
    stream: Services.of(context).db.watchHistory(),
    builder: (context, snap) {
      final entries = [
        for (final e in snap.data ?? const <HistoryEntry>[])
          if (byId[e.trackId] != null) e,
      ];
      _shown = [for (final e in entries) byId[e.trackId]!];
      return _list(context, [for (final e in entries) _when(DateTime.fromMillisecondsSinceEpoch(e.playedAtMs))]);
    },
  );

  Widget _most(BuildContext context, Map<String, Track> byId) => StreamBuilder<List<(String, int)>>(
    stream: Services.of(context).db.watchMostPlayed(),
    builder: (context, snap) {
      final rows = [
        for (final r in snap.data ?? const <(String, int)>[])
          if (byId[r.$1] != null) r,
      ];
      _shown = [for (final r in rows) byId[r.$1]!];
      return _list(context, [for (final r in rows) l10n.playedTimes(r.$2)]);
    },
  );

  Widget _list(BuildContext context, List<String> notes) {
    if (_shown.isEmpty) {
      return EmptyState(
        icon: Icons.history_rounded,
        text: l10n.historyEmpty,
      );
    }
    final tracks = _shown;
    return DragSelect(
      selection: _selection,
      child: ListView.builder(
        padding: EdgeInsets.fromLTRB(AppSpace.xs, 0, AppSpace.xs, AppSpace.endOf(context, AppSpace.lg)),
        itemCount: tracks.length,
        itemBuilder: (context, i) => DragSelectRow(
          index: i,
          child: TrackTile(
            track: tracks[i],
            isPlaying: false,
            subtitleExtra: notes[i],
            selected: _selection.active ? _selection.contains(i) : null,
            onTap: () => _selection.active ? _selection.toggle(i) : playList(context, tracks, start: i),
          ),
        ),
      ),
    );
  }
}

String _when(DateTime t) {
  final now = DateTime.now();
  final d = now.difference(t);
  if (d.inMinutes < 1) return l10n.momentAgo;
  if (d.inMinutes < 60) return l10n.minutesAgo(d.inMinutes);
  final hm = '${t.hour}:${t.minute.toString().padLeft(2, '0')}';
  final today = DateTime(now.year, now.month, now.day);
  if (t.isAfter(today)) return l10n.todayAt(hm);
  if (t.isAfter(today.subtract(const Duration(days: 1)))) return l10n.yesterdayAt(hm);
  return '${l10n.dayMonthNumeric(t.day, t.month.toString().padLeft(2, '0'))} $hm';
}
