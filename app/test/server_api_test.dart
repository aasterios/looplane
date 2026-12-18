import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:looplane/net/server_api.dart';
import 'package:looplane/net/server_connection.dart';

http.Response jsonResponse(Object body, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

void main() {
  group('normalizeServerUrl', () {
    test('adds scheme and default port', () {
      expect(normalizeServerUrl('172.24.81.137'), 'http://172.24.81.137:5000');
      expect(normalizeServerUrl(' 172.24.81.137:5055 '), 'http://172.24.81.137:5055');
      expect(normalizeServerUrl('http://pc.tailnet.ts.net:5000/api/'), 'http://pc.tailnet.ts.net:5000');
      expect(normalizeServerUrl('https://example.org'), 'https://example.org');
    });

    test('rejects garbage', () {
      expect(normalizeServerUrl(''), isNull);
      expect(normalizeServerUrl('ftp://x'), isNull);
      expect(normalizeServerUrl('http://'), isNull);
    });
  });

  test('pairing code round trip', () {
    const code = PairingCode('http://172.24.81.137:5000', 'abcdefghijklmnopqrstuvwxyz0123456789_-ABCD');
    final parsed = PairingCode.parse(code.encode())!;
    expect(parsed.url, code.url);
    expect(parsed.token, code.token);
    expect(PairingCode.parse('https://example.org'), isNull);
    expect(PairingCode.parse('looplane://pair?url=x&token=short'), isNull);
  });

  test('home network addresses come before VPN and link-local ones', () {
    expect(rankAddresses(['169.254.74.80', '10.5.0.2', '100.101.1.2', '192.168.0.77', '127.0.0.1', '172.20.0.3']),
        ['192.168.0.77', '172.20.0.3', '10.5.0.2', '100.101.1.2']);
  });

  test('link detection', () {
    expect(looksLikeLink('https://youtu.be/jNQXAC9IVRw'), isTrue);
    expect(looksLikeLink('soundcloud.com/a/b'), isTrue);
    expect(looksLikeLink('spotify:track:4cOdK2wGLETKBW3PvgPWqT'), isTrue);
    expect(looksLikeLink('beyoncé halo'), isFalse);
    expect(isSpotifyLink('https://open.spotify.com/intl-pl/track/4cOdK2wGLETKBW3PvgPWqT'), isTrue);
    expect(isSpotifyLink('https://youtu.be/jNQXAC9IVRw'), isFalse);
  });

  group('ServerApi', () {
    test('sends the token and parses search results with accented text', () async {
      late http.Request seen;
      final api = ServerApi('http://pc:5000', 'secret', client: MockClient((request) async {
        seen = request;
        return jsonResponse({
          'results': [
            {
              'source': 'sc', 'source_id': '1', 'url': 'https://soundcloud.com/a/b', 'title': 'Déjà Vu',
              'artist': 'Beyoncé', 'album': null, 'duration_s': 190, 'thumbnail': null, 'kind': 'song',
              'track_id': 'sc_1', 'in_library': true,
            },
          ],
        });
      }));
      final hits = await api.search('beyoncé', 'soundcloud');
      expect(seen.headers['X-Auth-Token'], 'secret');
      expect(seen.url.queryParameters['type'], 'soundcloud');
      expect(hits.single.title, 'Déjà Vu');
      expect(hits.single.trackId, 'sc_1');
      expect(hits.single.inLibrary, isTrue);
      expect(hits.single.duration, const Duration(seconds: 190));
    });

    test('addTrack: existing track or new job; nulls are not sent', () async {
      final bodies = <Map<String, dynamic>>[];
      final api = ServerApi('http://pc:5000', 't', client: MockClient((request) async {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        bodies.add(body);
        if (body['url'] == 'https://youtu.be/old') {
          return jsonResponse({'status': 'exists', 'track': {'id': 'yt_old', 'title': 'Old', 'size_bytes': 10}});
        }
        return jsonResponse({
          'status': 'queued',
          'job': {'id': 'j1', 'status': 'queued', 'progress': 0, 'error': null, 'track_id': null, 'title': 'New'},
        }, 202);
      }));
      final exists = await api.addTrack('https://youtu.be/old');
      expect(exists.track!.id, 'yt_old');
      final queued = await api.addTrack('https://youtu.be/new', extra: {'title': 'New', 'album': null});
      expect(queued.job!.id, 'j1');
      expect(bodies.last.containsKey('album'), isFalse);
    });

    test('errors carry the server message; 401 asks to pair again', () async {
      final api = ServerApi('http://pc:5000', 't', client: MockClient((request) async {
        if (request.url.path.endsWith('/tracks')) {
          return jsonResponse({'error': 'Tego linku nie obsługuję.', 'code': 'unsupported_url'}, 400);
        }
        return jsonResponse({'error': 'x', 'code': 'unauthorized'}, 401);
      }));
      await expectLater(
        api.addTrack('https://example.org'),
        throwsA(isA<ApiException>().having((e) => e.message, 'message', 'Tego linku nie obsługuję.')),
      );
      await expectLater(api.job('j'), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'unauthorized')));
    });

    test('unreachable server is reported as offline', () async {
      final api = ServerApi('http://pc:5000', 't',
          client: MockClient((request) async => throw http.ClientException('connection refused')));
      await expectLater(api.health(), throwsA(isA<OfflineException>()));
    });

    group('download', () {
      late Directory tmp;
      setUp(() async => tmp = await Directory.systemTemp.createTemp('looplane-dl-'));
      tearDown(() async => tmp.delete(recursive: true));

      final bytes = List<int>.generate(100000, (i) => i % 251);
      final digest = sha256.convert(bytes).toString();
      ServerApi serving(List<int> data) =>
          ServerApi('http://pc:5000', 't', client: MockClient((request) async => http.Response.bytes(data, 200)));

      test('writes the file when size and checksum match, reporting progress', () async {
        final dest = File('${tmp.path}/a.mp3');
        final progress = <double>[];
        await serving(bytes).download('/tracks/a/file', dest,
            expectedSize: bytes.length, expectedSha256: digest, onProgress: progress.add);
        expect(await dest.readAsBytes(), bytes);
        expect(progress.last, 1.0);
        expect(File('${dest.path}.part').existsSync(), isFalse);
      });

      test('rejects a corrupted file and leaves nothing behind', () async {
        final dest = File('${tmp.path}/a.mp3');
        final broken = List<int>.of(bytes)..[500] = 7;
        await expectLater(
          serving(broken).download('/tracks/a/file', dest, expectedSize: bytes.length, expectedSha256: digest),
          throwsA(isA<ApiException>()),
        );
        expect(dest.existsSync(), isFalse);
        expect(File('${dest.path}.part').existsSync(), isFalse);
      });

      test('rejects a truncated file', () async {
        final dest = File('${tmp.path}/a.mp3');
        await expectLater(
          serving(bytes.sublist(0, 5000)).download('/tracks/a/file', dest, expectedSize: bytes.length),
          throwsA(isA<ApiException>()),
        );
        expect(dest.existsSync(), isFalse);
      });
    });
  });

  group('resumable download', () {
    late Directory tmp;
    final data = List<int>.generate(10000, (i) => (i * 31) % 256);
    final hash = sha256.convert(data).toString();

    setUp(() async => tmp = await Directory.systemTemp.createTemp('looplane-dl-'));
    tearDown(() async => tmp.delete(recursive: true));

    MockClient server(List<String?> ranges) => MockClient((request) async {
          final range = request.headers['range'];
          ranges.add(range);
          if (range == null) return http.Response.bytes(data, 200);
          final start = int.parse(RegExp(r'bytes=(\d+)-').firstMatch(range)!.group(1)!);
          return http.Response.bytes(data.sublist(start), 206,
              headers: {'content-range': 'bytes $start-${data.length - 1}/${data.length}'});
        });

    test('continues a .part file with a Range request and checks the whole file', () async {
      final dest = File('${tmp.path}/a.mp3');
      await File('${dest.path}.part').writeAsBytes(data.sublist(0, 4000));
      final ranges = <String?>[];
      final api = ServerApi('http://pc:5000', 't', client: server(ranges));
      await api.download('/tracks/a/file', dest, expectedSize: data.length, expectedSha256: hash, resume: true);
      expect(ranges, ['bytes=4000-']);
      expect(await dest.readAsBytes(), data);
      expect(File('${dest.path}.part').existsSync(), isFalse);
    });

    test('a stale .part that does not match is thrown away', () async {
      final dest = File('${tmp.path}/a.mp3');
      await File('${dest.path}.part').writeAsBytes(List.filled(4000, 7));
      final api = ServerApi('http://pc:5000', 't', client: server([]));
      await expectLater(
          api.download('/tracks/a/file', dest, expectedSize: data.length, expectedSha256: hash, resume: true),
          throwsA(isA<ApiException>()));
      expect(File('${dest.path}.part').existsSync(), isFalse, reason: 'next try starts from zero');
      expect(dest.existsSync(), isFalse);
    });

    test('a server that ignores Range sends the whole file again', () async {
      final dest = File('${tmp.path}/a.mp3');
      await File('${dest.path}.part').writeAsBytes(data.sublist(0, 4000));
      final api = ServerApi('http://pc:5000', 't',
          client: MockClient((request) async => http.Response.bytes(data, 200)));
      await api.download('/tracks/a/file', dest, expectedSize: data.length, expectedSha256: hash, resume: true);
      expect(await dest.readAsBytes(), data);
    });
  });
}
