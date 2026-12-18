import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:looplane/data/database.dart';
import 'package:looplane/net/server_api.dart';
import 'package:looplane/net/server_connection.dart';

/// A tiny stand-in for the Looplane server that only answers /api/health.
Future<HttpServer> fakeServer() async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((request) {
    request.response
      ..headers.contentType = ContentType.json
      ..write(jsonEncode({'app': 'looplane', 'authenticated': true, 'status': 'ok'}))
      ..close();
  });
  return server;
}

String urlOf(HttpServer s) => 'http://127.0.0.1:${s.port}';

Future<String> deadUrl() async {
  final s = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  final url = urlOf(s);
  await s.close(force: true);
  return url;
}

const token = 'abcdefghijklmnopqrstuvwxyz';

void main() {
  test('pairing code carries the Tailscale address', () {
    final code = PairingCode('http://192.168.1.5:5000', token, alternatives: ['http://100.101.102.103:5000']);
    final back = PairingCode.parse(code.encode())!;
    expect(back.url, 'http://192.168.1.5:5000');
    expect(back.alternatives, ['http://100.101.102.103:5000']);
    expect(PairingCode.parse(PairingCode('http://192.168.1.5:5000', token).encode())!.alternatives, isEmpty);
    expect(isTailscaleAddress('100.101.102.103'), isTrue);
    expect(isTailscaleAddress('100.63.0.1'), isFalse);
    expect(isTailscaleAddress('192.168.1.5'), isFalse);
  });

  test('plain messages for any failure', () {
    expect(friendlyError(const SocketException('refused')), 'No connection to the server.');
    expect(friendlyError(const ApiException('Serwer mówi nie.')), 'Serwer mówi nie.');
    expect(friendlyError(const FileSystemException('x', 'p', OSError('No space', 28))), 'The device is out of space.');
    expect(friendlyError(StateError('Bad state: weird')), isNot(contains('Bad state')));
  });

  group('away from home', () {
    late AppDatabase db;
    late ServerConnection connection;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      connection = ServerConnection(db);
    });

    tearDown(() async {
      connection.dispose();
      await db.close();
    });

    test('pairing away from home uses the address that answers', () async {
      final tailscale = await fakeServer();
      final home = await deadUrl();
      expect(await connection.pair(home, token, alternatives: [urlOf(tailscale)]), isNull);
      expect(connection.url, urlOf(tailscale));
      expect(connection.addresses, [urlOf(tailscale), home], reason: 'the home address is kept for later');
      await tailscale.close(force: true);
    });

    test('switches to another address when the current one stops answering', () async {
      final home = await fakeServer();
      final tailscale = await fakeServer();
      expect(await connection.pair(urlOf(home), token, alternatives: [urlOf(tailscale)]), isNull);
      expect(connection.url, urlOf(home));

      await home.close(force: true); // left the house
      expect(await connection.check(), ServerStatus.online);
      expect(connection.url, urlOf(tailscale));

      await tailscale.close(force: true);
      expect(await connection.check(), ServerStatus.offline);
    });
  });
}
