import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:looplane/data/database.dart';
import 'package:looplane/data/storage.dart';
import 'package:looplane/net/server_api.dart';
import 'package:looplane/sync/sync_engine.dart';

/// An in-memory server with the same rules as the real one: a global change
/// counter, tombstones, last-write-wins playlists, deleted tracks leave playlists.
class FakeServer implements SyncBackend {
  int seq = 0;
  bool offline = false;
  final tracks = <String, RemoteTrack>{};
  final files = <String, List<int>>{};
  final playlists = <String, RemotePlaylist>{};
  final corrupt = <String>{};
  int pageSize = 500;
  final playsById = <String, (RemotePlay, int)>{}; // play, num
  int playsNum = 0;
  final itemDates = <String, Map<String, int>>{}; // playlist -> track -> added at

  void _check() {
    if (offline) throw const OfflineException();
  }

  void addTrack(String id, {String? title, List<int>? bytes, String format = 'mp3', double? gainDb}) {
    final data = bytes ?? List<int>.generate(1000 + id.length, (i) => (i * 7 + id.length) % 256);
    files[id] = data;
    tracks[id] = RemoteTrack(
      id: id,
      title: title ?? 'Tytuł $id',
      artist: 'Wykonawca',
      sizeBytes: data.length,
      sha256: sha256.convert(data).toString(),
      durationS: 180,
      addedAtMs: 1000,
      seq: ++seq,
      format: format,
      gainDb: gainDb,
    );
  }

  void putServerPlaylist(String id, String name, List<String> trackIds, int updatedAt,
      {Map<String, int> addedAt = const {}}) {
    final old = itemDates[id] ?? const {};
    final dates = {for (final t in trackIds) t: old[t] ?? addedAt[t] ?? 1000 + seq};
    itemDates[id] = dates;
    playlists[id] = RemotePlaylist(
        id: id, name: name, trackIds: trackIds, updatedAtMs: updatedAt, seq: ++seq, addedAt: dates);
  }

  @override
  Future<void> savePlays(List<RemotePlay> plays) async {
    _check();
    for (final p in plays) {
      playsById[p.id] = (p, ++playsNum);
    }
  }

  @override
  Future<PlaysPage> plays(int since, {int limit = 1000}) async {
    _check();
    final newer = [for (final e in playsById.values) if (e.$2 > since) e]..sort((a, b) => a.$2.compareTo(b.$2));
    return PlaysPage(plays: [for (final e in newer) e.$1], num: playsNum, hasMore: false);
  }

