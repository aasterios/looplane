import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/realms.dart';
import '../logic/tower_layout.dart';
import '../net/towers_api.dart';
import 'realm_art.dart';
import 'appearance.dart';
import 'realm_chrome.dart';
import 'wiki_button.dart';
import 'theme.dart';
import '../l10n/l10n.dart';

/// One realm of EToH opened from its strip: every tower (citadels too) on the realm's picture, or the
/// same towers as a list.

enum RealmView { map, list }

/// Settings key of the last view, 'map' or 'list'.
const realmViewSetting = 'realm_view';

RealmView realmViewFrom(String? value) => value == 'list' ? RealmView.list : RealmView.map;

class RealmScreen extends StatefulWidget {
  const RealmScreen({
    super.key,
    required this.realm,
    required this.group,
    required this.initialView,
    required this.onViewChanged,
    required this.onOpenFromMap,
    required this.onOpenFromList,
    this.previous,
    this.next,
    this.subrealms = const [],
    this.parent,
    this.onGo,
    this.onOpenMusic,
  });

  /// Opens the realm's own music (lobby, winroom, special rooms); null when the wiki lists none.
  final VoidCallback? onOpenMusic;

  /// The ring or zone before and after this one, its subrealms, and for a subrealm its ring; [onGo]
  /// opens one of them in place of this page.
  final Realm? previous, next, parent;
  final List<Realm> subrealms;
  final ValueChanged<Realm>? onGo;

  final Realm realm;
  final TowerGroup group;
  final RealmView initialView;
  final ValueChanged<RealmView> onViewChanged;

  /// [miniature] is where the tapped tower stands in the tab's navigator, for the zoom into it.
  final void Function(TowerSummary tower, Rect miniature) onOpenFromMap;
  final ValueChanged<TowerSummary> onOpenFromList;

  /// Another realm opened from this one's buttons. The next realm ([side] 1) comes in from the right
  /// and the previous one ([side] -1) from the left, a quarter of the width, as it fades in; a
  /// subrealm or its ring ([side] 0) only fades.
  static Route<void> swapRoute({required WidgetBuilder builder, int side = 0}) => PageRouteBuilder<void>(
    transitionDuration: const Duration(milliseconds: 250),
    reverseTransitionDuration: const Duration(milliseconds: 150),
    // its own copy of the app's background, as every other page has (see BackdropPageTransitionsBuilder):
    // without it the list was see-through, and the page under it showed while it opened
    pageBuilder: (context, _, _) => AppBackdrop(child: builder(context)),
    transitionsBuilder: (context, animation, _, child) {
      if (MediaQuery.disableAnimationsOf(context)) return child;
      final t = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
      return FadeTransition(
        opacity: t,
        child: side == 0
            ? child
            : SlideTransition(
                key: const ValueKey('realm-swap-slide'),
                position: Tween(begin: Offset(side * .25, 0), end: Offset.zero).animate(t),
                child: child,
              ),
      );
    },
  );

  /// The realm grows out of its strip at [from] (in the navigator) to the whole screen, and back.
  static Route<void> route({required Rect from, required WidgetBuilder builder}) => PageRouteBuilder<void>(
    transitionDuration: const Duration(milliseconds: 450),
    reverseTransitionDuration: const Duration(milliseconds: 200),
    // its own copy of the app's background, as every other page has (see BackdropPageTransitionsBuilder):
    // without it the list was see-through, and the page under it showed while it opened
    pageBuilder: (context, _, _) => AppBackdrop(child: builder(context)),
    transitionsBuilder: (context, animation, _, child) => LayoutBuilder(
      builder: (context, box) {
        final full = Offset.zero & box.biggest;
        final t = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
        return AnimatedBuilder(
          animation: t,
          child: child,
          builder: (context, child) => ClipRRect(
            clipper: _RectClipper(
              RRect.fromRectAndRadius(
                Rect.lerp(from.isEmpty ? full : from, full, t.value)!,
                Radius.circular(16 * (1 - t.value)),
              ),
            ),
            child: child,
          ),
        );
      },
    ),
  );

  @override
  State<RealmScreen> createState() => _RealmScreenState();
}

class _RectClipper extends CustomClipper<RRect> {
  _RectClipper(this.rect);

  final RRect rect;

  @override
  RRect getClip(Size size) => rect;

  @override
  bool shouldReclip(_RectClipper old) => old.rect != rect;
}

class _RealmScreenState extends State<RealmScreen> {
  late RealmView _view = widget.initialView;

  void _choose(RealmView view) {
    setState(() => _view = view);
    widget.onViewChanged(view);
  }

