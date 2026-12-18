import 'dart:io';

import 'package:flutter/services.dart';

const _links = MethodChannel('app.looplane/links');

/// Open a web page in the system browser. Returns false when it could not be opened.
Future<bool> openLink(Uri uri) async {
  if (uri.scheme != 'https') return false;
  try {
    if (Platform.isWindows) {
      final result = await Process.run('rundll32', ['url.dll,FileProtocolHandler', uri.toString()]);
      return result.exitCode == 0;
    }
    if (Platform.isAndroid) {
      await _links.invokeMethod<void>('open', {'url': uri.toString()});
      return true;
    }
  } catch (_) {
    // fall through: the caller offers the address instead
  }
  return false;
}
