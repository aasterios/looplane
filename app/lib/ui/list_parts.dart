import 'dart:io' show Platform;
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../services.dart';
import 'capped_clock.dart';
import 'cover_image.dart';
import 'smooth_scroll.dart';
import 'theme.dart';
import 'appearance.dart';
import '../l10n/l10n.dart';

/// Keeps a page at a readable width on wide windows (PC): the page, its app bar
/// and buttons sit centred instead of stretching across the whole window.
class PageFrame extends StatelessWidget {
  const PageFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SmoothScroll(
      child: LayoutBuilder(
        builder: (context, c) {
          const width = AppSize.contentMax + 2 * AppSpace.lg;
          if (c.maxWidth <= width) return child;
          return ColoredBox(
            // With a gradient the page's own background shows on both sides.
            color: appAppearance.value.background == null ? AppColors.background : Colors.transparent,
            child: Align(
              alignment: Alignment.topCenter,
              child: SizedBox(width: width, height: c.maxHeight, child: child),
            ),
          );
        },
      ),
    );
  }
}

/// A rounded search field; the same shape whether focused or not.
/// A search field that what scrolls under it shows through blurred (frosted), over a
/// background gradient; on the plain background just the field.
class FrostedField extends StatelessWidget {
  const FrostedField({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (appAppearance.value.background == null) return child;
    return ClipRRect(
      borderRadius: AppRadius.searchAll,
      child: BackdropFilter(filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14), child: child),
    );
  }
}

InputDecoration searchDecoration({required String hint, Widget? prefixIcon, Widget? suffixIcon}) {
  const pill = OutlineInputBorder(borderRadius: AppRadius.searchAll, borderSide: BorderSide.none);
  return InputDecoration(
    hintText: hint,
    prefixIcon: prefixIcon ?? const Icon(Icons.search),
    suffixIcon: suffixIcon,
    filled: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.sm),
    border: pill,
    enabledBorder: pill,
    focusedBorder: const OutlineInputBorder(
      borderRadius: AppRadius.searchAll,
      borderSide: BorderSide(color: AppColors.indigo, width: 2),
    ),
  );
}

/// "N utworów" with "Losowo" and "Odtwórz" next to it, above a list of tracks.
class PlayAllBar extends StatelessWidget {
  const PlayAllBar({super.key, required this.label, required this.onShuffle, required this.onPlay});

  final String label;
  final VoidCallback? onShuffle;
  final VoidCallback? onPlay;

  @override
  Widget build(BuildContext context) {
    // A phone: Shuffle is an icon, so "12 songs · 45:12" has room, on two lines if need be.
    final narrow = MediaQuery.sizeOf(context).width < 480;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, AppSpace.xs),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.textMuted),
            ),
          ),
          if (narrow)
            IconButton.filledTonal(tooltip: l10n.shuffle, onPressed: onShuffle, icon: const Icon(Icons.shuffle))
          else
            FilledButton.tonalIcon(onPressed: onShuffle, icon: const Icon(Icons.shuffle), label: Text(l10n.shuffle)),
          const SizedBox(width: AppSpace.xs),
          FilledButton.icon(
            onPressed: onPlay,
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(l10n.playAction),
          ),
        ],
      ),
    );
  }
}

/// A cover that shows an equaliser over it while its track is playing.
class TrackCover extends StatelessWidget {
  const TrackCover({
    super.key,
    required this.path,
    this.playing = false,
    this.size = AppSize.coverSm,
    this.title,
    this.seed,
  });

  final String? path;
  final bool playing;
  final double size;

  /// For the generated cover when there is no picture ([CoverImage]).
  final String? title;
  final String? seed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CoverImage(path: path, size: size, radius: AppRadius.sm, title: title, seed: seed),
          if (playing)
            DecoratedBox(
              decoration: const BoxDecoration(color: AppColors.scrim, borderRadius: AppRadius.smAll),
              child: Center(child: _PlayingBars(size: size * .5)),
            ),
        ],
      ),
    );
  }
}

/// Bars of the playing track: moving while the player plays, still while paused.
class _PlayingBars extends StatelessWidget {
  const _PlayingBars({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final player = context.dependOnInheritedWidgetOfExactType<Services>()?.services.player;
    if (player == null) return EqualizerBars(moving: false, color: AppColors.accent, size: size);
    return StreamBuilder<bool>(
      stream: player.playbackState.map((state) => state.playing).distinct(),
      initialData: player.playbackState.value.playing,
      builder: (context, playing) =>
          EqualizerBars(moving: playing.data ?? false, color: AppColors.accent, size: size),
    );
  }
}

/// Three bars bouncing like an equaliser.
class EqualizerBars extends StatefulWidget {
  const EqualizerBars({super.key, required this.moving, required this.color, this.size = 20});

