import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../theme.dart';
import 'tour_keys.dart';

/// One stop of the guided tour: the screen darkens around [targets] and a bubble explains it.
class TourStep {
  const TourStep(this.targets, this.text, {this.tap = false});

  /// What to light up; the first one on screen is used. None on screen: the step is left out.
  final List<GlobalKey> targets;

  /// Read when shown, so it is in the language of the moment.
  final String Function() text;

  /// The user presses the lit button itself to go on (it does what it always does).
  /// Otherwise the lit part is only shown, and the bubble's arrow goes on.
  final bool tap;
}

/// The tour of the app: where to press, then what is there.
List<TourStep> appTourSteps() => [
      TourStep([TourKeys.tabs[1]], () => l10n.tourDiscoverTap, tap: true),
      TourStep([TourKeys.discoverSearch, TourKeys.discoverBody], () => l10n.tourDiscoverSearch),
      TourStep([TourKeys.discoverTowers], () => l10n.tourTowers),
      TourStep([TourKeys.tabs[0]], () => l10n.tourLibraryTap, tap: true),
      TourStep([TourKeys.librarySelect], () => l10n.tourLibrary),
      TourStep([TourKeys.tabs[2]], () => l10n.tourPlaylists),
      TourStep([TourKeys.tabs[4]], () => l10n.tourSettingsTap, tap: true),
      TourStep([TourKeys.serverConnect], () => l10n.tourServer),
      TourStep([TourKeys.settingsGuide], () => l10n.tourGuide),
    ];

/// Runs the tour over whatever is on screen.
abstract final class AppTour {
  static OverlayEntry? _entry;

  static bool get running => _entry != null;

  /// Starts the tour (unless one is on), above every page. [onEnd] runs when it is finished
  /// or skipped.
  static void start(BuildContext context, {List<TourStep>? steps, VoidCallback? onEnd}) {
    if (_entry != null) return;
    final overlay = Overlay.of(context, rootOverlay: true);
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => TourOverlay(
        steps: steps ?? appTourSteps(),
        onEnd: () {
          if (identical(_entry, entry)) _entry = null;
          entry
            ..remove()
            ..dispose();
          onEnd?.call();
        },
      ),
    );
    _entry = entry;
    overlay.insert(entry);
  }
}

/// The darkened screen with one part lit, and the bubble that talks about it.
class TourOverlay extends StatefulWidget {
  const TourOverlay({super.key, required this.steps, required this.onEnd});

  final List<TourStep> steps;
  final VoidCallback onEnd;

  @override
  State<TourOverlay> createState() => _TourOverlayState();
}

