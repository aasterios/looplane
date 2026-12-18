import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../logic/realms.dart';
import '../logic/tower_layout.dart';
import '../net/towers_api.dart';
import 'realm_art.dart';
import 'realm_chrome.dart';
import '../l10n/l10n.dart';

/// A game's realm select (EToH's Ring Select, TEA's areas): a strip for each realm with its towers
/// standing on its picture (on TEA in rows from the easiest), World 1 / World 2 when the game has
/// two, and below the strips the groups that are not realms.
class RealmSelectView extends StatefulWidget {
  const RealmSelectView({
    super.key,
    required this.realms,
    required this.groups,
    required this.onOpenRealm,
    required this.otherGroup,
    this.world,
  });

  /// The widest the strips get, on a PC window.
  static const maxWidth = 1000.0;

  /// The world shown, when the page keeps the toggle itself (pinned with [WorldToggle]); null: the
  /// view shows its own toggle at its top.
  final int? world;

  final List<TowerGroup> groups;

  /// The game's realms: which groups get a strip, and in what order.
  final RealmSet realms;

  /// [from] is where the strip is on screen, for the zoom into the realm.
  final void Function(Realm realm, TowerGroup group, Rect from) onOpenRealm;

  /// A group that is not a realm (events, monthly towers, removed ones), as the old list shows it.
  final Widget Function(TowerGroup group) otherGroup;

  @override
  State<RealmSelectView> createState() => _RealmSelectViewState();
}

class _RealmSelectViewState extends State<RealmSelectView> {
  int _own = 1;

  int get _world => widget.world ?? _own;

  @override
  Widget build(BuildContext context) {
    final byName = {for (final g in widget.groups) g.name: g};
    final realmGroups = [for (final g in widget.groups) if (widget.realms.of(g.name) != null) g];
    final realms = widget.realms;
    // One height for every strip, so a tile is 15 px everywhere (on terraces, one smaller tile).
    final tallest = [
      for (final g in realmGroups)
        for (final t in g.towers)
          if (realms.onStrip(t)) towerFloorColours(t).length,
    ].fold(10, math.max);
    return LayoutBuilder(
      builder: (context, outer) {
        // On a wide window the strips stay in a centred column, so their towers do not drift apart.
        final box = BoxConstraints(maxWidth: math.min(outer.maxWidth, RealmSelectView.maxWidth));
        // Strips are as wide as the view less their margins (a subrealm's indent too); towers spread over
        // all but 30 px at each end. One tile for every strip, so none of them crowds its towers.
        final groups = [for (final g in realmGroups) (realms.of(g.name)!, g)];
        var tile = stripTile(
          spans: [for (final (r, _) in groups) box.maxWidth - 28 - (r.isSub ? 28 : 0) - 60],
          counts: [for (final (_, g) in groups) g.towers.where(realms.onStrip).length],
          maxTile: RealmStrip.fullTile,
        );
        final lineTile = tile;
        double Function(Realm) height = (realm) => stripHeight(tallest, sub: realm.isSub, tile: lineTile);
        if (realms.terraces) {
          tile = RealmStrip.fullTile;
          final width = box.maxWidth - 28 - 60;
          var lines = 1;
          for (final g in realmGroups) {
            final layout = terraces([for (final t in g.towers) if (realms.onStrip(t)) t],
                width: width, height: double.infinity, maxTile: RealmStrip.fullTile, sizes: realms.onStrip);
            tile = math.min(tile, layout.tile);
            lines = math.max(lines, layout.lines.length);
          }
          final terraced = terraceStripHeight(tile: tile, tallest: tallest, lines: lines);
          height = (_) => terraced;
        }
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(constraints: box, child: _column(byName, tile, height)),
        );
      },
    );
  }

  Widget _column(Map<String, TowerGroup> byName, double tile, double Function(Realm) height) {
    final realms = widget.realms;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.world == null && realms.worlds > 1)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 18, 14, 0),
            child: Center(child: WorldToggle(world: _own, onChanged: (w) => setState(() => _own = w))),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(14, widget.world == null ? 10 : 4, 14, 14),
          child: Text(
            realms.hintText,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Color(0xFF8A8AA6)),
          ),
        ),
        // Switching worlds: the new one slides in from its side (World 2 from the
        // right, World 1 from the left) while the old one slides out the other way.
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 320),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          layoutBuilder: (current, previous) => Stack(
            alignment: Alignment.topCenter,
            children: [...previous, ?current],
          ),
          transitionBuilder: (child, animation) {
            final incoming = child.key == ValueKey(_world);
            final side = (_world == 2) == incoming ? 1.0 : -1.0;
            return FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween(begin: Offset(.25 * side, 0), end: Offset.zero).animate(animation),
                child: child,
              ),
            );
          },
          child: Column(
            key: ValueKey(_world),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final realm in realms.ofWorld(_world))
                if (byName[realm.group] case final group?)
                  Padding(
                    padding: EdgeInsets.fromLTRB(14 + (realm.isSub ? 28 : 0), 0, 14, 12),
                    child: RealmStrip(
                      realms: realms,
                      realm: realm,
                      group: group,
                      tile: tile,
                      height: height(realm),
                      onTap: (from) => widget.onOpenRealm(realm, group, from),
                    ),
                  ),
            ],
          ),
        ),
        for (final group in widget.groups)
          if (realms.of(group.name) == null) widget.otherGroup(group),
      ],
    );
  }
}

