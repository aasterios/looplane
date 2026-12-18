import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:looplane/logic/realms.dart';
import 'package:looplane/logic/tower_layout.dart';
import 'package:looplane/net/server_api.dart';
import 'package:looplane/net/towers_api.dart';
import 'package:looplane/ui/realm_art.dart';
import 'package:looplane/ui/realm_chrome.dart';
import 'package:looplane/ui/realm_screen.dart';
import 'package:looplane/ui/realm_select.dart';
import 'package:looplane/ui/tower_zoom.dart';

/// The tower section at a phone's (360), a tablet's (600, 900) and the PC's (1400) width: nothing
/// overflows, towers keep apart, the bar hides no tower and every control is at least 40 px.

const widths = [360.0, 600.0, 900.0, 1400.0];
Size screen(double w) => Size(w, w < 600 ? 740 : 900);

const difficulties = ['Easy', 'Insane', 'Extreme', 'Terrifying', 'Catastrophic', 'Horrific', 'Unreal'];

TowerSummary tower(String game, String id,
        {String difficulty = 'Hard', String type = 'Tower', int floors = 10, String? acronym}) =>
    TowerSummary(
        id: '$game:$id',
        game: game,
        title: 'Tower of $id',
        acronym: acronym ?? id,
        towerType: type,
        floors: floors,
        difficultyName: difficulty);

/// Paradise Atoll on the server today: 17 towers on its strip, the most of any subrealm.
final paradise = TowerGroup(name: 'Paradise Atoll', kind: 'subrealm', towers: [
  for (var i = 0; i < 17; i++) tower('etoh', 'P$i', floors: 10 + i % 4),
  tower('etoh', 'CoV', type: 'Citadel', floors: 20),
]);

/// Zone 1: 16 towers on its strip, the most of any ring or zone, and a 13-floor tower.
final zone1 = TowerGroup(name: 'Zone 1', kind: 'zone', towers: [
  for (var i = 0; i < 16; i++) tower('etoh', 'Z$i', floors: i == 3 ? 13 : 10),
  tower('etoh', 'CoZ', type: 'Citadel', floors: 15),
]);

/// Timeless Manor: 58 towers in 7 difficulties, citadels, an obelisk and the 100-floor Great Citadel.
final manor = TowerGroup(name: 'Timeless Manor', kind: 'area', towers: [
  for (var i = 0; i < 58; i++) tower('tea', 'M$i', difficulty: difficulties[i * 7 ~/ 58], floors: i == 40 ? 13 : 10),
  tower('tea', 'CoM', difficulty: 'Extreme', type: 'Citadel', floors: 25),
  tower('tea', 'GCoGDC', difficulty: 'Unreal', type: 'Great Citadel', floors: 100),
  tower('tea', 'OoUS', difficulty: 'Extreme', type: 'Obelisk', floors: 39),
]);

Future<void> sized(WidgetTester tester, Size size, Widget child, {double statusBar = 0}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.view.padding = FakeViewPadding(top: statusBar);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: child));
  await tester.pumpAndSettle();
}

/// Every tap target inside [of]: none under 40 px either way.
void expectTargets(WidgetTester tester, Finder of, String where) {
  for (final ink in find.descendant(of: of, matching: find.byType(InkWell)).evaluate()) {
    final size = (ink.renderObject! as RenderBox).size;
    expect(math.min(size.width, size.height), greaterThanOrEqualTo(40),
        reason: '$where: a control is ${size.width.toStringAsFixed(1)}×${size.height.toStringAsFixed(1)}');
  }
}

Widget realmPage(String game, TowerGroup group, {RealmView view = RealmView.map}) {
  final realms = realmsFor(game);
  final realm = realms.of(group.name)!;
  final links = realms.links(realm, realms.realms.map((r) => r.group).toSet());
  return RealmScreen(
    realm: realm,
    group: group,
    initialView: view,
    onViewChanged: (_) {},
    onOpenFromMap: (_, _) {},
    onOpenFromList: (_) {},
    onOpenMusic: () {},
    previous: links.previous,
    next: links.next,
    subrealms: links.subrealms,
    parent: links.parent,
    onGo: (_) {},
  );
}

