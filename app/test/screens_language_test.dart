/// The main screens in every language on a narrow phone: nothing overflows, and nothing
/// Polish is left on screen in English or Spanish.
library;

import 'dart:io';

import 'package:audio_service/audio_service.dart' show MediaItem;
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:looplane/data/database.dart';
import 'package:looplane/data/library_scanner.dart';
import 'package:looplane/data/storage.dart';
import 'package:looplane/l10n/l10n.dart';
import 'package:looplane/net/downloads.dart';
import 'package:looplane/net/server_connection.dart';
import 'package:looplane/player/audio_handler.dart';
import 'package:looplane/services.dart';
import 'package:looplane/sync/sync_controller.dart';
import 'package:looplane/sync/sync_engine.dart';
import 'package:looplane/ui/appearance_screen.dart';
import 'package:looplane/ui/changelog_screen.dart';
import 'package:looplane/ui/history_screen.dart';
import 'package:looplane/ui/home_shell.dart';
import 'package:looplane/ui/player_bar.dart';
import 'package:looplane/ui/player_screen.dart';
import 'package:flutter/services.dart';
import 'package:looplane/ui/podcasts_screen.dart';
import 'package:looplane/ui/queue_screen.dart';
import 'package:looplane/ui/server_screens.dart';
import 'package:looplane/ui/settings_screen.dart';
import 'package:looplane/ui/theme.dart';

import 'audio_handler_test.dart' show FakePlayer;

/// Words only Polish has among the three; diacritics Spanish does not use.
final _polish = RegExp(r'[ąćęłńśźżĄĆĘŁŃŚŹŻ]|\b(Utwory|Anuluj|Wersja|Ustawienia|Szukaj|Pobierz|Zapisz|Teraz)\b');

Future<void> _loadFonts() async {
  for (final (family, files) in [
    ('Outfit', ['Outfit-Medium', 'Outfit-SemiBold', 'Outfit-Bold']),
    ('WorkSans', ['WorkSans-Regular', 'WorkSans-Medium', 'WorkSans-SemiBold']),
  ]) {
    final loader = FontLoader(family);
    for (final file in files) {
      loader.addFont(File('assets/fonts/$file.ttf').readAsBytes().then((b) => ByteData.sublistView(b)));
    }
    await loader.load();
  }
}