/// The World 1 / World 2 pill.
class WorldToggle extends StatelessWidget {
  const WorldToggle({super.key, required this.world, required this.onChanged, this.floating = false});

  final int world;

  /// Over the strips: a see-through dark pill, so the realms show around it and the words stay readable.
  final bool floating;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => PillToggle<int>(
    choices: const [(1, 'World 1', null), (2, 'World 2', null)],
    value: world,
    onChanged: onChanged,
    background: floating ? const Color(0x990B0B14) : const Color(0x12FFFFFF),
  );
}

/// One realm: its picture, emblem, name, tower count and every tower but the citadels.
class RealmStrip extends StatefulWidget {
  const RealmStrip({
    super.key,
    required this.realms,
    required this.realm,
    required this.group,
    required this.height,
    required this.onTap,
    this.tile = RealmStrip.fullTile,
  });

  /// The tile on every EToH strip.
  static const double fullTile = 16.0;

  /// This strip's tile: [fullTile], or smaller on terraces.
  final double tile;

  final RealmSet realms;
  final Realm realm;
  final TowerGroup group;
  final double height;
  final void Function(Rect from) onTap;

  /// The towers standing on the strip (all but the citadels, on TEA the obelisks too), easiest first
  /// (the server's order).
  List<TowerSummary> get towers => [for (final t in group.towers) if (realms.onStrip(t)) t];

  /// The strip's picture is decoded at most this wide (logical px), whatever the window.
  static const double pictureWidth = 1000;

  @override
  State<RealmStrip> createState() => _RealmStripState();
}

class _RealmStripState extends State<RealmStrip> {
  bool _hover = false;

  /// Kept between builds, so the towers are only drawn again when they change.
  late _StripTowers _towers = _painter();

  _StripTowers _painter() => _StripTowers(widget.towers, tile: widget.tile, terraced: widget.realms.terraces);

  @override
  void didUpdateWidget(RealmStrip old) {
    super.didUpdateWidget(old);
    if (old.group != widget.group || old.tile != widget.tile || old.realms != widget.realms) {
      _towers.dispose();
      _towers = _painter();
    }
  }

  @override
  void dispose() {
    _towers.dispose();
    super.dispose();
  }

  /// Hover lifts the strip, but not while the list scrolls under the pointer: then every strip
  /// passing under it would start its animation, and the whole list would be drawn every frame.
  void _setHover(bool on) {
    if (on && (Scrollable.maybeOf(context)?.position.isScrollingNotifier.value ?? false)) return;
    if (on != _hover) setState(() => _hover = on);
  }

