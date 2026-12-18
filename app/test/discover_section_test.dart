import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:looplane/net/towers_api.dart';
import 'package:looplane/ui/discover_section.dart';
import 'package:looplane/ui/home_shell.dart';

void main() {
  test('second tab label', () {
    expect(tabLabel(1), 'Discover');
    expect(tabLabel(0), 'Library');
  });

  testWidgets('tower games show counts and a note for games not copied yet', (tester) async {
    Future<List<TowerGame>> load() async => [
          TowerGame(id: 'etoh', name: 'EToH', towerCount: 859, refreshedAt: DateTime(2026, 12, 10)),
          const TowerGame(id: 'tea', name: 'TEA', towerCount: 0, lastError: 'The wiki is not responding.'),
        ];
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: DiscoverSection(load: load)))));
    await tester.pumpAndSettle();
    expect(find.text('EToH'), findsOneWidget);
    expect(find.text('859 towers'), findsOneWidget);
    expect(find.textContaining('No towers copied from the wiki yet'), findsOneWidget);
    expect(find.textContaining('The wiki is not responding.'), findsOneWidget);
    expect(find.text('Search in towers'), findsOneWidget);
  });

  testWidgets('the section loads again when the server comes back', (tester) async {
    var calls = 0;
    final online = ValueNotifier(false);
    Future<List<TowerGame>> load() async {
      calls++;
      if (calls == 1) throw Exception('offline');
      return const [TowerGame(id: 'etoh', name: 'EToH', towerCount: 1)];
    }

    await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: SingleChildScrollView(child: DiscoverSection(load: load, online: online)))));
    await tester.pumpAndSettle();
    expect(find.text('EToH'), findsNothing);
    online.value = true;
    await tester.pumpAndSettle();
    expect(find.text('EToH'), findsOneWidget);
  });

  testWidgets('game cards rise in one after another; on hover a card lifts, grows and its logo zooms', (tester) async {
    expect(cardStagger + cardRise, lessThan(const Duration(milliseconds: 400)));
    expect(cardHover, lessThan(const Duration(milliseconds: 100)));
    Future<List<TowerGame>> load() async => const [
          TowerGame(id: 'etoh', name: 'EToH', towerCount: 1),
          TowerGame(id: 'tea', name: 'TEA', towerCount: 1),
        ];
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: DiscoverSection(load: load)))));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    double seen(String name) => tester
        .widget<Opacity>(find.ancestor(of: find.text(name), matching: find.byType(Opacity)).first)
        .opacity;
    expect(seen('EToH'), greaterThan(seen('TEA')));
    await tester.pumpAndSettle();
    expect(seen('TEA'), 1);

    final logo = find.descendant(of: find.widgetWithText(GameCard, 'EToH'), matching: find.byKey(const ValueKey('game-card-logo')));
    expect(tester.widget<AnimatedScale>(logo).scale, 1);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.text('EToH')));
    await tester.pumpAndSettle();
    expect(tester.widget<AnimatedScale>(logo).scale, greaterThan(1));
    final body = find.descendant(of: find.widgetWithText(GameCard, 'EToH'), matching: find.byKey(const ValueKey('game-card-body')));
    expect(tester.widget<AnimatedContainer>(body).transform!.getTranslation().y, lessThan(0));
  });

  testWidgets('with reduced motion the game cards stand at once', (tester) async {
    Future<List<TowerGame>> load() async => const [TowerGame(id: 'etoh', name: 'EToH', towerCount: 1)];
    await tester.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: Scaffold(body: SingleChildScrollView(child: DiscoverSection(load: load))),
      ),
    ));
    await tester.pump();
    expect(find.byKey(const ValueKey('game-card-rise')), findsNothing);
    expect(find.text('EToH'), findsOneWidget);
  });
}
