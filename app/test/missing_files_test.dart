import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:looplane/data/database.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  TracksCompanion track(String id, {required bool here, bool online = false}) => TracksCompanion.insert(
    id: id,
    title: id,
    filePath: '/music/$id.mp3',
    sizeBytes: 1,
    fileModifiedMs: 0,
    addedAtMs: 0,
    searchKey: id,
    downloaded: Value(here),
    online: Value(online),
  );

  test('counts the tracks of each playlist that have no file here', () async {
    await db.upsertTracks([track('a', here: true), track('b', here: false), track('c', here: false)]);
    await db.savePlaylist(id: 'p1', name: 'P1', updatedAtMs: 1, deleted: false, trackIds: ['a', 'b', 'c']);
    await db.savePlaylist(id: 'p2', name: 'P2', updatedAtMs: 1, deleted: false, trackIds: ['a']);
    expect(await db.watchMissingFiles().first, {'p1': (count: 2, bytes: 2)});

    await db.setDownloaded('b', true);
    await db.setDownloaded('c', true);
    expect(await db.watchMissingFiles().first, isEmpty);
  });

  test('tracks listened to online are not missing files', () async {
    await db.upsertTracks([track('a', here: true), track('o', here: false, online: true)]);
    await db.savePlaylist(id: 'p1', name: 'P1', updatedAtMs: 1, deleted: false, trackIds: ['a', 'o']);
    expect(await db.watchMissingFiles().first, isEmpty);
  });
}