  @override
  Widget build(BuildContext context) {
    final realm = widget.realm;
    final count = widget.group.towers.length;
    final sub = realm.isSub;
    final ratio = MediaQuery.devicePixelRatioOf(context);
    // Its own layer: a strip's hover animation draws only that strip again, not the whole list.
    return RepaintBoundary(
      child: MouseRegion(
      onEnter: (_) => _setHover(true),
      onHover: (_) => _setHover(true),
      onExit: (_) => _setHover(false),
      child: AnimatedSlide(
        // hover answers at once (under 100 ms); the picture's slow zoom is the ambient part
        duration: const Duration(milliseconds: 90),
        offset: Offset(0, _hover ? -2 / widget.height : 0),
        child: Builder(
          builder: (context) => DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 18, offset: Offset(0, 6))],
            ),
            child: Material(
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: Color(0x14FFFFFF)),
              ),
              color: realm.look.skyBottom,
              child: InkWell(
                onTap: () {
                  final box = context.findRenderObject() as RenderBox?;
                  widget.onTap(box == null ? Rect.zero : rectInNavigator(context, box, Offset.zero & box.size));
                },
                child: SizedBox(
                  height: widget.height,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      AnimatedScale(
                        scale: _hover ? 1.04 : 1,
                        duration: const Duration(milliseconds: 400),
                        child: RealmBackdrop(
                          realm: realm,
                          cacheWidth: (RealmStrip.pictureWidth * ratio).round(),
                        ),
                      ),
                      // dark on the left for the name, dark at the bottom for the towers
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Color(0xAA000000), Color(0x66000000), Color(0x00000000)],
                            stops: [0, .38, .7],
                          ),
                        ),
                      ),
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0x00000000), Color(0xBB000000)],
                            stops: [.45, 1],
                          ),
                        ),
                      ),
                      // the towers are the costly part (glows, names): kept as a picture of their own
                      RepaintBoundary(child: CustomPaint(painter: _towers, isComplex: true)),
                      Positioned(
                        left: 14,
                        right: 16,
                        top: 10,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            // Laid out like the realm page's bar: emblem, name, then "Ring 1 · 13 towers".
                            RealmEmblem(realm: realm, size: sub ? 26 : 34),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    realm.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: sub ? 15 : 17,
                                      fontWeight: FontWeight.w700,
                                      color: sub ? const Color(0xFFFFE08A) : Colors.white,
                                      shadows: textShadow,
                                    ),
                                  ),
                                  Text(
                                    '${sub ? '' : '${realm.tag} · '}${l10n.towerCount(count)}',
                                    maxLines: 1,
                                    style: const TextStyle(fontSize: 12, color: realmMuted, shadows: textShadow),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      ),
    );
  }
}

/// The towers of a strip, evenly from 30 px in on the left to 30 px in on the right, on the ground.
class _StripTowers extends CustomPainter {
  _StripTowers(this.towers, {required this.tile, required this.terraced});

  final List<TowerSummary> towers;
  final double tile;

  /// Rows of towers on ground lines, easiest at the front, the further ones higher, drawn back to front.
  final bool terraced;

  static final _groundPaint = Paint()..color = const Color(0x59FFFFFF);

  static final _namePill = Paint()..color = const Color(0x99000000);

  /// Each tower's acronym at a font size, laid out once per size, not on every paint.
  final Map<double, List<TextPainter>> _names = {};