void main() {
  late AppDatabase db;
  late Directory dir;
  late AppServices services;

  setUpAll(_loadFonts);

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    dir = await Directory.systemTemp.createTemp('looplane_screens');
    final storage = MusicStorage(dir);
    final player = LooplaneAudioHandler(db, player: FakePlayer(), configureSession: false);
    final scanner = LibraryScanner(db, storage);
    final connection = ServerConnection(db);
    services = AppServices(
      db: db,
      storage: storage,
      player: player,
      scanner: scanner,
      connection: connection,
      downloads: DownloadManager(connection, storage, scanner),
      sync: SyncController(SyncEngine(db, storage, sharedFolder: false), connection, db),
    );
    await db.upsertTracks([TracksCompanion.insert(
      id: 'a',
      title: 'Song',
      artist: const Value('Artist'),
      filePath: '${dir.path}/a.mp3',
      sizeBytes: 1000,
      fileModifiedMs: 0,
      addedAtMs: 0,
      searchKey: 'song artist',
    )]);
    // Entries are stored as Polish sentences, older ones always were.
    await db.log('info', 'Usunięto z biblioteki: Song');
    await db.log('error', 'Synchronizacja nie powiodła się: Brak połączenia z serwerem.');
  });

  tearDown(() async {
    appLanguage.value = AppLanguage.en;
    await db.close();
    await dir.delete(recursive: true);
  });

  final screens = <String, Widget Function()>{
    'library': () => const HomeShell(),
    'changelog': () => const ChangelogScreen(),
    'appearance': () => const AppearanceScreen(),
    'history': () => const HistoryScreen(),
    'podcasts': () => const PodcastsScreen(),
    'queue': () => const QueueScreen(),
    'server': () => const ServerSetupScreen(),
    'sync log': () => const SyncLogScreen(),
  };

  /// Every text on screen, and the tooltips.
  List<String> words(WidgetTester tester) => [
    for (final widget in tester.allWidgets)
      if (widget is Text) widget.data ?? widget.textSpan?.toPlainText() ?? ''
      else if (widget is Tooltip) widget.message ?? '',
    // The language row names itself in all three.
  ]..removeWhere((t) => t == l10n.languageTitle);

  Future<void> show(WidgetTester tester, Widget screen) async {
    await tester.pumpWidget(Services(
      services: services,
      child: MaterialApp(theme: buildTheme(), home: LanguageScope(child: screen)),
    ));
    await settle(tester);
  }

  testWidgets('on a PC the player bar stands beside the menu and the page leaves room for it', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await show(tester, const HomeShell());
    final rail = tester.getRect(find.byType(NavigationRail));
    final bar = tester.getRect(find.byType(PlayerBar));
    expect(bar.left, greaterThanOrEqualTo(rail.right));
    expect(bar.bottom, 800);
    // the full player opens over the pages and the bar, beside the menu, and Back closes it
    Navigator.of(tester.element(find.byType(PlayerBar))).push(PlayerScreen.route());
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.getRect(find.byType(PlayerScreen)).left, greaterThanOrEqualTo(rail.right));
    // it reaches the bottom of the window: nothing is left under it
    expect(tester.getRect(find.byType(PlayerScreen)).bottom, 800);
    expect(find.byType(NavigationRail), findsOneWidget);
    await tester.binding.handlePopRoute();
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(PlayerScreen), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await settle(tester);
  });

  testWidgets('on a phone the full player fits on one screen, its last buttons in sight', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    services.player.mediaItem.add(
      const MediaItem(id: 'x', title: 'A song with a long title', artist: 'Someone', duration: Duration(minutes: 3)),
    );
    await show(tester, const PlayerScreen());
    await tester.pump(const Duration(milliseconds: 600));
    final scrollsDown = find.byWidgetPredicate((w) => w is SingleChildScrollView && w.scrollDirection == Axis.vertical);
    expect(find.descendant(of: find.byType(PlayerScreen), matching: scrollsDown), findsNothing);
    final queue = tester.getRect(find.byIcon(Icons.queue_music));
    expect(queue.bottom, lessThanOrEqualTo(740));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await settle(tester);
  });

  testWidgets('on every tab of a PC nothing of the page starts under its top bar', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await show(tester, const HomeShell());
    final rail = tester.getRect(find.byType(NavigationRail));
    for (var i = 0; i < 5; i++) {
      await tester.tap(find.descendant(of: find.byType(NavigationRail), matching: find.text(tabLabel(i))));
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 600));
      final bar = tester.getRect(find.byType(AppBar).first);
      for (final e in find.byType(Text).evaluate()) {
        final f = find.byElementPredicate((x) => x == e);
        if (find.ancestor(of: f, matching: find.byType(AppBar)).evaluate().isNotEmpty) continue;
        final r = tester.getRect(f);
        if (r.left < rail.right || r.height == 0) continue;
        expect(r.top, greaterThanOrEqualTo(bar.bottom - 1), reason: '${tabLabel(i)}: "${(e.widget as Text).data}" under the bar');
      }
    }
    await tester.pumpWidget(const SizedBox());
    await settle(tester);
  });

  testWidgets('the top bar goes when the list scrolls down and comes back when it scrolls up', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() => services.db.upsertTracks([
      for (var i = 0; i < 40; i++)
        TracksCompanion.insert(
          id: 'many$i',
          title: 'Many $i',
          filePath: '${dir.path}/many$i.mp3',
          sizeBytes: 1000,
          fileModifiedMs: 0,
          addedAtMs: 0,
          searchKey: 'many $i',
        ),
    ]));
    await show(tester, const HomeShell());
    // how far the bar is down from its place: 0 shown, gone when it is not built
    bool barShown() => find.byType(AppBar).evaluate().isNotEmpty;
    final field = find.byType(TextField).first;
    final fieldTop = tester.getTopLeft(field).dy;
    final list = find.byType(CustomScrollView);
    final song = find.text('Many 14');
    expect(barShown(), isTrue);

    final position = tester.state<ScrollableState>(find.descendant(of: list, matching: find.byType(Scrollable)).first).position;
    Future<void> scrollBy(double by) async {
      position.jumpTo(position.pixels + by);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    // a small nudge leaves the bar where it is
    await scrollBy(30);
    expect(barShown(), isTrue);
    expect(tester.getTopLeft(field).dy, fieldTop);

    // a real scroll down: the bar goes, the field takes its place, and a song moves only as
    // far as the list was scrolled (nothing else shifts the page)
    final before = tester.getTopLeft(song).dy;
    await scrollBy(300);
    expect(barShown(), isFalse);
    expect(tester.getTopLeft(field).dy, lessThan(fieldTop - 40));
    expect(tester.getTopLeft(song).dy, moreOrLessEquals(before - 300, epsilon: 1));

    // scrolling up brings it back
    await scrollBy(-200);
    expect(barShown(), isTrue);
    expect(tester.getTopLeft(field).dy, fieldTop);
    await tester.pumpWidget(const SizedBox());
    await settle(tester);
  });

  for (final language in AppLanguage.values) {
    for (final MapEntry(key: name, value: screen) in screens.entries) {
      testWidgets('$name in ${language.name} on a 360 px phone', (tester) async {
        tester.view.physicalSize = const Size(360, 740);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        appLanguage.value = language;
        // Changelog entries quote game and song names, which stay as they are.
        final check = language != AppLanguage.pl && name != 'changelog';
        await show(tester, screen());
        if (check) expect(words(tester).where(_polish.hasMatch).toList(), isEmpty);
        if (name == 'library') {
          // The other tabs of the shell: discover, playlists, statistics, settings.
          for (final label in [l10n.navDiscover, l10n.navPlaylists, l10n.navStatsTab, l10n.settingsTitle]) {
            await tester.tap(find.text(label).last);
            await settle(tester);
            if (check) expect(words(tester).where(_polish.hasMatch).toList(), isEmpty, reason: label);
          }
          // Settings to its end.
          for (var i = 0; i < 6; i++) {
            await tester.drag(find.byType(Scrollable).last, const Offset(0, -500));
            await settle(tester);
            if (check) expect(words(tester).where(_polish.hasMatch).toList(), isEmpty, reason: 'settings $i');
          }
        }
        await tester.pumpWidget(const SizedBox());
        await settle(tester);
      });
    }
  }
}

/// Database streams answer off the test's fake clock, and some spinners never stop.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}
