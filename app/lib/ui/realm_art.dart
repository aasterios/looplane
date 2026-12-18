import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../logic/realms.dart';
import '../logic/tower_layout.dart';
import '../net/towers_api.dart';

/// Pictures of the EToH realms (from assets/realms, drawn when missing) and tower miniatures.

/// Where [box]'s [rect] (in its own coordinates) is inside the tab's navigator, where routes and their
/// transitions are drawn; on PC that is right of the navigation rail and inside any centring.
Rect rectInNavigator(BuildContext context, RenderBox box, Rect rect) {
  final navigator = Navigator.maybeOf(context)?.context.findRenderObject();
  final topLeft = box.localToGlobal(rect.topLeft, ancestor: navigator);
  return topLeft & rect.size;
}

/// The realm's picture filling its box; a drawn landscape in its colours when the file is missing.
class RealmBackdrop extends StatelessWidget {
  const RealmBackdrop({super.key, required this.realm, this.cacheWidth});

  final Realm realm;

  /// Decode the picture only this many pixels wide (a strip needs far fewer than the file has).
  final int? cacheWidth;

  @override
  Widget build(BuildContext context) => Image.asset(
        'assets/realms/${realm.slug}.webp',
        cacheWidth: cacheWidth,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, _, _) => CustomPaint(
          painter: LandscapePainter(realm.look, seed: realm.group),
          child: const SizedBox.expand(),
        ),
      );
}

/// The realm's emblem; nothing when the file is missing.
class RealmEmblem extends StatelessWidget {
  const RealmEmblem({super.key, required this.realm, this.size = 30});

  final Realm realm;
  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
        'assets/realms/${realm.slug}-emblem.webp',
        width: size,
        height: size,
        // the files are about 256 px; shown at 20–54 px, so decode only what is drawn
        cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).ceil(),
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      );
}

/// Same numbers for the same seed, so a realm's drawing does not change between frames.
class _Rng {
  _Rng(String seed) : _s = seed.codeUnits.fold(0, (s, c) => (s * 31 + c) & 0xFFFFFFFF);
  int _s;

  double call() {
    _s = (_s * 1103515245 + 12345) & 0xFFFFFFFF;
    return _s / 4294967296;
  }
}

/// A landscape in the realm's colours: sky, its details (stars, clouds, sparks), far hills and the
/// ground with a lit edge, 22 px from the bottom.
class LandscapePainter extends CustomPainter {
  LandscapePainter(this.look, {required this.seed});

  final RealmLook look;
  final String seed;

