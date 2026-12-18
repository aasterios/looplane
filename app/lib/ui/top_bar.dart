import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'theme.dart';

/// The top bar of every page. With the plain background it is an ordinary [AppBar]. Over a
/// background gradient it is see-through: back, the title and the buttons stand on the
/// gradient with nothing behind them.
///
/// A tab's own page is a section header: its [icon] in a soft accent circle, the name, and
/// under it one quiet line about what is in it ([subtitle], e.g. "2,431 songs · Newest first").
class AppTopBar extends StatelessWidget implements PreferredSizeWidget {
  const AppTopBar({
    super.key,
    this.leading,
    this.title,
    this.actions,
    this.backgroundColor,
    this.foregroundColor,
    this.iconTheme,
    this.actionsIconTheme,
    this.icon,
    this.subtitle,
  });

  final Widget? leading;
  final Widget? title;
  final List<Widget>? actions;

  /// The bar's colour on the plain background (left out over a gradient).
  final Color? backgroundColor;
  final Color? foregroundColor;
  final IconThemeData? iconTheme;
  final IconThemeData? actionsIconTheme;

  /// The section's icon, the same as in the menu; shown before the name.
  final IconData? icon;

  /// One line under the name; changes cross-fade.
  final Widget? subtitle;


  /// As the theme's bar.
  static const double height = 64;

  /// A section header, with room for the icon and the line under the name.
  static const double headerHeight = 76;

  bool get _header => icon != null || subtitle != null;

  @override
  Size get preferredSize => Size.fromHeight(_header ? headerHeight : height);

  @override
  Widget build(BuildContext context) {
    final overGradient = appAppearance.value.background != null;
    return AppBar(
      leading: leading,
      title: _header ? _heading(context) : title,
      actions: [...?actions, if (_header) const SizedBox(width: AppSpace.xs)],
      // The selection bar's colour would cut a band out of the gradient: left out there.
      backgroundColor: overGradient ? Colors.transparent : backgroundColor,
      foregroundColor: foregroundColor,
      iconTheme: iconTheme,
      actionsIconTheme: actionsIconTheme,
      toolbarHeight: _header ? headerHeight : null,
    );
  }

