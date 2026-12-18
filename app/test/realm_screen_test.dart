import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:looplane/logic/realms.dart';
import 'package:looplane/net/towers_api.dart';
import 'package:looplane/ui/realm_art.dart';
import 'package:looplane/ui/realm_chrome.dart';
import 'package:looplane/ui/realm_screen.dart';
import 'package:looplane/ui/wiki_button.dart';

TowerSummary t(String acronym, {String type = 'Tower', bool featured = false, int floors = 10}) => TowerSummary(
    id: 'etoh:$acronym',
    game: 'etoh',
    title: 'Tower $acronym',
    acronym: acronym,
    towerType: type,
    floors: floors,
    difficultyName: 'Intense',
    difficultyNum: acronym == 'ToH' ? 7.1 : null,
    featured: featured);

final group = TowerGroup(name: 'Ring 1', kind: 'ring', towers: [
  t('ToH', featured: true),
  t('ToB'),
  t('CoLS', type: 'Citadel', floors: 17),
]);

Future<void> show(WidgetTester tester,
    {RealmView view = RealmView.map,
    ValueChanged<RealmView>? changed,
    ValueChanged<TowerSummary>? fromList,
    void Function(TowerSummary, Rect)? fromMap,
    VoidCallback? music,
    Realm? realm,
    TowerGroup? towers,
    Realm? previous,
    Realm? next,
    List<Realm> subrealms = const [],
    ValueChanged<Realm>? onGo,
    Size size = const Size(900, 800)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    home: RealmScreen(
      realm: realm ?? realmsFor('etoh').of('Ring 1')!,
      group: towers ?? group,
      initialView: view,
      onViewChanged: changed ?? (_) {},
      onOpenFromMap: fromMap ?? (_, _) {},
      onOpenFromList: fromList ?? (_) {},
      onOpenMusic: music,
      previous: previous,
      next: next,
      subrealms: subrealms,
      onGo: onGo,
    ),
  ));
  await tester.pumpAndSettle();
}

/// Shows [realm] with every bar control at [size], checks nothing overflows, and that each control
/// lies on the screen and answers a tap.
Future<void> expectBarFits(WidgetTester tester, Realm realm, TowerGroup towers, Size size,
    {required String subtitle, List<Realm> subrealms = const []}) async {
  final realms = realmsFor(realm.game);
  final links = realms.links(realm, realms.realms.map((r) => r.group).toSet());
  final went = <String>[];
  final views = <RealmView>[];
  var music = 0;
  await show(tester,
      realm: realm,
      towers: towers,
      size: size,
      music: () => music++,
      changed: views.add,
      previous: links.previous,
      next: links.next,
      subrealms: subrealms,
      onGo: (r) => went.add(r.group));
  expect(tester.takeException(), isNull);

  final screen = Offset.zero & size;
  void inReach(Finder finder) {
    expect(finder, findsOneWidget);
    final rect = tester.getRect(finder);
    expect(screen.intersect(rect), rect, reason: '$finder lies off the screen: $rect');
  }

  for (final control in [
    find.byTooltip('Back'),
    find.descendant(of: find.byType(OverlayBar), matching: find.byType(RealmEmblem)).first,
    find.text(realm.title),
    find.textContaining(subtitle),
    find.byType(WikiButton),
    find.text('Map'),
    find.text('List'),
  ]) {
    inReach(control);
  }
  final steps = [
    for (final (r, back) in [(links.previous!, true), (links.next!, false)])
      find.byTooltip('${back ? 'Back' : 'On'} to ${r.group} · ${r.title}'),
  ];
  final jumps = [for (final sub in subrealms) find.byTooltip('Subrealm: ${sub.title}')];
  for (final control in [...steps, ...jumps, find.byTooltip('Lobby & winroom music')]) {
    inReach(control);
    await tester.tap(control);
  }
  await tester.tap(find.text('List'));
  expect(went, [links.previous!.group, links.next!.group, for (final sub in subrealms) sub.group]);
  expect(music, 1);
  expect(views, [RealmView.list]);
}

TowerSummary tea(String acronym, String difficulty, {String type = 'Tower', int floors = 10}) => TowerSummary(
    id: 'tea:$acronym',
    game: 'tea',
    title: 'Tower $acronym',
    acronym: acronym,
    towerType: type,
    floors: floors,
    difficultyName: difficulty);

final hub = realmsFor('tea').of('The Eternal Abyss')!;

