import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'theme.dart';
import 'appearance.dart';

/// Album art from a local file, or a quiet placeholder.
class CoverImage extends StatelessWidget {
  const CoverImage({super.key, required this.path, required this.size, this.radius = 6, this.title, this.seed});

  final String? path;
  final double size;
  final double radius;

  /// For a song without a cover: its first letter is drawn on the generated cover.
  final String? title;

  /// Picks the generated cover's colours (the artist, so one artist's songs match);
  /// [title] when null.
  final String? seed;

  @override
  Widget build(BuildContext context) {
    final placeholder = GeneratedCover(seed: seed ?? title ?? '', title: title, size: size);
    final file = path == null ? null : File(path!);
    final pixels = (size * MediaQuery.devicePixelRatioOf(context)).round();
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: file == null
          ? placeholder
          : Image.file(
              file,
              width: size,
              height: size,
              fit: BoxFit.cover,
              cacheWidth: pixels, // decode small: keeps memory flat over long sessions
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => placeholder,
            ),
    );
  }
}

/// A cover for a song that has none: a gradient whose colours come from [seed], with the
/// first letter of [title] on it (a note when there is no letter). The same seed always
/// gives the same colours, on every device.
class GeneratedCover extends StatelessWidget {
  const GeneratedCover({super.key, required this.seed, required this.size, this.title});

  final String seed;
  final String? title;
  final double size;

  /// FNV-1a: stable across runs and platforms, unlike [String.hashCode].
  static int _hash(String text) {
    var h = 0x811c9dc5;
    for (final unit in text.toLowerCase().codeUnits) {
      h = ((h ^ unit) * 0x01000193) & 0xffffffff;
    }
    return h;
  }

  /// Two colours a little apart in hue, dark enough for white text.
  static List<Color> colorsFor(String seed) {
    final h = _hash(seed);
    final hue = (h % 360).toDouble();
    final turn = 25.0 + (h >> 9) % 35;
    return [
      HSLColor.fromAHSL(1, hue, 0.55, 0.42).toColor(),
      HSLColor.fromAHSL(1, (hue + turn) % 360, 0.60, 0.22).toColor(),
    ];
  }

  /// The first letter or digit of the title ("The" and "A" count like any other word).
  static final _letter = RegExp(r'[\p{L}\p{N}]', unicode: true);

  static String? initialOf(String? title) {
    if (title == null) return null;
    for (final rune in title.runes) {
      final char = String.fromCharCode(rune);
      if (_letter.hasMatch(char)) return char.toUpperCase();
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final initial = initialOf(title);
    final colors = colorsFor(seed);
    final ink = Colors.white.withValues(alpha: 0.88);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors),
      ),
      alignment: Alignment.center,
      child: initial == null
          ? Icon(Icons.music_note, size: size * 0.45, color: ink)
          : Text(
              initial,
              textScaler: TextScaler.noScaling,
              style: TextStyle(fontSize: size * 0.46, height: 1, fontWeight: FontWeight.w700, color: ink),
            ),
    );
  }
}

/// How bright covers are (0 black … 1 white), averaged over a tiny decode: decides how
/// much a blurred cover is darkened. Cached per file.
abstract final class CoverBrightness {
  static final _cache = <String, double>{};
  static final _pending = <String, Future<double?>>{};

  static double? cached(String path) => _cache[path];

  static Future<double?> of(String path) {
    final known = _cache[path];
    if (known != null) return Future.value(known);
    return _pending[path] ??= _measure(path).whenComplete(() => _pending.remove(path));
  }

  static Future<double?> _measure(String path) async {
    try {
      final bytes = await File(path).readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes, targetWidth: 16, targetHeight: 16);
      final frame = await codec.getNextFrame();
      final data = await frame.image.toByteData(format: ui.ImageByteFormat.rawRgba);
      frame.image.dispose();
      codec.dispose();
      if (data == null) return null;
      double linear(int c) {
        final v = c / 255;
        return v <= 0.04045 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
      }

      var sum = 0.0;
      final pixels = data.lengthInBytes ~/ 4;
      for (var i = 0; i < pixels; i++) {
        final o = i * 4;
        sum +=
            0.2126 * linear(data.getUint8(o)) +
            0.7152 * linear(data.getUint8(o + 1)) +
            0.0722 * linear(data.getUint8(o + 2));
      }
      final value = pixels == 0 ? 0.0 : sum / pixels;
      if (_cache.length > 64) _cache.remove(_cache.keys.first);
      return _cache[path] = value;
    } catch (_) {
      return null;
    }
  }

  /// Black over a cover of [brightness] so that the app's muted text stays readable on
  /// it: dark covers barely change, white ones get dark.
  static double dimFor(double brightness, {double min = 0.35}) =>
      brightness <= 0 ? min : (1 - 0.05 / brightness).clamp(min, 0.85);
}