  @override
  Future<ChangesPage> changes(int since, {int limit = 500}) async {
    _check();
    final items = <(int, Object)>[
      for (final t in tracks.values) if (t.seq > since) (t.seq, t),
      for (final p in playlists.values) if (p.seq > since) (p.seq, p),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    final size = limit < pageSize ? limit : pageSize;
    final page = items.take(size).toList();
    final hasMore = items.length > size;
    return ChangesPage(
      tracks: [for (final i in page) if (i.$2 is RemoteTrack) i.$2 as RemoteTrack],
      playlists: [for (final i in page) if (i.$2 is RemotePlaylist) i.$2 as RemotePlaylist],
      seq: hasMore ? page.last.$1 : (seq > since ? seq : since),
      hasMore: hasMore,
    );
  }

  @override
  Future<void> deleteTrack(String id) async {
    _check();
    final t = tracks[id];
    if (t == null || t.deleted) return;
    tracks[id] = RemoteTrack(id: id, title: t.title, sizeBytes: 0, deleted: true, seq: ++seq);
    files.remove(id);
    for (final p in playlists.values.toList()) {
      if (p.trackIds.contains(id)) {
        putServerPlaylist(p.id, p.name, p.trackIds.where((x) => x != id).toList(), p.updatedAtMs);
      }
    }
  }

  @override
  Future<RemotePlaylist> putPlaylist(String id, String name, List<String> trackIds, int updatedAtMs,
      {Map<String, int> addedAt = const {}}) async {
    _check();
    final existing = playlists[id];
    if (existing != null && existing.updatedAtMs > updatedAtMs) throw PlaylistConflictException(existing);
    putServerPlaylist(id, name, trackIds, updatedAtMs, addedAt: addedAt);
    return playlists[id]!;
  }

  @override
  Future<void> deletePlaylist(String id, int updatedAtMs) async {
    _check();
    final existing = playlists[id];
    if (existing == null) return;
    if (existing.updatedAtMs > updatedAtMs) throw PlaylistConflictException(existing);
    playlists[id] =
        RemotePlaylist(id: id, name: existing.name, trackIds: const [], updatedAtMs: updatedAtMs, deleted: true, seq: ++seq);
  }

  @override
  Future<void> download(String path, File dest,
      {int? expectedSize, String? expectedSha256, void Function(double)? onProgress, bool resume = false}) async {
    _check();
    final match = RegExp(r'^/tracks/([^/]+)/(file|cover)$').firstMatch(path)!;
    final id = match.group(1)!;
    if (match.group(2) == 'cover') throw const ApiException('Ten utwór nie ma okładki.', status: 404);
    final data = files[id];
    if (data == null) throw const ApiException('Nie ma pliku.', status: 404);
    final sent = corrupt.contains(id) ? (List<int>.of(data)..[0] ^= 0xff) : data;
    if (expectedSha256 != null && sha256.convert(sent).toString() != expectedSha256) {
      throw const ApiException('Plik pobrał się z błędem (suma kontrolna się nie zgadza).');
    }
    await dest.writeAsBytes(sent);
    onProgress?.call(1);
  }
}

void main() {
  late Directory tmp;
  late AppDatabase db;
  late MusicStorage storage;
  late FakeServer server;
  late List<String> removedFromPlayer;

  SyncEngine engine({bool shared = false, bool Function(String)? inUse}) => SyncEngine(db, storage,
      sharedFolder: shared, onTrackRemoved: (id) async => removedFromPlayer.add(id), isInUse: inUse);

  Future<Map<String, Track>> local() async => {for (final t in await db.allTracks()) t.id: t};

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('looplane-sync-');
    storage = MusicStorage(tmp);
    await storage.tracksDir.create();
    await storage.coversDir.create();
    db = AppDatabase(NativeDatabase.memory());
    server = FakeServer();
    removedFromPlayer = [];
  });

  tearDown(() async {
    await db.close();
    await tmp.delete(recursive: true);
  });

  test('a new device gets the whole library and its files; a second run changes nothing', () async {
    server
      ..addTrack('yt_a', title: 'Déjà Vu')
      ..addTrack('sc_1');
    final first = await engine().run(server);
    expect(first.downloaded, 2);
    final tracks = await local();
    expect(tracks.keys, unorderedEquals(['yt_a', 'sc_1']));
    expect(tracks['yt_a']!.title, 'Déjà Vu');
    expect(tracks['yt_a']!.downloaded, isTrue);
    expect(await storage.trackFile('yt_a').readAsBytes(), server.files['yt_a']);
    expect(await db.getSetting(SyncEngine.seqKey), '${server.seq}');

    final second = await engine().run(server);
    expect((second.changes, second.downloaded), (0, 0));
  });

  test('changes arrive in pages until has_more is false', () async {
    server.pageSize = 2;
    for (var i = 0; i < 5; i++) {
      server.addTrack('yt_$i');
    }
    await engine().run(server);
    expect((await local()).length, 5);
    expect(await db.getSetting(SyncEngine.seqKey), '5');
  });

  test('a track deleted on another device disappears here, file and queue included', () async {
    server.addTrack('yt_a');
    await engine().run(server);
    await server.deleteTrack('yt_a');
    await engine().run(server);
    expect(await local(), isEmpty);
    expect(storage.trackFile('yt_a').existsSync(), isFalse);
    expect(removedFromPlayer, ['yt_a']);
  });

  test('deleting offline: gone here at once, sent later, never comes back', () async {
    server
      ..addTrack('yt_a')
      ..addTrack('yt_b');
    server.putServerPlaylist('p1', 'Mix', ['yt_a', 'yt_b'], 100);
    await engine().run(server);

    server.offline = true;
    await engine().deleteTrackEverywhere('yt_a');
    expect((await local()).keys, ['yt_b']);
    expect(storage.trackFile('yt_a').existsSync(), isFalse);
    expect((await db.playlistById('p1'))!.trackIds, ['yt_b']);
    await expectLater(engine().run(server), throwsA(isA<OfflineException>()));
    expect(await db.pendingOutbox(), hasLength(1));

    server.offline = false;
    await engine().run(server);
    expect(server.tracks['yt_a']!.deleted, isTrue);
    expect(server.playlists['p1']!.trackIds, ['yt_b']);
    expect(await db.pendingOutbox(), isEmpty);
    expect((await local()).keys, ['yt_b']);
  });

  test('a playlist made offline reaches the server once back online', () async {
    server.addTrack('yt_a');
    await engine().run(server);
    server.offline = true;
    await engine().savePlaylist('p-new', 'W drodze', ['yt_a']);
    await engine().savePlaylist('p-new', 'W drodze 2', ['yt_a', 'yt_a']);
    await expectLater(engine().run(server), throwsA(isA<OfflineException>()));
    server.offline = false;
    final result = await engine().run(server);
    expect(result.pushed, 1, reason: 'only the newest version of the playlist is sent');
    expect(server.playlists['p-new']!.name, 'W drodze 2');
    expect(server.playlists['p-new']!.trackIds, ['yt_a', 'yt_a']);
  });

  test('conflict: an older offline edit loses to a newer one from another device, and it is logged', () async {
    server.addTrack('yt_a');
    server.putServerPlaylist('p1', 'Stara', [], 100);
    await engine().run(server);

    server.offline = true;
    await engine().savePlaylist('p1', 'Z telefonu', ['yt_a']);
    final phoneEdit = (await db.playlistById('p1'))!.playlist.updatedAtMs;
    // Meanwhile the PC renamed it later.
    server.putServerPlaylist('p1', 'Z komputera', [], phoneEdit + 5000);

    server.offline = false;
    await engine().run(server);
    expect(server.playlists['p1']!.name, 'Z komputera');
    expect((await db.playlistById('p1'))!.playlist.name, 'Z komputera');
    final log = await db.select(db.syncLog).get();
    expect(log.where((l) => l.level == 'conflict'), hasLength(1));
    expect(await db.pendingOutbox(), isEmpty);
  });

  test('conflict: a newer offline edit wins over an older server version', () async {
    server.putServerPlaylist('p1', 'Stara', [], 100);
    await engine().run(server);
    server.putServerPlaylist('p1', 'Z komputera', [], 200);
    await engine().savePlaylist('p1', 'Z telefonu, później', []);
    await engine().run(server);
    expect(server.playlists['p1']!.name, 'Z telefonu, później');
    expect((await db.playlistById('p1'))!.playlist.name, 'Z telefonu, później');
  });

  test('deleting a playlist is sent; a newer edit elsewhere keeps it alive', () async {
    server.putServerPlaylist('p1', 'A', [], 100);
    server.putServerPlaylist('p2', 'B', [], 100);
    await engine().run(server);
    await engine().deletePlaylist('p1');
    await engine().deletePlaylist('p2');
    server.putServerPlaylist('p2', 'B edytowana', [], DateTime.now().millisecondsSinceEpoch + 60000);
    await engine().run(server);
    expect(server.playlists['p1']!.deleted, isTrue);
    expect(server.playlists['p2']!.deleted, isFalse);
    expect((await db.livePlaylists()).map((p) => p.name), ['B edytowana']);
  });

  test('selected playlists mode downloads only their tracks and frees the rest', () async {
    server
      ..addTrack('yt_a')
      ..addTrack('yt_b')
      ..addTrack('yt_c');
    server.putServerPlaylist('p1', 'Mix', ['yt_b'], 100);
    await engine().run(server);
    expect((await local()).values.every((t) => t.downloaded), isTrue);

    await db.putSetting(SyncEngine.modeKey, 'playlists');
    await db.putSetting(SyncEngine.playlistsKey, '["p1"]');
    final result = await engine(inUse: (id) => id == 'yt_c').run(server);
    final tracks = await local();
    expect(tracks['yt_b']!.downloaded, isTrue);
    expect(tracks['yt_a']!.downloaded, isFalse, reason: 'freed, but still listed (can stream)');
    expect(storage.trackFile('yt_a').existsSync(), isFalse);
    expect(tracks['yt_c']!.downloaded, isTrue, reason: 'still in the play queue');
    expect(result.removed, 1);
  });

  test('a corrupted download is not kept and is reported', () async {
    server.addTrack('yt_a');
    server.corrupt.add('yt_a');
    final result = await engine().run(server);
    expect(result.failed, 1);
    expect((await local())['yt_a']!.downloaded, isFalse);
    expect(storage.trackFile('yt_a').existsSync(), isFalse);
    server.corrupt.clear();
    expect((await engine().run(server)).downloaded, 1);
  });

  test('on the PC (shared folder) files are never downloaded or deleted by sync', () async {
    server.addTrack('yt_a');
    // The server wrote this file into the shared folder itself.
    await storage.trackFile('yt_a').writeAsBytes(server.files['yt_a']!);
    server.addTrack('yt_b'); // not written yet
    final result = await engine(shared: true).run(server);
    expect(result.downloaded, 0);
    final tracks = await local();
    expect(tracks['yt_a']!.downloaded, isTrue);
    expect(tracks['yt_b']!.downloaded, isFalse);

    await engine(shared: true).deleteTrackEverywhere('yt_a');
    expect(storage.trackFile('yt_a').existsSync(), isTrue, reason: 'the server deletes it, not the app');
    await engine(shared: true).run(server);
    expect(server.tracks['yt_a']!.deleted, isTrue);
  });

  test('an M4A track is saved as .m4a with its loudness gain', () async {
    server.addTrack('yt_a', format: 'm4a', gainDb: -4.5);
    await engine().run(server);
    final track = (await local())['yt_a']!;
    expect(track.filePath, storage.trackFile('yt_a', 'm4a').path);
    expect(track.gainDb, -4.5);
    expect(await storage.trackFile('yt_a', 'm4a').readAsBytes(), server.files['yt_a']);
    expect(await storage.trackFile('yt_a').exists(), isFalse);
  });

  test('a measured gain for an old MP3 arrives without downloading the file again', () async {
    server.addTrack('yt_a');
    await engine().run(server);
    server.addTrack('yt_a', bytes: server.files['yt_a'], gainDb: -0.3);
    final again = await engine().run(server);
    expect(again.downloaded, 0);
    expect((await local())['yt_a']!.gainDb, -0.3);
  });

  test('an MP3 downloaded again on the server as M4A replaces the old file', () async {
    server.addTrack('yt_a');
    await engine().run(server);
    expect(await storage.trackFile('yt_a').exists(), isTrue);

    server.addTrack('yt_a', bytes: List<int>.generate(1500, (i) => i % 251), format: 'm4a', gainDb: -2);
    final again = await engine().run(server);
    expect(again.downloaded, 1);
    expect(await storage.trackFile('yt_a').exists(), isFalse);
    expect(await storage.trackFile('yt_a', 'm4a').readAsBytes(), server.files['yt_a']);
    expect((await local())['yt_a']!.filePath, storage.trackFile('yt_a', 'm4a').path);
  });

  test('deleting a track removes its M4A too', () async {
    server.addTrack('yt_a', format: 'm4a');
    await engine().run(server);
    await server.deleteTrack('yt_a');
    await engine().run(server);
    expect(await storage.trackFile('yt_a', 'm4a').exists(), isFalse);
  });

  test('listening from one device reaches the other, and grows in place', () async {
    final phone = AppDatabase(NativeDatabase.memory());
    addTearDown(phone.close);
    final phoneEngine = SyncEngine(phone, storage, sharedFolder: true);

    await db.saveListen(uid: 'pc-1', trackId: 'yt_a', startedAtMs: 5000, listenedMs: 40000, counted: true);
    await engine(shared: true).run(server);
    await phoneEngine.run(server);
    var onPhone = await phone.watchAllListens().first;
    expect([for (final h in onPhone) (h.uid, h.listenedMs, h.counted, h.synced)], [('pc-1', 40000, true, true)]);

    // The PC keeps listening to the same stretch.
    await db.saveListen(uid: 'pc-1', trackId: 'yt_a', startedAtMs: 5000, listenedMs: 95000, counted: true);
    await engine(shared: true).run(server);
    await phoneEngine.run(server);
    onPhone = await phone.watchAllListens().first;
    expect(onPhone.single.listenedMs, 95000);
    expect(await phone.watchPlayCounts().first, {'yt_a': 1});
    expect((await db.unsyncedListens()), isEmpty);
  });

  test('plays can be sent on their own, without a full sync', () async {
    server.addTrack('yt_a');
    await db.saveListen(uid: 'pc-1', trackId: 'yt_a', startedAtMs: 5000, listenedMs: 40000, counted: true);
    await engine(shared: true).sendPlays(server);
    expect(server.playsById.keys, ['pc-1']);
    expect(await db.unsyncedListens(), isEmpty);
    expect(await local(), isEmpty); // tracks wait for the next full sync
  });

  test('clearing the history keeps plays the server does not have yet', () async {
    await db.saveListen(uid: 'pc-1', trackId: 'yt_a', startedAtMs: 5000, listenedMs: 40000, counted: true);
    await engine(shared: true).sendPlays(server);
    await db.saveListen(uid: 'pc-2', trackId: 'yt_a', startedAtMs: 9000, listenedMs: 40000, counted: true);
    await db.clearHistory();
    final left = await db.watchAllListens().first;
    expect([for (final h in left) h.uid], ['pc-2']);
    await engine(shared: true).sendPlays(server);
    expect(server.playsById.keys, ['pc-1', 'pc-2']);
  });

  test('a device counts its unsent plays', () async {
    final counts = db.watchUnsyncedListenCount();
    expect(await counts.first, 0);
    await db.saveListen(uid: 'pc-1', trackId: 'yt_a', startedAtMs: 5000, listenedMs: 40000, counted: true);
    expect(await db.watchUnsyncedListenCount().first, 1);
  });

  test('playlist items keep the date they were added on, through the server', () async {
    server
      ..addTrack('yt_a')
      ..addTrack('yt_b');
    final id = '11111111-1111-4111-8111-111111111111';
    await engine().savePlaylist(id, 'Lista', ['yt_a']);
    final first = (await db.playlistAddedDates(id))['yt_a']!;
    await engine().run(server);
    expect(server.itemDates[id], {'yt_a': first}); // sent with the playlist

    await engine().savePlaylist(id, 'Lista', ['yt_b', 'yt_a']);
    await engine().run(server);
    final dates = await db.playlistAddedDates(id);
    expect(dates['yt_a'], first);
    expect(dates['yt_b'], greaterThanOrEqualTo(first));
  });
}