TowerRow song(String label, String title) => TowerRow(
      label: label,
      section: 'current',
      position: 0,
      text: title,
      match: TowerMatch.wiki,
      hit: SearchHit(
          source: 'yt', sourceId: title, url: 'https://youtu.be/$title', title: title, trackId: 'yt_$title',
          artist: 'Band', durationS: 125),
    );

Widget zoom(Size size, {Animation<double>? reveal}) => Scaffold(
      body: Builder(
        builder: (context) => TowerZoomBody(
          detail: TowerDetail(
            tower: tower('etoh', 'ToX', floors: 10),
            gameName: 'EToH',
            groups: const ['Ring 1'],
            rows: [
              for (var f = 1; f <= 10; f++) song('Floor $f', 'Song $f'),
              song('Floor 2', 'Second'),
              song('Winroom', 'Win'),
            ],
          ),
          size: size,
          reveal: reveal,
          songButtons: (_) => const SizedBox(width: 40, height: 40),
          onPlay: (_) {},
          onPlayAll: () {},
          onPlaylist: () {},
          onDownloadAll: () {},
          onHistory: () {},
        ),
      ),
    );

void main() {
  for (final w in widths) {
    group('at $w px', () {
      testWidgets('EToH strips: neighbouring towers keep at least 3 px apart', (tester) async {
        await sized(
          tester,
          Size(w, 3000),
          Scaffold(
            body: SingleChildScrollView(
              child: RealmSelectView(
                realms: realmsFor('etoh'),
                groups: [zone1, paradise],
                world: 2,
                onOpenRealm: (_, _, _) {},
                otherGroup: (g) => Text(g.name),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        final strips = tester.widgetList<RealmStrip>(find.byType(RealmStrip)).toList();
        expect(strips, hasLength(2));
        // one tile on every strip
        expect(strips.map((s) => s.tile).toSet(), hasLength(1));
        for (final strip in strips) {
          final width = tester.getSize(find.byWidget(strip)).width;
          final step = (width - 60) / (strip.towers.length - 1);
          expect(step - strip.tile, greaterThanOrEqualTo(3),
              reason: '${strip.realm.title}: ${strip.towers.length} towers, tile ${strip.tile}, step $step');
        }
      });

      for (final (game, group) in [('etoh', zone1), ('tea', manor)]) {
        testWidgets('$game map: the bar covers no tower and its controls are 40 px', (tester) async {
          await sized(tester, screen(w), realmPage(game, group), statusBar: w < 600 ? 24 : 0);
          expect(tester.takeException(), isNull);
          final bar = tester.getRect(find.byType(OverlayBar));
          // the bar's controls end where its shade still is: measure the lowest control
          var barBottom = 0.0;
          for (final e in find.descendant(of: find.byType(OverlayBar), matching: find.byType(InkWell)).evaluate()) {
            final box = e.renderObject! as RenderBox;
            barBottom = math.max(barBottom, box.localToGlobal(Offset(0, box.size.height)).dy);
          }
          expect(barBottom, lessThanOrEqualTo(bar.bottom));
          var drawn = 0;
          for (final e in find.byType(CustomPaint).evaluate()) {
            final painter = (e.widget as CustomPaint).painter;
            if (painter is! TowerMiniaturePainter) continue;
            // citadels and obelisks may fade out under the bar
            if (!realmsFor(game).onStrip(painter.tower)) continue;
            drawn++;
            final box = e.renderObject! as RenderBox;
            final top = box.localToGlobal(painter.base).dy - TowerMiniaturePainter.heightOf(painter.tower, painter.tile);
            expect(top, greaterThanOrEqualTo(barBottom), reason: '${painter.tower.acronym} under the bar');
          }
          expect(drawn, greaterThan(0));
          expectTargets(tester, find.byType(OverlayBar), '$game bar');
        });
      }

      testWidgets('EToH map: tower names are at least 9 px or not shown', (tester) async {
        await sized(tester, screen(w), realmPage('etoh', zone1));
        for (final t in zone1.towers) {
          final name = find.text(t.acronym!);
          if (name.evaluate().isEmpty) continue;
          expect(tester.widget<Text>(name).style!.fontSize, greaterThanOrEqualTo(9), reason: t.acronym);
        }
      });

      testWidgets('tower zoom: actions sit under the bar, also under a status bar, and are 40 px', (tester) async {
        const statusBar = 24.0;
        final size = screen(w);
        await sized(tester, size, zoom(size), statusBar: statusBar);
        expect(tester.takeException(), isNull);
        // the bar is the status bar, 10 + 40 + 10, laid over the screen
        final play = find.byTooltip('Play all');
        expect(tester.getRect(play).top, greaterThanOrEqualTo(statusBar + 60));
        final actions = find.ancestor(of: play, matching: find.byType(Row)).last;
        expectTargets(tester, actions, 'tower actions');
        // floor 2 has two songs: on a wide band side by side, else the second under a "+1" target;
        // floor 1 has one song and never splits
        final split = find.byKey(const ValueKey('split-band'));
        final band2 = tester.getSize(find.ancestor(of: find.text('Song 2'), matching: find.byType(ZoomBand)));
        if (band2.width >= 2 * songTile) {
          expect(split, findsOneWidget);
          expect(find.descendant(of: split, matching: find.text('Second')), findsOneWidget);
          expect(find.text('+1'), findsNothing);
        } else {
          expect(split, findsNothing);
          final more = find.ancestor(of: find.text('+1'), matching: find.byType(InkWell));
          expect(tester.getSize(more).width, greaterThanOrEqualTo(40));
        }
        expect(find.descendant(of: split, matching: find.text('Song 1')), findsNothing);
      });

      testWidgets('realm list: nothing overflows', (tester) async {
        await sized(tester, screen(w), realmPage('tea', manor, view: RealmView.list));
        expect(tester.takeException(), isNull);
      });
    });
  }
  testWidgets('the list banner says what the bar and the strip say: "Area 3 · N towers"', (tester) async {
    await sized(tester, screen(900), realmPage('tea', manor, view: RealmView.list));
    expect(find.text('Area 3 · ${manor.towers.length} towers'), findsNWidgets(2)); // the bar and the banner
  });

  testWidgets('Mapa / Lista cross-fades instead of jumping', (tester) async {
    await sized(tester, screen(900), realmPage('etoh', zone1));
    await tester.tap(find.text('List'));
    await tester.pump(const Duration(milliseconds: 60));
    // halfway: the old map and the new list are both there, one fading out, one in
    expect(find.byType(ListView), findsOneWidget);
    expect(find.byKey(const ValueKey('realm-map')), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byType(ListView), findsOneWidget);
    expect(find.byKey(const ValueKey('realm-map')), findsNothing);
  });

  testWidgets('with animations turned off a rainbow floor stands still', (tester) async {
    final size = screen(900);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(size: size, disableAnimations: true),
        child: Scaffold(
          body: TowerZoomBody(
            detail: TowerDetail(
              tower: const TowerSummary(id: 'tea:1307', game: 'tea', title: 'Citadel of Void', floors: 2,
                  difficultyName: 'Hard', floorColours: [[Color(0xFF635F62)], [Color(0xFF635F62)]], rainbowFloors: {2}),
              gameName: 'TEA',
              groups: const ['The Eternal Abyss'],
              rows: [song('Floor 1', 'S1')],
            ),
            size: size,
            songButtons: (_) => const SizedBox(width: 40, height: 40),
            onPlay: (_) {},
            onPlayAll: () {},
            onPlaylist: () {},
            onDownloadAll: () {},
          ),
        ),
      ),
    ));
    // nothing keeps moving, so the screen settles
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('rainbow-floor-2')), findsOneWidget);
  });

  for (final w in [900.0, 1400.0]) {
    testWidgets('TEA map at $w px: the citadels standing aside have their short names under them', (tester) async {
      await sized(tester, screen(w), realmPage('tea', manor));
      for (final name in ['CoM', 'GCoGDC']) {
        expect(find.text(name), findsOneWidget, reason: name);
      }
      // two names next to each other never overlap: each citadel has room for its name
      double half(String name) => tester.renderObject<RenderParagraph>(find.text(name)).getMaxIntrinsicWidth(double.infinity) / 2;
      final a = tester.getCenter(find.text('CoM')).dx, b = tester.getCenter(find.text('GCoGDC')).dx;
      expect((a - b).abs(), greaterThan(half('CoM') + half('GCoGDC')));
    });
  }
  testWidgets('on a wide PC window the strips stay at most 1000 px wide, in the middle', (tester) async {
    await sized(
      tester,
      const Size(1400, 3000),
      Scaffold(
        body: SingleChildScrollView(
          child: RealmSelectView(
            realms: realmsFor('etoh'),
            groups: [zone1],
            world: 2,
            onOpenRealm: (_, _, _) {},
            otherGroup: (g) => Text(g.name),
          ),
        ),
      ),
    );
    final strip = tester.getRect(find.byType(RealmStrip));
    expect(strip.width, lessThanOrEqualTo(RealmSelectView.maxWidth - 28));
    expect(strip.center.dx, closeTo(700, 1));
  });

  // -- motion ---------------------------------------------------------------------------

  test('map towers rise 30 ms apart, the whole map within 400 ms', () {
    expect(riseDelay(0, 1), Duration.zero);
    expect(riseDelay(1, 3), const Duration(milliseconds: 30));
    for (final count in [2, 5, 17, 61]) {
      final last = riseDelay(count - 1, count);
      expect(last, lessThanOrEqualTo(const Duration(milliseconds: 160)));
      expect(last + riseTime, lessThan(const Duration(milliseconds: 400)));
    }
  });

  testWidgets('EToH map: the towers rise in from the left, one after another', (tester) async {
    tester.view.physicalSize = screen(1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: realmPage('etoh', zone1)));
    await tester.pump(const Duration(milliseconds: 100));
    double seen(String id) => tester
        .widget<Opacity>(find.descendant(of: find.byKey(ValueKey('rise-etoh:$id')), matching: find.byType(Opacity)).first)
        .opacity;
    expect(seen('Z0'), greaterThan(seen('Z15')));
    await tester.pumpAndSettle();
    expect(seen('Z15'), 1);
  });

  testWidgets('with reduced motion the map towers stand at once', (tester) async {
    tester.view.physicalSize = screen(900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(disableAnimations: true, size: Size(900, 900)),
        child: realmPage('tea', manor),
      ),
    ));
    expect(find.descendant(of: find.byKey(const ValueKey('rise-tea:M57')), matching: find.byType(Opacity)), findsNothing);
  });

  for (final (side, from) in [(1, 'right'), (-1, 'left')]) {
    testWidgets('the ${side == 1 ? 'next' : 'previous'} realm comes in from the $from', (tester) async {
      tester.view.physicalSize = screen(900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(MaterialApp(navigatorKey: key, home: const SizedBox()));
      unawaited(key.currentState!.push(RealmScreen.swapRoute(side: side, builder: (_) => const SizedBox(key: ValueKey('page')))));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final dx = tester.getTopLeft(find.byKey(const ValueKey('page'))).dx;
      expect(side == 1 ? dx > 0 : dx < 0, isTrue, reason: 'page left edge at $dx');
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byKey(const ValueKey('page'))).dx, 0);
    });
  }

  test('zoom bands slide out of their tiles one after another, all in by the end', () {
    expect(bandReveal(.5, 0), 0);
    expect(bandReveal(.7, 0), greaterThan(bandReveal(.7, 3)));
    for (final i in [0, 1, 5, 40]) {
      expect(bandReveal(1, i), 1);
    }
  });

  testWidgets('a zoom band starts 12 px into its tile and slides out', (tester) async {
    final reveal = AnimationController(vsync: const TestVSync(), value: .6);
    addTearDown(reveal.dispose);
    await sized(tester, screen(900), zoom(screen(900), reveal: reveal));
    final early = tester.widget<Transform>(find.byKey(const ValueKey('band-slide-0'))).transform.getTranslation().x;
    expect(early, lessThan(0));
    reveal.value = 1;
    await tester.pump();
    expect(tester.widget<Transform>(find.byKey(const ValueKey('band-slide-0'))).transform.getTranslation().x, 0);
  });

  test('a band splits into one tile per 320 px, up to 4, only for the songs its floor has', () {
    TowerBand band(int songs) {
      final (:bands, other: _) = towerBands([for (var i = 0; i < songs; i++) song('Floor 1', 'S$i')], 1);
      return bands.single;
    }

    expect(band(1).tiles(1400), 1);
    expect(band(2).tiles(600), 1);
    expect(band(2).tiles(700), 2);
    expect(band(3).tiles(1300), 3);
    expect(band(6).tiles(1300), 4);
    expect(band(6).tiles(5000), maxSongTiles);
  });

  testWidgets('song tiles are as wide on a 2-song floor as on a 3-song one; a 1-song floor is whole', (tester) async {
    final size = screen(1400);
    await sized(
      tester,
      size,
      Scaffold(
        body: TowerZoomBody(
          detail: TowerDetail(
            tower: tower('etoh', 'ToX', floors: 5),
            gameName: 'EToH',
            groups: const ['Ring 1'],
            rows: [
              for (var f = 1; f <= 5; f++) song('Floor $f', 'Song $f'),
              song('Floor 2', 'Two b'),
              song('Floor 4', 'Four b'),
              song('Floor 4', 'Four c'),
            ],
          ),
          size: size,
          songButtons: (_) => const SizedBox(width: 40, height: 40),
          onPlay: (_) {},
          onPlayAll: () {},
          onPlaylist: () {},
          onDownloadAll: () {},
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    double tileOf(String title) =>
        tester.getSize(find.ancestor(of: find.text(title), matching: find.byKey(const ValueKey('song-tile-0')))).width;
    expect(tileOf('Song 2'), closeTo(tileOf('Song 4'), .5));
    expect(find.byKey(const ValueKey('split-band')), findsNWidgets(2));
    expect(find.ancestor(of: find.text('Song 1'), matching: find.byKey(const ValueKey('split-band'))), findsNothing);
  });

  test('on a band of several floors an earlier song says its own floor (ToCR: Silence on 2–10)', () {
    TowerRow at(String label, String title, String section) => TowerRow(
        label: label, section: section, position: 0, text: title, match: TowerMatch.wiki, hit: song(label, title).hit);
    final (:bands, other: _) = towerBands([
      song('Floor 1', 'Summit'),
      song('Floors 2-10', 'Silence'),
      at('Floor 5', 'Worlds 1 & 2', 'Previous'),
      at('Floor 10', 'Dreemurrs United', 'Previous'),
    ], 10);
    final wide = bands.firstWhere((b) => b.from == 2);
    expect(bandSongTag(wide, wide.earlier.first), 'Previously · F5');
    expect(bandSongTag(wide, wide.earlier.last), 'Previously · F10');
    final single = towerBands([song('Floor 3', 'A'), at('Floor 3', 'B', 'Previous')], 5).bands.firstWhere((b) => b.from == 3);
    expect(bandSongTag(single, single.earlier.first), 'Previously');
  });

  test('an earlier song over more floors than its band says them (ToC: old Floors 1-2 on floor 1)', () {
    final old = TowerRow(label: 'Floors 1-2', section: 'Previous', position: 0, text: 'Old', match: TowerMatch.wiki,
        hit: song('Floors 1-2', 'Old').hit);
    final (:bands, other: _) = towerBands([song('Floor 1', 'A'), song('Floor 2', 'B'), old], 2);
    expect(bandSongTag(bands.first, old), 'Previously · F1–2');
  });

  testWidgets('the realm list shows the difficulty right after the tower name', (tester) async {
    await sized(tester, screen(1400), realmPage('etoh', zone1, view: RealmView.list));
    final name = tester.getRect(find.text('Tower of Z0'));
    final badge = find.descendant(of: find.ancestor(of: find.text('Tower of Z0'), matching: find.byType(Row)).first,
        matching: find.byType(DifficultyChip));
    expect(badge, findsOneWidget);
    expect(tester.getRect(badge).left - name.right, inInclusiveRange(0, 12));
  });
}
