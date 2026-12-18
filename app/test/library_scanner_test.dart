import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:looplane/data/database.dart';
import 'package:looplane/data/library_scanner.dart';
import 'package:looplane/data/storage.dart';

bool get hasFfmpeg {
  try {
    return Process.runSync('ffmpeg', ['-version']).exitCode == 0;
  } catch (_) {
    return false;
  }
}

/// A short tagged MP3 like the ones the server writes.
Future<void> makeMp3(String path, {String? title, String? artist, double seconds = 1}) async {
  final result = await Process.run('ffmpeg', [
    '-hide_banner', '-loglevel', 'error', '-y', '-f', 'lavfi', '-i', 'sine=frequency=440:duration=$seconds',
    '-c:a', 'libmp3lame', '-b:a', '64k',
    if (title != null) ...['-metadata', 'title=$title'],
    if (artist != null) ...['-metadata', 'artist=$artist'],
    '-id3v2_version', '3', path,
  ]);
  if (result.exitCode != 0) throw StateError('ffmpeg failed: ${result.stderr}');
}

/// A short tagged M4A (AAC) like the ones the server writes since M4A.
Future<void> makeM4a(String path, {String? title}) async {
  final result = await Process.run('ffmpeg', [
    '-hide_banner', '-loglevel', 'error', '-y', '-f', 'lavfi', '-i', 'sine=frequency=440:duration=1',
    '-c:a', 'aac', '-b:a', '64k',
    if (title != null) ...['-metadata', 'title=$title'],
    path,
  ]);
  if (result.exitCode != 0) throw StateError('ffmpeg failed: ${result.stderr}');
}

void main() {
  late Directory tmp;
  late AppDatabase db;
  late MusicStorage storage;
  late LibraryScanner scanner;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('looplane-scan-');
    storage = MusicStorage(tmp);
    await storage.tracksDir.create();
    await storage.coversDir.create();
    db = AppDatabase(NativeDatabase.memory());
    scanner = LibraryScanner(db, storage);
  });

  tearDown(() async {
    await db.close();
    await tmp.delete(recursive: true);
  });

  test('picks up new files with their tags, cover and duration', () async {
    await makeMp3(storage.trackFile('yt_aaaaaaaaaaa').path, title: 'Déjà Vu', artist: 'Beyoncé', seconds: 2);
    await makeMp3(storage.trackFile('yt_bbbbbbbbbbb').path);
    await storage.coverFile('yt_aaaaaaaaaaa').writeAsBytes([0xff, 0xd8, 0xff]);

    final result = await scanner.scan();
    expect(result.added, 2);
    expect(result.total, 2);

    final byId = {for (final t in await db.allTracks()) t.id: t};
    final a = byId['yt_aaaaaaaaaaa']!;
    expect(a.title, 'Déjà Vu');
    expect(a.artist, 'Beyoncé');
    expect(a.coverPath, storage.coverFile('yt_aaaaaaaaaaa').path);
    expect(a.durationMs, inInclusiveRange(1800, 2300));
    expect(a.searchKey, contains('beyonce'));

    final b = byId['yt_bbbbbbbbbbb']!;
    expect(b.title, 'yt_bbbbbbbbbbb', reason: 'untagged files fall back to their name');
    expect(b.coverPath, isNull);
  }, skip: hasFfmpeg ? false : 'ffmpeg not installed');

  test('second scan is a no-op; removed files disappear; added cover is noticed', () async {
    await makeMp3(storage.trackFile('yt_aaaaaaaaaaa').path, title: 'A');
    await makeMp3(storage.trackFile('yt_bbbbbbbbbbb').path, title: 'B');
    await scanner.scan();

    final again = await scanner.scan();
    expect((again.added, again.updated, again.removed), (0, 0, 0));

    await storage.trackFile('yt_bbbbbbbbbbb').delete();
    await storage.coverFile('yt_aaaaaaaaaaa').writeAsBytes([1]);
    final third = await scanner.scan();
    expect(third.removed, 1);
    expect(third.updated, 1);
    final tracks = await db.allTracks();
    expect(tracks.map((t) => t.id), ['yt_aaaaaaaaaaa']);
    expect(tracks.single.coverPath, isNotNull);
  }, skip: hasFfmpeg ? false : 'ffmpeg not installed');

  test('ignores files that are not audio', () async {
    await File(p.join(storage.tracksDir.path, 'notes.txt')).writeAsString('x');
    expect((await scanner.scan()).total, 0);
  });

  test('reads M4A files too, and prefers the M4A when both are there', () async {
    await makeM4a(storage.trackFile('yt_aaaaaaaaaaa', 'm4a').path, title: 'Nowy');
    await makeMp3(storage.trackFile('yt_bbbbbbbbbbb').path, title: 'Stary');
    await makeM4a(storage.trackFile('yt_bbbbbbbbbbb', 'm4a').path, title: 'Stary w M4A');
    expect((await scanner.scan()).total, 2);
    final byId = {for (final t in await db.allTracks()) t.id: t};
    expect(byId['yt_aaaaaaaaaaa']!.title, 'Nowy');
    expect(byId['yt_aaaaaaaaaaa']!.durationMs, closeTo(1000, 150));
    expect(byId['yt_bbbbbbbbbbb']!.filePath, storage.trackFile('yt_bbbbbbbbbbb', 'm4a').path);
  }, skip: hasFfmpeg ? false : 'ffmpeg not installed');
}
