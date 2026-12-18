import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

import '../data/database.dart';
import '../logic/collections.dart';
import '../net/server_api.dart';
import '../net/server_connection.dart';
import 'sync_engine.dart';
import '../l10n/l10n.dart';

enum SyncState { idle, syncing, waitingForWifi, failed }

/// Decides when to sync: when the server becomes reachable, every few minutes
/// while it is, when the network changes, after a download, and on request.
class SyncController extends ChangeNotifier {
  SyncController(this.engine, this._connection, this._db);

  static const wifiOnlyKey = 'sync_wifi_only';
  static const lastSyncKey = 'sync_last_ms';
  static const pendingKey = 'pending_playlists';
  static const pendingMaxAge = Duration(days: 3);
  static const _interval = Duration(minutes: 5);

  final SyncEngine engine;
  final ServerConnection _connection;
  final AppDatabase _db;
  final _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _networkSub;
  Timer? _timer;
  StreamSubscription<int>? _playsSub;
  Timer? _playsTimer;
  bool _wasOnline = false;
  bool _again = false;

  SyncState state = SyncState.idle;
  SyncProgress progress = const SyncProgress();
  Object? _lastFailure;

  /// Why the last sync failed, worded when shown.
  String? get lastError => _lastFailure == null ? null : friendlyError(_lastFailure!);
  DateTime? lastSync;
  SyncResult? lastResult;

  bool get busy => state == SyncState.syncing;

  Future<void> start() async {
    final last = int.tryParse(await _db.getSetting(lastSyncKey) ?? '');
    if (last != null) lastSync = DateTime.fromMillisecondsSinceEpoch(last);
    _connection.addListener(_onConnection);
    _networkSub = _connectivity.onConnectivityChanged.listen((_) {
      // The network changed: see whether the server is reachable now.
      unawaited(_connection.check());
    });
    _timer = Timer.periodic(_interval, (_) {
      if (_connection.isOnline) unawaited(syncNow());
    });
    // New plays go to the server within half a minute, not with the next full sync.
    _playsSub = _db.watchUnsyncedListenCount().listen((waiting) {
      if (waiting > 0) _playsTimer ??= Timer(_playsDelay, _sendPlays);
    });
    _onConnection();
  }

  static const _playsDelay = Duration(seconds: 20);

  Future<void> _sendPlays() async {
    _playsTimer = null;
    final api = _connection.api;
    if (api == null || !_connection.isOnline) return; // the next full sync sends them
    if (busy) {
      _playsTimer ??= Timer(_playsDelay, _sendPlays);
      return;
    }
    try {
      await engine.sendPlays(api);
    } catch (_) {
      // Not sent now: the next full sync tries again.
    }
  }

  void _onConnection() {
    final online = _connection.isOnline;
    if (online && !_wasOnline) unawaited(syncNow());
    _wasOnline = online;
  }

  Future<bool> _filesAllowed() async {
    if (engine.sharedFolder) return true;
    if ((await _db.getSetting(wifiOnlyKey) ?? 'true') != 'true') return true;
    final types = await _connectivity.checkConnectivity();
    return types.contains(ConnectivityResult.wifi) || types.contains(ConnectivityResult.ethernet);
  }

  /// Run a sync now; if one is running, run another right after it.
  Future<void> syncNow() async {
    if (busy) {
      _again = true;
      return;
    }
    final api = _connection.api;
    if (api == null || !_connection.isOnline) return;
    state = SyncState.syncing;
    progress = const SyncProgress(phase: SyncPhase.connecting);
    notifyListeners();
    try {
      final result = await engine.run(api, files: await _filesAllowed(), onProgress: (p) {
        progress = p;
        notifyListeners();
      });
      lastResult = result;
      _lastFailure = null;
      lastSync = DateTime.now();
      await _db.putSetting(lastSyncKey, '${lastSync!.millisecondsSinceEpoch}');
      state = result.filesSkipped ? SyncState.waitingForWifi : SyncState.idle;
      if (await fillPendingPlaylists()) _again = true; // send the grown playlists
      if (result.downloaded > 0 || result.failed > 0) {
        await _db.log(result.failed > 0 ? 'error' : 'info',
            'Synchronizacja: pobrano ${result.downloaded} plików${result.failed > 0 ? ', nieudane: ${result.failed}' : ''}.');
      }
    } on OfflineException {
      state = SyncState.idle;
      unawaited(_connection.check());
    } catch (e) {
      state = SyncState.failed;
      _lastFailure = e;
      await _db.log('error', 'Synchronizacja nie powiodła się: $lastError');
    }
    progress = const SyncProgress();
    notifyListeners();
    if (_again) {
      _again = false;
      unawaited(syncNow());
    }
  }

