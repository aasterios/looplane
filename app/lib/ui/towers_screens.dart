import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../net/server_api.dart';
import '../net/towers_api.dart';
import '../services.dart';
import 'list_parts.dart';
import '../logic/realms.dart';
import 'realm_screen.dart';
import 'realm_select.dart';
import 'smooth_scroll.dart';
import 'theme.dart';
import 'tower_screen.dart';
import 'tower_zoom.dart';
import 'tower_widgets.dart';
import '../l10n/l10n.dart';
import 'top_bar.dart';

ServerApi? _api(BuildContext context) => Services.of(context).connection.api;

final _offline = l10n.towerMusicOffline;

/// All towers of one game, grouped by ring / zone / area / event.
class TowerGameScreen extends StatefulWidget {
  const TowerGameScreen({super.key, required this.game});

  final TowerGame game;

  static Route<void> route(TowerGame game) => MaterialPageRoute(
    // Realm strips (EToH, TEA) use the whole width, like the zoomed tower; other games keep the centred column.
    builder: (_) => usesRealms(game.id)
        ? SmoothScroll(child: TowerGameScreen(game: game))
        : PageFrame(child: TowerGameScreen(game: game)),
  );

  @override
  State<TowerGameScreen> createState() => _TowerGameScreenState();
}

class _TowerGameScreenState extends State<TowerGameScreen> {
  Future<List<TowerGroup>>? _groups;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _groups ??= _load();
  }

  Future<List<TowerGroup>> _load() {
    final api = _api(context);
    if (api == null) return Future.error(_offline);
    return api.towerGroups(widget.game.id);
  }

  Future<void> _refresh() async {
    final api = _api(context);
    final messenger = ScaffoldMessenger.of(context);
    if (api == null) {
      messenger.showSnackBar(SnackBar(content: Text(_offline)));
      return;
    }
    try {
      final status = await api.refreshTowers(widget.game.id);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            status == 'fresh' ? l10n.towersFresh : l10n.refreshingWiki,
          ),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  int _world = 1;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppTopBar(
        title: Text(widget.game.name),
        actions: [IconButton(tooltip: l10n.refreshFromWiki, icon: const Icon(Icons.refresh), onPressed: _refresh)],
      ),
      body: FutureBuilder<List<TowerGroup>>(
        future: _groups,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return ErrorState(
              text: snapshot.error is String ? snapshot.error as String : friendlyError(snapshot.error!),
              action: FilledButton(
                onPressed: () => setState(() => _groups = _load()),
                child: Text(l10n.towerTryAgain),
              ),
            );
          }
          final all = snapshot.data;
          if (all == null) return const SkeletonList(cover: false);
          if (all.isEmpty) {
            return EmptyState(
              icon: Icons.domain_disabled,
              text: l10n.noTowers,
              detail:
                  widget.game.lastError ?? l10n.serverCopiesWiki,
            );
          }
          final groups = all;
          _byName = {for (final g in groups) g.name: g};
          final realms = realmsFor(widget.game.id);
          // EToH keeps World 1 / World 2 floating over its strips; TEA has one world.
          final toggle = realms.worlds > 1;
          final list = ListView(
            // On EToH the strips start under the floating World toggle.
            padding: EdgeInsets.only(top: toggle ? 60 : 0, bottom: AppSpace.endOf(context)),
            children: [
              if (!realms.isEmpty)
                RealmSelectView(
                  realms: realms,
                  groups: groups,
                  world: _world,
                  onOpenRealm: _openRealm,
                  otherGroup: (group) => _groupTile(group, open: false),
                )
              else
                for (final group in groups) _groupTile(group, open: groups.length == 1),
            ],
          );
          if (!toggle) return list;
          // World 1 / World 2 floats at the top, in the middle; the strips scroll on under it, seen around it.
          return Stack(
            children: [
              Positioned.fill(child: list),
              Positioned(
                left: 0,
                right: 0,
                top: AppSpace.sm,
                child: Center(
                  child: WorldToggle(world: _world, floating: true, onChanged: (w) => setState(() => _world = w)),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Opens a realm from its strip in the view the user had last time.
  /// The groups of the last load, so a realm page can step to its neighbours.
  Map<String, TowerGroup> _byName = const {};

  Future<void> _openRealm(Realm realm, TowerGroup group, Rect from) async {
    final db = Services.of(context).db;
    final navigator = Navigator.of(context);
    var view = realmViewFrom(await db.getSetting(realmViewSetting));
    final game = widget.game.name;

    Widget page(Realm realm, TowerGroup group) {
      final links = realmsFor(realm.game).links(realm, _byName.keys.toSet());
      return SmoothScroll(
        child: Builder(
          builder: (context) => RealmScreen(
            key: ValueKey(realm.group),
            realm: realm,
            group: group,
            initialView: view,
            previous: links.previous,
            next: links.next,
            subrealms: links.subrealms,
            parent: links.parent,
            onGo: (to) {
              final target = _byName[to.group];
              if (target == null) return;
              final side = to.group == links.next?.group ? 1 : (to.group == links.previous?.group ? -1 : 0);
              Navigator.of(context)
                  .pushReplacement(RealmScreen.swapRoute(side: side, builder: (_) => page(to, target)));
            },
            onViewChanged: (v) {
              view = v;
              unawaited(db.putSetting(realmViewSetting, v.name));
            },
            onOpenFromMap: (tower, miniature) => Navigator.of(context).push(
              TowerZoomScreen.route(towerId: tower.id, gameName: game, realm: realm, summary: tower, from: miniature),
            ),
            onOpenFromList: (tower) =>
                Navigator.of(context).push(TowerScreen.route(tower.id, game, fullWidth: true)),
            onOpenMusic: group.musicId == null
                ? null
                : () => Navigator.of(context).push(TowerScreen.route(group.musicId!, game, fullWidth: true)),
          ),
        ),
      );
    }

    await navigator.push(RealmScreen.route(from: from, builder: (_) => page(realm, group)));
  }

  /// A group as a list that opens: [open] when it is the only one.
  Widget _groupTile(TowerGroup group, {required bool open}) => Builder(
    builder: (context) => ExpansionTile(
      onExpansionChanged: (opened) => revealOnOpen(context, opened),
      key: PageStorageKey('${widget.game.id}/${group.name}'),
      initiallyExpanded: open,
      title: Text(group.name, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(
        '${group.towers.length} ${group.towers.length == 1 ? 'tower' : 'towers'}',
        style: const TextStyle(color: AppColors.textMuted),
      ),
      children: [
        for (final tower in group.towers)
          TowerTile(
            tower: tower,
            onTap: () => Navigator.of(context).push(TowerScreen.route(tower.id, widget.game.name)),
          ),
      ],
    ),
  );
}

/// Search tower names and the songs on their floors.
class TowerSearchScreen extends StatefulWidget {
  const TowerSearchScreen({super.key});

  static Route<void> route() => MaterialPageRoute(builder: (_) => PageFrame(child: const TowerSearchScreen()));

  @override
  State<TowerSearchScreen> createState() => _TowerSearchScreenState();
}

class _TowerSearchScreenState extends State<TowerSearchScreen> {
  Timer? _debounce;
  Future<TowerSearchResult>? _result;
  Map<String, String> _gameNames = const {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_gameNames.isEmpty) {
      _api(context)
          ?.towerGames()
          .then((games) {
            if (mounted) setState(() => _gameNames = {for (final g in games) g.id: g.name});
          })
          .catchError((_) {});
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _changed(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      final query = text.trim();
      final api = _api(context);
      setState(() {
        if (query.isEmpty) {
          _result = null;
        } else {
          _result = api == null ? Future.error(_offline) : api.searchTowers(query);
        }
      });
    });
  }

  void _open(TowerSummary tower) =>
      Navigator.of(context).push(TowerScreen.route(tower.id, _gameNames[tower.game] ?? tower.game.toUpperCase()));

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.textMuted);
    return Scaffold(
      appBar: AppTopBar(
        title: TextField(
          autofocus: true,
          decoration: InputDecoration(hintText: l10n.towerOrSong, border: InputBorder.none),
          onChanged: _changed,
        ),
      ),
      body: _result == null
          ? EmptyState(icon: Icons.manage_search, text: l10n.towerSearchPrompt)
          : FutureBuilder<TowerSearchResult>(
              future: _result,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return ErrorState(
                    text: snapshot.error is String ? snapshot.error as String : friendlyError(snapshot.error!),
                  );
                }
                final found = snapshot.data;
                if (found == null) return const SkeletonList(cover: false);
                if (found.towers.isEmpty && found.music.isEmpty) {
                  return EmptyState(icon: Icons.search_off, text: l10n.nothingInTowers);
                }
                final header = Theme.of(context).textTheme.titleSmall?.copyWith(color: AppColors.textMuted);
                return ListView(
                  padding: EdgeInsets.only(bottom: AppSpace.endOf(context)),
                  children: [
                    if (found.towers.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.md, AppSpace.md, 0),
                        child: Text(l10n.towersHeader, style: header),
                      ),
                    for (final tower in found.towers) TowerTile(tower: tower, onTap: () => _open(tower)),
                    if (found.music.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.md, AppSpace.md, 0),
                        child: Text(l10n.musicInTowers, style: header),
                      ),
                    for (final entry in found.music)
                      ListTile(
                        onTap: () => _open(entry.tower),
                        title: TowerName(entry.tower, maxLines: 1),
                        subtitle: Text(
                          [
                            for (final row in entry.rows)
                              '${row.label}${row.section == 'current' ? '' : ' ${l10n.earlierMark}'}: ${row.hit?.title ?? row.text}',
                          ].join('\n'),
                          style: muted,
                        ),
                        trailing: Text(_gameNames[entry.tower.game] ?? entry.tower.game.toUpperCase(), style: muted),
                      ),
                  ],
                );
              },
            ),
    );
  }
}