class _TourOverlayState extends State<TourOverlay> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);

  /// The step on show; -1 before the first.
  var _index = -1;

  /// Between two steps: no bubble, and the lit part takes no presses.
  var _moving = true;

  var _ended = false;

  /// The lit part as drawn: it glides to where the target is.
  Rect? _hole;

  /// 0 → 1, over and over: the ring that spreads from the lit part.
  double _pulse = 0;

  bool get _still => MediaQuery.disableAnimationsOf(context);

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!_still) unawaited(_ticker.start());
      unawaited(_go(0));
    });
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    _ticker.dispose();
    super.dispose();
  }

  RenderBox? _boxOf(GlobalKey key) {
    final object = key.currentContext?.findRenderObject();
    return object is RenderBox && object.attached && object.hasSize ? object : null;
  }

  GlobalKey? _targetOf(TourStep step) {
    for (final key in step.targets) {
      if (_boxOf(key) != null) return key;
    }
    return null;
  }

  /// Where [key] is, in this overlay, with room around a small target (a menu icon).
  Rect? _rectOf(GlobalKey key) {
    final box = _boxOf(key);
    final me = context.findRenderObject();
    if (box == null || me is! RenderBox || !me.hasSize) return null;
    final rect = me.globalToLocal(box.localToGlobal(Offset.zero)) & box.size;
    return Rect.fromCenter(
      center: rect.center,
      width: math.max(rect.width + 12, 56),
      height: math.max(rect.height + 12, 56),
    );
  }

  Rect? get _target {
    if (_index < 0) return null;
    final key = _targetOf(widget.steps[_index]);
    return key == null ? null : _rectOf(key);
  }

  void _tick(Duration elapsed) {
    final target = _target;
    final hole = _hole;
    setState(() {
      _pulse = (elapsed.inMilliseconds % 1600) / 1600;
      if (target == null || hole == null) {
        _hole = target ?? hole;
      } else {
        final next = Rect.lerp(hole, target, 0.22)!;
        final close = (next.topLeft - target.topLeft).distance < 0.5 && (next.bottomRight - target.bottomRight).distance < 0.5;
        _hole = close ? target : next;
      }
    });
  }

  /// Without animations there is no ticker: the lit part is measured after each frame.
  void _measure() {
    if (!mounted || _ticker.isActive) return;
    final target = _target;
    if (target != _hole && target != null) setState(() => _hole = target);
  }

  /// Shows step [i], or the next one that is on screen.
  Future<void> _go(int i) async {
    if (_ended) return;
    setState(() => _moving = true);
    while (i < widget.steps.length && _targetOf(widget.steps[i]) == null) {
      i++;
    }
    if (i >= widget.steps.length) return _end();
    final target = _targetOf(widget.steps[i])!.currentContext!;
    if (Scrollable.maybeOf(target) != null) {
      await Scrollable.ensureVisible(
        target,
        alignment: 0.5,
        duration: _still ? Duration.zero : AppMotion.slow,
        curve: AppMotion.standard,
      );
    }
    if (!mounted || _ended) return;
    setState(() {
      _index = i;
      _moving = false;
    });
  }

  void _next() {
    if (!_moving) unawaited(_go(_index + 1));
  }

  /// The lit button was pressed: it does its own thing, then the tour goes on.
  void _pressed() {
    if (_moving) return;
    setState(() => _moving = true);
    Future<void>.delayed(const Duration(milliseconds: 380), () {
      if (mounted) unawaited(_go(_index + 1));
    });
  }

  void _end() {
    if (_ended) return;
    _ended = true;
    widget.onEnd();
  }

  /// Escape skips the tour; Enter or → goes on from a step that only explains.
  bool _onKey(KeyEvent event) {
    if (event is! KeyDownEvent || _ended) return false;
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      _end();
      return true;
    }
    final step = _index >= 0 && !_moving ? widget.steps[_index] : null;
    if (step != null &&
        !step.tap &&
        (event.logicalKey == LogicalKeyboardKey.enter || event.logicalKey == LogicalKeyboardKey.arrowRight)) {
      _next();
      return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    if (!_ticker.isActive) WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
    final step = _index >= 0 && !_moving ? widget.steps[_index] : null;
    final hole = _hole;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: _still ? Duration.zero : AppMotion.slow,
      builder: (context, fade, child) => Opacity(opacity: fade, child: child),
      child: Stack(
        children: [
          Positioned.fill(
            child: _Veil(
              hole: hole,
              passThrough: step != null && step.tap,
              child: CustomPaint(painter: _VeilPainter(hole: hole, pulse: _still ? null : _pulse)),
            ),
          ),
          if (step != null && step.tap && hole != null)
            Positioned.fromRect(
              rect: hole,
              // Hears the press without taking it: the button under it gets it too.
              child: Listener(behavior: HitTestBehavior.translucent, onPointerUp: (_) => _pressed()),
            ),
          if (step != null && hole != null)
            Positioned.fill(
              child: CustomMultiChildLayout(
                delegate: _BubbleLayout(hole: hole, padding: MediaQuery.paddingOf(context)),
                children: [
                  LayoutId(
                    id: _Part.arrow,
                    child: Transform.rotate(
                      angle: math.pi / 4,
                      child: ColoredBox(color: _bubbleColor),
                    ),
                  ),
                  LayoutId(id: _Part.bubble, child: _bubble(step)),
                ],
              ),
            ),
          Positioned(
            top: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.xs),
                child: TextButton(
                  style: TextButton.styleFrom(foregroundColor: AppColors.text),
                  onPressed: _end,
                  child: Text(l10n.skip),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bubble(TourStep step) {
    final last = _index == widget.steps.length - 1;
    return _Bubble(
      key: ValueKey(_index),
      text: step.text(),
      count: widget.steps.length,
      index: _index,
      animate: !_still,
      footer: step.tap
          ? _PressHint(pulse: _still ? null : _pulse)
          : last
              ? FilledButton(onPressed: _next, child: Text(l10n.tourDone))
              : IconButton.filled(
                  tooltip: l10n.tutorialNext,
                  style: IconButton.styleFrom(backgroundColor: AppColors.text, foregroundColor: AppColors.background),
                  onPressed: _next,
                  icon: const Icon(Icons.arrow_forward),
                ),
    );
  }
}

enum _Part { bubble, arrow }

/// Puts the bubble under the lit part if it fits there, else above it, else over its lower
/// end; the arrow sits between the two, pointing at the lit part.
class _BubbleLayout extends MultiChildLayoutDelegate {
  _BubbleLayout({required this.hole, required this.padding});

  final Rect hole;
  final EdgeInsets padding;

  /// A square turned on its corner; the bubble covers half of it.
  static const arrow = Size(14, 14);
  static const _margin = AppSpace.md;
  static const _gap = 14.0;

  @override
  void performLayout(Size size) {
    final width = math.min(360.0, size.width - 2 * _margin);
    final top = padding.top + _margin;
    final bottom = size.height - padding.bottom - _margin;
    final bubble = layoutChild(
      _Part.bubble,
      BoxConstraints(minWidth: width, maxWidth: width, maxHeight: math.max(0, bottom - top)),
    );
    layoutChild(_Part.arrow, BoxConstraints.tight(arrow));

    final double left = (hole.center.dx - width / 2).clamp(_margin, math.max(_margin, size.width - width - _margin));
    final double arrowLeft =
        (hole.center.dx - arrow.width / 2).clamp(left + AppSpace.md, math.max(left + AppSpace.md, left + width - AppSpace.md - arrow.width));
    if (hole.bottom + _gap + bubble.height <= bottom) {
      positionChild(_Part.bubble, Offset(left, hole.bottom + _gap));
      positionChild(_Part.arrow, Offset(arrowLeft, hole.bottom + _gap - arrow.height / 2));
    } else if (hole.top - _gap - bubble.height >= top) {
      positionChild(_Part.bubble, Offset(left, hole.top - _gap - bubble.height));
      positionChild(_Part.arrow, Offset(arrowLeft, hole.top - _gap - arrow.height / 2));
    } else {
      // Too big a part to go beside: over its lower end, without an arrow.
      final double y = (hole.bottom - _margin - bubble.height).clamp(top, math.max(top, bottom - bubble.height));
      positionChild(_Part.bubble, Offset(left, y));
      positionChild(_Part.arrow, Offset(-arrow.width * 4, 0));
    }
  }

  @override
  bool shouldRelayout(_BubbleLayout old) => old.hole != hole || old.padding != padding;
}

/// Takes every press on the dark part; with [passThrough] presses on the lit part reach the
/// app beneath.
class _Veil extends SingleChildRenderObjectWidget {
  const _Veil({required this.hole, required this.passThrough, super.child});

  final Rect? hole;
  final bool passThrough;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderVeil(hole, passThrough);

  @override
  void updateRenderObject(BuildContext context, _RenderVeil renderObject) => renderObject
    ..hole = hole
    ..passThrough = passThrough;
}

class _RenderVeil extends RenderProxyBox {
  _RenderVeil(this.hole, this.passThrough);

  Rect? hole;
  bool passThrough;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!size.contains(position)) return false;
    if (passThrough && (hole?.contains(position) ?? false)) return false;
    result.add(BoxHitTestEntry(this, position));
    return true;
  }
}

class _VeilPainter extends CustomPainter {
  const _VeilPainter({required this.hole, required this.pulse});

  final Rect? hole;

  /// Null: no animations, so no spreading ring.
  final double? pulse;

  static const _radius = Radius.circular(AppRadius.lg);

  @override
  void paint(Canvas canvas, Size size) {
    final veil = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size);
    final hole = this.hole;
    if (hole != null) veil.addRRect(RRect.fromRectAndRadius(hole, _radius));
    canvas.drawPath(veil, Paint()..color = const Color(0xC8000000));
    if (hole == null) return;

    final ring = RRect.fromRectAndRadius(hole, _radius);
    final pulse = this.pulse;
    if (pulse != null) {
      canvas.drawRRect(
        ring.inflate(2 + pulse * 10),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = AppColors.accent.withValues(alpha: 0.6 * (1 - pulse)),
      );
    }
    canvas.drawRRect(
      ring,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = AppColors.accent,
    );
  }

  @override
  bool shouldRepaint(_VeilPainter old) => old.hole != hole || old.pulse != pulse;
}