  /// Delete tracks everywhere and tell the server as soon as possible.
  Future<void> deleteTracks(Iterable<String> trackIds) async {
    for (final id in trackIds.toSet()) {
      await engine.deleteTrackEverywhere(id);
    }
    notifyListeners();
    unawaited(syncNow());
  }

  Future<void> deleteTrack(String trackId) => deleteTracks([trackId]);

  // -- playlists (saved here at once, sent to the server on the next sync) --------------

  /// A playlist imported from elsewhere: created now with the tracks already in the
  /// library; the rest join it in the original order as the server downloads them.
  Future<String> createImportedPlaylist(String name, List<String> desired) async {
    final present = <String>[];
    for (final id in desired) {
      if (await _db.trackById(id) != null) present.add(id);
    }
    final id = await createPlaylist(name, present);
    final waiting = desired.where((t) => !present.contains(t)).toList();
    if (waiting.isNotEmpty) {
      final pending = await _pending();
      pending.add({
        'id': id,
        'desired': desired,
        'waiting': waiting,
        'since': DateTime.now().millisecondsSinceEpoch,
      });
      await _db.putSetting(pendingKey, jsonEncode(pending));
    }
    return id;
  }

  Future<List<Map<String, dynamic>>> _pending() async {
    try {
      return [
        for (final p in jsonDecode(await _db.getSetting(pendingKey) ?? '[]') as List) p as Map<String, dynamic>,
      ];
    } catch (_) {
      return [];
    }
  }

