import 'dart:io' show Platform;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../services.dart';

/// Keyboard shortcuts on a PC (Windows, Linux, macOS); a phone has none.
bool get keyboardShortcuts => !Platform.isAndroid && !Platform.isIOS;

/// A text field has the focus: the keys are its own (a space, Ctrl+← to jump a word).
bool _typing() {
  final focused = FocusManager.instance.primaryFocus?.context;
  if (focused == null) return false;
  return focused.widget is EditableText || focused.findAncestorWidgetOfExactType<EditableText>() != null;
}

/// A button or other control has the keyboard focus: Space presses it, not play/pause.
bool _controlFocused() {
  final node = FocusManager.instance.primaryFocus;
  return node != null && node is! FocusScopeNode && node.context?.widget is! AppKeys;
}

bool get _ctrl => HardwareKeyboard.instance.isControlPressed || HardwareKeyboard.instance.isMetaPressed;

/// The shortcuts that work on every screen, listed in Settings › How to use:
/// - Space: play / pause
/// - Ctrl+→ / Ctrl+←: next / previous song
/// - Ctrl+↑ / Ctrl+↓: louder / quieter
/// - Ctrl+F: search
/// - Ctrl+L: add the playing song to Favourites (or take it out)
class AppKeys extends StatefulWidget {
  const AppKeys({super.key, required this.onSearch, required this.child});

  final VoidCallback onSearch;
  final Widget child;

  @override
  State<AppKeys> createState() => _AppKeysState();
}

class _AppKeysState extends State<AppKeys> {
  @override
  void initState() {
    super.initState();
    if (keyboardShortcuts) HardwareKeyboard.instance.addHandler(_key);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_key);
    super.dispose();
  }

  bool _key(KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return false;
    if (!mounted || _typing()) return false;
    final services = Services.of(context);
    final player = services.player;
    final key = event.logicalKey;
    if (!_ctrl) {
      if (key != LogicalKeyboardKey.space || event is KeyRepeatEvent || _controlFocused()) return false;
      player.playbackState.value.playing ? player.pause() : player.play();
      return true;
    }
    if (key == LogicalKeyboardKey.arrowRight && event is KeyDownEvent) {
      player.skipToNext();
    } else if (key == LogicalKeyboardKey.arrowLeft && event is KeyDownEvent) {
      player.skipToPrevious();
    } else if (key == LogicalKeyboardKey.arrowUp) {
      player.setVolume((player.volume + 0.05).clamp(0.0, 1.0));
    } else if (key == LogicalKeyboardKey.arrowDown) {
      player.setVolume((player.volume - 0.05).clamp(0.0, 1.0));
    } else if (key == LogicalKeyboardKey.keyF && event is KeyDownEvent) {
      widget.onSearch();
    } else if (key == LogicalKeyboardKey.keyL && event is KeyDownEvent) {
      final id = player.mediaItem.value?.extras?['trackId'] as String?;
      if (id == null) return false;
      services.db.watchFavoriteIds().first.then((favs) => services.sync.setFavorite([id], !favs.contains(id)));
    } else {
      return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Ctrl+A and Delete for a list of songs, while it is the page on screen.
class ListKeys extends StatefulWidget {
  const ListKeys({super.key, required this.onSelectAll, this.onDelete, required this.child});

  final VoidCallback onSelectAll;

  /// Delete: the selected rows (null: the key does nothing here).
  final VoidCallback? onDelete;
  final Widget child;

  @override
  State<ListKeys> createState() => _ListKeysState();
}

class _ListKeysState extends State<ListKeys> {
  @override
  void initState() {
    super.initState();
    if (keyboardShortcuts) HardwareKeyboard.instance.addHandler(_key);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_key);
    super.dispose();
  }

  /// This list is what the user sees: its tab is open and no page lies over it.
  bool get _onScreen =>
      mounted && TickerMode.valuesOf(context).enabled && (ModalRoute.of(context)?.isCurrent ?? true);

  bool _key(KeyEvent event) {
    if (event is! KeyDownEvent || !_onScreen || _typing()) return false;
    if (_ctrl && event.logicalKey == LogicalKeyboardKey.keyA) {
      widget.onSelectAll();
      return true;
    }
    if (!_ctrl && event.logicalKey == LogicalKeyboardKey.delete && widget.onDelete != null) {
      widget.onDelete!();
      return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