/// Solid, over the darkened screen (surface 3 of the plain look).
const _bubbleColor = Color(0xFF282848);

/// What a step says, how far the tour is, and how to go on.
class _Bubble extends StatelessWidget {
  const _Bubble({
    super.key,
    required this.text,
    required this.count,
    required this.index,
    required this.footer,
    required this.animate,
  });

  final String text;
  final int count;
  final int index;
  final Widget footer;

  /// Grows in as it appears.
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: animate ? AppMotion.slow : Duration.zero,
      curve: AppMotion.enter,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.scale(scale: 0.94 + 0.06 * t, child: child),
      ),
      child: Semantics(
        container: true,
        liveRegion: true,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: _bubbleColor,
            borderRadius: AppRadius.lgAll,
            boxShadow: AppShadows.floating,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.md, AppSpace.sm, AppSpace.sm),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.only(right: AppSpace.xxs),
                    child: Text(text, style: theme.bodyLarge),
                  ),
                ),
                const SizedBox(height: AppSpace.sm),
                Row(
                  children: [
                    _Dots(count: count, index: index),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(child: Align(alignment: Alignment.centerRight, child: footer)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// How far the tour is: the current step is a longer dash.
class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.index});

  final int count;
  final int index;

  @override
  Widget build(BuildContext context) => Semantics(
        label: '${index + 1} / $count',
        child: ExcludeSemantics(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < count; i++)
                Container(
                  margin: const EdgeInsets.only(right: AppSpace.xxs),
                  width: i == index ? 16 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: i == index
                        ? AppColors.accent
                        : i < index
                            ? AppColors.textMuted
                            : AppColors.outlineStrong,
                    borderRadius: AppRadius.pillAll,
                  ),
                ),
            ],
          ),
        ),
      );
}

/// Instead of an arrow: press the lit button.
class _PressHint extends StatelessWidget {
  const _PressHint({required this.pulse});

  final double? pulse;

  @override
  Widget build(BuildContext context) {
    final pulse = this.pulse;
    final bounce = pulse == null ? 0.0 : math.sin(pulse * math.pi * 2) * 2;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              l10n.tourTapHint,
              textAlign: TextAlign.end,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          const SizedBox(width: AppSpace.xs),
          Transform.translate(
            offset: Offset(0, bounce),
            child: Icon(Icons.touch_app, color: AppColors.accent, size: AppSize.iconSm),
          ),
        ],
      ),
    );
  }
}
