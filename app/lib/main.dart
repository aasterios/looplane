import 'ui/escape_back.dart';

import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'data/database.dart';
import 'data/library_scanner.dart';
import 'data/old_name_data.dart';
import 'data/storage.dart';
import 'net/downloads.dart';
import 'net/server_connection.dart';
import 'player/audio_handler.dart';
import 'services.dart';
import 'sync/sync_controller.dart';
import 'sync/sync_engine.dart';
import 'ui/home_shell.dart';
import 'ui/theme.dart';
import 'ui/welcome/welcome_gate.dart';
import 'ui/appearance.dart';
import 'l10n/l10n.dart';
import 'ui/window_caption.dart';

const _channelId = 'app.looplane.looplane.playback';

/// Android keeps the name a notification channel was created with; this renames it.
Future<void> _nameNotificationChannel() async {
  if (!Platform.isAndroid) return;
  try {
    await const MethodChannel('app.looplane/notifications')
        .invokeMethod<void>('rename', {'id': _channelId, 'name': l10n.playbackChannel});
  } on Exception {
    // The old name stays; nothing else depends on it.
  }
}

/// Decoded pictures Flutter keeps for reuse: at most 48 MB instead of its default 100 MB
/// (covers are decoded small; a realm picture is about 4 MB), and none kept while the
/// window is minimised or the app is in the background. Pictures on screen stay.
void _limitPictureMemory() {
  PaintingBinding.instance.imageCache.maximumSizeBytes = 48 << 20;
  // registers itself with the binding, which keeps it for the app's lifetime
  AppLifecycleListener(onHide: PaintingBinding.instance.imageCache.clear);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _limitPictureMemory();
  await bringOverOldNameData(); // the data of the app's old name (Looplane), once
  registerFontLicenses();
  final db = AppDatabase();
  // Before anything that words text: the notification channel is named right below.
  // Read before the first choice is stored: what the first start still has to show.
  final firstRun = await FirstRun.read(db);
  await loadLanguage(db);
  await loadAppearance(db);
  final storage = await MusicStorage.forThisDevice();
  final player = await AudioService.init(
    builder: () => LooplaneAudioHandler(db),
    config: AudioServiceConfig(
      androidNotificationChannelId: _channelId,
      androidNotificationChannelName: l10n.playbackChannel,
      androidNotificationIcon: 'drawable/ic_stat_looplane',
      androidStopForegroundOnPause: true,
    ),
  );
  unawaited(_nameNotificationChannel());
  appLanguage.addListener(() {
    player.relabel();
    unawaited(_nameNotificationChannel());
  });
  final scanner = LibraryScanner(db, storage);
  final connection = ServerConnection(db);
  final engine = SyncEngine(
    db,
    storage,
    // On the PC the server writes into the same Desktop\music folder the app plays from.
    sharedFolder: Platform.isWindows,
    onTrackRemoved: player.removeTrack,
    isInUse: player.isQueued,
  );
  final sync = SyncController(engine, connection, db);
  player.streamUri = (id) => connection.isOnline ? connection.api?.streamUri(id) : null;
  player.prepareStream = (id, {url, wait = false}) async {
    final api = connection.isOnline ? connection.api : null;
    if (api != null) await api.prepareStream(id, url: url, wait: wait);
  };
  player.endlessPool = (playlistId) async {
    final List<Track> tracks;
    if (playlistId == null) {
      tracks = await db.allTracks();
    } else {
      final playlist = await db.playlistById(playlistId);
      tracks = (await db.tracksById(playlist?.trackIds ?? const [])).values.toList();
    }
    // Offline, only tracks whose file is here can play.
    return [
      for (final t in tracks)
        if (connection.isOnline || t.downloaded) t.id,
    ];
  };
  final services = AppServices(
    db: db,
    storage: storage,
    player: player,
    scanner: scanner,
    connection: connection,
    downloads: DownloadManager(connection, storage, scanner),
    sync: sync,
  );
  services.downloads.onTrackAdded = () => unawaited(sync.syncNow());
  services.downloads.refreshLibrary = () async {
    await sync.syncNow();
  };
  services.downloads.addToPlaylist = (playlistId, trackId) async {
    final current = await db.playlistById(playlistId);
    if (playlistId != kFavoritesId && (current == null || current.playlist.deleted)) return null;
    final outcome = await sync.addToPlaylist(playlistId, [trackId]);
    return (name: playlistName(playlistId, current?.playlist.name ?? ''), added: outcome.added > 0);
  };
  services.downloads.notices.listen(
    (text) => scaffoldMessengerKey.currentState?.showSnackBar(SnackBar(content: Text(text))),
  );

  runApp(LooplaneApp(services: services, firstRun: firstRun));
  // Pick up files added or removed while the app was closed, then bring back the queue;
  // sync starts after the scan so it sees which files are here.
  unawaited(
    services.scanner.scan().whenComplete(() async {
      await player.restore();
      await sync.start();
    }),
  );
  unawaited(connection.start());
}

class LooplaneApp extends StatelessWidget {
  const LooplaneApp({super.key, required this.services, this.firstRun = const FirstRun()});

  final AppServices services;
  final FirstRun firstRun;

  static final _navigator = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    return Services(
      services: services,
      // The theme follows the look chosen in Settings → Appearance.
      child: ListenableBuilder(
        listenable: Listenable.merge([appLanguage, appAppearance]),
        builder: (context, _) => MaterialApp(
          title: 'Looplane',
          debugShowCheckedModeBanner: false,
          scaffoldMessengerKey: scaffoldMessengerKey,
          navigatorKey: _navigator,
          locale: appLanguage.value.locale,
          supportedLocales: AppStrings.supportedLocales,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (context, child) => LanguageScope(
            // The gradient under every page too, so a page transition never shows the black window.
            child: AppearanceScope(
              child: AppBackdrop(child: WindowCaption(child: EscapeGoesBack(navigator: _navigator, child: child!))),
            ),
          ),
          themeMode: ThemeMode.dark,
          darkTheme: buildTheme(),
          home: WelcomeGate(db: services.db, firstRun: firstRun, child: const HomeShell()),
        ),
      ),
    );
  }
}
