import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Mouse-wheel scrolling that glides instead of jumping a notch at a time.
///
/// Lists below this widget pick up its controller as their primary one, on
/// every platform. Each wheel notch extends the current glide, so fast
/// scrolling stays fluid. Touch, touchpad and scrollbar dragging are unchanged,
/// and with reduced motion the wheel jumps as before.
class SmoothScroll extends StatefulWidget {
  const SmoothScroll({super.key, required this.child});

  final Widget child;

  @override
  State<SmoothScroll> createState() => _SmoothScrollState();
}

class _SmoothScrollState extends State<SmoothScroll> {
  final _controller = SmoothScrollController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller.glide = !MediaQuery.disableAnimationsOf(context);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PrimaryScrollController(
    controller: _controller,
    automaticallyInheritForPlatforms: TargetPlatform.values.toSet(),
    child: widget.child,
  );
}

class SmoothScrollController extends ScrollController {
  bool glide = true;

  @override
  ScrollPosition createScrollPosition(ScrollPhysics physics, ScrollContext context, ScrollPosition? oldPosition) =>
      _GlidingPosition(
        owner: this,
        physics: physics,
        context: context,
        initialPixels: initialScrollOffset,
        keepScrollOffset: keepScrollOffset,
        oldPosition: oldPosition,
        debugLabel: debugLabel,
      );
}

class _GlidingPosition extends ScrollPositionWithSingleContext {
  _GlidingPosition({
    required this.owner,
    required super.physics,
    required super.context,
    super.initialPixels,
    super.keepScrollOffset,
    super.oldPosition,
    super.debugLabel,
  });

  final SmoothScrollController owner;

  /// Where the current glide ends; the next notch continues from there.
  double? _target;

  @override
  void pointerScroll(double delta) {
    if (!owner.glide || delta == 0) {
      super.pointerScroll(delta);
      return;
    }
    final gliding = _target != null && activity is DrivenScrollActivity;
    final from = gliding ? _target! : pixels;
    final target = (from + delta).clamp(minScrollExtent, maxScrollExtent);
    if (target == pixels) return;
    _target = target;
    animateTo(target, duration: AppMotion.medium, curve: Curves.easeOutCubic).whenComplete(() {
      if (_target == target) _target = null;
    });
  }
}
