import 'dart:math';

/// One slot in the play queue. The same track may sit in the queue twice,
/// so each slot has its own [uid].
class QueueEntry {
  const QueueEntry(this.uid, this.trackId);

  final String uid;
  final String trackId;

  @override
  bool operator ==(Object other) => other is QueueEntry && other.uid == uid && other.trackId == trackId;

  @override
  int get hashCode => Object.hash(uid, trackId);

  @override
  String toString() => 'QueueEntry($uid, $trackId)';
}

enum QueueRepeat { off, all, one }

/// A change to apply to the audio player's playlist so it mirrors [PlayQueue.items].
sealed class QueueEdit {
  const QueueEdit();
}

/// Load a whole new playlist and start at [index].
class ReplaceEdit extends QueueEdit {
  const ReplaceEdit(this.entries, this.index);
  final List<QueueEntry> entries;
  final int index;
}

class InsertEdit extends QueueEdit {
  const InsertEdit(this.at, this.entries);
  final int at;
  final List<QueueEntry> entries;
}

/// Remove items [start, end).
class RemoveRangeEdit extends QueueEdit {
  const RemoveRangeEdit(this.start, this.end);
  final int start;
  final int end;
}

class MoveEdit extends QueueEdit {
  const MoveEdit(this.from, this.to);
  final int from;
  final int to;
}

/// Applies edits to a plain list. Used by tests, and documents the edit semantics.
List<T> applyEdits<T>(List<T> list, List<QueueEdit> edits, T Function(QueueEntry) convert) {
  final out = List<T>.of(list);
  for (final edit in edits) {
    switch (edit) {
      case ReplaceEdit(:final entries):
        out
          ..clear()
          ..addAll(entries.map(convert));
      case InsertEdit(:final at, :final entries):
        out.insertAll(at, entries.map(convert));
      case RemoveRangeEdit(:final start, :final end):
        out.removeRange(start, end);
      case MoveEdit(:final from, :final to):
        out.insert(to, out.removeAt(from));
    }
  }
  return out;
}

/// The play queue, in play order.
///
/// Shuffle works like in most music apps: it physically reorders the *upcoming*
/// items (played ones and the current one stay put), so the audio player always
/// plays [items] front to back and "play next" really plays next, even when
/// shuffled. Turning shuffle off restores the original order around the current item.
///
/// Every mutating method returns the [QueueEdit]s that bring the player's playlist
/// in line without interrupting the current item (except [load]).
class PlayQueue {
  PlayQueue({Random? random}) : _random = random ?? Random();

  final Random _random;
  List<QueueEntry> _items = [];
  List<QueueEntry> _original = [];
  int _index = -1;
  bool _shuffled = false;
  QueueRepeat repeat = QueueRepeat.off;

  List<QueueEntry> get items => List.unmodifiable(_items);
  int get length => _items.length;
  bool get isEmpty => _items.isEmpty;
  int get index => _index;
  bool get shuffled => _shuffled;
  QueueEntry? get current => _index >= 0 && _index < _items.length ? _items[_index] : null;

  /// Replace the queue. With [shuffle], [start] plays first and the rest is shuffled.
  List<QueueEdit> load(List<QueueEntry> entries, {int start = 0, bool shuffle = false}) {
    _original = List.of(entries);
    _shuffled = shuffle && entries.isNotEmpty;
    if (entries.isEmpty) {
      _items = [];
      _index = -1;
    } else {
      start = start.clamp(0, entries.length - 1);
      if (_shuffled) {
        final first = entries[start];
        final rest = List.of(entries)..removeAt(start);
        rest.shuffle(_random);
        _items = [first, ...rest];
        _index = 0;
      } else {
        _items = List.of(entries);
        _index = start;
      }
    }
    return [ReplaceEdit(List.of(_items), _index)];
  }