final teaGroup = TowerGroup(name: 'The Eternal Abyss', kind: 'area', towers: [
  tea('E1', 'Easy'),
  tea('E2', 'Easy'),
  tea('I1', 'Insane'),
  tea('I2', 'Insane'),
  tea('I3', 'Insane'),
  tea('CoX', 'Insane', type: 'Citadel', floors: 25),
  tea('OoX', 'Extreme', type: 'Obelisk', floors: 39),
]);

void main() {
  testWidgets('the bar opens the realm music only when there is some', (tester) async {
    await show(tester);
    expect(find.byTooltip('Lobby & winroom music'), findsNothing);
    var opened = 0;
    await show(tester, music: () => opened++);
    await tester.tap(find.byTooltip('Lobby & winroom music'));
    expect(opened, 1);
  });

  testWidgets('starts in the remembered view', (tester) async {
    await show(tester, view: RealmView.list);
    expect(find.textContaining('★ Ring Select'), findsOneWidget);
  });

  testWidgets('switching views reports the choice', (tester) async {
    RealmView? chosen;
    await show(tester, view: RealmView.list, changed: (v) => chosen = v);
    await tester.tap(find.text('Map'));
    await tester.pumpAndSettle();
    expect(chosen, RealmView.map);
    expect(find.text('ToB'), findsOneWidget);
  });

  testWidgets('map shows citadels too', (tester) async {
    TowerSummary? opened;
    await show(tester, fromMap: (tower, rect) => opened = tower);
    expect(find.text('CoLS'), findsOneWidget);
    await tester.tap(find.text('CoLS'));
    expect(opened?.acronym, 'CoLS');
  });

  testWidgets('list tap opens the tower', (tester) async {
    TowerSummary? opened;
    await show(tester, view: RealmView.list, fromList: (tower) => opened = tower);
    await tester.tap(find.text('Tower ToB'));
    expect(opened?.acronym, 'ToB');
  });

  testWidgets('the tower rect is measured inside the tab, not the window', (tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Rect? rect;
    await tester.pumpWidget(MaterialApp(
      home: Row(children: [
        const SizedBox(width: 100),
        Expanded(
          child: Navigator(
            onGenerateRoute: (_) => MaterialPageRoute(
              builder: (_) => RealmScreen(
                realm: realmsFor('etoh').of('Ring 1')!,
                group: group,
                initialView: RealmView.map,
                onViewChanged: (_) {},
                onOpenFromMap: (_, r) => rect = r,
                onOpenFromList: (_) {},
              ),
            ),
          ),
        ),
      ]),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ToB'));
    final label = tester.getRect(find.text('ToB'));
    expect(rect!.center.dx, closeTo(label.center.dx - 100, 1));
  });

  testWidgets('the list shows the exact difficulty when the wiki gives it', (tester) async {
    await show(tester, view: RealmView.list);
    expect(find.text('Intense 7.10'), findsOneWidget);
    expect(find.text('Intense'), findsNWidgets(2));
  });

  testWidgets('the bar steps to the next realm and opens the subrealm', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final went = <String>[];
    await tester.pumpWidget(MaterialApp(
      home: RealmScreen(
        realm: realmsFor('etoh').of('Ring 1')!,
        group: group,
        initialView: RealmView.list,
        onViewChanged: (_) {},
        onOpenFromMap: (_, _) {},
        onOpenFromList: (_) {},
        previous: realmsFor('etoh').of('Ring 0'),
        next: realmsFor('etoh').of('Ring 2'),
        subrealms: [realmsFor('etoh').of('Forgotten Ridge')!],
        onGo: (r) => went.add(r.group),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.chevron_right_rounded));
    await tester.tap(find.text('Forgotten Ridge'));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    expect(went, ['Ring 2', 'Forgotten Ridge', 'Ring 0']);
  });

  testWidgets('tea map stands every tower on a terrace', (tester) async {
    await show(tester, realm: hub, towers: teaGroup);
    for (final tower in teaGroup.towers) {
      expect(find.byKey(ValueKey('map-${tower.id}')), findsOneWidget);
    }
    expect(find.byKey(const ValueKey('terrace-0')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a front tower wins the tap', (tester) async {
    // so crowded that the tile is at its smallest: the tap areas of neighbouring lines overlap
    final towers = TowerGroup(name: 'The Eternal Abyss', kind: 'area', towers: [
      for (var i = 0; i < 60; i++) tea('E${i + 1}', 'Easy'),
      for (var i = 0; i < 60; i++) tea('I${i + 1}', 'Insane'),
    ]);
    TowerSummary? opened;
    await show(tester, realm: hub, towers: towers, fromMap: (tower, _) => opened = tower);
    final front = tester.getRect(find.byKey(const ValueKey('map-tea:E1')));
    final back = tester.getRect(find.byKey(const ValueKey('map-tea:I1')));
    expect(front.overlaps(back), isTrue);
    await tester.tapAt(front.center);
    expect(opened?.acronym, 'E1');
  });

  testWidgets('every tower keeps its acronym; crowded, every other one a line lower', (tester) async {
    await show(tester, realm: hub, towers: teaGroup, size: const Size(1000, 800));
    expect(find.text('E1'), findsOneWidget);
    final crowded = TowerGroup(
        name: 'The Eternal Abyss', kind: 'area', towers: [for (var i = 0; i < 30; i++) tea('A$i', 'Insane')]);
    // 460 px for 30 towers: under 28 px each
    await show(tester, realm: hub, towers: crowded, size: const Size(500, 700));
    expect(find.text('A0'), findsOneWidget);
    expect(tester.getTopLeft(find.text('A1')).dy, greaterThan(tester.getTopLeft(find.text('A0')).dy));
    expect(tester.takeException(), isNull);
  });

  testWidgets('tea bar says Area and opens the area wiki page', (tester) async {
    await show(tester, realm: hub, towers: teaGroup);
    expect(find.textContaining('Area 1 · 7 towers'), findsOneWidget);
    expect(tester.widget<WikiButton>(find.byType(WikiButton)).title, 'The Eternal Abyss (Area)');
    expect(tester.widget<WikiButton>(find.byType(WikiButton)).game, 'tea');
  });

  testWidgets('towers too tall for the map fade out at its top', (tester) async {
    await show(tester, realm: hub, towers: teaGroup);
    final fade = find.byKey(const ValueKey('map-fade'));
    expect(fade, findsOneWidget);
    expect(tester.widget(fade), isA<ShaderMask>());
    expect(find.descendant(of: fade, matching: find.byKey(const ValueKey('map-tea:CoX'))), findsOneWidget);
    expect(find.descendant(of: fade, matching: find.byKey(const ValueKey('map-tea:E1'))), findsOneWidget);
  });

  testWidgets('the EToH bar fits a 360 px phone with every control', (tester) async {
    final etoh = realmsFor('etoh');
    await expectBarFits(tester, etoh.of('Ring 1')!, group, const Size(360, 700),
        subtitle: 'Ring 1 · 3 towers', subrealms: [etoh.of('Forgotten Ridge')!]);
  });

  testWidgets('the TEA bar fits a 360 px phone with every control', (tester) async {
    await expectBarFits(tester, realmsFor('tea').of('Pit of Misery')!, teaGroup, const Size(360, 700),
        subtitle: 'Area 2 · 7 towers');
  });

  testWidgets('the bar keeps one line on a PC', (tester) async {
    final etoh = realmsFor('etoh');
    await expectBarFits(tester, etoh.of('Ring 1')!, group, const Size(900, 800),
        subtitle: 'Ring 1 · 3 towers', subrealms: [etoh.of('Forgotten Ridge')!]);
    final title = tester.getRect(find.text(etoh.of('Ring 1')!.title));
    final toggle = tester.getRect(find.text('Map'));
    expect((toggle.center.dy - title.center.dy).abs(), lessThan(20));
  });

  testWidgets('the bar never overflows from 360 px up', (tester) async {
    final etoh = realmsFor('etoh');
    for (var width = 360.0; width <= 1000; width += 40) {
      await show(tester,
          size: Size(width, 700),
          music: () {},
          previous: etoh.of('Ring 0'),
          next: etoh.of('Ring 2'),
          subrealms: [etoh.of('Forgotten Ridge')!],
          onGo: (_) {});
      expect(tester.takeException(), isNull, reason: 'at $width px');
    }
  });

  testWidgets('tea citadels stand whole at the front left of the map', (tester) async {
    final towers = TowerGroup(name: 'The Eternal Abyss', kind: 'area', towers: [
      for (var i = 0; i < 8; i++) tea('E${i + 1}', 'Easy'),
      tea('GC', 'Insane', type: 'Great Citadel', floors: 100),
    ]);
    await show(tester, realm: hub, towers: towers);
    final citadel = tester.getRect(find.byKey(const ValueKey('map-tea:GC')));
    final firstRow = [for (var i = 0; i < 8; i++) tester.getRect(find.byKey(ValueKey('map-tea:E${i + 1}')))];
    expect(citadel.top, greaterThan(100)); // under the bar and its fade, not cut
    expect(citadel.center.dx, lessThan(firstRow.map((r) => r.center.dx).reduce(math.min)));
    expect(tester.takeException(), isNull);
  });
}