  /// "Ring 1 · 13 towers", or for a subrealm only the count: the same words on the bar and the banner.
  String get _subtitle {
    final count = widget.group.towers.length;
    return '${widget.realm.isSub ? '' : '${widget.realm.tag} · '}${l10n.towerCount(count)}';
  }

  @override
  Widget build(BuildContext context) {
    final realm = widget.realm;
    final go = widget.onGo;
    return CallbackShortcuts(
      bindings: {
        if (go != null && widget.previous != null)
          const SingleActivator(LogicalKeyboardKey.arrowLeft): () => go(widget.previous!),
        if (go != null && widget.next != null)
          const SingleActivator(LogicalKeyboardKey.arrowRight): () => go(widget.next!),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          // The list stands on the app's own background (plain or the chosen gradient), as
          // every other list does; the map covers it with the realm's picture.
          backgroundColor: appAppearance.value.background == null ? AppColors.background : Colors.transparent,
          body: Stack(
            children: [
              // Mapa / Lista: the new view rises 12 px into place as the old one fades away
              Positioned.fill(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 240),
                  reverseDuration: const Duration(milliseconds: 160),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween(begin: const Offset(0, .015), end: Offset.zero).animate(animation),
                      child: child,
                    ),
                  ),
                  child: _view == RealmView.map
                      ? KeyedSubtree(
                          key: const ValueKey('realm-map'),
                          // The realm's picture goes on under the player bar (see-through, it shows
                          // there); the towers and their names stand above it.
                          child: Stack(
                            children: [
                              Positioned.fill(child: RealmBackdrop(realm: widget.realm)),
                              // as dark under the bar as the map's darkening is at its foot
                              Positioned(
                                left: 0,
                                right: 0,
                                bottom: 0,
                                height: MediaQuery.paddingOf(context).bottom,
                                child: const ColoredBox(color: Color(0xCC000000)),
                              ),
                              Padding(padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom), child: _map()),
                            ],
                          ),
                        )
                      : KeyedSubtree(key: const ValueKey('realm-list'), child: _list()),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                child: OverlayBar(
                  onBack: () => Navigator.of(context).maybePop(),
                  leading: RealmEmblem(realm: realm, size: 30),
                  title: realm.title,
                  subtitle: _subtitle,
                  actions: [
                    if (go != null) ...[
                      if (widget.parent case final parent?)
                        _RealmJump(realm: parent, onTap: () => go(parent), up: true),
                      for (final sub in widget.subrealms) _RealmJump(realm: sub, onTap: () => go(sub)),
                      _Step(realm: widget.previous, back: true, onGo: go),
                      _Step(realm: widget.next, back: false, onGo: go),
                    ],
                    if (widget.onOpenMusic case final open?) RealmMusicButton(onTap: open),
                    WikiButton(game: widget.realm.game, title: widget.realm.wikiPage),
                    PillToggle<RealmView>(
                      choices: [
                        (RealmView.map, l10n.mapView, Icons.map_outlined),
                        (RealmView.list, l10n.listView, Icons.format_list_bulleted),
                      ],
                      value: _view,
                      onChanged: _choose,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // -- map ---------------------------------------------------------------------------

  Widget _map() => realmsFor(widget.realm.game).terraces ? _terraceMap() : _lineMap();

  /// The map's darkening at the top (for the bar) and the bottom (for the names), over its picture
  /// (which lies under the whole page, player bar included).
  List<Widget> _mapBackdrop() => [
    const Positioned.fill(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x88000000), Color(0x00000000), Color(0x00000000), Color(0xCC000000)],
            stops: [0, .25, .45, 1],
          ),
        ),
      ),
    ),
  ];

