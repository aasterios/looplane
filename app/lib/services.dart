import 'package:material_ui/material_ui.dart';

import 'data/database.dart';
import 'data/library_scanner.dart';
import 'data/storage.dart';
import 'net/downloads.dart';
import 'net/server_connection.dart';
import 'player/audio_handler.dart';
import 'sync/sync_controller.dart';

/// Everything the screens need, handed down the widget tree.
class AppServices {
  AppServices({
    required this.db,
    required this.storage,
    required this.player,
    required this.scanner,
    required this.connection,
    required this.downloads,
    required this.sync,
  });

  final AppDatabase db;
  final MusicStorage storage;
  final LooplaneAudioHandler player;
  final LibraryScanner scanner;
  final ServerConnection connection;
  final DownloadManager downloads;
  final SyncController sync;
}

class Services extends InheritedWidget {
  const Services({super.key, required this.services, required super.child});

  final AppServices services;

  static AppServices of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<Services>()!.services;

  /// The services, or null where there are none (a widget shown on its own in a test).
  static AppServices? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<Services>()?.services;

  @override
  bool updateShouldNotify(Services oldWidget) => oldWidget.services != services;
}

/// For snack bars from places without a BuildContext (downloads finishing).
final scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();
