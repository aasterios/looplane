import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Where this device keeps its music.
///
/// - Windows: the home server's own folder, Desktop\music (tracks\ and covers\),
///   so the PC plays the library directly without copying.
/// - Android: the app's own external folder,
///   /storage/emulated/0/Android/data/app.looplane.looplane/files (tracks/ and covers/).
class MusicStorage {
  MusicStorage(this.root);

  final Directory root;

  Directory get tracksDir => Directory(p.join(root.path, 'tracks'));
  Directory get coversDir => Directory(p.join(root.path, 'covers'));

  /// On the PC: audio files dropped here are added to the library by the server.
  Directory get inboxDir => Directory(p.join(root.path, 'do-dodania'));

  /// Audio file types a track can be stored as (the server says which, see RemoteTrack.format).
  static const audioFormats = ['m4a', 'mp3'];

  File trackFile(String id, [String format = 'mp3']) =>
      File(p.join(tracksDir.path, '$id.${audioFormats.contains(format) ? format : 'mp3'}'));
  File coverFile(String id) => File(p.join(coversDir.path, '$id.jpg'));

  static Future<MusicStorage> forThisDevice() async {
    Directory root;
    if (Platform.isWindows) {
      final home = Platform.environment['USERPROFILE'] ?? Directory.current.path;
      root = Directory(p.join(home, 'Desktop', 'music'));
    } else if (Platform.isAndroid) {
      root = await getExternalStorageDirectory() ?? await getApplicationSupportDirectory();
    } else {
      root = Directory(p.join((await getApplicationSupportDirectory()).path, 'music'));
    }
    final storage = MusicStorage(root);
    await storage.tracksDir.create(recursive: true);
    await storage.coversDir.create(recursive: true);
    return storage;
  }
}
