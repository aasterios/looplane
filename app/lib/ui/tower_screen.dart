import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../logic/tower_actions.dart';
import '../logic/realms.dart';
import '../logic/tower_layout.dart';
import '../net/server_api.dart';
import '../net/towers_api.dart';
import '../services.dart';
import 'list_parts.dart';
import 'search_screen.dart';
import 'smooth_scroll.dart';
import 'song_pick.dart';
import 'wiki_button.dart';
import 'theme.dart';
import 'tower_actions_mixin.dart';
import 'tower_widgets.dart';
import '../l10n/l10n.dart';
import 'top_bar.dart';

final _offline = l10n.towerMusicOffline;

/// One tower: the song of every floor, ready to play, add or download, plus earlier music.
class TowerScreen extends StatefulWidget {
  const TowerScreen({super.key, required this.towerId, required this.gameName});

  final String towerId;
  final String gameName;

  /// [fullWidth]: the whole window, as from an EToH realm's list; else the centred column.
  static Route<void> route(String towerId, String gameName, {bool fullWidth = false}) => MaterialPageRoute(
    builder: (_) => fullWidth
        ? SmoothScroll(child: TowerScreen(towerId: towerId, gameName: gameName))
        : PageFrame(child: TowerScreen(towerId: towerId, gameName: gameName)),
  );

  @override
  State<TowerScreen> createState() => _TowerScreenState();
}

class _TowerScreenState extends State<TowerScreen> with TowerActions<TowerScreen> {
  Future<TowerDetail>? _tower;

  /// Songs held and tapped, to add to a playlist together.
  final _pick = SongPick();

  @override
  void dispose() {
    _pick.dispose();
    super.dispose();
  }

  @override
  String get towerId => widget.towerId;

  @override
  String get gameName => widget.gameName;

