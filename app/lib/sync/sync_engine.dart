import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';

import '../data/database.dart';
import '../data/storage.dart';
import '../net/server_api.dart';
import '../util/text.dart';
import '../l10n/l10n.dart';

enum SyncMode { all, playlists }

/// What the sync is doing now.
enum SyncPhase {
  idle,
  connecting,
  sending,
  receiving,
  history,
  files;

  String get label => switch (this) {
    SyncPhase.idle => '',
    SyncPhase.connecting => l10n.syncConnecting,
    SyncPhase.sending => l10n.syncSending,
    SyncPhase.receiving => l10n.syncReceiving,
    SyncPhase.history => l10n.listeningHistory,
    SyncPhase.files => l10n.syncFiles,
  };
}

class SyncProgress {
  const SyncProgress({
    this.phase = SyncPhase.idle,
    this.filesDone = 0,
    this.filesTotal = 0,
    this.current,
    this.fileProgress = 0,
  });

  final SyncPhase phase;
  final int filesDone;
  final int filesTotal;
  final String? current;
  final double fileProgress;
}

class SyncResult {
  const SyncResult(
      {this.pushed = 0, this.changes = 0, this.downloaded = 0, this.removed = 0, this.failed = 0, this.filesSkipped = false});

  final int pushed;
  final int changes;
  final int downloaded;
  final int removed;
  final int failed;

  /// Files were not downloaded (mobile data while "Wi-Fi only" is on).
  final bool filesSkipped;
}

/// Keeps this device's library, playlists and files in step with the server.
///
/// 1. push: send changes made here (outbox), last write wins on conflicts;
/// 2. pull: apply GET /api/changes?since=seq page by page, saving seq after each;
/// 3. files: download wanted tracks that are missing (resumable, size + sha256
///    checked) and, in "selected playlists" mode, free the rest.
///
/// When [sharedFolder] is true (the PC), the server writes into the same folder
/// this device plays from, so files are never downloaded or deleted here.
class SyncEngine {
  SyncEngine(this.db, this.storage, {required this.sharedFolder, this.onTrackRemoved, this.isInUse});

  static const seqKey = 'sync_seq';
  static const playsKey = 'sync_plays_num';
  static const modeKey = 'sync_mode';
  static const playlistsKey = 'sync_playlists';

  final AppDatabase db;
  final MusicStorage storage;
  final bool sharedFolder;

  /// Lets the player drop a deleted track from its queue.
  final Future<void> Function(String trackId)? onTrackRemoved;

  /// Whether the player still needs a track's file (not freed while queued).
  final bool Function(String trackId)? isInUse;

  // -- local actions (work offline; sent on the next sync) -----------------------------

  /// Delete a track from the library on every device.
  Future<void> deleteTrackEverywhere(String trackId) async {
    await onTrackRemoved?.call(trackId);
    final track = await db.trackById(trackId);
    await _removeLocal(trackId, deleteFiles: !sharedFolder);
    await db.addToOutbox('delete_track', trackId);
    // Playlists here lose it too (the server does the same on its side).
    for (final playlist in await db.livePlaylists()) {
      final full = await db.playlistById(playlist.id);
      if (full != null && full.trackIds.contains(trackId)) {
        await db.savePlaylist(
          id: playlist.id,
          name: playlist.name,
          updatedAtMs: playlist.updatedAtMs,
          deleted: false,
          trackIds: full.trackIds.where((id) => id != trackId).toList(),
          remoteSeq: playlist.remoteSeq,
        );
      }
    }
    await db.log('info', 'Usunięto z biblioteki: ${track?.title ?? trackId}');
  }

