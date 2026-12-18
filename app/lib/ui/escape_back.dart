import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Esc goes back, like the back button: it closes the open window or menu first,
/// otherwise the open page. Wrap the app's navigator in it (MaterialApp.builder).
class EscapeGoesBack extends StatelessWidget {
  const EscapeGoesBack({super.key, required this.navigator, required this.child});

  final GlobalKey<NavigatorState> navigator;
  final Widget child;

  @override
  Widget build(BuildContext context) => Focus(
        autofocus: true,
        debugLabel: 'Esc goes back',
        onKeyEvent: (node, event) {
          if (event is! KeyDownEvent || event.logicalKey != LogicalKeyboardKey.escape) return KeyEventResult.ignored;
          navigator.currentState?.maybePop();
          return KeyEventResult.handled;
        },
        child: child,
      );
}