  final bool moving;
  final Color color;
  final double size;

  @override
  State<EqualizerBars> createState() => _EqualizerBarsState();
}

class _EqualizerBarsState extends State<EqualizerBars> {
  // 30 steps a second, not one per screen refresh: they show all the time music plays
  final _clock = CappedClock(fps: 30);
  static const _loopMs = 2400;

  // Each bar bounces at its own pace, so they never line up.
  static const _speeds = [3.0, 5.0, 4.0]; // whole turns per loop, so the loop has no jump
  static const _phases = [0.0, 0.35, 0.7];
  static const _still = [.45, .8, .6];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _clock.run(widget.moving && CappedClock.shouldRun(context));
  }

  @override
  void didUpdateWidget(EqualizerBars old) {
    super.didUpdateWidget(old);
    _clock.run(widget.moving && CappedClock.shouldRun(context));
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final barWidth = widget.size / 5;
    return SizedBox.square(
      dimension: widget.size,
      child: AnimatedBuilder(
        animation: _clock,
        builder: (context, _) => Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < 3; i++)
              Container(
                width: barWidth,
                constraints: BoxConstraints.tightFor(height: widget.size * _height(i)),
                decoration: BoxDecoration(color: widget.color, borderRadius: BorderRadius.circular(barWidth / 2)),
              ),
          ],
        ),
      ),
    );
  }

  double _height(int i) {
    if (!widget.moving) return _still[i];
    final loop = (_clock.value.inMilliseconds % _loopMs) / _loopMs;
    final wave = math.sin((loop * _speeds[i] + _phases[i]) * 2 * math.pi);
    return .3 + .7 * (wave + 1) / 2;
  }
}

/// Grip for reordering rows: a plain handle at the end of a row, with room for a finger, that
/// brightens under the mouse. Inside a [GripHover] row on a PC it shows only while the mouse is
/// over that row; elsewhere it is always shown.
class DragGrip extends StatefulWidget {
  const DragGrip({super.key});

  @override
  State<DragGrip> createState() => _DragGripState();
}

class _DragGripState extends State<DragGrip> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final shown = GripHover.shownOf(context) ?? true;
    return Semantics(
      label: l10n.dragToReorder,
      child: MouseRegion(
        cursor: SystemMouseCursors.grab,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: AnimatedOpacity(
          opacity: shown || _hover ? 1 : 0,
          duration: AppMotion.of(context, AppMotion.fast),
          child: SizedBox(
            width: 40,
            height: AppSize.touch,
            child: Icon(
              Icons.drag_indicator_rounded,
              size: AppSize.iconSm,
              color: _hover ? AppColors.text : AppColors.textFaint,
            ),
          ),
        ),
      ),
    );
  }
}

/// A row whose [DragGrip]s show only while the mouse is over it (PC), so a list is not a
/// column of handles. On a phone (touch, no hover) the grips are always shown.
class GripHover extends StatefulWidget {
  const GripHover({super.key, required this.child});

  final Widget child;

  /// Whether the grips under [context] are shown; null outside a [GripHover] row.
  static bool? shownOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_GripHoverScope>()?.shown;

  @override
  State<GripHover> createState() => _GripHoverState();
}

class _GripHoverState extends State<GripHover> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    if (Platform.isAndroid) return widget.child;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: _GripHoverScope(shown: _hover, child: widget.child),
    );
  }
}

class _GripHoverScope extends InheritedWidget {
  const _GripHoverScope({required this.shown, required super.child});

  final bool shown;

  @override
  bool updateShouldNotify(_GripHoverScope old) => old.shown != shown;
}

/// A square tile with an icon, coloured from [seed] so each playlist keeps
/// its own colour.
class IconTile extends StatelessWidget {
  const IconTile({super.key, required this.icon, this.seed, this.gradient, this.size = AppSize.coverMd});

  final IconData icon;
  final String? seed;
  final List<Color>? gradient;
  final double size;

  static const _palette = [
    [Color(0xFF3B3F8F), Color(0xFF1E1E3A)],
    [Color(0xFF0F5E3A), Color(0xFF14142A)],
    [Color(0xFF6B2F5E), Color(0xFF1E1E3A)],
    [Color(0xFF7A4A12), Color(0xFF1E1E3A)],
    [Color(0xFF1F5A73), Color(0xFF14142A)],
    [Color(0xFF5B2A86), Color(0xFF14142A)],
  ];

  @override
  Widget build(BuildContext context) {
    final colors =
        gradient ??
        (seed == null
            ? [AppColors.surface3, AppColors.surface2]
            : _palette[seed!.hashCode.abs() % _palette.length]);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: AppRadius.mdAll,
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors),
      ),
      child: Icon(icon, color: AppColors.text, size: size * 0.45),
    );
  }
}