  Widget _heading(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(
      children: [
        if (icon != null) ...[
          _SectionBadge(icon: icon!),
          const SizedBox(width: AppSpace.sm),
        ],
        Flexible(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DefaultTextStyle.merge(
                style: text.headlineSmall!.copyWith(fontSize: 24, fontWeight: FontWeight.w700, height: 1.15),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                child: title ?? const SizedBox.shrink(),
              ),
              if (subtitle != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: DefaultTextStyle.merge(
                    style: text.bodySmall!.copyWith(color: AppColors.textMuted, height: 1.3),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    child: AnimatedSwitcher(
                      duration: AppMotion.of(context, AppMotion.fast),
                      layoutBuilder: (current, previous) =>
                          Stack(alignment: Alignment.centerLeft, children: [...previous, ?current]),
                      child: subtitle,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The section's icon in a soft circle of the accent colour, with a faint ring.
class _SectionBadge extends StatelessWidget {
  const _SectionBadge({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.accent.withValues(alpha: 0.28), AppColors.accent.withValues(alpha: 0.10)],
          ),
          border: Border.all(color: AppColors.accent.withValues(alpha: 0.35)),
        ),
        child: Icon(icon, size: 22, color: AppColors.accent),
      );
}

/// A section's page whose top bar slides away while its list is scrolled down and comes back
/// when it is scrolled up (or reaches the top). The bar lies over the page, which is laid out
/// once, as if the bar were there (top padding), and never again for it: the bar follows the
/// scroll, a little slower, so the list moves only as far as it is scrolled. When the scroll
/// stops, a bar halfway gone goes on or comes back. What stood under the bar (a search field)
/// rides along with it ([RideWithBar]), into its place and back. The bar stays while
/// [keepShown] (selecting).
class HidingTopBar extends StatefulWidget {
  const HidingTopBar({super.key, required this.bar, required this.child, this.keepShown = false});

  final PreferredSizeWidget bar;
  final Widget child;
  final bool keepShown;

  /// How far the nearest bar has gone up, in pixels; null with no hiding bar above.
  static ValueListenable<double>? goneOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Gone>()?.gone;

  @override
  State<HidingTopBar> createState() => _HidingTopBarState();
}

class _Gone extends InheritedWidget {
  const _Gone({required this.gone, required super.child});

  final ValueListenable<double> gone;

  @override
  bool updateShouldNotify(_Gone old) => gone != old.gone;
}

class _HidingTopBarState extends State<HidingTopBar> with SingleTickerProviderStateMixin {
  /// 0 shown, 1 gone.
  late final AnimationController _away = AnimationController(vsync: this, duration: const Duration(milliseconds: 200));
  late final _GonePixels _gone = _GonePixels(_away, () => _height);

  /// The bar moves at this share of the scroll, so a small nudge of the list leaves it be.
  static const _follow = .45;

  double get _height => widget.bar.preferredSize.height;

  @override
  void didUpdateWidget(HidingTopBar old) {
    super.didUpdateWidget(old);
    if (widget.keepShown && _away.value != 0) _settle(0);
  }

  @override
  void dispose() {
    _gone.dispose();
    _away.dispose();
    super.dispose();
  }

  void _settle(double to) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _away.value = to;
    } else {
      _away.animateTo(to, curve: Curves.easeOutCubic);
    }
  }

  bool _onScroll(ScrollNotification n) {
    final metrics = n.metrics;
    if (metrics.axis != Axis.vertical) return false;
    final scrolled = math.max(0.0, metrics.pixels - metrics.minScrollExtent);
    if (n is ScrollUpdateNotification) {
      final delta = n.scrollDelta ?? 0;
      if (widget.keepShown || delta == 0) return false;
      _away.stop();
      var gone = (_away.value * _height + delta * _follow).clamp(0.0, _height);
      // near the top the bar is never further gone than the list is scrolled
      gone = math.min(gone, scrolled);
      _away.value = gone / _height;
    } else if (n is ScrollEndNotification && !widget.keepShown) {
      final v = _away.value;
      if (v > 0 && v < 1) _settle(v > .5 && scrolled >= _height ? 1 : 0);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final top = media.padding.top;
    final overGradient = appAppearance.value.background != null;
    // What lies under the bar while the list scrolls on under it: the page's own background.
    Widget backed(Widget child) =>
        overGradient ? AppBackdrop(child: child) : ColoredBox(color: AppColors.background, child: child);
    final bar = MediaQuery.removePadding(
      context: context,
      removeTop: true,
      child: SizedBox(height: _height, child: widget.bar),
    );
    return _Gone(
      gone: _gone,
      child: Stack(
        children: [
          Positioned.fill(
            child: MediaQuery(
              data: media.copyWith(padding: media.padding.copyWith(top: top + _height)),
              child: NotificationListener<ScrollNotification>(onNotification: _onScroll, child: widget.child),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: top,
            child: AnimatedBuilder(
              animation: _away,
              child: backed(bar),
              // Gone, the bar is kept (offstage), not thrown away: built anew it read its
              // subtitle again (on Statistics every play), and the first step back stuttered.
              // It slides only: fading it as well drew it into a layer of its own each frame.
              builder: (context, child) => Offstage(
                offstage: _away.value == 1,
                child: Transform.translate(offset: Offset(0, -_away.value * _height), child: child),
              ),
            ),
          ),
          // the status bar's room stays covered; only the bar goes
          if (top > 0)
            Positioned(left: 0, right: 0, top: 0, height: top, child: backed(const SizedBox.expand())),
        ],
      ),
    );
  }
}

class _GonePixels extends ChangeNotifier implements ValueListenable<double> {
  _GonePixels(this._away, this._height) {
    _away.addListener(notifyListeners);
  }

  final Animation<double> _away;
  final double Function() _height;

  @override
  double get value => _away.value * _height();

  @override
  void dispose() {
    _away.removeListener(notifyListeners);
    super.dispose();
  }
}

/// What stands under a [HidingTopBar] and rides up with it into its place.
class RideWithBar extends StatelessWidget {
  const RideWithBar({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final gone = HidingTopBar.goneOf(context);
    if (gone == null) return child;
    return ValueListenableBuilder<double>(
      valueListenable: gone,
      child: child,
      builder: (context, px, child) => Transform.translate(offset: Offset(0, -px), child: child),
    );
  }
}
