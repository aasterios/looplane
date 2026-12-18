import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'server_api.dart';
import '../l10n/l10n.dart';

/// Version baked in by tool/build_release.ps1 (--dart-define=LOOPLANE_VERSION=x.y.z);
/// empty in builds made another way (flutter run).
const String kBuildVersion = String.fromEnvironment('LOOPLANE_VERSION');

/// The version as shown to the user.
String get appVersionLabel => kBuildVersion.isEmpty ? l10n.devVersion : kBuildVersion;

/// The newest Android build the home server offers (from tool/build_release.ps1).
class AppRelease {
  const AppRelease({required this.version, required this.size, required this.sha256});

  factory AppRelease.fromJson(Map<String, dynamic> json) => AppRelease(
    version: json['version'] as String,
    size: (json['size'] as num).toInt(),
    sha256: json['sha256'] as String,
  );

  final String version;
  final int size;
  final String sha256;
}

/// Compares "1.2.10"-style versions part by part; a "+build" suffix is ignored.
/// Returns a negative number when [a] is older than [b], 0 when equal.
int compareVersions(String a, String b) {
  List<int> parts(String v) => v.split('+').first.trim().split('.').map((s) => int.tryParse(s.trim()) ?? 0).toList();
  final x = parts(a), y = parts(b);
  for (var i = 0; i < x.length || i < y.length; i++) {
    final d = (i < x.length ? x[i] : 0) - (i < y.length ? y[i] : 0);
    if (d != 0) return d;
  }
  return 0;
}

/// Talks to the Android side (MainActivity.kt): own version and the system installer.
class AppInstaller {
  static const _channel = MethodChannel('app.looplane/installer');

  static bool get supported => Platform.isAndroid;

  static Future<String?> currentVersion() => _channel.invokeMethod<String>('version');

  static Future<bool> canInstall() async => await _channel.invokeMethod<bool>('canInstall') ?? false;

  static Future<void> openInstallSettings() => _channel.invokeMethod<void>('openInstallSettings');

  /// Downloads the APK into cache/updates/ (resuming an interrupted download,
  /// checking size and sha256), removing older ones, and returns the file.
  static Future<File> download(ServerApi api, AppRelease release, {void Function(double)? onProgress}) async {
    final dir = Directory(p.join((await getTemporaryDirectory()).path, 'updates'));
    await dir.create(recursive: true);
    final dest = File(p.join(dir.path, 'Looplane-${release.version}.apk'));
    await for (final old in dir.list()) {
      if (old is File &&
          p.basename(old.path) != p.basename(dest.path) &&
          p.basename(old.path) != '${p.basename(dest.path)}.part') {
        await old.delete().catchError((_) => old);
      }
    }
    if (await dest.exists() && await dest.length() == release.size) return dest;
    await api.download(
      '/app/android/apk',
      dest,
      expectedSize: release.size,
      expectedSha256: release.sha256,
      onProgress: onProgress,
      resume: true,
    );
    return dest;
  }

  /// Opens the system installer; Android asks the user to confirm the update.
  static Future<void> install(File apk) => _channel.invokeMethod<void>('install', {'path': apk.path});
}
