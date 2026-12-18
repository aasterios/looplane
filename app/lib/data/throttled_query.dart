import 'dart:async';

/// A live query that runs again when its tables change, but at most once per [gap]: a change
/// soon after a run waits until the gap is over, and several changes in that time make one run.
/// Like drift's own streams, any number may listen, and a new listener gets the latest result
/// at once.
///
/// For queries that read a whole table (every listen, for statistics) while that table is
/// written often (the listening being saved every 30 seconds while music plays).
class ThrottledQuery<T> {
  ThrottledQuery({required this._changes, required this._load, required this.gap});

  final Stream<Object?> Function() _changes;
  final Future<T> Function() _load;
  final Duration gap;

  final _listeners = <MultiStreamController<T>>{};
  StreamSubscription<Object?>? _watching;
  Timer? _waiting;
  final _sinceRun = Stopwatch();
  bool _running = false;
  bool _changedWhileRunning = false;
  bool _hasResult = false;
  late T _result;

  late final Stream<T> stream = Stream<T>.multi((listener) {
    _listeners.add(listener);
    if (_hasResult) listener.add(_result);
    listener.onCancel = () {
      _listeners.remove(listener);
      if (_listeners.isEmpty) _stop();
    };
    if (_watching == null) {
      _watching = _changes().listen((_) => _changed());
      unawaited(_run());
    }
  }, isBroadcast: true);

  void _changed() {
    if (_running) {
      _changedWhileRunning = true;
      return;
    }
    if (_waiting != null) return;
    final wait = gap - _sinceRun.elapsed;
    if (!_sinceRun.isRunning || wait <= Duration.zero) {
      unawaited(_run());
    } else {
      _waiting = Timer(wait, () {
        _waiting = null;
        unawaited(_run());
      });
    }
  }

  Future<void> _run() async {
    _running = true;
    _sinceRun
      ..reset()
      ..start();
    try {
      final result = await _load();
      _result = result;
      _hasResult = true;
      for (final listener in _listeners.toList()) {
        listener.add(result);
      }
    } catch (e, s) {
      for (final listener in _listeners.toList()) {
        listener.addError(e, s);
      }
    } finally {
      _running = false;
      if (_changedWhileRunning) {
        _changedWhileRunning = false;
        if (_watching != null) _changed();
      }
    }
  }

  void _stop() {
    _watching?.cancel();
    _watching = null;
    _waiting?.cancel();
    _waiting = null;
  }
}
