import 'dart:math';

import '../data/database.dart';

/// Measures how long each queue item is really listened to and saves it to the
/// listening history (synced to the server, used by Historia and Statystyki).
///
/// Time counts only while playing; pauses, seeking and sleep don't add any. An item
/// counts as a play once it has been listened to for 30 s, or half of it if shorter.
/// Listening is saved in stretches of at most [maxStretch], so long recordings land
/// in the right hours of the statistics.
class ListenTracker {
  ListenTracker(this._db, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  static const maxStretch = Duration(minutes: 30);
  static const _saveEvery = Duration(seconds: 30);
  static const _maxStep = Duration(seconds: 10); // longer gaps: the app was asleep

  final AppDatabase _db;
  final DateTime Function() _clock;

  String? _itemUid;
  String? _trackId;
  int? _durationMs;
  int _itemListenedMs = 0;
  bool _itemCounted = false;

  _Stretch? _stretch;
  DateTime? _since; // playing since, null while paused
  DateTime? _savedAt;
  int _counter = 0;
  String? _device;

  /// The current queue item changed (or the queue became empty). [alreadyCounted]: an
  /// item restored from the last session, whose play was counted then.
  Future<void> item(String? itemUid, String? trackId, int? durationMs, {bool alreadyCounted = false}) async {
    if (itemUid == _itemUid && trackId == _trackId) return;
    _take();
    await flush();
    _itemUid = itemUid;
    _trackId = trackId;
    _durationMs = durationMs;
    _itemListenedMs = 0;
    _itemCounted = alreadyCounted;
    _stretch = null;
  }

  Future<void> playing(bool on) async {
    _take();
    _since = on ? _clock() : null;
    if (!on) await flush();
  }

  /// Called often while playing (on position updates).
  Future<void> tick() async {
    final countedNow = _take();
    final stretch = _stretch;
    if (stretch == null) return;
    final now = _clock();
    if (now.difference(stretch.startedAt) >= maxStretch) {
      await flush();
      _stretch = null; // the next one starts with the next tick
    } else if (countedNow || _savedAt == null || now.difference(_savedAt!) >= _saveEvery) {
      await flush();
    }
  }

  /// The same item started again from the beginning (repeat one, or a queue of one on
  /// repeat): each time round is a play of its own.
  Future<void> startedAgain() async {
    _take();
    await flush();
    _itemListenedMs = 0;
    _itemCounted = false;
    _stretch = null;
  }

  /// Count the time played so far and save it now (for "Odśwież").
  Future<void> saveNow() async {
    _take();
    await flush();
  }

  /// Save the current stretch (it is updated in place as it grows).
  Future<void> flush() async {
    final s = _stretch;
    final trackId = _trackId;
    if (s == null || trackId == null || s.listenedMs < 1000) return;
    _savedAt = _clock();
    await _db.saveListen(
      uid: s.uid,
      trackId: trackId,
      startedAtMs: s.startedAt.millisecondsSinceEpoch,
      listenedMs: s.listenedMs,
      counted: s.counted,
    );
  }

  /// Add the time played since the last call. Returns whether the item just became a play.
  bool _take() {
    final since = _since;
    if (since == null || _trackId == null) return false;
    final now = _clock();
    _since = now;
    final step = now.difference(since);
    if (step <= Duration.zero || step > _maxStep) return false;
    final stretch = _stretch ??= _Stretch(_newUid(now.subtract(step)), now.subtract(step));
    stretch.listenedMs += step.inMilliseconds;
    _itemListenedMs += step.inMilliseconds;
    if (!_itemCounted && _itemListenedMs >= _threshold) {
      _itemCounted = true;
      stretch.counted = true;
      return true;
    }
    return false;
  }

  int get _threshold => _durationMs == null || _durationMs! <= 0 ? 30000 : min(30000, _durationMs! ~/ 2);

  String _newUid(DateTime at) {
    _device ??= 'x${Random().nextInt(1 << 32).toRadixString(16)}';
    return '$_device-${at.millisecondsSinceEpoch}-${_counter++}';
  }

  /// Use this device's id in play ids (set once the database is ready).
  set device(String id) => _device = id;
}

class _Stretch {
  _Stretch(this.uid, this.startedAt);

  final String uid;
  final DateTime startedAt;
  int listenedMs = 0;
  bool counted = false;
}
