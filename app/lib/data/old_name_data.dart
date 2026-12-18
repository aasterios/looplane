import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// The app was once called Looplane, and on Windows its data lived in %APPDATA%\app.looplane\Looplane.
/// Renamed, Windows gives it %APPDATA%\app.looplane\Looplane. On the first start after the
/// rename, the library database (and anything else there) is copied across, so songs,
/// playlists and plays carry on. The old folder is left as it was, as a backup.
///
/// Android gives the renamed app a new sandbox the old one's data can't be read from.
Future<void> bringOverOldNameData() async {
  if (!Platform.isWindows) return;
  try {
    final appData = Platform.environment['APPDATA'];
    if (appData == null) return;
    final old = Directory(p.join(appData, 'app.looplane', 'Looplane'));
    if (!old.existsSync() || !File(p.join(old.path, 'looplane.sqlite')).existsSync()) return;
    final now = await getApplicationSupportDirectory();
    if (File(p.join(now.path, 'looplane.sqlite')).existsSync()) return; // already here
    now.createSync(recursive: true);
    for (final entity in old.listSync(recursive: true)) {
      final rel = p.relative(entity.path, from: old.path);
      if (rel.contains('uszkodzona')) continue; // a damaged copy kept from an old repair
      // looplane.sqlite, looplane.sqlite-wal, looplane.sqlite-shm → looplane.sqlite…
      final target = p.join(now.path, rel.startsWith('looplane.sqlite') ? rel.replaceFirst('looplane', 'looplane') : rel);
      if (entity is Directory) {
        Directory(target).createSync(recursive: true);
      } else if (entity is File) {
        File(target).parent.createSync(recursive: true);
        entity.copySync(target);
      }
    }
  } catch (_) {
    // A failed copy leaves the old data untouched; the app starts with an empty library.
  }
}
