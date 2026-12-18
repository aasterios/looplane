import 'dart:async';

import 'package:flutter/widgets.dart';

import 'track_actions.dart';

/// Hold a row, then slide up or down: every row passed gets selected (or, when the
/// held row was already selected, unselected). Near the top or bottom edge the list
/// scrolls on by itself. Holding without sliding works like before: one row.
///
/// Wrap the list in [DragSelect] and each row in [DragSelectRow]; the rows' own
/// long press must be off, or it wins over this one.
class DragSelect extends StatefulWidget {
  const DragSelect({super.key, required this.selection, required this.child});

  final Selection selection;
  final Widget child;

  @override
  State<DragSelect> createState() => _DragSelectState();
}

class _DragSelectState extends State<DragSelect> {
  static const _edge = 56.0; // how close to an edge scrolling starts
  static const _maxStep = 18.0; // pixels per frame at the very edge

  final _rows = <_DragSelectRowState>{};
  Offset? _pointer;
  Timer? _scroller;

  int? _rowAt(Offset global) {
    for (final row in _rows) {
      if (!row.mounted) continue;
      final box = row.context.findRenderObject() as RenderBox?;
      if (box == null || !box.attached || !box.hasSize) continue;
      // A row kept off screen (scrolled away) has no position: skip it.
      final topLeft = box.localToGlobal(Offset.zero);
      if (topLeft.isFinite && (topLeft & box.size).contains(global)) return row.widget.index;
    }
    return null;
  }

  void _start(LongPressStartDetails details) {
    final i = _rowAt(details.globalPosition);
    if (i == null) return;
    _pointer = details.globalPosition;
    widget.selection.dragStart(i);
    _scroller = Timer.periodic(const Duration(milliseconds: 16), (_) => _scroll());
  }

  void _move(LongPressMoveUpdateDetails details) {
    if (_pointer == null) return;
    _pointer = details.globalPosition;
    _follow();
  }

  void _end() {
    _scroller?.cancel();
    _scroller = null;
    if (_pointer == null) return;
    _pointer = null;
    widget.selection.dragEnd();
  }

  void _follow() {
    final i = _rowAt(_pointer!);
    if (i != null) widget.selection.dragTo(i);
  }

  void _scroll() {
    final pointer = _pointer;
    final box = context.findRenderObject() as RenderBox?;
    if (pointer == null || box == null || _rows.isEmpty) return;
    final y = box.globalToLocal(pointer).dy;
    final double step;
    if (y < _edge) {
      step = -_maxStep * (1 - (y / _edge).clamp(0.0, 1.0));
    } else if (y > box.size.height - _edge) {
      step = _maxStep * (1 - ((box.size.height - y) / _edge).clamp(0.0, 1.0));
    } else {
      return;
    }
    final position = Scrollable.maybeOf(_rows.first.context)?.position;
    if (position == null) return;
    final to = (position.pixels + step).clamp(position.minScrollExtent, position.maxScrollExtent);
    if (to == position.pixels) return;
    position.jumpTo(to);
    // The rows under the finger change as the list moves; look again after layout.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_pointer != null) _follow();
    });
  }

  @override
  void dispose() {
    _scroller?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    onLongPressStart: _start,
    onLongPressMoveUpdate: _move,
    onLongPressEnd: (_) => _end(),
    onLongPressCancel: _end,
    child: _Scope(state: this, child: widget.child),
  );
}

class _Scope extends InheritedWidget {
  const _Scope({required this.state, required super.child});

  final _DragSelectState state;

  @override
  bool updateShouldNotify(_Scope old) => old.state != state;
}

/// One row of a [DragSelect] list.
class DragSelectRow extends StatefulWidget {
  const DragSelectRow({super.key, required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  State<DragSelectRow> createState() => _DragSelectRowState();
}

class _DragSelectRowState extends State<DragSelectRow> {
  _DragSelectState? _owner;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final owner = context.dependOnInheritedWidgetOfExactType<_Scope>()?.state;
    if (owner == _owner) return;
    _owner?._rows.remove(this);
    _owner = owner?.._rows.add(this);
  }

  @override
  void dispose() {
    _owner?._rows.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