  @override
  void paint(Canvas canvas, Size size) {
    final r = _Rng(seed);
    final w = size.width, h = size.height, gy = h - 22;
    final rect = Offset.zero & size;
    canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [
            look.skyTop,
            look.skyBottom,
          ]).createShader(rect));
    final theme = look.theme;
    final blur = Paint()..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    if (theme == RealmTheme.stars || theme == RealmTheme.moon || theme == RealmTheme.void_) {
      for (var i = 0; i < 70; i++) {
        canvas.drawCircle(Offset(r() * w, r() * gy), r() * 1.1 + .3,
            Paint()..color = Colors.white.withValues(alpha: .3 + r() * .7));
      }
    }
    if (theme == RealmTheme.void_) {
      final c = Offset(w * .8, gy * .45);
      canvas.drawCircle(c, 34, Paint()
        ..color = look.edge
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
      canvas.drawCircle(c, 24, Paint()..color = Colors.black);
    }
    if (theme == RealmTheme.moon) canvas.drawCircle(Offset(w * .86, 24), 14, Paint()..color = const Color(0xFF5FA8E6));
    if (const {RealmTheme.cloud, RealmTheme.grass, RealmTheme.sand, RealmTheme.sea}.contains(theme)) {
      canvas.drawCircle(Offset(w * .9, 18), 30, blur..color = const Color(0x8CFFF8D8));
      for (var i = 0; i < 5; i++) {
        final cx = r() * w, cy = 14 + r() * 30, rx = 40 + r() * 50, ry = 8 + r() * 6;
        canvas.drawOval(Rect.fromCenter(center: Offset(cx, cy), width: rx * 2, height: ry * 2),
            blur..color = Colors.white.withValues(alpha: .35 + r() * .3));
      }
    }
    if (theme == RealmTheme.lava) {
      for (var i = 0; i < 26; i++) {
        canvas.drawCircle(Offset(r() * w, gy - r() * 60), r() * 1.6 + .4,
            Paint()..color = const Color(0xFFFFB05A).withValues(alpha: .4 + r() * .6));
      }
    }
    void ridge(double base, double amp, double opacity) {
      final path = Path()..moveTo(0, h)..lineTo(0, base);
      for (var x = 0.0; x <= w + 40; x += 40) {
        path.lineTo(x, base - r() * amp);
      }
      path..lineTo(w, h)..close();
      canvas.drawPath(path, Paint()..color = look.hills.withValues(alpha: opacity));
    }

    if (theme == RealmTheme.cloud) {
      final path = Path()..moveTo(0, gy);
      for (var x = 0.0; x < w; x += 40) {
        path.quadraticBezierTo(x + 20, gy - 18 - r() * 10, x + 40, gy);
      }
      path..lineTo(w, h)..lineTo(0, h)..close();
      canvas.drawPath(path, Paint()..color = Colors.white.withValues(alpha: .7));
    } else if (theme == RealmTheme.sea) {
      canvas.drawRect(Rect.fromLTWH(0, gy - 18, w, 20), Paint()..color = look.hills);
    } else {
      ridge(gy - 14, 26, .45);
      ridge(gy - 4, 16, .8);
    }
    final ground = Rect.fromLTWH(0, gy, w, h - gy);
    canvas.drawRect(
        ground,
        Paint()
          ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [
            look.ground,
            look.ground.withValues(alpha: .55),
          ]).createShader(ground));
    canvas.drawRect(Rect.fromLTWH(0, gy, w, 2.5),
        Paint()..color = look.edge.withValues(alpha: theme == RealmTheme.lava ? 1 : .8));
    if (theme == RealmTheme.ice) {
      for (var i = 0; i < 10; i++) {
        final x = r() * w;
        canvas.drawPath(
            Path()
              ..moveTo(x - 3, gy)
              ..lineTo(x, gy - 8 - r() * 8)
              ..lineTo(x + 3, gy)
              ..close(),
            Paint()..color = const Color(0xE6EEF8FF));
      }
    }
    canvas.drawRect(
        rect,
        Paint()
          ..shader = const RadialGradient(radius: .75, colors: [Color(0x00000000), Color(0x59000000)], stops: [.6, 1])
              .createShader(rect));
  }

  @override
  bool shouldRepaint(LandscapePainter old) => old.look != look || old.seed != seed;
}

/// One tower standing on [base] (the middle of its foot): a square tile per floor, bottom first, parts
/// of a floor (8A, 8B) side by side, a thin outline and its difficulty glow under it.
class TowerMiniaturePainter extends CustomPainter {
  TowerMiniaturePainter({
    required this.tower,
    required this.tile,
    required this.base,
    this.glow,
    this.glowOpacity = .7,
    this.intenseOpacity = .9,
    this.glowBlur = 6,
  });

  final TowerSummary tower;
  final double tile;
  final Offset base;
  final Size? glow;
  final double glowOpacity, intenseOpacity, glowBlur;

  /// How tall the drawn tower is.
  static double heightOf(TowerSummary tower, double tile) =>
      towerFloorColours(tower).length * tile * (isMiniTower(tower) ? .75 : 1);

  @override
  void paint(Canvas canvas, Size size) => paintTower(canvas, tower, tile, base,
      glow: glow, glowOpacity: glowOpacity, intenseOpacity: intenseOpacity, glowBlur: glowBlur);

  @override
  bool shouldRepaint(TowerMiniaturePainter old) => old.tower != tower || old.tile != tile || old.base != base;
}

/// Ukraine Tower (once IKEA Tower) has the game's IKEA sign standing beside it.
bool hasIkeaSign(TowerSummary tower) => tower.game == 'tea' && tower.title == 'Ukraine Tower';

/// Where the IKEA sign stands beside a miniature [side] px wide on [base]: right of it, on the ground,
/// about half the tower's height. Null for a tower without one.
Rect? ikeaSignRect(TowerSummary tower, double side, Offset base) {
  if (!hasIkeaSign(tower)) return null;
  final width = side * 2.2;
  final height = math.min(towerFloorColours(tower).length * side * .55, width * 2.4);
  return Rect.fromLTWH(base.dx + side / 2 + side * .6, base.dy - height, width, height);
}

