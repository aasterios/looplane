import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:looplane/data/library_scanner.dart';
import 'package:looplane/data/storage.dart';
import 'package:looplane/net/downloads.dart';
import 'package:looplane/net/server_api.dart';
import 'package:looplane/net/server_connection.dart';

/// The server already has the track: addTrack answers with it at once.
class _FakeApi implements ServerApi {
  int adds = 0;

  @override
  Future<AddResult> addTrack(String url, {Map<String, Object?> extra = const {}}) async {
    adds++;
    return const AddResult(
      track: RemoteTrack(id: 't1', title: 'Song', sizeBytes: 3),
    );
  }

  @override
  Future<void> download(
    String path,
    File dest, {
    int? expectedSize,
    String? expectedSha256,
    void Function(double)? onProgress,
    bool resume = false,
  }) async {
    await dest.parent.create(recursive: true);
    await dest.writeAsBytes([1, 2, 3]);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeConnection implements ServerConnection {
  _FakeConnection(this.api);

  @override
  final ServerApi api;

  @override
  bool get isOnline => true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeScanner implements LibraryScanner {
  @override
  Future<ScanResult> scan() async => const ScanResult(added: 0, updated: 0, removed: 0, total: 1);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _hit = SearchHit(
  source: 'ytmusic',
  sourceId: 'abc',
  url: 'https://music.youtube.com/watch?v=abc',
  title: 'Song',
  trackId: 't1',
);

void main() {
  late Directory dir;
  late DownloadManager downloads;
  late List<String> notices;
  late List<(String, String)> added;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('looplane_downloads');
    downloads = DownloadManager(_FakeConnection(_FakeApi()), MusicStorage(dir), _FakeScanner());
    notices = [];
    added = [];
    downloads.notices.listen(notices.add);
  });

  tearDown(() async {
    downloads.dispose();
    await dir.delete(recursive: true);
  });

  test('a download for a playlist lands in that playlist', () async {
    downloads.addToPlaylist = (playlistId, trackId) async {
      added.add((playlistId, trackId));
      return (name: 'Na trening', added: true);
    };
    await downloads.addHit(_hit, playlist: (id: 'p1', name: 'Na trening'));
    await pumpEventQueue();
    expect(downloads.taskFor('t1')!.phase, DownloadPhase.done);
    expect(added, [('p1', 't1')]);
    expect(notices, ['Added to "Na trening": Song']);
  });

  test('a plain download touches no playlist', () async {
    downloads.addToPlaylist = (playlistId, trackId) async {
      added.add((playlistId, trackId));
      return (name: 'x', added: true);
    };
    await downloads.addHit(_hit);
    await pumpEventQueue();
    expect(added, isEmpty);
    expect(notices, ['Added to the Library: Song']);
  });

  test('a playlist deleted meanwhile is reported, the track stays in the library', () async {
    downloads.addToPlaylist = (playlistId, trackId) async => null;
    await downloads.addHit(_hit, playlist: (id: 'p1', name: 'Stara'));
    await pumpEventQueue();
    expect(downloads.taskFor('t1')!.phase, DownloadPhase.done);
    expect(notices, ['Added to the Library: Song. The playlist "Stara" no longer exists.']);
  });

  test('a track already on the playlist is reported', () async {
    downloads.addToPlaylist = (playlistId, trackId) async => (name: 'Na trening', added: false);
    await downloads.addHit(_hit, playlist: (id: 'p1', name: 'Na trening'));
    await pumpEventQueue();
    expect(notices, ['The song is already in the playlist "Na trening": Song']);
  });

  test('the chosen playlist is remembered', () {
    var changes = 0;
    downloads.addListener(() => changes++);
    downloads.target = (id: 'p1', name: 'Na trening');
    expect(downloads.target?.name, 'Na trening');
    downloads.target = null;
    expect(downloads.target, isNull);
    expect(changes, 2);
  });
}
