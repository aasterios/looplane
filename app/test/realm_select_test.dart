import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:looplane/logic/realms.dart';
import 'package:looplane/net/towers_api.dart';
import 'package:looplane/ui/realm_select.dart';

TowerSummary t(String id, {String type = 'Tower', int floors = 10}) =>
    TowerSummary(id: id, game: 'etoh', title: id, towerType: type, floors: floors, difficultyName: 'Hard');

final groups = [
  TowerGroup(name: 'Ring 0', kind: 'ring', towers: [t('a')]),
  TowerGroup(name: 'Ring 1', kind: 'ring', towers: [t('b'), t('c'), t('CoLS', type: 'Citadel', floors: 17)]),
  TowerGroup(name: 'Forgotten Ridge', kind: 'subrealm', towers: [t('d')]),
  TowerGroup(name: 'Zone 1', kind: 'zone', towers: [t('e')]),
  TowerGroup(name: 'Monthly towers', kind: 'monthly', towers: [t('f')]),
];

TowerSummary tea(String id, String difficulty, {String type = 'Tower', int floors = 10}) =>
    TowerSummary(id: id, game: 'tea', title: id, towerType: type, floors: floors, difficultyName: difficulty);

final teaGroups = [
  TowerGroup(name: 'The Eternal Abyss', kind: 'area', towers: [tea('h1', 'Easy'), tea('h2', 'Insane')]),
  TowerGroup(name: 'Pit of Misery', kind: 'area', towers: [tea('p1', 'Insane')]),
  TowerGroup(name: 'Timeless Manor', kind: 'area', towers: [
    tea('m1', 'Insane'),
    tea('m2', 'Extreme'),
    tea('OoUS', 'Extreme', type: 'Obelisk', floors: 39),
  ]),
  TowerGroup(name: 'Starry Night', kind: 'area', towers: [tea('s1', 'Catastrophic')]),
  TowerGroup(name: 'The Final Horizon', kind: 'area', towers: [tea('f1', 'Unreal')]),
  TowerGroup(name: 'Other', kind: 'other', towers: [tea('o1', 'Insane')]),
  TowerGroup(name: 'Removed / Legacy', kind: 'legacy', towers: [tea('r1', 'Insane')]),
];

