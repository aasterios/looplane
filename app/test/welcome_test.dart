import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:looplane/data/database.dart';
import 'package:looplane/l10n/l10n.dart';
import 'package:looplane/ui/welcome/how_to_use_tile.dart';
import 'package:looplane/ui/welcome/setup_screen.dart';
import 'package:looplane/ui/welcome/tour.dart';
import 'package:looplane/ui/welcome/welcome_gate.dart';
import 'package:looplane/ui/welcome/welcome_screen.dart';

Widget _app(Widget home) => MaterialApp(
      builder: (context, child) => LanguageScope(child: child!),
      home: home,
    );

FilledButton _mainButton(WidgetTester tester) => tester.widget<FilledButton>(find.byType(FilledButton));

bool _nextEnabled(WidgetTester tester) => _mainButton(tester).onPressed != null;

/// Ticks every step of setup page [page].
Future<void> _tickAll(WidgetTester tester, int page) async {
  var i = 0;
  while (find.byKey(SetupScreen.stepKey(page, i)).evaluate().isNotEmpty) {
    final step = find.byKey(SetupScreen.stepKey(page, i));
    await tester.ensureVisible(step);
    await tester.pumpAndSettle();
    // The step's own title, so a copy button inside it is not hit instead.
    await tester.tapAt(tester.getTopLeft(step) + const Offset(24, 24));
    await tester.pump();
    i++;
  }
  expect(i, greaterThan(1));
}

/// Goes through the whole setup; returns how many pages it had.
Future<int> _finish(WidgetTester tester, {required String next, required String last}) async {
  var page = 0;
  while (find.text(next).evaluate().isNotEmpty) {
    await _tickAll(tester, page);
    await tester.tap(find.text(next));
    await tester.pumpAndSettle();
    page++;
  }
  await _tickAll(tester, page);
  await tester.tap(find.text(last));
  await tester.pumpAndSettle();
  return page + 1;
}

/// A screen with buttons for the tour to point at.
class _Stage extends StatelessWidget {
  const _Stage({required this.keys, required this.pressed});

  final List<GlobalKey> keys;
  final List<String> pressed;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (i, key) in keys.indexed)
                Padding(
                  padding: const EdgeInsets.all(40),
                  child: TextButton(key: key, onPressed: () => pressed.add('B$i'), child: Text('B$i')),
                ),
            ],
          ),
        ),
      );
}