  @override
  void reloadTower() => _reload();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tower ??= _load();
  }

  Future<TowerDetail> _load() {
    final api = Services.of(context).connection.api;
    if (api == null) return Future.error(_offline);
    return api.tower(widget.towerId);
  }

  void _reload() => setState(() => _tower = _load());


  // -- page -----------------------------------------------------------------------

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _pick,
    builder: (context, _) => PopScope(
      // Escape and back first leave picking songs, then the tower
      canPop: !_pick.active,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _pick.clear();
      },
      child: _scaffold(),
    ),
  );

  Widget _scaffold() {
    return Scaffold(
      appBar: _pick.active
          ? AppTopBar(
              key: const ValueKey('song-pick-appbar'),
              leading: IconButton(tooltip: l10n.towerClear, icon: const Icon(Icons.close), onPressed: _pick.clear),
              title: Text(l10n.songsPicked(_pick.count)),
              actions: [
                TextButton.icon(
                  onPressed: () => addPickedToPlaylist(_pick),
                  icon: const Icon(Icons.playlist_add),
                  label: Text(l10n.towerAddToPlaylist),
                ),
              ],
            )
          : AppTopBar(
        // The game until the tower has loaded, then "EToH · Tower of Inception".
        title: FutureBuilder<TowerDetail>(
          future: _tower,
          builder: (context, snapshot) => Text(
            snapshot.hasData ? '${widget.gameName} · ${snapshot.data!.tower.title}' : widget.gameName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
      body: FutureBuilder<TowerDetail>(
        future: _tower,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return ErrorState(
              text: snapshot.error is String ? snapshot.error as String : friendlyError(snapshot.error!),
              action: FilledButton(onPressed: _reload, child: Text(l10n.towerTryAgain)),
            );
          }
          final tower = snapshot.data;
          if (tower == null) return const SkeletonList();
          return _page(tower);
        },
      ),
    );
  }

  Widget _page(TowerDetail tower) {
    final services = Services.of(context);
    final theme = Theme.of(context).textTheme;
    final muted = theme.bodyMedium?.copyWith(color: AppColors.textMuted);
    final current = tower.current;
    final all = towerPlayOrder(tower.rows);
    final (:floors, :apart) = towerFloors(tower.rows);
    return StreamBuilder<List<Track>>(
      stream: services.db.watchTracks(),
      builder: (context, snapshot) {
        final tracks = snapshot.data ?? const <Track>[];
        final local = {for (final t in tracks) t.id};
        final online = {
          for (final t in tracks)
            if (t.online) t.id,
        };
        final list = ListView(
          padding: EdgeInsets.only(bottom: AppSpace.endOf(context)),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.md, AppSpace.md, AppSpace.xs),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TowerName(tower.tower, style: theme.headlineSmall, maxLines: 3),
                  const SizedBox(height: AppSpace.xxs),
                  Text(towerFacts(tower.tower), style: muted),
                  if (shapeWords(tower.tower) case final shape?) Text(shape, style: muted),
                  if (tower.groups.isNotEmpty) Text(tower.groups.join(' · '), style: muted),
                  if (tower.tower.creators.isNotEmpty)
                    Text(l10n.builtBy(tower.tower.creators.join(', ')), style: muted),
                  if (tower.tower.removedFromWiki) Text(l10n.pageGone, style: muted),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
              child: Wrap(
                spacing: AppSpace.xs,
                runSpacing: AppSpace.xs,
                children: [
                  FilledButton.icon(
                    onPressed: () => playFrom(tower, all),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text(l10n.playAll),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => makePlaylist(tower, all),
                    icon: const Icon(Icons.playlist_add),
                    label: Text(l10n.createPlaylist),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => openWikiPage(context, tower.tower.game, tower.tower.title),
                    icon: const Icon(Icons.menu_book_outlined),
                    label: const Text('Wiki'),
                  ),
                  if (tower.winroomId case final winroom?)
                    OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).push(TowerScreen.route(winroom, tower.gameName)),
                      icon: const Icon(Icons.emoji_events_outlined),
                      label: const Text('Winroom'),
                    ),
                  OutlinedButton.icon(
                    onPressed: () => downloadAll(tower, all),
                    icon: const Icon(Icons.download),
                    label: Text(l10n.downloadAll),
                  ),
                  OutlinedButton.icon(
                    onPressed: () =>
                        Navigator.of(context).push(TowerHistoryScreen.route(widget.towerId, tower.tower.title)),
                    icon: const Icon(Icons.history),
                    label: Text(l10n.musicHistory),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.sm),
            if (current.isEmpty)
              EmptyState(icon: Icons.music_off, text: l10n.noTowerMusic),
            for (final floor in floors) ...[
              for (final (i, row) in floor.current.indexed)
                _row(
                  row,
                  local,
                  online,
                  showLabel: i == 0,
                  tint: rowTint(tower.tower, row),
                  playFrom: (h) => playFrom(tower, all, from: h),
                ),
              for (final row in floor.earlier)
                _row(
                  row,
                  local,
                  online,
                  earlier: sectionWord(row.section),
                  tint: rowTint(tower.tower, row),
                  playFrom: (h) => playFrom(tower, all, from: h),
                ),
            ],
            for (final MapEntry(key: section, value: rows) in apart.entries)
              ExpansionTile(
                title: Text(
                  l10n.earlierMusicSongs(section == 'previously' ? l10n.notesWord : section, rows.length),
                ),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
                      child: OutlinedButton.icon(
                        onPressed: () => makePlaylist(tower, rows, suffix: section),
                        icon: const Icon(Icons.playlist_add),
                        label: Text(l10n.createPlaylist),
                      ),
                    ),
                  ),
                  for (final row in rows) _row(row, local, online, playFrom: (h) => playFrom(tower, rows, from: h)),
                ],
              ),
          ],
        );
        // No picture behind the page: each song row carries its own floor's colour (rowTint).
        return list;
      },
    );
  }

  /// One song. [earlier] is the word for an earlier song under its floor ("Previously"); the floor
  /// name is shown only on its first current song.
  Widget _row(
    TowerRow row,
    Set<String> local,
    Set<String> online, {
    bool showLabel = true,
    String? earlier,
    Color? tint,
    void Function(SearchHit hit)? playFrom,
  }) {
    final theme = Theme.of(context).textTheme;
    final hit = row.hit;
    final unknown = isUnknownSong(row);
    final note = unknown
        ? null
        : switch (row.match) {
            TowerMatch.search => null,
            TowerMatch.replaced => l10n.linkUnavailable,
            TowerMatch.dead => l10n.linkDead,
            TowerMatch.none => l10n.linkNone,
            TowerMatch.wiki => null,
          };
    final searching = finding.contains(rowKey(row));
    final fromYouTube = !unknown && isFromYouTube(row);
    // A floor is not a full-width block of its colour: each song is a brick of the tower
    // ([_FloorBrick]), and only the floor's name stands on its colour.
    final brick = tint != null;
    const muted = AppColors.textMuted;
    final heading = earlier != null
        ? TextSpan(
            text: '$earlier:',
            style: theme.labelMedium?.copyWith(color: muted),
          )
        : brick
            ? WidgetSpan(alignment: PlaceholderAlignment.middle, child: _FloorPill(label: row.label, color: tint))
            : TextSpan(
                text: row.label,
                style: theme.labelLarge?.copyWith(color: AppColors.indigo),
              );
    final song = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showLabel || earlier != null || note != null || fromYouTube)
          Padding(
            padding: EdgeInsets.fromLTRB(AppSpace.md, earlier != null ? 0 : AppSpace.sm, AppSpace.md, 0),
            child: Text.rich(
              TextSpan(
                children: [
                  if (showLabel || earlier != null) heading,
                  if (fromYouTube) const WidgetSpan(alignment: PlaceholderAlignment.middle, child: YouTubeBadge()),
                  if (note != null)
                    TextSpan(
                      text: '  ·  $note',
                      style: theme.labelSmall?.copyWith(color: muted),
                    ),
                ],
              ),
            ),
          ),
        if (hit != null && row.match != TowerMatch.dead)
          Row(
            children: [
              Expanded(
                child: ResultTile(
                  hit: hit,
                  onDevice: local.contains(hit.trackId),
                  online: online.contains(hit.trackId),
                  // hold a song to pick it; while picking, a tap picks or lets go
                  selected: _pick.active ? _pick.has(hit) : null,
                  onTap: _pick.active ? () => _pick.toggle(hit) : (playFrom == null ? null : () => playFrom(hit)),
                  onLongPress: () => _pick.toggle(hit),
                ),
              ),
              IconButton(
                tooltip: l10n.changeSong,
                icon: const Icon(Icons.swap_horiz),
                onPressed: () => changeSong(row),
              ),
            ],
          )
        else if (unknown)
          ListTile(
            title: Text(
              l10n.unknownSong,
              style: theme.bodyLarge?.copyWith(color: muted, fontStyle: FontStyle.italic),
            ),
            subtitle: Text(l10n.wikiUnknownSong),
            trailing: IconButton(tooltip: l10n.searchMyself, icon: const Icon(Icons.manage_search), onPressed: () => changeSong(row)),
          )
        else
          ListTile(
            title: Text(row.text.isEmpty ? '—' : row.text, maxLines: 3, overflow: TextOverflow.ellipsis),
            trailing: searching
                ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(tooltip: l10n.searchMyself, icon: const Icon(Icons.manage_search), onPressed: () => changeSong(row)),
                      OutlinedButton(onPressed: () => findOne(row), child: Text(l10n.findSong)),
                    ],
                  ),
          ),
      ],
    );
    if (brick) return _FloorBrick(color: tint, earlier: earlier != null, first: showLabel && earlier == null, child: song);
    // Earlier songs sit a little in from their floor.
    return earlier == null ? song : Padding(padding: const EdgeInsets.only(left: AppSpace.lg), child: song);
  }
}

