import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// The icon of a chosen tab, with a short animation that says what the tab is about. It
/// plays once when the tab is chosen (the chosen icon is a new widget each time):
///
/// * Library: the icon drops into place and settles, like a record set down.
/// * Discover: the compass needle swings round and overshoots north a little.
/// * Playlists: the lines slide in from the left, like a list being added to.
/// * Statistics: the chart draws itself from left to right.
/// * Settings: the gear turns a quarter, as if tightened.
///
/// Short (0.32–0.52 s) and eased out with a small overshoot; with reduced motion the icon
/// just shows.
class TabIcon extends StatefulWidget {
  const TabIcon({super.key, required this.tab, required this.child});

  /// 0 Library, 1 Discover, 2 Playlists, 3 Statistics, 4 Settings.
  final int tab;
  final Widget child;

  static Duration durationOf(int tab) => Duration(
        milliseconds: switch (tab) {
          0 => 380,
          1 => 520,
          2 => 340,
          3 => 440,
          _ => 460,
        },
      );

  @override
  State<TabIcon> createState() => _TabIconState();
}

class _TabIconState extends State<TabIcon> with SingleTickerProviderStateMixin {
  late final AnimationController _play = AnimationController(vsync: this, duration: TabIcon.durationOf(widget.tab));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_play.status == AnimationStatus.dismissed) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _play.value = 1;
      } else {
        _play.forward();
      }
    }
  }

  @override
  void dispose() {
    _play.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _play,
        child: widget.child,
        builder: (context, child) {
          final t = _play.value;
          return switch (widget.tab) {
            0 => _library(t, child!),
            1 => _discover(t, child!),
            2 => _playlists(t, child!),
            3 => _statistics(t, child!),
            _ => _settings(t, child!),
          };
        },
      );

  /// Drops 6 px into place, squashes a little on landing and springs back.
  Widget _library(double t, Widget child) {
    final fall = Curves.easeInCubic.transform((t / 0.45).clamp(0.0, 1.0));
    final settle = ((t - 0.45) / 0.55).clamp(0.0, 1.0);
    // squash on landing: shorter and wider, back to round with a small bounce
    final squash = t < 0.45 ? 0.0 : math.sin(settle * math.pi) * (1 - settle) * 0.16;
    return Transform.translate(
      offset: Offset(0, -6 * (1 - fall)),
      child: Transform(
        alignment: Alignment.bottomCenter,
        transform: Matrix4.diagonal3Values(1 + squash * 0.6, 1 - squash, 1),
        child: child,
      ),
    );
  }

  /// Swings from half a turn back to north, a little past it and back.
  Widget _discover(double t, Widget child) =>
      Transform.rotate(angle: -math.pi * (1 - Curves.easeOutBack.transform(t)), child: child);

  /// Slides in 7 px from the left with a small overshoot.
  Widget _playlists(double t, Widget child) => Transform.translate(
        offset: Offset(-7 * (1 - Curves.easeOutBack.transform(t)), 0),
        child: Opacity(opacity: 0.35 + 0.65 * Curves.easeOut.transform(t), child: child),
      );

  /// Draws itself left to right while growing from 90 % to full size.
  Widget _statistics(double t, Widget child) {
    final draw = Curves.easeOutCubic.transform(t);
    return Transform.scale(
      scale: 0.9 + 0.1 * Curves.easeOutBack.transform(t),
      child: ClipRect(clipper: _FromLeft(0.15 + 0.85 * draw), child: child),
    );
  }

  /// A quarter turn (the gear looks the same after it), past it a little and back.
  Widget _settings(double t, Widget child) =>
      Transform.rotate(angle: math.pi / 2 * Curves.easeOutBack.transform(t), child: child);
}

/// The left [fraction] of the box: the chart drawn so far. The box keeps its size.
class _FromLeft extends CustomClipper<Rect> {
  const _FromLeft(this.fraction);

  final double fraction;

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, size.width * fraction, size.height);

  @override
  bool shouldReclip(_FromLeft old) => old.fraction != fraction;
}