  /// Add tracks that reached the library to the playlists still being imported.
  Future<bool> fillPendingPlaylists() async {
    final pending = await _pending();
    if (pending.isEmpty) return false;
    var changed = false;
    final keep = <Map<String, dynamic>>[];
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final p in pending) {
      final id = p['id'] as String;
      final desired = [for (final t in p['desired'] as List) t as String];
      final waiting = [for (final t in p['waiting'] as List) t as String];
      final arrived = <String>[];
      for (final t in waiting) {
        if (await _db.trackById(t) != null) arrived.add(t);
      }
      final current = await _db.playlistById(id);
      if (current == null || current.playlist.deleted) continue; // the user deleted it
      if (arrived.isNotEmpty) {
        await engine.savePlaylist(id, current.playlist.name, placeArrived(current.trackIds, desired, arrived));
        changed = true;
      }
      final left = waiting.where((t) => !arrived.contains(t)).toList();
      final age = Duration(milliseconds: now - ((p['since'] as num?)?.toInt() ?? now));
      if (left.isNotEmpty && age < pendingMaxAge) keep.add({...p, 'waiting': left});
    }
    await _db.putSetting(pendingKey, jsonEncode(keep));
    return changed;
  }

  Future<void> _save(String id, String name, List<String> trackIds) async {
    await engine.savePlaylist(id, name, trackIds);
    unawaited(syncNow());
  }

  Future<String> createPlaylist(String name, [List<String> trackIds = const []]) async {
    final id = newUuid();
    await _save(id, name.trim(), addToPlaylistList(const [], trackIds).trackIds);
    return id;
  }

  Future<AddOutcome> addToPlaylist(String playlistId, Iterable<String> trackIds) async {
    final current = await _db.playlistById(playlistId);
    final live = current != null && !current.playlist.deleted;
    final outcome = addToPlaylistList(live ? current.trackIds : const [], trackIds);
    final name = live ? current.playlist.name : (playlistId == kFavoritesId ? kFavoritesName : l10n.playlistWord);
    if (outcome.added > 0 || !live) await _save(playlistId, name, outcome.trackIds);
    return outcome;
  }

  Future<void> removeFromPlaylist(String playlistId, Set<int> positions) async {
    final current = await _db.playlistById(playlistId);
    if (current == null || positions.isEmpty) return;
    await _save(playlistId, current.playlist.name, removeAtIndexes(current.trackIds, positions));
  }

  Future<void> reorderPlaylist(String playlistId, int from, int to) async {
    final current = await _db.playlistById(playlistId);
    if (current == null) return;
    await _save(playlistId, current.playlist.name, reorder(current.trackIds, from, to));
  }

  Future<void> renamePlaylist(String playlistId, String name) async {
    final current = await _db.playlistById(playlistId);
    if (current == null || playlistId == kFavoritesId) return;
    await _save(playlistId, name.trim(), current.trackIds);
  }

  Future<String> duplicatePlaylist(String playlistId) async {
    final current = await _db.playlistById(playlistId);
    return createPlaylist(
      l10n.copyName(current == null ? l10n.playlistWord : playlistName(playlistId, current.playlist.name)),
      current?.trackIds ?? const [],
    );
  }

  Future<void> deletePlaylist(String playlistId) async {
    if (playlistId == kFavoritesId) return;
    await engine.deletePlaylist(playlistId);
    unawaited(syncNow());
  }

  /// Add to or remove from "Ulubione". Returns whether the tracks are favorites now.
  Future<bool> setFavorite(Iterable<String> trackIds, bool favorite) async {
    if (favorite) {
      await addToPlaylist(kFavoritesId, trackIds);
    } else {
      final current = await _db.playlistById(kFavoritesId);
      if (current != null) await _save(kFavoritesId, kFavoritesName, removeIds(current.trackIds, trackIds.toSet()));
    }
    return favorite;
  }

  /// Keep a playlist's tracks on this device and fetch the missing files now (in
  /// "selected playlists" mode it joins the selection). False when files wait for Wi-Fi.
  Future<bool> downloadPlaylist(String playlistId) async {
    if (await engine.mode() == SyncMode.playlists) {
      final selected = await engine.selectedPlaylists();
      if (!selected.contains(playlistId)) {
        await _db.putSetting(SyncEngine.playlistsKey, jsonList({...selected, playlistId}));
        notifyListeners();
      }
    }
    final allowed = await _filesAllowed();
    unawaited(syncNow());
    return allowed;
  }

  /// Stop keeping a playlist on this device: its files go at the next sync unless another
  /// kept playlist has them. Null when done, otherwise why it can't be done here.
  Future<String?> removePlaylistFromDevice(String playlistId) async {
    if (engine.sharedFolder) return l10n.sharedFolderKeeps;
    if (await engine.mode() == SyncMode.all) {
      return l10n.keepsWholeLibrary;
    }
    final selected = await engine.selectedPlaylists();
    await _db.putSetting(SyncEngine.playlistsKey, jsonList(selected..remove(playlistId)));
    notifyListeners();
    unawaited(syncNow());
    return null;
  }

  Future<void> setMode(SyncMode mode, Set<String> playlistIds) async {
    await _db.putSetting(SyncEngine.modeKey, mode.name);
    await _db.putSetting(SyncEngine.playlistsKey, jsonList(playlistIds));
    notifyListeners();
    unawaited(syncNow());
  }

  Future<void> setWifiOnly(bool value) async {
    await _db.putSetting(wifiOnlyKey, '$value');
    notifyListeners();
    unawaited(syncNow());
  }

  Future<bool> wifiOnly() async => (await _db.getSetting(wifiOnlyKey) ?? 'true') == 'true';

  @override
  void dispose() {
    _connection.removeListener(_onConnection);
    _networkSub?.cancel();
    _timer?.cancel();
    _playsSub?.cancel();
    _playsTimer?.cancel();
    super.dispose();
  }
}

String jsonList(Iterable<String> ids) => '[${ids.map((id) => '"$id"').join(',')}]';

/// A random (version 4) UUID, as the server expects for playlist ids.
String newUuid() {
  final r = Random.secure();
  final b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}

AddOutcome addToPlaylistList(List<String> current, Iterable<String> add) => addToPlaylist(current, add);