/// How the music of each floor changed over the life of the wiki page.
class TowerHistoryScreen extends StatefulWidget {
  const TowerHistoryScreen({super.key, required this.towerId, required this.title});

  final String towerId;
  final String title;

  static Route<void> route(String towerId, String title) => MaterialPageRoute(
    builder: (_) => PageFrame(
      child: TowerHistoryScreen(towerId: towerId, title: title),
    ),
  );

  @override
  State<TowerHistoryScreen> createState() => _TowerHistoryScreenState();
}

class _TowerHistoryScreenState extends State<TowerHistoryScreen> {
  TowerHistory? _history;
  String? _error;
  Timer? _poll;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_history == null && _error == null && _poll == null) _start();
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _start() async {
    final api = Services.of(context).connection.api;
    if (api == null) {
      setState(() => _error = _offline);
      return;
    }
    try {
      _show(await api.startTowerHistory(widget.towerId));
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    }
  }

  void _show(TowerHistory history) {
    if (!mounted) return;
    setState(() => _history = history);
    _poll?.cancel();
    if (history.status == 'running') {
      _poll = Timer(const Duration(seconds: 2), () async {
        final api = Services.of(context).connection.api;
        if (api == null) return;
        try {
          _show(await api.towerHistory(widget.towerId));
        } catch (e) {
          if (mounted) setState(() => _error = friendlyError(e));
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final history = _history;
    Widget body;
    if (_error != null || history?.status == 'failed') {
      body = ErrorState(
        text: _error ?? history?.message ?? l10n.historyLoadFailed,
        action: FilledButton(
          onPressed: () {
            setState(() {
              _error = null;
              _history = null;
            });
            _start();
          },
          child: Text(l10n.towerTryAgain),
        ),
      );
    } else if (history == null || history.status != 'ready') {
      final done = history?.done ?? 0;
      body = EmptyState(
        icon: Icons.history,
        text: l10n.readingHistory,
        detail: done > 0 ? l10n.versionsRead(done) : l10n.historySlow,
        action: const CircularProgressIndicator(),
      );
    } else if (history.floors.isEmpty) {
      body = EmptyState(icon: Icons.music_off, text: l10n.noHistoryMusic);
    } else {
      body = _timeline(history);
    }
    return Scaffold(
      appBar: AppTopBar(title: Text(l10n.musicHistoryTitle(widget.title))),
      body: body,
    );
  }

  Widget _timeline(TowerHistory history) {
    final theme = Theme.of(context).textTheme;
    final muted = theme.bodySmall?.copyWith(color: AppColors.textMuted);
    return ListView(
      padding: EdgeInsets.only(bottom: AppSpace.endOf(context)),
      children: [
        for (final floor in history.floors) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.md, AppSpace.md, 0),
            child: Text(floor.label, style: theme.labelLarge?.copyWith(color: AppColors.indigo)),
          ),
          for (final span in floor.spans)
            ListTile(
              dense: true,
              title: Text(span.hit?.title ?? span.text, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                '${monthYear(span.from)} → ${span.to == null ? 'now' : monthYear(span.to!)}'
                '${span.hit?.artist == null ? '' : ' · ${span.hit!.artist}'}',
                style: muted,
              ),
              trailing: span.hit == null
                  ? null
                  : IconButton(
                      tooltip: l10n.towerListenOnline,
                      icon: const Icon(Icons.play_arrow_rounded),
                      onPressed: () => playHitOnline(context, span.hit!),
                    ),
            ),
        ],
      ],
    );
  }
}