/// The blue board with yellow "IKEA" on a yellow pole, filling [area] (board on top, pole below).
void paintIkeaSign(Canvas canvas, Rect area) {
  const blue = Color(0xFF0051BA), yellow = Color(0xFFFFDA1A);
  final w = area.width;
  final board = Rect.fromLTWH(area.left, area.top, w, w * .48);
  final pole = w * .09;
  canvas.drawRect(Rect.fromLTWH(area.center.dx - pole / 2, board.bottom - 1, pole, area.bottom - board.bottom + 1),
      Paint()..color = yellow);
  canvas.drawRect(board, Paint()..color = yellow);
  canvas.drawRect(board.deflate(w * .045), Paint()..color = blue);
  final text = TextPainter(
    text: TextSpan(
      text: 'IKEA',
      style: TextStyle(color: yellow, fontWeight: FontWeight.w900, fontSize: w * .27, height: 1, letterSpacing: -.5),
    ),
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: w);
  text.paint(canvas, board.center - Offset(text.width / 2, text.height / 2));
}

/// The IKEA sign filling its box, for the tower page.
class IkeaSignPainter extends CustomPainter {
  const IkeaSignPainter();

  @override
  void paint(Canvas canvas, Size size) => paintIkeaSign(canvas, Offset.zero & size);

  @override
  bool shouldRepaint(IkeaSignPainter old) => false;
}

/// The thin line round a tower: white, or dark round a tower nearly white itself, where white would
/// not show.
Color towerOutline(TowerSummary tower) {
  final floors = towerFloorColours(tower);
  if (floors.isEmpty) return const Color(0xE6FFFFFF);
  final light = floors.map((parts) => parts.first.computeLuminance()).reduce((a, b) => a + b) / floors.length;
  return light > .8 ? const Color(0xCC000000) : const Color(0xE6FFFFFF);
}

/// How thick a miniature's outline is on a tile [side] px wide: 1 px on small tiles, 2 px at most.
double towerOutlineWidth(double side) => (side * .08).clamp(1.0, 2.0);

/// Draws [tower] standing on [base]; shared by the strips and the realm map.
/// The glow is [glow] wide and tall (default: from the tile), [glowOpacity] strong (Intense stronger).
void paintTower(Canvas canvas, TowerSummary tower, double tile, Offset base,
    {Size? glow, double glowOpacity = .7, double intenseOpacity = .9, double glowBlur = 6}) {
  final floors = towerFloorColours(tower);
  final side = tile * (isMiniTower(tower) ? .75 : 1);
  final left = base.dx - side / 2;
  final black = glowColour(tower) == const Color(0xFF000000);
  canvas.drawOval(
      Rect.fromCenter(
          center: base + const Offset(0, 1),
          width: glow?.width ?? side * 2.8,
          height: glow?.height ?? math.max(6, side * .8)),
      Paint()
        ..color = glowColour(tower).withValues(alpha: black ? intenseOpacity : glowOpacity)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, glowBlur));
  for (var i = 0; i < floors.length; i++) {
    final parts = floors[i];
    final top = base.dy - floorSlot(i + 1, floors.length, descending: tower.descending) * side;
    final pw = side / parts.length;
    for (var j = 0; j < parts.length; j++) {
      canvas.drawRect(Rect.fromLTWH(left + j * pw, top, pw + (j < parts.length - 1 ? .3 : 0), side + .3),
          Paint()..color = parts[j]);
    }
    final edge = tower.floorEdge;
    if (edge != null) {
      // the tower's own outline round every floor (Ukraine Tower's yellow over blue)
      final w = math.max(.8, side * .12);
      canvas.drawRect(Rect.fromLTWH(left + w / 2, top + w / 2, side - w, side - w),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = w
            ..color = edge);
    }
  }
  final sign = ikeaSignRect(tower, side, base);
  if (sign != null) paintIkeaSign(canvas, sign);
  // the outline round the whole tower, inside its edge so neighbours keep their space
  final stroke = towerOutlineWidth(side);
  canvas.drawRect(
      Rect.fromLTWH(left, base.dy - side * floors.length, side, side * floors.length).deflate(stroke / 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = towerOutline(tower));
}

