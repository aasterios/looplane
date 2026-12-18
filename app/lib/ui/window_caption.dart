import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'appearance.dart';
import 'theme.dart';

/// The window's own title bar on Windows, in place of the system one (the runner leaves it
/// out): see-through, so the page's background goes right up to the top edge. Drag it to
/// move the window, double-click it to maximise; minimise, maximise and close on the right;
/// its top edge resizes the window.
class WindowCaption extends StatefulWidget {
  const WindowCaption({super.key, required this.child});

  final Widget child;

  static const double height = 32;

  /// Only in the Windows app, not in tests.
  static final bool shown = !kIsWeb && Platform.isWindows && !Platform.environment.containsKey('FLUTTER_TEST');

  static const _channel = MethodChannel('looplane/window');

  @override
  State<WindowCaption> createState() => _WindowCaptionState();
}

class _WindowCaptionState extends State<WindowCaption> {
  bool _maximized = false;

  @override
  void initState() {
    super.initState();
    if (!WindowCaption.shown) return;
    WindowCaption._channel.setMethodCallHandler((call) async {
      if (call.method == 'maximized' && mounted) setState(() => _maximized = call.arguments == true);
    });
    WindowCaption._channel.invokeMethod<bool>('isMaximized').then((on) {
      if (mounted) setState(() => _maximized = on ?? false);
    }, onError: (_) {});
  }

  void _call(String method, [Object? argument]) =>
      WindowCaption._channel.invokeMethod<void>(method, argument).catchError((_) {});

  @override
  Widget build(BuildContext context) {
    if (!WindowCaption.shown) return widget.child;
    return Column(
      children: [
        Container(
          height: WindowCaption.height,
          // Over a gradient the gradient itself; otherwise the page's colour. A thin line under
          // it, the same as the menu's beside the pages, so the two meet.
          decoration: BoxDecoration(
            color: appAppearance.value.background == null ? AppColors.background : Colors.transparent,
            border: Border(bottom: BorderSide(color: kEdgeLine)),
          ),
          child: Stack(
            children: [
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onPanStart: (_) => _call('drag'),
                      onDoubleTap: () => _call('toggleMaximize'),
                    ),
                  ),
                  _CaptionButton(icon: Icons.remove, tooltip: 'Minimize', onTap: () => _call('minimize')),
                  _CaptionButton(
                    icon: _maximized ? Icons.filter_none : Icons.crop_square,
                    iconSize: _maximized ? 13 : 15,
                    tooltip: _maximized ? 'Restore' : 'Maximize',
                    onTap: () => _call('toggleMaximize'),
                  ),
                  _CaptionButton(icon: Icons.close, tooltip: 'Close', close: true, onTap: () => _call('close')),
                ],
              ),
              // The top edge resizes the window (not when maximised); corners resize both ways.
              if (!_maximized) ...[
                Positioned(left: 8, right: 8, top: 0, height: 4, child: _edge('top', SystemMouseCursors.resizeUp)),
                Positioned(left: 0, top: 0, width: 8, height: 8, child: _edge('topLeft', SystemMouseCursors.resizeUpLeft)),
                Positioned(right: 0, top: 0, width: 8, height: 8, child: _edge('topRight', SystemMouseCursors.resizeUpRight)),
              ],
            ],
          ),
        ),
        Expanded(child: widget.child),
      ],
    );
  }

  Widget _edge(String edge, MouseCursor cursor) => MouseRegion(
        cursor: cursor,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanStart: (_) => _call('resize', edge),
        ),
      );
}

class _CaptionButton extends StatefulWidget {
  const _CaptionButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.iconSize = 16,
    this.close = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final double iconSize;

  /// Red on hover, as Windows does.
  final bool close;

  @override
  State<_CaptionButton> createState() => _CaptionButtonState();
}

class _CaptionButtonState extends State<_CaptionButton> {
  bool _hover = false;
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final Color background;
    if (widget.close) {
      background = _down ? const Color(0xFF94141C) : (_hover ? const Color(0xFFC42B1C) : Colors.transparent);
    } else {
      background = _down ? const Color(0x26FFFFFF) : (_hover ? const Color(0x14FFFFFF) : Colors.transparent);
    }
    return Semantics(
      button: true,
      label: widget.tooltip,
      child: MouseRegion(
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = _down = false),
        child: GestureDetector(
          onTapDown: (_) => setState(() => _down = true),
          onTapCancel: () => setState(() => _down = false),
          onTap: () {
            setState(() => _down = false);
            widget.onTap();
          },
          child: Container(
            width: 46,
            height: WindowCaption.height,
            color: background,
            alignment: Alignment.center,
            child: Icon(
              widget.icon,
              size: widget.iconSize,
              color: widget.close && _hover ? Colors.white : AppColors.textMuted,
            ),
          ),
        ),
      ),
    );
  }
}

/// The thin line round the page area: under the window's caption and beside the menu. A
/// little stronger over a gradient, where a faint one is lost.
Color get kEdgeLine => AppColors.edgeLine;