/// What is behind the player bar and the mini player, as chosen in Appearance: the blurred
/// cover ([BlurredCover]) or a plain see-through, page, black or accent colour.
class PlayerBackdrop extends StatelessWidget {
  const PlayerBackdrop({super.key, required this.path, required this.child, this.borderRadius});

  final String? path;
  final Widget child;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final Color color;
    switch (appAppearance.value.playerBar) {
      case PlayerBarLook.cover:
        return BlurredCover(path: path, borderRadius: borderRadius, child: child);
      case PlayerBarLook.clear:
        color = appAppearance.value.glass
            ? Colors.white.withValues(alpha: appAppearance.value.playerTint * 0.3)
            : const Color(0xFF14142A).withValues(alpha: appAppearance.value.playerTint);
      case PlayerBarLook.page:
        color = appAppearance.value.background == null ? AppColors.background : Colors.transparent;
      case PlayerBarLook.black:
        color = Colors.black;
      case PlayerBarLook.accent:
        color = Color.lerp(AppColors.background, AppColors.accent, 0.28)!;
    }
    return GlassBlur(
      // see-through: what scrolls under it shows blurred, so the bar stays readable
      always: appAppearance.value.playerBar == PlayerBarLook.clear,
      borderRadius: borderRadius ?? BorderRadius.zero,
      child: AnimatedContainer(duration: AppMotion.of(context, AppMotion.medium), color: color, child: child),
    );
  }
}

/// The cover, blurred and darkened, filling the space behind [child] (player bar, mini
/// player and the full player). Fades to the next cover when the track changes.
class BlurredCover extends StatelessWidget {
  const BlurredCover({super.key, required this.path, required this.child, this.borderRadius, this.minDim = 0.35});

  final String? path;
  final Widget child;
  final BorderRadius? borderRadius;

  /// The least black laid over the blur; brighter covers get more (see [CoverBrightness]).
  final double minDim;

  @override
  Widget build(BuildContext context) {
    final path = this.path;
    if (path == null) return _build(context, minDim);
    final known = CoverBrightness.cached(path);
    if (known != null) return _build(context, CoverBrightness.dimFor(known, min: minDim));
    return FutureBuilder<double?>(
      future: CoverBrightness.of(path),
      builder: (context, snap) => _build(context, CoverBrightness.dimFor(snap.data ?? 0.3, min: minDim)),
    );
  }

  Widget _build(BuildContext context, double dim) {
    final file = path == null ? null : File(path!);
    final background = file == null
        ? DecoratedBox(
            key: ValueKey('none'),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.indigoContainer, AppColors.background],
              ),
            ),
          )
        : ImageFiltered(
            key: ValueKey(path),
            imageFilter: ui.ImageFilter.blur(sigmaX: 40, sigmaY: 40, tileMode: TileMode.mirror),
            child: Image.file(
              file,
              fit: BoxFit.cover,
              // A tiny decode is all a blur needs, and it's cheap to redraw.
              cacheWidth: 96,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => ColoredBox(color: AppColors.surface2),
            ),
          );
    return ClipRRect(
      borderRadius: borderRadius ?? BorderRadius.zero,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: AnimatedSwitcher(
                duration: AppMotion.of(context, AppMotion.medium),
                layoutBuilder: (current, previous) => Stack(fit: StackFit.expand, children: [...previous, ?current]),
                child: SizedBox.expand(key: ValueKey(path), child: background),
              ),
            ),
          ),
          Positioned.fill(
            child: AnimatedContainer(
              duration: AppMotion.of(context, AppMotion.medium),
              color: Colors.black.withValues(alpha: dim),
            ),
          ),
          child,
        ],
      ),
    );
  }
}
