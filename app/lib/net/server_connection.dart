import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:path/path.dart' as p;

import '../data/database.dart';
import 'server_api.dart';
import '../l10n/l10n.dart';

enum ServerStatus { notConfigured, checking, online, offline, unauthorized }

/// The pairing with the home server and whether it is reachable right now.
class ServerConnection extends ChangeNotifier {
  ServerConnection(this._db);

  static const _urlKey = 'server_url';
  static const _tokenKey = 'server_token';
  static const _altKey = 'server_urls_alt';

  final AppDatabase _db;
  Timer? _timer;
  ServerApi? _api;
  ServerStatus _status = ServerStatus.notConfigured;

  /// Every address of the server that is known to work (home network, Tailscale),
  /// in the order to try them. The one in use is [url].
  List<String> _addresses = const [];
  List<String> get addresses => _addresses;

  ServerStatus get status => _status;
  bool get isOnline => _status == ServerStatus.online;
  ServerApi? get api => _api;
  String? get url => _api?.baseUrl;
  String? get token => _api?.token;

  Future<void> start() async {
    final url = await _db.getSetting(_urlKey);
    final token = await _db.getSetting(_tokenKey);
    _addresses = [?url, ...decodeAddresses(await _db.getSetting(_altKey))];
    // On the PC the server is local: look it up at the best address first (the saved
    // one may belong to a VPN that is switched off later).
    final local = Platform.isWindows && await connectToLocalServer();
    if (!local && url != null && token != null) {
      _use(ServerApi(url, token));
      await check();
    }
    _probeEvery30s();
    // A phone in a pocket playing music would otherwise wake its radio every half minute
    // for a status nobody looks at. Hidden: no probes (a network change still checks, see
    // SyncController); shown again: check at once, then every half minute as before.
    _lifecycle = AppLifecycleListener(
      onHide: () {
        _timer?.cancel();
        _timer = null;
      },
      onShow: () {
        _probeEvery30s();
        unawaited(_probe30s());
      },
    );
  }

  AppLifecycleListener? _lifecycle;

  void _probeEvery30s() => _timer ??= Timer.periodic(const Duration(seconds: 30), (_) => _probe30s());

  Future<void> _probe30s() async {
    if (_api == null) return;
    if (await check() != ServerStatus.online && Platform.isWindows) await connectToLocalServer();
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    _timer?.cancel();
    _api?.close();
    super.dispose();
  }

  void _use(ServerApi api) {
    _api?.close();
    _api = api;
  }

  void _set(ServerStatus status) {
    if (status == _status) return;
    _status = status;
    notifyListeners();
  }

  Future<ServerStatus> check() async {
    final api = _api;
    if (api == null) {
      _set(ServerStatus.notConfigured);
      return _status;
    }
    final status = await _probe(api);
    if (status == ServerStatus.offline) {
      // At home the Wi-Fi address works, away from home the Tailscale one: try the others.
      for (final other in _addresses.where((a) => a != api.baseUrl)) {
        final candidate = ServerApi(other, api.token);
        if (await _probe(candidate) == ServerStatus.online) {
          _use(candidate);
          _set(ServerStatus.online);
          notifyListeners(); // the address changed even if the status did not
          return _status;
        }
        candidate.close();
      }
    }
    _set(status);
    return _status;
  }

  static Future<ServerStatus> _probe(ServerApi api) async {
    try {
      final health = await api.health();
      return !health.isLooplane
          ? ServerStatus.offline
          : health.authenticated
              ? ServerStatus.online
              : ServerStatus.unauthorized;
    } catch (_) {
      return ServerStatus.offline;
    }
  }

  /// Save a pairing after checking it works. Returns an error message, or null when connected.
  Future<String?> pair(String rawUrl, String token, {List<String> alternatives = const []}) async {
    final url = normalizeServerUrl(rawUrl);
    if (url == null) return l10n.badAddress;
    token = token.trim();
    if (token.isEmpty) return l10n.enterToken;
    final alts = alternatives.where((a) => a != url).toList();
    // Paired away from home: the home address does not answer, but Tailscale may.
    if (alts.isNotEmpty) {
      final first = ServerApi(url, token);
      final reachable = await _probe(first) != ServerStatus.offline;
      first.close();
      if (!reachable) {
        for (final alt in alts) {
          final api = ServerApi(alt, token);
          final ok = await _probe(api) == ServerStatus.online;
          api.close();
          if (ok) return pair(alt, token, alternatives: [url, ...alts.where((a) => a != alt)]);
        }
      }
    }
    final api = ServerApi(url, token);
    try {
      final health = await api.health();
      if (!health.isLooplane) {
        api.close();
        return l10n.otherProgram;
      }
      if (!health.authenticated) {
        api.close();
        return l10n.tokenWrong;
      }
    } catch (_) {
      api.close();
      return l10n.cannotConnect(url);
    }
    await _db.putSetting(_urlKey, url);
    await _db.putSetting(_tokenKey, token);
    await _db.putSetting(_altKey, encodeAddresses(alts));
    _addresses = [url, ...alts];
    _use(api);
    _set(ServerStatus.online);
    return null;
  }

