import 'dart:io';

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
import 'package:looplane/ui/appearance.dart';
import 'package:looplane/ui/appearance_screen.dart';
import 'package:looplane/ui/theme.dart';
import 'package:looplane/ui/top_bar.dart';

import 'audio_handler_test.dart' show FakePlayer;

void main() {
  tearDown(() {
    appAppearance.value = Appearance.defaults;
    appLanguage.value = AppLanguage.en;
  });

  group('choice', () {
    test('is kept and read back', () {
      const look = Appearance(
        gradient: 'sunset',
        strength: GradientStrength.vivid,
        accent: AccentChoice.rose,
        textSize: TextSizeChoice.large,
        compact: true,
      );
      final back = Appearance.fromJson(look.toJson());
      expect(back.toJson(), look.toJson());
      expect(back.background?.name, 'Sunset');
    });

    test('what cannot be read falls back to the defaults', () {
      expect(Appearance.fromJson(null).isDefault, isTrue);
      expect(Appearance.fromJson('not json').isDefault, isTrue);
      final odd = Appearance.fromJson('{"gradient":"gone","accent":"plaid","text":"huge","compact":true}');
      expect(odd.gradient, isNull);
      expect(odd.accent, AccentChoice.green);
      expect(odd.textSize, TextSizeChoice.normal);
      expect(odd.compact, isTrue);
    });

    test('19 gradients with their own ids, the app’s own first', () {
      expect(appGradients, hasLength(19));
      expect(appGradients.map((g) => g.id).toSet(), hasLength(appGradients.length));
      expect(appGradients.first.id, 'looplane');
    });
  });

  group('new choices', () {
    test('player bar, tiles, font are kept and read back', () {
      const look = Appearance(
        playerBar: PlayerBarLook.clear,
        playerTint: 0.3,
        tiles: 0.8,
        font: FontChoice.poppins,
      );
      final back = Appearance.fromJson(look.toJson());
      expect(back.playerBar, PlayerBarLook.clear);
      expect(back.playerTint, 0.3);
      expect(back.tiles, 0.8);
      expect(back.font, FontChoice.poppins);
    });

    test('tiles are night blue, each layer a little lighter', () {
      expect(AppColors.surface1, const Color(0xFF14142A));
      expect(AppColors.surface2, const Color(0xFF1E1E3A));
      expect(AppColors.surface2.computeLuminance(), greaterThan(AppColors.surface1.computeLuminance()));
    });

    test('glass: frosted white panes over a gradient, even with none chosen', () {
      appAppearance.value = const Appearance(theme: AppThemeChoice.glass);
      expect(appAppearance.value.background, isNotNull);
      final pane = AppColors.surface1;
      expect((pane.r, pane.g, pane.b), (1.0, 1.0, 1.0));
      expect(pane.a, inInclusiveRange(0.05, 0.3));
      expect(Appearance.fromJson(appAppearance.value.toJson()).theme, AppThemeChoice.glass);
    });

    test('every font is bundled under its family name', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      for (final font in FontChoice.values) {
        if (font.body != null) expect(pubspec, contains('family: ${font.body}'));
        if (font.heading != null) expect(pubspec, contains('family: ${font.heading}'));
      }
    });
  });

  group('readable', () {
    test('every gradient at every strength stays dark enough for the text', () {
      for (final gradient in appGradients) {
        for (final strength in GradientStrength.values) {
          for (final color in gradient.backgroundColors(strength)) {
            final what = '${gradient.name} ${strength.name}';
            expect(color.computeLuminance(), lessThanOrEqualTo(strength.maxLuminance + 1e-3), reason: what);
            expect(contrast(AppColors.text, color), greaterThanOrEqualTo(7), reason: what);
            expect(contrast(AppColors.textMuted, color), greaterThanOrEqualTo(3), reason: what);
          }
        }
      }
    });

    test('a stronger gradient shows more of its colours', () {
      final sunset = appGradients.firstWhere((g) => g.id == 'sunset');
      final lums = [
        for (final s in GradientStrength.values) sunset.backgroundColors(s).first.computeLuminance(),
      ];
      expect(lums[0], lessThan(lums[1]));
      expect(lums[1], lessThan(lums[2]));
    });

    test('every accent stands out on the background, and its own text on it', () {
      for (final accent in AccentChoice.values) {
        expect(contrast(accent.color, AppColors.background), greaterThanOrEqualTo(4.5), reason: accent.name);
        expect(contrast(accent.onColor, accent.color), greaterThanOrEqualTo(4.5), reason: accent.name);
      }
    });
  });

  group('theme', () {
    test('follows the choice', () {
      expect(AppColors.accent, AccentChoice.green.color);
      expect(buildTheme().scaffoldBackgroundColor, AppColors.background);
      expect(buildTheme().visualDensity, VisualDensity.standard);

      appAppearance.value = const Appearance(gradient: 'ocean', accent: AccentChoice.violet, compact: true);
      expect(AppColors.accent, AccentChoice.violet.color);
      final theme = buildTheme();
      expect(theme.colorScheme.primary, AccentChoice.violet.color);
      // See-through pages: each brings the gradient along.
      expect(theme.scaffoldBackgroundColor, Colors.transparent);
      expect(theme.visualDensity, VisualDensity.compact);
      // A see-through top bar, and cards and tiles the gradient shows through.
      expect(theme.appBarTheme.backgroundColor, Colors.transparent);
      expect(AppColors.surface2.a, lessThan(1));
      expect(theme.cardTheme.color!.a, lessThan(1));
      expect(AppColors.emptyCell.a, lessThan(1));

      appAppearance.value = Appearance.defaults;
      expect(buildTheme().appBarTheme.backgroundColor, AppColors.background);
      expect(buildTheme().cardTheme.color, AppColors.surface1);
    });
  });

  group('top bar', () {
    Future<void> open(WidgetTester tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => Scaffold(
                appBar: AppTopBar(
                  title: const Text('Library'),
                  actions: [IconButton(onPressed: () {}, icon: const Icon(Icons.sort))],
                ),
              ),
            )),
            child: const Text('go'),
          ),
        ),
      ));
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
    }

    testWidgets('over a gradient: nothing behind back, the title or the buttons', (tester) async {
      appAppearance.value = const Appearance(gradient: 'mojito');
      await open(tester);
      final bar = tester.widget<AppBar>(find.byType(AppBar));
      expect(bar.backgroundColor, Colors.transparent);
      expect(find.byType(BackButton), findsOneWidget);
      expect(find.byIcon(Icons.sort), findsOneWidget);
    });

    testWidgets('a section header: icon, name and the line under it', (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(),
        home: const Scaffold(
          appBar: AppTopBar(icon: Icons.library_music, title: Text('Library'), subtitle: Text('12 songs · Newest first')),
        ),
      ));
      expect(find.byIcon(Icons.library_music), findsOneWidget);
      expect(find.text('Library'), findsOneWidget);
      expect(find.text('12 songs · Newest first'), findsOneWidget);
      expect(tester.getSize(find.byType(AppBar)).height, AppTopBar.headerHeight);
      // The line sits under the name, not beside it.
      expect(tester.getTopLeft(find.text('12 songs · Newest first')).dy,
          greaterThan(tester.getBottomLeft(find.text('Library')).dy - 1));
    });

    testWidgets('on the plain background: the usual bar', (tester) async {
      await open(tester);
      expect(tester.widget<AppBar>(find.byType(AppBar)).backgroundColor, isNull);
      expect(find.byType(BackButton), findsOneWidget);
    });
  });

  group('screen', () {
    late AppDatabase db;
    late Directory dir;
    late AppServices services;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      dir = await Directory.systemTemp.createTemp('looplane_appearance');
      final storage = MusicStorage(dir);
      final scanner = LibraryScanner(db, storage);
      final connection = ServerConnection(db);
      final player = LooplaneAudioHandler(db, player: FakePlayer(), configureSession: false);
      // Its start writes to the database: done before a test can close it.
      await player.restore();
      services = AppServices(
        db: db,
        storage: storage,
        player: player,
        scanner: scanner,
        connection: connection,
        downloads: DownloadManager(connection, storage, scanner),
        sync: SyncController(SyncEngine(db, storage, sharedFolder: false), connection, db),
      );
    });

    tearDown(() async {
      await db.close();
      await dir.delete(recursive: true);
    });

    Future<void> show(WidgetTester tester, Widget home) async {
      await tester.pumpWidget(Services(
        services: services,
        child: ListenableBuilder(
          listenable: appAppearance,
          builder: (context, _) => MaterialApp(
            theme: buildTheme(),
            builder: (context, child) => LanguageScope(child: AppearanceScope(child: child!)),
            home: home,
          ),
        ),
      ));
      await tester.pumpAndSettle();
    }

    /// What is stored, once the save started by a tap is through: the database answers off
    /// the test's fake clock.
    Future<String?> saved(WidgetTester tester) async {
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      return tester.runAsync<String?>(() => db.getSetting(kAppearanceSetting));
    }

    testWidgets('a choice shows at once and is kept; Back to default undoes all', (tester) async {
      tester.view.physicalSize = const Size(400, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await show(tester, const AppearanceScreen());
      expect(find.text('Preview'), findsNothing); // a label for screen readers only
      expect(find.bySemanticsLabel('Preview'), findsOneWidget);

      // Strength waits for a gradient.
      final strength = tester.widget<SegmentedButton<GradientStrength>>(find.byType(SegmentedButton<GradientStrength>));
      expect(strength.onSelectionChanged, isNull);

      await tester.tap(find.bySemanticsLabel('Sunset'));
      await tester.pumpAndSettle();
      expect(appAppearance.value.gradient, 'sunset');
      expect(Appearance.fromJson(await saved(tester)).gradient, 'sunset');

      await tester.tap(find.text('Vivid'));
      await tester.pumpAndSettle();
      expect(appAppearance.value.strength, GradientStrength.vivid);

      await tester.tap(find.bySemanticsLabel('Rose'));
      await tester.pumpAndSettle();
      expect(appAppearance.value.accent, AccentChoice.rose);
      expect(AppColors.accent, AccentChoice.rose.color);

      await tester.tap(find.byTooltip('Larger'));
      await tester.pumpAndSettle();
      expect(appAppearance.value.textSize, TextSizeChoice.larger);
      // The whole app reads larger.
      expect(MediaQuery.textScalerOf(tester.element(find.text('Night Loop'))).scale(10), closeTo(13, 0.01));

      await tester.tap(find.text('Compact lists'));
      await tester.pumpAndSettle();
      expect(appAppearance.value.compact, isTrue);

      // Further down: the player bar and the font.
      await tester.scrollUntilVisible(find.text('Poppins'), 200, scrollable: find.byType(Scrollable).first);
      for (final finder in [find.text('See-through'), find.text('Poppins')]) {
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }
      expect(appAppearance.value.playerBar, PlayerBarLook.clear);
      expect(appAppearance.value.font, FontChoice.poppins);

      await tester.scrollUntilVisible(find.text('Back to default'), 200, scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(find.text('Back to default'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Back to default'));
      await tester.pumpAndSettle();
      expect(appAppearance.value.isDefault, isTrue);
      expect(Appearance.fromJson(await saved(tester)).isDefault, isTrue);
    });

    testWidgets('fits a small phone in every language, with the largest text', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      appAppearance.value = const Appearance(gradient: 'instagram', textSize: TextSizeChoice.larger);
      for (final language in AppLanguage.values) {
        appLanguage.value = language;
        await show(tester, AppearanceScreen(key: ValueKey(language)));
        for (var i = 0; i < 6; i++) {
          await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: '${language.name} $i');
        }
      }
    });

    testWidgets('Settings shows what is chosen and opens the screen', (tester) async {
      appAppearance.value = const Appearance(gradient: 'mojito', accent: AccentChoice.teal);
      await show(tester, const Scaffold(body: AppearanceTile()));
      expect(find.text('Night · Mojito · Teal'), findsOneWidget);
      await tester.tap(find.text('Appearance'));
      await tester.pumpAndSettle();
      expect(find.byType(AppearanceScreen), findsOneWidget);
    });
  });
}