/// A clear mark on a song that was found on YouTube, not taken from the wiki.
class YouTubeBadge extends StatelessWidget {
  const YouTubeBadge({super.key});

  @override
  Widget build(BuildContext context) => Tooltip(
    message: l10n.notFromWiki,
    child: Container(
      margin: const EdgeInsets.only(left: 6),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: const Color(0xFFFFB020).withValues(alpha: .18),
        border: Border.all(color: const Color(0xFFFFB020)),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        l10n.notFromWikiShort,
        style: TextStyle(color: Color(0xFFFFC24D), fontSize: 11, fontWeight: FontWeight.w600),
      ),
    ),
  );
}

/// A floor's name on its own colour, in the ink that reads on it.
class _FloorPill extends StatelessWidget {
  const _FloorPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(right: AppSpace.xs),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(999),
          boxShadow: [BoxShadow(color: color.withValues(alpha: .35), blurRadius: 10)],
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(color: inkOn(color), fontWeight: FontWeight.w700),
        ),
      );
}

/// Each song of a floor is a brick of the tower: a rounded tile washed with the
/// floor's colour, its edge on the left in the colour itself. Bricks stack with a little
/// gap, so the floors read as the tower they build, bottom to top in their own colours;
/// earlier songs of a floor sit further in and fainter, under the floor they belonged to.
class _FloorBrick extends StatelessWidget {
  const _FloorBrick({required this.color, required this.earlier, required this.first, required this.child});

  final Color color;
  final bool earlier;

  /// The floor's first song: a little more room above it, where a new floor starts.
  final bool first;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(14));
    return Padding(
      padding: EdgeInsets.fromLTRB(earlier ? AppSpace.xl : AppSpace.sm, first ? AppSpace.xs : 3, AppSpace.sm, 0),
      child: ClipRRect(
        borderRadius: radius,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [color.withValues(alpha: earlier ? .10 : .22), color.withValues(alpha: earlier ? .03 : .07)],
            ),
          ),
          child: Stack(
            children: [
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: earlier ? 3 : 5,
                child: ColoredBox(color: earlier ? color.withValues(alpha: .55) : color),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 5, bottom: AppSpace.xxs),
                child: child,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