  /// Windows: the server runs on this PC; its token is in Desktop\music\config.json.
  Future<bool> connectToLocalServer() async {
    final local = await readLocalServerConfig();
    if (local == null) return false;
    for (final host in await _localAddresses()) {
      if (await pair('http://$host:${local.port}', local.token) == null) return true;
    }
    return false;
  }

  /// Addresses of this PC a phone can use (for the pairing QR code): the best home
  /// network address first, then the Tailscale address for use away from home.
  Future<List<String>> addressesForPhone() async {
    final local = await readLocalServerConfig();
    final token = _api?.token ?? local?.token;
    if (token == null) return const [];
    final port = local?.port ?? Uri.parse(_api!.baseUrl).port;
    final hosts = (await _localAddresses()).where((h) => !_isLoopback(h));
    String? home;
    final tailscale = <String>[];
    for (final host in hosts) {
      final isTs = isTailscaleAddress(host);
      if (!isTs && home != null) continue;
      final api = ServerApi('http://$host:$port', token);
      final ok = await _probe(api) == ServerStatus.online;
      api.close();
      if (!ok) continue;
      if (isTs) {
        tailscale.add(api.baseUrl);
      } else {
        home = api.baseUrl;
      }
    }
    return [?home, ...tailscale];
  }

  static bool _isLoopback(String host) => host == '127.0.0.1' || host == 'localhost' || host == '::1';

  /// Loopback first, then this PC's addresses in the order a phone is most likely to
  /// reach them: home Wi-Fi/Ethernet (192.168.x), 172.16-31.x, 10.x (often a VPN such
  /// as NordLynx), then the rest (e.g. Tailscale 100.x).
  static Future<List<String>> _localAddresses() async {
    final found = <String>[];
    try {
      final interfaces = await NetworkInterface.list(type: InternetAddressType.IPv4);
      found.addAll([for (final i in interfaces) ...i.addresses.map((a) => a.address)]);
    } catch (_) {
      // no network interfaces: loopback only
    }
    return ['127.0.0.1', ...rankAddresses(found)];
  }
}

class LocalServerConfig {
  const LocalServerConfig(this.token, this.port);
  final String token;
  final int port;
}

/// Reads the token and port the server keeps next to the music on this PC.
Future<LocalServerConfig?> readLocalServerConfig() async {
  if (!Platform.isWindows) return null;
  final home = Platform.environment['USERPROFILE'];
  if (home == null) return null;
  final file = File(p.join(home, 'Desktop', 'music', 'config.json'));
  try {
    final json = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
    final token = json['token'] as String?;
    if (token == null || token.isEmpty) return null;
    return LocalServerConfig(token, (json['port'] as num?)?.toInt() ?? 5000);
  } catch (_) {
    return null;
  }
}

/// Tailscale gives devices addresses in 100.64.0.0/10.
bool isTailscaleAddress(String host) {
  final parts = host.split('.');
  if (parts.length != 4 || parts[0] != '100') return false;
  final second = int.tryParse(parts[1]) ?? -1;
  return second >= 64 && second <= 127;
}

String encodeAddresses(List<String> addresses) => jsonEncode(addresses);

List<String> decodeAddresses(String? raw) {
  try {
    return [for (final a in jsonDecode(raw ?? '[]') as List) a as String];
  } catch (_) {
    return const [];
  }
}

/// Usable addresses, best first for reaching this PC from a phone at home.
List<String> rankAddresses(Iterable<String> addresses) {
  int rank(String a) {
    if (a.startsWith('192.168.')) return 0;
    if (RegExp(r'^172\.(1[6-9]|2\d|3[01])\.').hasMatch(a)) return 1;
    if (a.startsWith('10.')) return 2;
    return 3;
  }

  final usable = addresses.where((a) => !a.startsWith('127.') && !a.startsWith('169.254.')).toSet().toList();
  usable.sort((a, b) => rank(a).compareTo(rank(b)));
  return usable;
}