/// A rounded card that groups related settings rows.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.md),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
        ),
      ),
    );
  }
}

/// A short coloured label in a soft pill ("Pewne dopasowanie").
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: AppSpace.xxs),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xxxs),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: AppRadius.pillAll),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(color: color, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// A calm, centred message for an empty screen: icon in a soft circle, text,
/// and an optional button.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.text,
    this.detail,
    this.action,
    this.color = AppColors.indigo,
  });

  final IconData icon;
  final String text;
  final String? detail;
  final Widget? action;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpace.xl,
          AppSpace.xl + MediaQuery.paddingOf(context).top,
          AppSpace.xl,
          AppSpace.endOf(context, AppSpace.xl),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(color: color.withValues(alpha: 0.14), shape: BoxShape.circle),
                child: Icon(icon, size: 40, color: color),
              ),
              const SizedBox(height: AppSpace.lg),
              Text(text, textAlign: TextAlign.center, style: theme.titleMedium),
              if (detail != null) ...[
                const SizedBox(height: AppSpace.xs),
                Text(
                  detail!,
                  textAlign: TextAlign.center,
                  style: theme.bodyMedium?.copyWith(color: AppColors.textMuted),
                ),
              ],
              if (action != null) ...[const SizedBox(height: AppSpace.lg), action!],
            ],
          ),
        ),
      ),
    );
  }
}

/// Something went wrong: the plain message from friendlyError and, when it
/// makes sense, a way to try again.
class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.text, this.icon = Icons.error_outline_rounded, this.action});

  final String text;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) => EmptyState(icon: icon, text: text, action: action, color: AppColors.warning);
}

/// Grey placeholder rows that gently pulse while a list loads, so the screen
/// keeps its shape instead of showing a lone spinner.
class SkeletonList extends StatefulWidget {
  const SkeletonList({super.key, this.rows = 8, this.cover = true});

  final int rows;
  final bool cover;

  @override
  State<SkeletonList> createState() => _SkeletonListState();
}

class _SkeletonListState extends State<SkeletonList> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse.value = 1;
      _pulse.stop();
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget bar(double widthFactor, double height) => FractionallySizedBox(
      widthFactor: widthFactor,
      alignment: Alignment.centerLeft,
      child: Container(
        height: height,
        decoration: BoxDecoration(color: AppColors.surface2, borderRadius: AppRadius.pillAll),
      ),
    );
    return ExcludeSemantics(
      child: FadeTransition(
        opacity: Tween(begin: 0.45, end: 1.0).animate(_pulse),
        child: ListView.builder(
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(AppSpace.xs, AppSpace.xxs + MediaQuery.paddingOf(context).top, AppSpace.xs, 0),
          itemCount: widget.rows,
          itemBuilder: (context, i) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
            child: Row(
              children: [
                if (widget.cover) ...[
                  Container(
                    width: AppSize.coverSm,
                    height: AppSize.coverSm,
                    decoration: BoxDecoration(color: AppColors.surface2, borderRadius: AppRadius.smAll),
                  ),
                  const SizedBox(width: AppSpace.md),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      bar(i.isEven ? 0.55 : 0.4, 12),
                      const SizedBox(height: AppSpace.xs),
                      bar(i.isEven ? 0.3 : 0.38, 10),
                    ],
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

/// The app's own icon, as on the desktop and the home screen.
class AppMark extends StatelessWidget {
  const AppMark({super.key, this.size = AppSize.touch});

  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Image.asset(
      // Over a background gradient: the mark alone, without its dark tile.
      appAppearance.value.background == null ? 'assets/icon/app_icon.png' : 'assets/icon/app_mark.png',
      width: size,
      height: size,
      filterQuality: FilterQuality.medium,
    ),
  );
}

/// Tells [onSize] the size of [child] whenever it changes (after the frame it was laid out in).
class MeasureSize extends SingleChildRenderObjectWidget {
  const MeasureSize({super.key, required this.onSize, super.child});

  final ValueChanged<Size> onSize;

  @override
  RenderObject createRenderObject(BuildContext context) => RenderMeasureSize(onSize);

  @override
  void updateRenderObject(BuildContext context, RenderMeasureSize renderObject) => renderObject.onSize = onSize;
}

class RenderMeasureSize extends RenderProxyBox {
  RenderMeasureSize(this.onSize);

  ValueChanged<Size> onSize;
  Size? _last;

  @override
  void performLayout() {
    super.performLayout();
    if (size == _last) return;
    _last = size;
    final reported = size;
    WidgetsBinding.instance.addPostFrameCallback((_) => onSize(reported));
  }
}