  /// Save a playlist here and queue it for the server.
  Future<void> savePlaylist(String id, String name, List<String> trackIds) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final old = await db.playlistById(id);
    await db.savePlaylist(
      id: id,
      name: name,
      updatedAtMs: now,
      deleted: false,
      trackIds: trackIds,
      remoteSeq: old?.playlist.remoteSeq,
    );
    await db.addToOutbox('put_playlist', id, {'name': name, 'track_ids': trackIds, 'updated_at': now});
  }

  /// Dates of adding for a playlist upload, read when it is sent (the newest state).
  Future<Map<String, int>> _addedAt(String playlistId) => db.playlistAddedDates(playlistId);

  Future<void> deletePlaylist(String id) async {
    final old = await db.playlistById(id);
    if (old == null) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.savePlaylist(
        id: id, name: old.playlist.name, updatedAtMs: now, deleted: true, trackIds: const [], remoteSeq: old.playlist.remoteSeq);
    await db.addToOutbox('delete_playlist', id, {'updated_at': now});
  }

  // -- settings -------------------------------------------------------------------------

  Future<SyncMode> mode() async =>
      sharedFolder ? SyncMode.all : SyncMode.values.asNameMap()[await db.getSetting(modeKey)] ?? SyncMode.all;

  Future<Set<String>> selectedPlaylists() async {
    final raw = await db.getSetting(playlistsKey);
    if (raw == null) return {};
    return {for (final id in jsonDecode(raw) as List) id as String};
  }

  // -- sync -----------------------------------------------------------------------------

  Future<SyncResult> run(SyncBackend backend, {bool files = true, void Function(SyncProgress)? onProgress}) async {
    onProgress?.call(const SyncProgress(phase: SyncPhase.sending));
    final pushed = await _push(backend);
    onProgress?.call(const SyncProgress(phase: SyncPhase.receiving));
    final changes = await _pull(backend);
    onProgress?.call(const SyncProgress(phase: SyncPhase.history));
    await _syncPlays(backend);
    if (!files) return SyncResult(pushed: pushed, changes: changes, filesSkipped: !sharedFolder);
    final (downloaded, removed, failed) = await _files(backend, onProgress);
    return SyncResult(pushed: pushed, changes: changes, downloaded: downloaded, removed: removed, failed: failed);
  }

  Future<int> _push(SyncBackend backend) async {
    final entries = await db.pendingOutbox();
    // Only the newest change of a playlist matters; older ones are dropped.
    final lastForPlaylist = <String, int>{};
    for (final e in entries) {
      if (e.kind != 'delete_track') lastForPlaylist[e.targetId] = e.id;
    }
    var sent = 0;
    for (final entry in entries) {
      if (entry.kind != 'delete_track' && lastForPlaylist[entry.targetId] != entry.id) {
        await db.removeFromOutbox(entry.id);
        continue;
      }
      final payload = jsonDecode(entry.payload) as Map<String, dynamic>;
      try {
        switch (entry.kind) {
          case 'delete_track':
            await backend.deleteTrack(entry.targetId);
          case 'put_playlist':
            final saved = await backend.putPlaylist(
              entry.targetId,
              payload['name'] as String,
              [for (final t in payload['track_ids'] as List) t as String],
              (payload['updated_at'] as num).toInt(),
              addedAt: await _addedAt(entry.targetId),
            );
            await _applyPlaylist(saved);
          case 'delete_playlist':
            await backend.deletePlaylist(entry.targetId, (payload['updated_at'] as num).toInt());
        }
        await db.removeFromOutbox(entry.id);
        sent++;
      } on PlaylistConflictException catch (conflict) {
        final name = conflict.current.name.isEmpty ? entry.targetId : conflict.current.name;
        await db.log('conflict',
            'Playlista „$name”: na serwerze była nowsza zmiana z innego urządzenia, zostaje wersja z serwera.');
        await _applyPlaylist(conflict.current);
        await db.removeFromOutbox(entry.id);
      } on OfflineException {
        rethrow;
      } on ApiException catch (e) {
        if (e.status != null && e.status! >= 400 && e.status! < 500) {
          // The server will never accept this change; don't retry forever.
          await db.log('error', 'Nie udało się wysłać zmiany (${entry.kind}): ${e.message}');
          await db.removeFromOutbox(entry.id);
        } else {
          await db.outboxFailed(entry, e.message);
          rethrow;
        }
      }
    }
    return sent;
  }

  /// Send this device's plays the server does not have yet (also on their own,
  /// right after listening, so a broken local database loses as little as possible).
  Future<void> sendPlays(SyncBackend backend) async {
    while (true) {
      final batch = await db.unsyncedListens();
      if (batch.isEmpty) break;
      await backend.savePlays([
        for (final h in batch)
          RemotePlay(
              id: h.uid!, trackId: h.trackId, startedAtMs: h.playedAtMs, listenedMs: h.listenedMs, counted: h.counted),
      ]);
      await db.markListensSynced(batch);
      if (batch.length < 500) break;
    }
  }

  /// Send this device's listening, then fetch every device's. An older server without
  /// /api/plays (404) just means no shared statistics yet.
  Future<void> _syncPlays(SyncBackend backend) async {
    try {
      await sendPlays(backend);
      var since = int.tryParse(await db.getSetting(playsKey) ?? '') ?? 0;
      while (true) {
        final page = await backend.plays(since);
        await db.applyRemoteListens([
          for (final p in page.plays)
            HistoryEntry(
              id: 0,
              trackId: p.trackId,
              playedAtMs: p.startedAtMs,
              uid: p.id,
              listenedMs: p.listenedMs,
              counted: p.counted,
              synced: true,
            ),
        ]);
        since = page.num;
        await db.putSetting(playsKey, '$since');
        if (!page.hasMore) break;
      }
    } on ApiException catch (e) {
      if (e.status != 404) rethrow;
    }
  }

  Future<int> _pull(SyncBackend backend) async {
    var since = int.tryParse(await db.getSetting(seqKey) ?? '') ?? 0;
    var count = 0;
    while (true) {
      final page = await backend.changes(since);
      final pendingDeletes = await db.pendingTargets('delete_track');
      final pendingPlaylists = {
        ...await db.pendingTargets('put_playlist'),
        ...await db.pendingTargets('delete_playlist'),
      };
      for (final track in page.tracks) {
        if (pendingDeletes.contains(track.id)) continue; // our delete is on its way
        await _applyTrack(track);
        count++;
      }
      for (final playlist in page.playlists) {
        if (pendingPlaylists.contains(playlist.id)) {
          final local = await db.playlistById(playlist.id);
          if (local != null && local.playlist.updatedAtMs >= playlist.updatedAtMs) continue; // ours is newer
          await db.log('conflict',
              'Playlista „${playlist.name}”: nowsza zmiana z innego urządzenia zastąpiła zmianę z tego urządzenia.');
          await (db.delete(db.outbox)..where((o) => o.targetId.equals(playlist.id))).go();
        }
        await _applyPlaylist(playlist);
        count++;
      }
      since = page.seq;
      await db.putSetting(seqKey, '$since');
      if (!page.hasMore) break;
    }
    return count;
  }

  Future<void> _applyTrack(RemoteTrack remote) async {
    if (remote.deleted) {
      if (await db.trackById(remote.id) != null) {
        await onTrackRemoved?.call(remote.id);
        await _removeLocal(remote.id, deleteFiles: !sharedFolder);
      }
      return;
    }
    final local = await db.trackById(remote.id);
    final file = storage.trackFile(remote.id, remote.format);
    final cover = storage.coverFile(remote.id);
    var downloaded = local?.downloaded ?? false;
    if (local != null && local.filePath != file.path) {
      // Downloaded again on the server in another format (mp3 -> m4a): the old file goes.
      downloaded = false;
      if (!sharedFolder) await _deleteQuietly(File(local.filePath));
    }
    if (sharedFolder || !downloaded) downloaded = await file.exists() && await file.length() == remote.sizeBytes;
    if (remote.online) downloaded = false;
    if (local != null && local.downloaded && local.sizeBytes != remote.sizeBytes && !sharedFolder) {
      downloaded = false; // the server has a new version of the file
    }
    await db.upsertTracks([
      TracksCompanion.insert(
        id: remote.id,
        title: remote.title.isEmpty ? remote.id : remote.title,
        artist: Value(remote.artist),
        album: Value(remote.album),
        durationMs: Value(remote.durationS == null ? local?.durationMs : remote.durationS! * 1000),
        filePath: file.path,
        coverPath: Value(await cover.exists() ? cover.path : null),
        sizeBytes: remote.sizeBytes,
        fileModifiedMs: local?.fileModifiedMs ?? 0,
        addedAtMs: remote.addedAtMs ?? local?.addedAtMs ?? DateTime.now().millisecondsSinceEpoch,
        searchKey: foldForSearch([remote.title, remote.artist ?? '', remote.album ?? ''].join(' ')),
        downloaded: Value(downloaded),
        remoteSeq: Value(remote.seq),
        sha256: Value(remote.sha256),
        gainDb: Value(remote.gainDb),
        online: Value(remote.online),
      ),
    ]);
  }

  Future<void> _deleteQuietly(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } catch (_) {
      // a file in use is left; the scanner forgets files the library doesn't point to
    }
  }

  Future<void> _applyPlaylist(RemotePlaylist remote) => db.savePlaylist(
        id: remote.id,
        name: remote.name,
        updatedAtMs: remote.updatedAtMs,
        deleted: remote.deleted,
        trackIds: remote.trackIds,
        remoteSeq: remote.seq,
        addedAt: remote.addedAt,
      );

  Future<void> _removeLocal(String trackId, {required bool deleteFiles}) async {
    if (deleteFiles) {
      final track = await db.trackById(trackId);
      final audio = <String>{
        for (final format in MusicStorage.audioFormats) storage.trackFile(trackId, format).path,
        if (track != null) track.filePath,
      };
      for (final file in [
        for (final path in audio) ...[File(path), File('$path.part')],
        storage.coverFile(trackId),
      ]) {
        await _deleteQuietly(file); // a file in use is removed on the next sync
      }
    }
    await db.deleteTracks([trackId]);
  }

  Future<(int, int, int)> _files(SyncBackend backend, void Function(SyncProgress)? onProgress) async {
    if (sharedFolder) return (0, 0, 0);
    final all = await db.allTracks();
    final remote = all.where((t) => t.remoteSeq != null).toList();
    final Set<String> wanted;
    if (await mode() == SyncMode.all) {
      wanted = {for (final t in remote) t.id};
    } else {
      wanted = await db.trackIdsInPlaylists(await selectedPlaylists());
    }

    // Tracks are marked in groups, not one write per track: every write to the tracks table
    // reloads each open list of the library.
    final unmarked = <({String id, bool downloaded, String? coverPath})>[];
    try {
      for (final track in remote.where((t) => t.downloaded && !wanted.contains(t.id))) {
        if (isInUse?.call(track.id) ?? false) continue;
        for (final file in [File(track.filePath), storage.coverFile(track.id)]) {
          if (await file.exists()) await file.delete();
        }
        unmarked.add((id: track.id, downloaded: false, coverPath: null));
      }
    } finally {
      await db.setDownloadedAll(unmarked);
    }
    final removed = unmarked.length;

    // Online tracks have no file to download, only their cover.
    final covers = <String, String?>{};
    try {
      for (final track in remote.where((t) => t.online && t.coverPath == null)) {
        final cover = storage.coverFile(track.id);
        try {
          await backend.download('/tracks/${track.id}/cover', cover);
          covers[track.id] = cover.path;
        } on OfflineException {
          rethrow;
        } catch (_) {
          // no cover: fine
        }
      }
    } finally {
      await db.setCoverPaths(covers);
    }

    final missing = remote.where((t) => wanted.contains(t.id) && !t.downloaded && !t.online).toList();
    var done = 0;
    var failed = 0;
    // downloaded tracks not marked yet: marked every few seconds, and when this ends however it ends
    final finished = <({String id, bool downloaded, String? coverPath})>[];
    final sinceMarked = Stopwatch()..start();
    Future<void> markFinished() async {
      if (finished.isEmpty) return;
      final marks = List.of(finished);
      finished.clear();
      sinceMarked.reset();
      await db.setDownloadedAll(marks);
    }

    try {
      for (final track in missing) {
        onProgress?.call(SyncProgress(
            phase: SyncPhase.files, filesDone: done, filesTotal: missing.length, current: track.title));
        try {
          await backend.download('/tracks/${track.id}/file', File(track.filePath),
              expectedSize: track.sizeBytes, expectedSha256: track.sha256, resume: true, onProgress: (f) {
            onProgress?.call(SyncProgress(
                phase: SyncPhase.files,
                filesDone: done,
                filesTotal: missing.length,
                current: track.title,
                fileProgress: f));
          });
          String? coverPath;
          final cover = storage.coverFile(track.id);
          try {
            await backend.download('/tracks/${track.id}/cover', cover);
            coverPath = cover.path;
          } on OfflineException {
            rethrow;
          } catch (_) {
            // no cover: fine
          }
          finished.add((id: track.id, downloaded: true, coverPath: coverPath));
          done++;
          if (sinceMarked.elapsed >= const Duration(seconds: 3)) await markFinished();
        } on OfflineException {
          rethrow;
        } on ApiException catch (e) {
          failed++;
          await db.log('error', '${track.title}: ${e.message}');
        }
      }
    } finally {
      await markFinished();
    }
    return (done, removed, failed);
  }
}