Future<void> show(
  WidgetTester tester, {
  void Function(Realm, TowerGroup, Rect)? open,
  String game = 'etoh',
  List<TowerGroup>? using,
  double width = 900,
}) async {
  tester.view.physicalSize = Size(width, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: RealmSelectView(
          realms: realmsFor(game),
          groups: using ?? (game == 'tea' ? teaGroups : groups),
          onOpenRealm: open ?? (_, _, _) {},
          otherGroup: (g) => Text('other: ${g.name}'),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('switching worlds slides one out as the other comes in', (tester) async {
    await show(tester);
    await tester.tap(find.text('World 2'));
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.text('Purgatorio'), findsOneWidget);
    expect(find.text('Sea'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Sea')).dx, greaterThan(tester.getTopLeft(find.text('Purgatorio')).dx));
    await tester.pumpAndSettle();
    expect(find.text('Purgatorio'), findsNothing);
  });

  testWidgets('world switch shows the other world', (tester) async {
    await show(tester);
    expect(find.text('Purgatorio'), findsOneWidget);
    expect(find.text('Sea'), findsNothing);
    await tester.tap(find.text('World 2'));
    await tester.pumpAndSettle();
    expect(find.text('Sea'), findsOneWidget);
    expect(find.text('Purgatorio'), findsNothing);
  });

  testWidgets('strips leave citadels out but count them', (tester) async {
    await show(tester);
    final strip = tester.widget<RealmStrip>(find.byWidgetPredicate((w) => w is RealmStrip && w.realm.group == 'Ring 1'));
    expect(strip.towers.map((x) => x.id), ['b', 'c']);
    expect(find.text('Ring 1 · 3 towers'), findsOneWidget); // like the realm page's bar
    expect(find.text('1 tower'), findsWidgets); // subrealms: just the count
  });

  testWidgets('groups that are not realms stay below', (tester) async {
    await show(tester);
    expect(find.text('other: Monthly towers'), findsOneWidget);
  });

  testWidgets('tapping a strip opens its realm', (tester) async {
    Realm? opened;
    await show(tester, open: (realm, group, from) => opened = realm);
    await tester.tap(find.text('Limbo'));
    expect(opened?.group, 'Ring 1');
  });

  testWidgets('the strip rect is measured inside the tab, not the window', (tester) async {
    tester.view.physicalSize = const Size(1200, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Rect? from;
    await tester.pumpWidget(MaterialApp(
      home: Row(children: [
        const SizedBox(width: 100),
        Expanded(
          child: Navigator(
            onGenerateRoute: (_) => MaterialPageRoute(
              builder: (_) => Scaffold(
                body: SingleChildScrollView(
                  child: RealmSelectView(realms: realmsFor('etoh'), groups: groups, onOpenRealm: (_, _, r) => from = r, otherGroup: (g) => Text(g.name)),
                ),
              ),
            ),
          ),
        ),
      ]),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Limbo'));
    final strip = tester.getRect(find.byWidgetPredicate((w) => w is RealmStrip && w.realm.group == 'Ring 1'));
    expect(from!.left, closeTo(strip.left - 100, .5));
    expect(from!.top, closeTo(strip.top, .5));
  });

  testWidgets('a world given by the page shows that world and no toggle of its own', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: RealmSelectView(realms: realmsFor('etoh'), groups: groups, world: 2, onOpenRealm: (_, _, _) {}, otherGroup: (g) => Text(g.name)),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Sea'), findsOneWidget);
    expect(find.text('Purgatorio'), findsNothing);
    expect(find.byType(WorldToggle), findsNothing);
  });

  testWidgets('etoh hint speaks of realms', (tester) async {
    await show(tester);
    expect(find.text('Every tower of a realm but its citadels stands on its strip. Tap a realm.'), findsOneWidget);
  });

  testWidgets('a crowded strip on a phone and every TEA area draw their towers\' names', (tester) async {
    // twenty towers on a 360 px phone: the names go on staggered lines
    final crowded = [
      TowerGroup(name: 'Ring 1', kind: 'ring', towers: [
        for (var i = 0; i < 20; i++)
          TowerSummary(id: 't$i', game: 'etoh', title: 't$i', acronym: 'ToX$i', towerType: 'Tower', floors: 10, difficultyName: 'Hard'),
      ]),
    ];
    await show(tester, using: crowded, width: 360);
    expect(tester.takeException(), isNull);
    await show(tester, game: 'tea', width: 360);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tea shows five strips and no world toggle', (tester) async {
    await show(tester, game: 'tea');
    for (final name in ['The Eternal Abyss', 'Pit of Misery', 'Timeless Manor', 'Starry Night', 'The Final Horizon']) {
      expect(find.text(name), findsOneWidget);
    }
    expect(find.text('World 1'), findsNothing);
    expect(find.text('Area 1 · 2 towers'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tea hint speaks of areas', (tester) async {
    await show(tester, game: 'tea');
    expect(find.text('Every tower of an area but its citadels and obelisks stands on its strip. Tap an area.'),
        findsOneWidget);
  });

  testWidgets('tea strips leave obelisks out but count them', (tester) async {
    await show(tester, game: 'tea');
    final strip =
        tester.widget<RealmStrip>(find.byWidgetPredicate((w) => w is RealmStrip && w.realm.group == 'Timeless Manor'));
    expect(strip.towers.map((x) => x.id), ['m1', 'm2']);
    expect(find.text('Area 3 · 3 towers'), findsOneWidget);
  });

  testWidgets('tea strips are all one height', (tester) async {
    await show(tester, game: 'tea');
    final heights = {
      for (final e in tester.elementList(find.byType(RealmStrip))) (e.renderObject! as RenderBox).size.height,
    };
    expect(heights.length, 1);
  });

  testWidgets('tea groups that are not areas stay below', (tester) async {
    await show(tester, game: 'tea');
    expect(find.text('other: Other'), findsOneWidget);
    expect(find.text('other: Removed / Legacy'), findsOneWidget);
    expect(tester.getTopLeft(find.text('other: Other')).dy,
        greaterThan(tester.getTopLeft(find.text('The Final Horizon')).dy));
  });
}