  /// Restore a saved queue as it was (no reshuffling).
  void restore({
    required List<QueueEntry> items,
    required List<QueueEntry> original,
    required int index,
    required bool shuffled,
    required QueueRepeat repeat,
  }) {
    _items = List.of(items);
    _original = original.isEmpty ? List.of(items) : List.of(original);
    _index = items.isEmpty ? -1 : index.clamp(0, items.length - 1);
    _shuffled = shuffled;
    this.repeat = repeat;
  }

  List<QueueEntry> get originalOrder => List.unmodifiable(_original);

  List<QueueEdit> setShuffle(bool on) {
    if (on == _shuffled) return const [];
    _shuffled = on;
    if (_items.isEmpty) return const [];

    if (on) {
      _original = List.of(_items);
      final upcoming = _items.sublist(_index + 1)..shuffle(_random);
      final edits = <QueueEdit>[];
      if (upcoming.isNotEmpty) {
        edits
          ..add(RemoveRangeEdit(_index + 1, _items.length))
          ..add(InsertEdit(_index + 1, upcoming));
      }
      _items = [..._items.sublist(0, _index + 1), ...upcoming];
      return edits;
    }

    // Shuffle off: everything returns to its original place around the current item.
    final current = _items[_index];
    final known = _original.map((e) => e.uid).toSet();
    // Items added while shuffled and not yet in the original order are kept at the end.
    final order = [..._original, ..._items.where((e) => !known.contains(e.uid))];
    final present = _items.map((e) => e.uid).toSet();
    order.removeWhere((e) => !present.contains(e.uid));
    final pos = order.indexWhere((e) => e.uid == current.uid);
    final before = order.sublist(0, pos);
    final after = order.sublist(pos + 1);

    final edits = <QueueEdit>[];
    if (_index + 1 < _items.length) edits.add(RemoveRangeEdit(_index + 1, _items.length));
    if (_index > 0) edits.add(RemoveRangeEdit(0, _index));
    if (before.isNotEmpty) edits.add(InsertEdit(0, before));
    if (after.isNotEmpty) edits.add(InsertEdit(before.length + 1, after));

    _items = order;
    _original = List.of(order);
    _index = pos;
    return edits;
  }

  /// Insert right after the current item.
  List<QueueEdit> playNext(List<QueueEntry> entries) {
    if (entries.isEmpty) return const [];
    if (_items.isEmpty) return load(entries);
    final at = _index + 1;
    _items.insertAll(at, entries);
    final cur = _original.indexWhere((e) => e.uid == _items[_index].uid);
    _original.insertAll(cur < 0 ? _original.length : cur + 1, entries);
    return [InsertEdit(at, List.of(entries))];
  }

  /// Append to the end of the queue.
  List<QueueEdit> add(List<QueueEntry> entries) {
    if (entries.isEmpty) return const [];
    if (_items.isEmpty) return load(entries);
    final at = _items.length;
    _items.addAll(entries);
    _original.addAll(entries);
    return [InsertEdit(at, List.of(entries))];
  }

  /// Move an item; [to] is the final index of the moved item.
  List<QueueEdit> move(int from, int to) {
    if (from == to || from < 0 || to < 0 || from >= _items.length || to >= _items.length) return const [];
    final entry = _items.removeAt(from);
    _items.insert(to, entry);
    if (from == _index) {
      _index = to;
    } else if (from < _index && to >= _index) {
      _index -= 1;
    } else if (from > _index && to <= _index) {
      _index += 1;
    }
    if (!_shuffled) _original = List.of(_items);
    return [MoveEdit(from, to)];
  }

  /// Remove an item other than the current one.
  List<QueueEdit> removeAt(int i) {
    if (i < 0 || i >= _items.length || i == _index) return const [];
    final removed = _items.removeAt(i);
    _original.removeWhere((e) => e.uid == removed.uid);
    if (i < _index) _index -= 1;
    return [RemoveRangeEdit(i, i + 1)];
  }

  /// Called when the player moves to another item by itself (track ended, skip).
  void syncIndex(int? playerIndex) {
    if (playerIndex != null && playerIndex >= 0 && playerIndex < _items.length) {
      _index = playerIndex;
    }
  }
}