  List<TextPainter> _namesAt(double fontSize) => _names[fontSize] ??= [
        for (final t in towers)
          TextPainter(
            text: TextSpan(
              text: t.acronym ?? '?',
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.w700,
                color: const Color(0xE6FFFFFF),
                shadows: const [Shadow(color: Color(0xCC000000), blurRadius: 2)],
              ),
            ),
            textDirection: TextDirection.ltr,
            maxLines: 1,
          )..layout(),
      ];

  void dispose() {
    for (final list in _names.values) {
      for (final n in list) {
        n.dispose();
      }
    }
  }

  /// How the names under towers [spacing] apart fit: on one line when there is room, else
  /// staggered over two or three lines in a smaller size, so none of them run into another
  /// (a phone's narrow strip). Returns the font size, the line count and the step between lines.
  (double, int, double) _nameLines(double spacing, {required double room}) {
    for (final (size, lines) in const [(9.5, 1), (8.5, 2), (7.5, 3)]) {
      final widest = _namesAt(size).fold(0.0, (w, n) => math.max(w, n.width));
      // a name is free of its neighbours on the same line when they are [lines] towers apart
      if (widest + 3 <= spacing * lines || lines == 3) {
        final step = lines == 1 ? 0.0 : math.min(size + 1.5, (room - size - 2) / (lines - 1));
        return (size, lines, step);
      }
    }
    throw StateError('unreachable');
  }

  /// The acronyms under the towers standing at [xs] on the ground at [ground], staggered when
  /// they are close; [pill] puts a dark backing behind each (TEA, where names stand among towers).
  void _paintNames(Canvas canvas, List<int> which, List<double> xs, double ground, double room, {bool pill = false}) {
    if (which.isEmpty) return;
    var spacing = double.infinity;
    for (var k = 1; k < xs.length; k++) {
      spacing = math.min(spacing, (xs[k] - xs[k - 1]).abs());
    }
    final (size, lines, step) = _nameLines(spacing, room: room);
    final names = _namesAt(size);
    for (var k = 0; k < which.length; k++) {
      final name = names[which[k]];
      final line = k % lines;
      final at = Offset(xs[k] - name.width / 2, ground + (pill ? 2 : 4) + line * step);
      if (line > 0 && !pill) {
        // a hairline from the tower down to its name on a lower line
        canvas.drawRect(Rect.fromLTWH(xs[k] - .5, ground + 2, 1, line * step), _groundPaint);
      }
      if (pill) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(at.dx - 3, at.dy - 1, name.width + 6, name.height + 2), const Radius.circular(4)),
          _namePill,
        );
      }
      name.paint(canvas, at);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (towers.isEmpty) return;
    final ground = size.height - 22;
    if (terraced) {
      final layout = terraces(towers, width: size.width - 60, height: ground, maxTile: tile, sizes: (_) => true);
      final index = {for (final (i, t) in towers.indexed) t: i};
      for (final line in layout.lines.reversed) {
        canvas.drawRect(Rect.fromLTWH(0, line.ground, size.width, 1), _groundPaint);
        for (final (j, tower) in line.towers.indexed) {
          paintTower(canvas, tower, layout.tile, Offset(30 + line.xs[j], line.ground),
              glow: Size(layout.tile * 2.6, layout.tile * .7), glowBlur: 3);
        }
      }
      // the names after every tower, so no tower in front hides one
      for (final line in layout.lines.reversed) {
        _paintNames(
          canvas,
          [for (final t in line.towers) index[t]!],
          [for (final x in line.xs) 30 + x],
          line.ground,
          18,
          pill: true,
        );
      }
      return;
    }
    canvas.drawRect(Rect.fromLTWH(0, ground, size.width, 1.5), _groundPaint);
    final span = size.width - 60;
    final xs = [
      for (var i = 0; i < towers.length; i++) towers.length == 1 ? size.width / 2 : 30 + span * i / (towers.length - 1),
    ];
    for (var i = 0; i < towers.length; i++) {
      paintTower(canvas, towers[i], tile, Offset(xs[i], ground), glow: const Size(40, 11), glowBlur: 3);
    }
    // the towers' acronyms under them, as on the realm's map
    _paintNames(canvas, [for (var i = 0; i < towers.length; i++) i], xs, ground, 22);
  }

  @override
  bool shouldRepaint(_StripTowers old) => old.towers != towers || old.tile != tile || old.terraced != terraced;
}
