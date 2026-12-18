import 'dart:convert';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';

import 'throttled_query.dart';

part 'database.g.dart';

/// The library as this device knows it: tracks whose file is here, and tracks the
/// server has that are not downloaded to this device (yet).
@DataClassName('Track')
class Tracks extends Table {
  /// Same id as on the server, e.g. yt_jNQXAC9IVRw (the file name without .m4a / .mp3).
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get artist => text().nullable()();
  TextColumn get album => text().nullable()();
  IntColumn get durationMs => integer().nullable()();

  /// Where the file is (or will be once downloaded).
  TextColumn get filePath => text()();
  TextColumn get coverPath => text().nullable()();
  IntColumn get sizeBytes => integer()();
  IntColumn get fileModifiedMs => integer()();
  IntColumn get addedAtMs => integer()();

  /// Title, artist and album folded for diacritics-insensitive search.
  TextColumn get searchKey => text()();

  /// The audio file is on this device.
  BoolColumn get downloaded => boolean().withDefault(const Constant(true))();

  /// Server change number of the metadata; null for files the server doesn't know.
  IntColumn get remoteSeq => integer().nullable()();
  TextColumn get sha256 => text().nullable()();

  /// dB the player applies so tracks play equally loud (from the server); null = as is.
  RealColumn get gainDb => real().nullable()();

  /// In the library for listening online: the server has no file, it streams the track.
  BoolColumn get online => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Small key/value store: saved queue, player and sync settings.
class Settings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

@DataClassName('PlaylistRow')
class Playlists extends Table {
  TextColumn get id => text()(); // UUID
  TextColumn get name => text()();
  IntColumn get updatedAtMs => integer()();
  BoolColumn get deleted => boolean().withDefault(const Constant(false))();
  IntColumn get remoteSeq => integer().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('PlaylistItem')
class PlaylistItems extends Table {
  TextColumn get playlistId => text()();
  IntColumn get position => integer()();
  TextColumn get trackId => text()();

  /// When the track was put on the playlist (from the server, or when added here).
  IntColumn get addedAtMs => integer().nullable()();

  @override
  Set<Column> get primaryKey => {playlistId, position};
}

/// Changes made on this device that the server hasn't confirmed yet (sent when online).
@DataClassName('OutboxEntry')
class Outbox extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// delete_track, put_playlist, delete_playlist
  TextColumn get kind => text()();
  TextColumn get targetId => text()();
  TextColumn get payload => text().withDefault(const Constant('{}'))();
  IntColumn get createdAtMs => integer()();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().nullable()();
}

/// What sync did, including conflicts (shown in Settings).
@DataClassName('SyncLogEntry')
class SyncLog extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get atMs => integer()();

  /// info, conflict, error
  TextColumn get level => text()();
  TextColumn get message => text()();
}

/// Listening history of all devices (synced through the server), for history and
/// statistics. A row is one stretch of listening to a track: [listenedMs] grows while
/// it plays, and [counted] marks the stretch that counts as a play.
@DataClassName('HistoryEntry')
class PlayHistory extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get trackId => text()();

  /// When listening started.
  IntColumn get playedAtMs => integer()();

  /// Same id on every device (made by the device that played it).
  TextColumn get uid => text().nullable()();
  IntColumn get listenedMs => integer().withDefault(const Constant(0))();
  BoolColumn get counted => boolean().withDefault(const Constant(true))();

  /// The server has this version of the row.
  BoolColumn get synced => boolean().withDefault(const Constant(false))();
}

/// Where a long recording (podcast, mix) was left off.
@DataClassName('SavedPosition')
class TrackPositions extends Table {
  TextColumn get trackId => text()();
  IntColumn get positionMs => integer()();
  IntColumn get updatedAtMs => integer()();

  @override
  Set<Column> get primaryKey => {trackId};
}

/// The "Ulubione" playlist: a normal playlist with a fixed id, so it syncs like any other.
const kFavoritesId = '00000000-0000-4000-8000-000000000001';
const kFavoritesName = 'Ulubione';

class PlaylistWithItems {
  const PlaylistWithItems(this.playlist, this.trackIds);