void main() {
  late AppDatabase db;
  setUp(() {
    appLanguage.value = AppLanguage.en;
    db = AppDatabase(NativeDatabase.memory());
  });
  tearDown(() async {
    appLanguage.value = AppLanguage.en;
    await db.close();
  });

  testWidgets('first start: welcome and language, then the setup in it, then the app', (tester) async {
    final run = (await tester.runAsync(() => FirstRun.read(db)))!;
    await tester.pumpWidget(_app(WelcomeGate(db: db, firstRun: run, child: const Text('HOME'))));
    await tester.pumpAndSettle();
    expect(find.byType(WelcomeScreen), findsOneWidget);
    expect(find.text('English'), findsOneWidget);
    expect(find.text('Español'), findsOneWidget);
    expect(find.text('Polski'), findsOneWidget);
    expect(find.text('HOME'), findsNothing);

    await tester.tap(find.text('Español'));
    await tester.pump();
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    expect(find.byType(SetupScreen), findsOneWidget);
    expect(find.byType(CloseButton), findsNothing);

    expect(await _finish(tester, next: 'Siguiente', last: 'Empezar'), 2);
    await tester.pumpAndSettle();
    expect(find.text('HOME'), findsOneWidget);
    // The tour finds nothing of the app to point at here, so it ends at once.
    expect(find.byType(TourOverlay), findsNothing);
    expect(AppTour.running, isFalse);
    expect(await tester.runAsync(() => db.getSetting('language')), 'es');
    expect(await tester.runAsync(() => db.getSetting('tutorial_done')), '1');
  });

  testWidgets('someone who already chose a language sees only the setup', (tester) async {
    final run = (await tester.runAsync(() async {
      await db.putSetting('language', 'pl');
      return FirstRun.read(db);
    }))!;
    await tester.pumpWidget(_app(WelcomeGate(db: db, firstRun: run, child: const Text('HOME'))));
    expect(find.byType(SetupScreen), findsOneWidget);
    expect(find.text('English'), findsNothing);
  });

  testWidgets('later starts go straight to the app', (tester) async {
    final run = (await tester.runAsync(() async {
      await db.putSetting('language', 'pl');
      await db.putSetting('tutorial_done', '1');
      return FirstRun.read(db);
    }))!;
    await tester.pumpWidget(_app(WelcomeGate(db: db, firstRun: run, child: const Text('HOME'))));
    expect(find.text('HOME'), findsOneWidget);
  });

  testWidgets('Next waits until every step of the page is ticked', (tester) async {
    await tester.pumpWidget(_app(SetupScreen(onDone: () {})));
    expect(_nextEnabled(tester), isFalse);
    expect(find.text('Tick each point to continue.'), findsOneWidget);

    await tester.tap(find.byKey(SetupScreen.stepKey(0, 0)));
    await tester.pump();
    expect(_nextEnabled(tester), isFalse);

    // Swiping does not get past a page either.
    await tester.drag(find.byType(PageView), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(find.text('1 / 2'), findsOneWidget);
  });

  testWidgets('a tick can be taken back', (tester) async {
    await tester.pumpWidget(_app(SetupScreen(onDone: () {})));
    await _tickAll(tester, 0);
    expect(_nextEnabled(tester), isTrue);
    await tester.ensureVisible(find.byKey(SetupScreen.stepKey(0, 0)));
    await tester.tapAt(tester.getTopLeft(find.byKey(SetupScreen.stepKey(0, 0))) + const Offset(24, 24));
    await tester.pump();
    expect(_nextEnabled(tester), isFalse);
  });

  testWidgets('the first page sets up the server; a ticked page stays ticked after Back', (tester) async {
    await tester.pumpWidget(_app(SetupScreen(onDone: () {})));
    expect(find.text('powershell -ExecutionPolicy Bypass -File setup.ps1'), findsOneWidget);
    await _tickAll(tester, 0);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('2 / 2'), findsOneWidget);
    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(_nextEnabled(tester), isTrue);
  });

  testWidgets('a command is copied with its button', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.pumpWidget(_app(SetupScreen(onDone: () {})));
    final copy = find.byTooltip('Copy').first;
    await tester.ensureVisible(copy);
    await tester.pumpAndSettle();
    await tester.tap(copy);
    await tester.pump();
    expect(copied, 'winget install Python.Python.3.13');
    expect(find.byTooltip('Copied'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(find.byTooltip('Copied'), findsNothing);
  });

  testWidgets('every page can be ticked through to the end, on a small phone, in every language', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final (language, next, last) in [
      (AppLanguage.en, 'Next', 'Get started'),
      (AppLanguage.es, 'Siguiente', 'Empezar'),
      (AppLanguage.pl, 'Dalej', 'Zaczynamy'),
    ]) {
      appLanguage.value = language;
      var done = false;
      await tester.pumpWidget(_app(SetupScreen(key: ValueKey(language), onDone: () => done = true)));
      expect(await _finish(tester, next: next, last: last), 2);
      expect(done, isTrue);
    }
  });

  testWidgets('the welcome screen fits a small phone in every language', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final language in AppLanguage.values) {
      appLanguage.value = language;
      await tester.pumpWidget(_app(WelcomeScreen(key: ValueKey(language), onDone: () {})));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('Settings opens the setup again, and it can be closed at once', (tester) async {
    await tester.pumpWidget(_app(const Scaffold(body: ServerGuideTile())));
    await tester.tap(find.text('Server setup guide'));
    await tester.pumpAndSettle();
    expect(find.byType(SetupScreen), findsOneWidget);
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(find.byType(SetupScreen), findsNothing);
  });

  group('tour', () {
    late List<GlobalKey> keys;
    late List<String> pressed;
    late List<TourStep> steps;
    var ended = 0;

    setUp(() {
      keys = List.generate(3, (_) => GlobalKey());
      pressed = [];
      ended = 0;
      steps = [
        TourStep([keys[0]], () => 'Press B0', tap: true),
        TourStep([GlobalKey()], () => 'Never shown'),
        TourStep([keys[1]], () => 'About B1'),
        TourStep([GlobalKey(), keys[2]], () => 'About B2'),
      ];
    });

    Future<void> start(WidgetTester tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await tester.pumpWidget(_app(_Stage(keys: keys, pressed: pressed)));
      AppTour.start(tester.element(find.byType(_Stage)), steps: steps, onEnd: () => ended++);
      await tester.pumpAndSettle();
    }

    testWidgets('points at a button, which only works itself; then explains, step by step', (tester) async {
      await start(tester);
      expect(find.text('Press B0'), findsOneWidget);
      expect(find.text('Press the highlighted button'), findsOneWidget);

      // The dark part takes presses.
      await tester.tap(find.text('B1'), warnIfMissed: false);
      await tester.pump();
      expect(pressed, isEmpty);

      // The lit button works, and the tour goes on, past the step with nothing to show.
      await tester.tap(find.text('B0'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(pressed, ['B0']);
      expect(find.text('Never shown'), findsNothing);
      expect(find.text('About B1'), findsOneWidget);

      // Explained parts are only shown.
      await tester.tap(find.text('B1'), warnIfMissed: false);
      await tester.pump();
      expect(pressed, ['B0']);

      await tester.tap(find.byIcon(Icons.arrow_forward));
      await tester.pumpAndSettle();
      expect(find.text('About B2'), findsOneWidget);

      await tester.tap(find.text('Got it'));
      await tester.pumpAndSettle();
      expect(find.byType(TourOverlay), findsNothing);
      expect(ended, 1);
      expect(AppTour.running, isFalse);

      // The app works again.
      await tester.tap(find.text('B1'));
      expect(pressed, ['B0', 'B1']);
    });

    testWidgets('Skip and Escape end it at once', (tester) async {
      await start(tester);
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();
      expect(find.byType(TourOverlay), findsNothing);
      expect(ended, 1);

      AppTour.start(tester.element(find.byType(_Stage)), steps: steps, onEnd: () => ended++);
      await tester.pumpAndSettle();
      expect(find.text('Press B0'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(TourOverlay), findsNothing);
      expect(ended, 2);
    });

    testWidgets('in every language, on a small phone, the bubble fits', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      for (final language in AppLanguage.values) {
        appLanguage.value = language;
        steps = [
          TourStep([keys[0]], () => l10n.tourDiscoverTap, tap: true),
          TourStep([keys[1]], () => l10n.tourDiscoverSearch),
          TourStep([keys[2]], () => l10n.tourGuide),
        ];
        await start(tester);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('B0'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.tap(find.byIcon(Icons.arrow_forward));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.tap(find.text(l10n.tourDone));
        await tester.pumpAndSettle();
        expect(AppTour.running, isFalse);
      }
    });

    testWidgets('Settings starts the tour', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await tester.pumpWidget(_app(const Scaffold(body: HowToUseTile())));
      await tester.tap(find.text('How to use Looplane'));
      expect(AppTour.running, isTrue);
      // Nothing of the app is here to point at, so it ends by itself.
      await tester.pumpAndSettle();
      expect(find.byType(TourOverlay), findsNothing);
    });
  });
}