  /// TEA: rows of towers on ground lines, easiest at the front. The further lines are added first,
  /// so a nearer tower is on top and wins the tap. Citadels and obelisks do not set the tile; when
  /// too tall they fade out above the room the towers have, under the bar.
  Widget _terraceMap() => LayoutBuilder(
    builder: (context, box) {
      final realms = realmsFor(widget.realm.game);
      final w = box.maxWidth, h = box.maxHeight;
      final front = h - 70;
      final room = math.max(40.0, h - 190);
      final top = front - room;
      final layout = terraces(widget.group.towers,
          width: w - 40, height: room, maxTile: mapMaxTile, sizes: realms.onStrip, aside: isCitadel);
      final tile = layout.tile;
      // Towers taller than the room fade out between the bar and the top of the room.
      final fadeFrom = math.max(0.0, top - 60) / h, fadeTo = top / h;
      return Stack(
        children: [
          ..._mapBackdrop(),
          Positioned.fill(
            child: ShaderMask(
              key: const ValueKey('map-fade'),
              blendMode: BlendMode.dstIn,
              shaderCallback: (bounds) => LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: const [Color(0x00000000), Color(0xFF000000)],
                stops: [fadeFrom, fadeTo],
              ).createShader(bounds),
              child: Stack(
                children: [
                  for (final (i, line) in layout.lines.indexed.toList().reversed) ...[
                    Positioned(
                      key: ValueKey('terrace-$i'),
                      left: 0,
                      right: 0,
                      top: top + line.ground,
                      height: 1.5,
                      child: const ColoredBox(color: Color(0x59FFFFFF)),
                    ),
                    // every tower keeps its name; where they stand close, every other one a line lower
                    for (final (j, tower) in line.towers.indexed)
                      _terraceTower(tower, tile, x: 20 + line.xs[j], ground: top + line.ground,
                          label: true,
                          drop: (w - 40) / line.towers.length < mapLabelRoom && j.isOdd ? 13 : 0,
                          rise: riseDelay(i, layout.lines.length)),
                  ],
                  // citadels whole at the front left, in front of every row, each with room for its name
                  for (final a in layout.aside)
                    _terraceTower(a.tower, a.tile, x: 20 + a.x, ground: front, label: true, rise: Duration.zero),
                ],
              ),
            ),
          ),
        ],
      );
    },
  );

  Widget _terraceTower(TowerSummary tower, double tile,
      {required double x, required double ground, required bool label, double drop = 0, required Duration rise}) {
    final high = TowerMiniaturePainter.heightOf(tower, tile);
    final side = tile * (isMiniTower(tower) ? .75 : 1);
    final slot = math.max(side * 1.4, 16.0);
    return Positioned(
      key: ValueKey('map-${tower.id}'),
      left: x - slot / 2,
      width: slot,
      top: ground - high,
      height: high + (label ? 18 + drop : 4),
      child: Builder(
        builder: (context) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            final box = context.findRenderObject() as RenderBox;
            widget.onOpenFromMap(
                tower, rectInNavigator(context, box, Rect.fromLTWH(slot / 2 - side / 2, 0, side, high)));
          },
          child: _NameAbove(
            name: tower.title,
            top: -4,
            child: _Rise(
              key: ValueKey('rise-${tower.id}'),
              delay: rise,
              child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: _Lift(
                    child: CustomPaint(
                      painter: TowerMiniaturePainter(
                        tower: tower,
                        tile: tile,
                        base: Offset(slot / 2, high),
                        glow: Size(tile * 2.4, tile * .7),
                        glowOpacity: .75,
                        intenseOpacity: .95,
                        glowBlur: 4,
                      ),
                    ),
                  ),
                ),
                if (label)
                  Positioned(
                    left: -40,
                    right: -40,
                    top: high + 3 + drop,
                    child: Text(
                      tower.acronym ?? '?',
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.visible,
                      softWrap: false,
                      style: const TextStyle(
                        fontSize: mapLabelSize,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        shadows: [Shadow(color: Color(0xCC000000), blurRadius: 2)],
                      ),
                    ),
                  ),
              ],
            ),
            ),
          ),
        ),
      ),
    );
  }

  /// EToH: every tower on one ground line.
  Widget _lineMap() => LayoutBuilder(
    builder: (context, box) {
      final towers = widget.group.towers;
      final w = box.maxWidth, h = box.maxHeight;
      final ground = h - 70;
      final room = math.max(40.0, h - 190);
      final tallest = towers.map((t) => towerFloorColours(t).length).fold(10, math.max);
      final tile = mapTile(width: w - 40, height: room, towers: math.max(1, towers.length), tallest: tallest);
      final gap = (w - 40) / math.max(1, towers.length);
      // every tower keeps its name; where they stand close, every other one a line lower
      final crowded = gap < mapLabelRoom;
      return Stack(
        children: [
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x88000000), Color(0x00000000), Color(0x00000000), Color(0xCC000000)],
                  stops: [0, .25, .45, 1],
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: ground,
            height: 2,
            child: const ColoredBox(color: Color(0x73FFFFFF)),
          ),
          for (final (i, tower) in towers.indexed)
            Positioned(
              left: 20 + gap * i,
              width: gap,
              top: ground - room,
              height: room + 60,
              child: Builder(
                builder: (context) => GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    final box = context.findRenderObject() as RenderBox;
                    final high = TowerMiniaturePainter.heightOf(tower, tile);
                    final side = tile * (isMiniTower(tower) ? .75 : 1);
                    widget.onOpenFromMap(
                      tower,
                      rectInNavigator(context, box, Rect.fromLTWH(gap / 2 - side / 2, room - high, side, high)),
                    );
                  },
                  child: _NameAbove(
                    name: tower.title,
                    // just above the tower's top, whatever its height
                    top: room - TowerMiniaturePainter.heightOf(tower, tile) - 12,
                    child: _Rise(
                      key: ValueKey('rise-${tower.id}'),
                      delay: riseDelay(i, towers.length),
                      child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned.fill(
                          child: _Lift(
                            child: CustomPaint(
                              painter: TowerMiniaturePainter(
                                tower: tower,
                                tile: tile,
                                base: Offset(gap / 2, room),
                                glow: Size(tile * 2.8, tile * .8),
                                glowOpacity: .75,
                                intenseOpacity: .95,
                                glowBlur: 4,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: -8,
                          right: -8,
                          top: room + 6 + (crowded && i.isOdd ? 13 : 0),
                          child: Text(
                            tower.acronym ?? '?',
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.visible,
                            softWrap: false,
                            style: const TextStyle(
                              fontSize: mapLabelSize,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                              shadows: [
                                Shadow(color: Color(0xAA000000), blurRadius: 1, offset: Offset(1, 1)),
                                Shadow(color: Color(0xAA000000), blurRadius: 1, offset: Offset(-1, -1)),
                                Shadow(color: Color(0xAA000000), blurRadius: 1, offset: Offset(1, -1)),
                                Shadow(color: Color(0xAA000000), blurRadius: 1, offset: Offset(-1, 1)),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );

  // -- list --------------------------------------------------------------------------

  Widget _list() {
    final towers = widget.group.towers;
    return ListView(
      padding: EdgeInsets.only(bottom: AppSpace.endOf(context)),
      children: [
        SizedBox(
          height: 170,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // The ring's picture on top, fading out into the page's background below it.
              ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (rect) => const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.white, Colors.white, Colors.transparent],
                  stops: [0, .45, 1],
                ).createShader(rect),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    RealmBackdrop(realm: widget.realm),
                    // darker at the top, under the floating bar, so its buttons read
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0x99000000), Color(0x33000000)],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(left: 16, bottom: 14, child: RealmEmblem(realm: widget.realm, size: 54)),
              Positioned(
                left: 80,
                right: 16,
                bottom: 18,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.realm.title,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        shadows: textShadow,
                      ),
                    ),
                    Text(
                      _subtitle,
                      style: const TextStyle(fontSize: 13, color: Colors.white, shadows: textShadow),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        for (final tower in towers) _row(tower),
      ],
    );
  }

  Widget _row(TowerSummary tower) {
    final floors = towerFloorColours(tower);
    final facts = [
      if (tower.acronym != null) tower.acronym!,
      tower.towerType ?? l10n.towerWord,
      l10n.floorsUnknown('${tower.floors ?? '?'}'),
    ].join(' · ');
    return InkWell(
      onTap: () => widget.onOpenFromList(tower),
      hoverColor: const Color(0x08FFFFFF),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        // the same thin line between rows as the app's other lists
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.edgeLine)),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 34,
              height: 44,
              child: CustomPaint(
                painter: TowerMiniaturePainter(
                  tower: tower,
                  tile: math.min(4.0, 40 / math.max(1, floors.length)),
                  base: const Offset(17, 42),
                  glow: const Size(24, 6),
                  glowOpacity: .8,
                  intenseOpacity: .8,
                  glowBlur: 2,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // the difficulty right after the name, where the eye already is
                  Row(
                    spacing: 8,
                    children: [
                      Flexible(
                        child: Text(
                          tower.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.white),
                        ),
                      ),
                      DifficultyChip(tower: tower, withValue: true),
                    ],
                  ),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: facts),
                        if (tower.featured)
                          TextSpan(
                            text: l10n.ringSelect,
                            style: TextStyle(color: Color(0xFFFFE08A), fontSize: 11),
                          ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: realmMuted),
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: SizedBox(
                      height: 4,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [for (final f in floors) Expanded(child: ColoredBox(color: f.first))],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Lifts a map tower 4 px while the mouse is over it.
class _Lift extends StatefulWidget {
  const _Lift({required this.child});

  final Widget child;

  @override
  State<_Lift> createState() => _LiftState();
}

class _LiftState extends State<_Lift> {
  bool _over = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => setState(() => _over = true),
    onExit: (_) => setState(() => _over = false),
    child: TweenAnimationBuilder<double>(
      tween: Tween(end: _over ? -4 : 0),
      duration: const Duration(milliseconds: 90),
      curve: Curves.easeOut,
      builder: (context, dy, child) => Transform.translate(offset: Offset(0, dy), child: child),
      child: widget.child,
    ),
  );
}

/// The round arrow to the ring or zone before or after; greyed out at the end of a world.
class _Step extends StatelessWidget {
  const _Step({required this.realm, required this.back, required this.onGo});

  final Realm? realm;
  final bool back;
  final ValueChanged<Realm> onGo;

  @override
  Widget build(BuildContext context) {
    final target = realm;
    return Tooltip(
      message: target == null
          ? (back ? l10n.noRealmBefore : l10n.noRealmAfter)
          : back
                ? l10n.backToRealm(target.group, target.title)
                : l10n.onToRealm(target.group, target.title),
      child: SizedBox.square(
        dimension: 40,
        child: Material(
          color: target == null ? const Color(0x0DFFFFFF) : const Color(0x1CFFFFFF),
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: target == null ? null : () => onGo(target),
            child: Icon(
              back ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
              size: 26,
              color: target == null ? const Color(0x40FFFFFF) : Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}

/// A pill with a realm's emblem and name: a ring's subrealm, or (with [up]) a subrealm's ring.
class _RealmJump extends StatelessWidget {
  const _RealmJump({required this.realm, required this.onTap, this.up = false});

  final Realm realm;
  final VoidCallback onTap;
  final bool up;

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 700;
    return Tooltip(
      message: up ? l10n.backToRealm(realm.group, realm.title) : l10n.subrealm(realm.title),
      child: Material(
        color: up ? const Color(0x1AFFFFFF) : const Color(0x33FFE08A),
        borderRadius: BorderRadius.circular(realmRadius),
        child: InkWell(
          borderRadius: BorderRadius.circular(realmRadius),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: minTarget, minWidth: minTarget),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [
                if (up) const Icon(Icons.arrow_upward_rounded, size: 16, color: Colors.white),
                RealmEmblem(realm: realm, size: 20),
                if (!narrow)
                  Text(
                    up ? realm.group : realm.title,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: up ? Colors.white : const Color(0xFFFFE08A),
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

/// The tower's full name, shown right above it while the mouse is over it (or for a
/// moment after a long press).
class _NameAbove extends StatefulWidget {
  const _NameAbove({required this.name, required this.top, required this.child});

  final String name;

  /// Where the name's bottom edge sits, from the top of [child].
  final double top;
  final Widget child;

  @override
  State<_NameAbove> createState() => _NameAboveState();
}

class _NameAboveState extends State<_NameAbove> {
  bool _shown = false;
  Timer? _hide;

  void _show(bool on) {
    _hide?.cancel();
    if (_shown != on) setState(() => _shown = on);
  }

  @override
  void dispose() {
    _hide?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => _show(true),
    onExit: (_) => _show(false),
    child: GestureDetector(
      onLongPress: () {
        _show(true);
        _hide = Timer(const Duration(seconds: 2), () => _show(false));
      },
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(child: widget.child),
          if (_shown)
            Positioned(
              left: -120,
              right: -120,
              bottom: null,
              top: widget.top - 30,
              height: 30,
              child: IgnorePointer(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  // the name rises 4 px into place as it fades in, quick as a tooltip
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 120),
                    curve: Curves.easeOut,
                    builder: (context, v, child) =>
                        Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 4 * (1 - v)), child: child)),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(color: const Color(0xE61B1B2B), borderRadius: BorderRadius.circular(8)),
                      child: Text(widget.name, maxLines: 1, style: const TextStyle(fontSize: 12, color: Colors.white)),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

/// How long the tower (EToH) or row (TEA) at [order] of [count] waits before it rises into place on
/// the map: 30 ms after the one before, but all of them within 160 ms, so the map is whole in 380 ms.
Duration riseDelay(int order, int count) {
  if (count < 2) return Duration.zero;
  final step = math.min(30.0, 160 / (count - 1));
  return Duration(microseconds: (order * step * 1000).round());
}

/// How long one tower takes to rise into place.
const riseTime = Duration(milliseconds: 220);

/// A map tower that rises 10 px into place as it fades in, after [delay]; at once with reduced motion.
class _Rise extends StatelessWidget {
  const _Rise({super.key, required this.delay, required this.child});

  final Duration delay;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final total = delay + riseTime;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: total,
      curve: Interval(delay.inMicroseconds / total.inMicroseconds, 1, curve: Curves.easeOutCubic),
      child: child,
      builder: (context, v, child) =>
          Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 10 * (1 - v)), child: child)),
    );
  }
}