  final PlaylistRow playlist;
  final List<String> trackIds;
}

@DriftDatabase(tables: [Tracks, Settings, Playlists, PlaylistItems, Outbox, SyncLog, PlayHistory, TrackPositions])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
      : super(executor ??
            driftDatabase(
              name: 'looplane',
              native: const DriftNativeOptions(databaseDirectory: getApplicationSupportDirectory),
            ));

  @override
  int get schemaVersion => 7;

  /// Indexes for the queries that run often: play counts and history (grouped or ordered over
  /// every listen), one track's listens, plays not yet sent, and the playlists a track is on.
  /// Without them each of those reads the whole table.
  Future<void> _createIndexes() async {
    await customStatement('CREATE UNIQUE INDEX IF NOT EXISTS play_history_uid ON play_history (uid)');
    await customStatement('CREATE INDEX IF NOT EXISTS play_history_track ON play_history (track_id)');
    await customStatement(
        'CREATE INDEX IF NOT EXISTS play_history_counted_track ON play_history (counted, track_id)');
    await customStatement(
        'CREATE INDEX IF NOT EXISTS play_history_counted_played ON play_history (counted, played_at_ms)');
    await customStatement('CREATE INDEX IF NOT EXISTS play_history_unsynced ON play_history (id) WHERE synced = 0');
    await customStatement('CREATE INDEX IF NOT EXISTS playlist_items_track ON playlist_items (track_id)');
  }

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await _createIndexes();
        },
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.addColumn(tracks, tracks.downloaded);
            await m.addColumn(tracks, tracks.remoteSeq);
            await m.addColumn(tracks, tracks.sha256);
            await m.createTable(playlists);
            await m.createTable(playlistItems);
            await m.createTable(outbox);
            await m.createTable(syncLog);
          }
          if (from < 3) {
            await m.createTable(playHistory);
            await m.createTable(trackPositions);
          }
          if (from < 4) {
            await m.addColumn(tracks, tracks.gainDb);
          }
          if (from < 5) {
            await m.addColumn(playHistory, playHistory.uid);
            await m.addColumn(playHistory, playHistory.listenedMs);
            await m.addColumn(playHistory, playHistory.counted);
            await m.addColumn(playHistory, playHistory.synced);
            await m.addColumn(playlistItems, playlistItems.addedAtMs);
            // Plays from before: listening time unknown, the track's length is the best guess.
            final device = await deviceId();
            await customStatement(
                "UPDATE play_history SET uid = 'old-$device-' || id, "
                'listened_ms = COALESCE((SELECT duration_ms FROM tracks WHERE tracks.id = play_history.track_id), 0)');
            // Playlist items from before: when the track came into the library.
            await customStatement('UPDATE playlist_items SET added_at_ms = '
                '(SELECT added_at_ms FROM tracks WHERE tracks.id = playlist_items.track_id)');
          }
          if (from < 6) {
            await m.addColumn(tracks, tracks.online);
          }
          // 7: only new indexes
          await _createIndexes();
        },
      );

  // -- tracks -------------------------------------------------------------------------

  Stream<List<Track>> watchTracks() => select(tracks).watch();

  Future<List<Track>> allTracks() => select(tracks).get();

  Future<Track?> trackById(String id) => (select(tracks)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<Map<String, Track>> tracksById(Iterable<String> ids) async {
    final list = ids.toSet().toList();
    if (list.isEmpty) return {};
    final rows = await (select(tracks)..where((t) => t.id.isIn(list))).get();
    return {for (final row in rows) row.id: row};
  }

  Future<void> upsertTracks(List<TracksCompanion> rows) => batch((b) => b.insertAllOnConflictUpdate(tracks, rows));

  Future<int> deleteTracks(Iterable<String> ids) => (delete(tracks)..where((t) => t.id.isIn(ids.toList()))).go();

  Future<void> setDownloaded(String id, bool value, {String? coverPath}) => (update(tracks)..where((t) => t.id.equals(id)))
      .write(TracksCompanion(downloaded: Value(value), coverPath: Value(coverPath)));

  /// [setDownloaded] for several tracks in one write, so open lists reload once, not per track.
  Future<void> setDownloadedAll(List<({String id, bool downloaded, String? coverPath})> marks) async {
    if (marks.isEmpty) return;
    await batch((b) {
      for (final m in marks) {
        b.update(tracks, TracksCompanion(downloaded: Value(m.downloaded), coverPath: Value(m.coverPath)),
            where: (t) => t.id.equals(m.id));
      }
    });
  }

  /// [setCoverPath] for several tracks in one write.
  Future<void> setCoverPaths(Map<String, String?> paths) async {
    if (paths.isEmpty) return;
    await batch((b) {
      for (final MapEntry(key: id, value: path) in paths.entries) {
        b.update(tracks, TracksCompanion(coverPath: Value(path)), where: (t) => t.id.equals(id));
      }
    });
  }

  Future<void> setCoverPath(String id, String? coverPath) =>
      (update(tracks)..where((t) => t.id.equals(id))).write(TracksCompanion(coverPath: Value(coverPath)));

  // -- settings -----------------------------------------------------------------------

  Future<String?> getSetting(String key) async =>
      (await (select(settings)..where((s) => s.key.equals(key))).getSingleOrNull())?.value;

  Future<void> putSetting(String key, String value) =>
      into(settings).insertOnConflictUpdate(SettingsCompanion.insert(key: key, value: value));

  Stream<String?> watchSetting(String key) =>
      (select(settings)..where((s) => s.key.equals(key))).watchSingleOrNull().map((row) => row?.value);

  // -- playlists ----------------------------------------------------------------------

  Future<PlaylistWithItems?> playlistById(String id) async {
    final row = await (select(playlists)..where((p) => p.id.equals(id))).getSingleOrNull();
    if (row == null) return null;
    final items = await (select(playlistItems)
          ..where((i) => i.playlistId.equals(id))
          ..orderBy([(i) => OrderingTerm(expression: i.position)]))
        .get();
    return PlaylistWithItems(row, [for (final i in items) i.trackId]);
  }

  Future<List<PlaylistRow>> livePlaylists() =>
      (select(playlists)..where((p) => p.deleted.equals(false))..orderBy([(p) => OrderingTerm(expression: p.name)])).get();

  Stream<List<PlaylistRow>> watchPlaylists() =>
      (select(playlists)..where((p) => p.deleted.equals(false))..orderBy([(p) => OrderingTerm(expression: p.name)]))
          .watch();

  /// Replace a playlist and its items in one go. Tracks already on it keep their date of
  /// adding unless [addedAt] (from the server) says otherwise; new ones are added now.
  Future<void> savePlaylist({
    required String id,
    required String name,
    required int updatedAtMs,
    required bool deleted,
    required List<String> trackIds,
    int? remoteSeq,
    Map<String, int> addedAt = const {},
  }) =>
      transaction(() async {
        final known = await playlistAddedDates(id);
        final now = DateTime.now().millisecondsSinceEpoch;
        await into(playlists).insertOnConflictUpdate(PlaylistsCompanion.insert(
          id: id,
          name: name,
          updatedAtMs: updatedAtMs,
          deleted: Value(deleted),
          remoteSeq: Value(remoteSeq),
        ));
        await (delete(playlistItems)..where((i) => i.playlistId.equals(id))).go();
        await batch((b) => b.insertAll(playlistItems, [
              for (var i = 0; i < trackIds.length; i++)
                PlaylistItemsCompanion.insert(
                  playlistId: id,
                  position: i,
                  trackId: trackIds[i],
                  addedAtMs: Value(addedAt[trackIds[i]] ?? known[trackIds[i]] ?? now),
                ),
            ]));
      });

  /// When each track was put on a playlist (the first time, if it is there twice).
  Future<Map<String, int>> playlistAddedDates(String playlistId) async {
    final rows = await (select(playlistItems)
          ..where((i) => i.playlistId.equals(playlistId))
          ..orderBy([(i) => OrderingTerm(expression: i.position, mode: OrderingMode.desc)]))
        .get();
    return {for (final r in rows) if (r.addedAtMs != null) r.trackId: r.addedAtMs!};
  }

  Stream<Map<String, int>> watchPlaylistAddedDates(String playlistId) =>
      (select(playlistItems)..where((i) => i.playlistId.equals(playlistId))).watch().asyncMap((_) => playlistAddedDates(playlistId));

  /// Track ids of the given playlists.
  Future<Set<String>> trackIdsInPlaylists(Iterable<String> playlistIds) async {
    final ids = playlistIds.toList();
    if (ids.isEmpty) return {};
    final rows = await (select(playlistItems)..where((i) => i.playlistId.isIn(ids))).get();
    return {for (final r in rows) r.trackId};
  }

  Stream<PlaylistWithItems?> watchPlaylist(String id) =>
      (select(playlists)..where((p) => p.id.equals(id))).watchSingleOrNull().asyncMap((_) => playlistById(id));

  /// Live playlists with their track counts, kept up to date.
  Stream<List<(PlaylistRow, int)>> watchPlaylistsWithCounts() {
    final count = playlistItems.trackId.count();
    final query = select(playlists).join([
      leftOuterJoin(playlistItems, playlistItems.playlistId.equalsExp(playlists.id), useColumns: false),
    ])
      ..where(playlists.deleted.equals(false))
      ..addColumns([count])
      ..groupBy([playlists.id])
      ..orderBy([OrderingTerm(expression: playlists.name)]);
    return query.watch().map((rows) => [for (final r in rows) (r.readTable(playlists), r.read(count) ?? 0)]);
  }

  /// How many tracks of each playlist have no file on this device, and their size
  /// (playlists missing from the map have every file here).
  Stream<Map<String, ({int count, int bytes})>> watchMissingFiles() {
    final count = playlistItems.trackId.count();
    final bytes = tracks.sizeBytes.sum();
    final query = selectOnly(playlistItems).join([
      innerJoin(tracks, tracks.id.equalsExp(playlistItems.trackId), useColumns: false),
    ])
      ..addColumns([playlistItems.playlistId, count, bytes])
      ..where(tracks.downloaded.equals(false) & tracks.online.equals(false))
      ..groupBy([playlistItems.playlistId]);
    return query.watch().map((rows) => {
          for (final r in rows) r.read(playlistItems.playlistId)!: (count: r.read(count) ?? 0, bytes: r.read(bytes) ?? 0),
        });
  }

  Stream<Set<String>> watchFavoriteIds() => (select(playlistItems)..where((i) => i.playlistId.equals(kFavoritesId)))
      .watch()
      .map((rows) => {for (final r in rows) r.trackId});

  // -- history and positions -----------------------------------------------------------

  /// This device's random id: the prefix of the play ids it makes.
  Future<String> deviceId() async {
    final saved = await getSetting('device_id');
    if (saved != null) return saved;
    final random = Random.secure();
    final id = [for (var i = 0; i < 12; i++) '0123456789abcdef'[random.nextInt(16)]].join();
    await putSetting('device_id', id);
    return id;
  }

  /// When Looplane was first used: remembered on first call; on an existing install the
  /// oldest listening, track or setting this device knows about.
  Future<int> installedAtMs() async {
    final saved = int.tryParse(await getSetting('installed_at') ?? '');
    if (saved != null) return saved;
    final oldest = await customSelect(
      'SELECT MIN(t) AS t FROM (SELECT MIN(played_at_ms) AS t FROM play_history '
      'UNION ALL SELECT MIN(added_at_ms) FROM tracks)',
    ).getSingleOrNull();
    final now = DateTime.now().millisecondsSinceEpoch;
    final at = oldest?.read<int?>('t') ?? now;
    await putSetting('installed_at', '${at < now ? at : now}');
    return at < now ? at : now;
  }

  /// Save a stretch of listening made on this device (insert, or update as it grows).
  /// It goes to the server on the next sync.
  Future<void> saveListen({
    required String uid,
    required String trackId,
    required int startedAtMs,
    required int listenedMs,
    required bool counted,
  }) =>
      transaction(() async {
        final changed = await (update(playHistory)..where((h) => h.uid.equals(uid))).write(PlayHistoryCompanion(
          listenedMs: Value(listenedMs),
          counted: Value(counted),
          synced: const Value(false),
        ));
        if (changed == 0) {
          await into(playHistory).insert(PlayHistoryCompanion.insert(
            trackId: trackId,
            playedAtMs: startedAtMs,
            uid: Value(uid),
            listenedMs: Value(listenedMs),
            counted: Value(counted),
            synced: const Value(false),
          ));
        }
      });

  Future<List<HistoryEntry>> unsyncedListens({int limit = 500}) =>
      (select(playHistory)..where((h) => h.synced.equals(false))..orderBy([(h) => OrderingTerm(expression: h.id)])
            ..limit(limit))
          .get();

  /// Mark rows as on the server, unless they grew while being sent.
  Future<void> markListensSynced(List<HistoryEntry> sent) => transaction(() async {
        for (final h in sent) {
          await (update(playHistory)
                ..where((r) => r.id.equals(h.id) & r.listenedMs.equals(h.listenedMs) & r.counted.equals(h.counted)))
              .write(const PlayHistoryCompanion(synced: Value(true)));
        }
      });

  /// Plays from the server (any device). A row changed here and not sent yet is kept.
  Future<void> applyRemoteListens(List<HistoryEntry> plays) => transaction(() async {
        for (final p in plays) {
          final local = await (select(playHistory)..where((h) => h.uid.equals(p.uid!))).getSingleOrNull();
          if (local == null) {
            await into(playHistory).insert(p.toCompanion(false).copyWith(id: const Value.absent(), synced: const Value(true)));
          } else if (local.synced) {
            await (update(playHistory)..where((h) => h.id.equals(local.id))).write(PlayHistoryCompanion(
              listenedMs: Value(p.listenedMs),
              counted: Value(p.counted),
            ));
          }
        }
      });

  /// Plays (counted stretches), newest first.
  Stream<List<HistoryEntry>> watchHistory({int limit = 300}) => (select(playHistory)
        ..where((h) => h.counted.equals(true))
        ..orderBy([(h) => OrderingTerm(expression: h.playedAtMs, mode: OrderingMode.desc)])
        ..limit(limit))
      .watch();

  /// One track's listening, for its statistics.
  Future<List<HistoryEntry>> listensOf(String trackId) =>
      (select(playHistory)..where((h) => h.trackId.equals(trackId))).get();

  /// Live playlists that have the track, with when it was put on each.
  Future<List<(PlaylistRow, int?)>> playlistsWith(String trackId) async {
    final query = select(playlists).join([
      innerJoin(playlistItems, playlistItems.playlistId.equalsExp(playlists.id)),
    ])
      ..where(playlists.deleted.equals(false) & playlistItems.trackId.equals(trackId))
      ..orderBy([OrderingTerm(expression: playlists.name)]);
    final seen = <String>{};
    return [
      for (final row in await query.get())
        if (seen.add(row.readTable(playlists).id)) (row.readTable(playlists), row.readTable(playlistItems).addedAtMs),
    ];
  }

  /// How long live views over the whole listening history wait between runs. The history is
  /// saved every 30 seconds while music plays; statistics a minute or two behind are fine.
  static const listensGap = Duration(minutes: 2);
  static const playCountsGap = Duration(minutes: 1);

  Stream<Object?> _historyChanges() => tableUpdates(TableUpdateQuery.onTable(playHistory));

  /// Every stretch of listening, for statistics; at most once per [listensGap] after a change.
  Stream<List<HistoryEntry>> watchAllListens() =>
      ThrottledQuery(changes: _historyChanges, load: () => select(playHistory).get(), gap: listensGap).stream;

  Future<List<String>> recentlyPlayed(int limit) async => [
        for (final h in await (select(playHistory)
              ..where((h) => h.counted.equals(true))
              ..orderBy([(h) => OrderingTerm(expression: h.playedAtMs, mode: OrderingMode.desc)])
              ..limit(limit))
            .get())
          h.trackId
      ];

  /// Track ids with play counts, most played first.
  Stream<List<(String, int)>> watchMostPlayed({int limit = 100}) {
    final plays = playHistory.trackId.count();
    final query = selectOnly(playHistory)
      ..addColumns([playHistory.trackId, plays])
      ..where(playHistory.counted.equals(true))
      ..groupBy([playHistory.trackId])
      ..orderBy([OrderingTerm(expression: plays, mode: OrderingMode.desc)])
      ..limit(limit);
    return query.watch().map((rows) => [for (final r in rows) (r.read(playHistory.trackId)!, r.read(plays) ?? 0)]);
  }

  /// How many times each track was played (tracks never played are missing); at most once per
  /// [playCountsGap] after a change.
  Stream<Map<String, int>> watchPlayCounts() {
    final plays = playHistory.trackId.count();
    final query = selectOnly(playHistory)
      ..addColumns([playHistory.trackId, plays])
      ..where(playHistory.counted.equals(true))
      ..groupBy([playHistory.trackId]);
    return ThrottledQuery(
      changes: _historyChanges,
      load: () async => {for (final r in await query.get()) r.read(playHistory.trackId)!: r.read(plays) ?? 0},
      gap: playCountsGap,
    ).stream;
  }

  /// Clears the history shown on this device (the server and other devices keep theirs).
  /// Clear this device's history. Plays the server does not have yet stay, so they
  /// still reach it (the server and the other devices keep the whole history).
  Future<void> clearHistory() => (delete(playHistory)..where((h) => h.synced.equals(true))).go();

  /// How many plays wait to be sent to the server.
  Stream<int> watchUnsyncedListenCount() {
    final count = playHistory.id.count();
    return (selectOnly(playHistory)
          ..addColumns([count])
          ..where(playHistory.synced.equals(false)))
        .map((row) => row.read(count) ?? 0)
        .watchSingle();
  }

  Future<int?> savedPosition(String trackId) async =>
      (await (select(trackPositions)..where((p) => p.trackId.equals(trackId))).getSingleOrNull())?.positionMs;

  Future<void> savePosition(String trackId, int positionMs) => into(trackPositions).insertOnConflictUpdate(
      TrackPositionsCompanion.insert(
          trackId: trackId, positionMs: positionMs, updatedAtMs: DateTime.now().millisecondsSinceEpoch));

  Future<void> clearPosition(String trackId) =>
      (delete(trackPositions)..where((p) => p.trackId.equals(trackId))).go();

  // -- outbox -------------------------------------------------------------------------

  Future<void> addToOutbox(String kind, String targetId, [Map<String, Object?> payload = const {}]) =>
      into(outbox).insert(OutboxCompanion.insert(
        kind: kind,
        targetId: targetId,
        payload: Value(jsonEncode(payload)),
        createdAtMs: DateTime.now().millisecondsSinceEpoch,
      ));

  Future<List<OutboxEntry>> pendingOutbox() => (select(outbox)..orderBy([(o) => OrderingTerm(expression: o.id)])).get();

  Stream<int> watchOutboxCount() => select(outbox).watch().map((rows) => rows.length);

  Future<void> removeFromOutbox(int id) => (delete(outbox)..where((o) => o.id.equals(id))).go();

  Future<void> outboxFailed(OutboxEntry entry, String error) => (update(outbox)..where((o) => o.id.equals(entry.id)))
      .write(OutboxCompanion(attempts: Value(entry.attempts + 1), lastError: Value(error)));

  Future<Set<String>> pendingTargets(String kind) async =>
      {for (final e in await (select(outbox)..where((o) => o.kind.equals(kind))).get()) e.targetId};

  // -- sync log -----------------------------------------------------------------------

  Future<void> log(String level, String message) async {
    await into(syncLog).insert(SyncLogCompanion.insert(
      atMs: DateTime.now().millisecondsSinceEpoch,
      level: level,
      message: message,
    ));
    // Keep the newest 300 entries.
    await customStatement('DELETE FROM sync_log WHERE id <= (SELECT MAX(id) - 300 FROM sync_log)');
  }

  Stream<List<SyncLogEntry>> watchLog({int limit = 50}) =>
      (select(syncLog)..orderBy([(l) => OrderingTerm(expression: l.id, mode: OrderingMode.desc)])..limit(limit))
          .watch();
}
