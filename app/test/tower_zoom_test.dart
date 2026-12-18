import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:looplane/logic/tower_layout.dart';
import 'package:looplane/net/server_api.dart';
import 'package:looplane/net/towers_api.dart';
import 'package:looplane/ui/tower_zoom.dart';

TowerRow row(String label, String title, {String section = 'current', int position = 0}) => TowerRow(
      label: label,
      section: section,
      position: position,
      text: title,
      match: TowerMatch.wiki,
      hit: SearchHit(
          source: 'yt', sourceId: title, url: 'https://youtu.be/$title', title: title, trackId: 'yt_$title',
          artist: 'Band', durationS: 125),
    );

TowerDetail detail(int floors, List<TowerRow> rows, {String type = 'Tower'}) => TowerDetail(
      tower: TowerSummary(id: 'etoh:1', game: 'etoh', title: 'Tower', floors: floors, towerType: type,
          difficultyName: 'Hard'),
      gameName: 'EToH',
      groups: const ['Ring 1'],
      rows: rows,
    );

Future<void> show(WidgetTester tester, TowerDetail d, Size size,
    {VoidCallback? playAll, TowerZoomController? controller, bool settle = true}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: TowerZoomBody(
        detail: d,
        size: size,
        controller: controller,
        songButtons: (r) => const SizedBox(width: 40, height: 40),
        onPlay: (_) {},
        onPlayAll: playAll ?? () {},
        onPlaylist: () {},
        onDownloadAll: () {},
      ),
    ),
  ));
  // a rainbow floor never settles: let the tower open instead
  settle ? await tester.pumpAndSettle() : await tester.pump(const Duration(seconds: 2));
}

void main() {
  testWidgets('every floor has one band and ten floors do not scroll', (tester) async {
    const size = Size(900, 800);
    await show(tester, detail(10, [row('Floors 1-3', 'A'), for (var f = 4; f <= 10; f++) row('Floor $f', 'S$f')]), size);
    expect(find.byType(ZoomBand), findsNWidgets(8));
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable)).position;
    expect(scroll.maxScrollExtent, 0);
    for (final band in tester.widgetList(find.byType(ZoomBand))) {
      final rect = tester.getRect(find.byWidget(band));
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.top, greaterThanOrEqualTo(0));
      expect(rect.bottom, lessThanOrEqualTo(size.height));
      expect(rect.right, lessThanOrEqualTo(size.width));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('plus opens the floor\'s other songs', (tester) async {
    await show(
        tester,
        detail(10, [
          row('Floor 8', 'Main'),
          row('Floor 8', 'Second', position: 1),
          row('Floor 8', 'Before', section: 'Previously'),
        ]),
        const Size(600, 800));
    expect(find.text('+2'), findsOneWidget);
    await tester.tap(find.text('+2'));
    await tester.pumpAndSettle();
    expect(find.text('FLOOR 8 · 2 MORE'), findsOneWidget);
    expect(find.text('PREVIOUSLY'), findsOneWidget);
    expect(find.text('Before'), findsOneWidget);
  });

  testWidgets('a 25 floor citadel keeps the ten-floor tile and scrolls, starting at floor 1', (tester) async {
    await show(tester, detail(25, [row('Floor 1', 'A')], type: 'Citadel'), const Size(1000, 600));
    final first = tester.getRect(find.byKey(const ValueKey('tile-1')));
    expect(first.bottom, closeTo(600 - 54, .5));
    expect(first.height, (600 - 54 - 118) ~/ 10);
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable)).position;
    expect(scroll.maxScrollExtent, greaterThan(0));
    scroll.jumpTo(scroll.maxScrollExtent);
    await tester.pump();
    expect(tester.getRect(find.byKey(const ValueKey('tile-25'))).top, greaterThanOrEqualTo(110));
    expect(tester.takeException(), isNull);
  });

  testWidgets('other music lists songs without a floor', (tester) async {
    await show(tester, detail(10, [row('Floor 1', 'A'), row('Final Stretch', 'End')]), const Size(900, 800));
    expect(find.text('Other music (1)'), findsOneWidget);
  });

  testWidgets('play all calls back', (tester) async {
    var played = false;
    await show(tester, detail(5, [row('Floor 1', 'A')]), const Size(900, 800), playAll: () => played = true);
    await tester.tap(find.text('Play all'));
    expect(played, isTrue);
  });

  testWidgets('back closes an open +N first', (tester) async {
    final controller = TowerZoomController();
    await show(
        tester,
        detail(10, [row('Floor 8', 'Main'), row('Floor 8', 'Before', section: 'Previously')]),
        const Size(600, 800),
        controller: controller);
    expect(controller.closePopover(), isFalse);
    await tester.tap(find.text('+1'));
    await tester.pumpAndSettle();
    expect(find.text('FLOOR 8 · 1 MORE'), findsOneWidget);
    expect(controller.closePopover(), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('FLOOR 8 · 1 MORE'), findsNothing);
    expect(find.byType(PopScope), findsNothing);
  });

  testWidgets('on a phone the buttons stay above the tower', (tester) async {
    await show(
        tester,
        detail(25, [row('Floor 1', 'A'), row('Final Stretch', 'End')], type: 'Citadel'),
        const Size(380, 780));
    expect(tester.getRect(find.byTooltip('Play all')).bottom, lessThanOrEqualTo(118));
    expect(tester.getRect(find.byTooltip('Download all')).bottom, lessThanOrEqualTo(118));
    expect(tester.takeException(), isNull);
  });

  testWidgets('floor colours fill their tiles and bands', (tester) async {
    await show(tester, detail(5, [for (var f = 1; f <= 5; f++) row('Floor $f', 'S$f')]), const Size(900, 800));
    final boxes = tester.renderObjectList<RenderBox>(find.byType(ColoredBox)).toList();
    expect(boxes, isNotEmpty);
    for (final box in boxes) {
      expect(box.size.height, greaterThan(0));
      expect(box.size.width, greaterThan(0));
    }
  });

  testWidgets('a tower with an edge colour outlines every floor in it', (tester) async {
    const blue = Color(0xFF0051BA), yellow = Color(0xFFFFDA1A);
    final d = TowerDetail(
      tower: const TowerSummary(id: 'tea:824', game: 'tea', title: 'Ukraine Tower', floors: 3, difficultyName: 'Easy',
          floorColours: [[blue], [blue], [blue]], floorEdge: yellow),
      gameName: 'TEA',
      groups: const ['The Eternal Abyss'],
      rows: [for (var f = 1; f <= 3; f++) row('Floor $f', 'S$f')],
    );
    await show(tester, d, const Size(900, 800));
    final edged = tester.widgetList<DecoratedBox>(find.byType(DecoratedBox)).where((b) {
      final border = (b.decoration as BoxDecoration?)?.border;
      return border is Border && border.left.color == yellow && border.top.color == yellow;
    });
    expect(edged.length, 3);
  });

  testWidgets('Ukraine Tower has its IKEA sign beside it, other towers do not', (tester) async {
    final d = TowerDetail(
      tower: const TowerSummary(id: 'tea:824', game: 'tea', title: 'Ukraine Tower', floors: 10, difficultyName: 'Easy'),
      gameName: 'TEA',
      groups: const ['The Eternal Abyss'],
      rows: [row('Floor 1', 'S1')],
    );
    await show(tester, d, const Size(900, 800));
    final sign = find.byKey(const ValueKey('ikea-sign'));
    expect(sign, findsOneWidget);
    expect(tester.getRect(sign).right, lessThanOrEqualTo(90)); // left of the tower, on screen
    expect(tester.getRect(sign).left, greaterThanOrEqualTo(0));
    await show(tester, detail(10, [row('Floor 1', 'S1')]), const Size(900, 800));
    expect(find.byKey(const ValueKey('ikea-sign')), findsNothing);
  });

  testWidgets('a rainbow floor shifts its colour through the rainbow over time', (tester) async {
    const grey = Color(0xFF635F62);
    final d = TowerDetail(
      tower: const TowerSummary(id: 'tea:1307', game: 'tea', title: 'Citadel of Void', floors: 2, difficultyName: 'Hard',
          floorColours: [[grey], [grey]], rainbowFloors: {2}),
      gameName: 'TEA',
      groups: const ['The Eternal Abyss'],
      rows: [row('Floor 1', 'S1')],
    );
    await show(tester, d, const Size(900, 800), settle: false);
    final rainbow = find.byKey(const ValueKey('rainbow-floor-2'));
    expect(rainbow, findsOneWidget);
    Color now() => tester.widget<ColoredBox>(find.descendant(of: rainbow, matching: find.byType(ColoredBox)).first).color;
    final before = now();
    await tester.pump(const Duration(milliseconds: 700));
    expect(now(), isNot(before));
    expect(find.byKey(const ValueKey('rainbow-floor-1')), findsNothing);
  });

  testWidgets('a descending tower has floor 1 at the top and its bands follow', (tester) async {
    final d = TowerDetail(
      tower: const TowerSummary(id: 'tea:5', game: 'tea', title: 'Tower of Down', floors: 5, difficultyName: 'Hard',
          descending: true),
      gameName: 'TEA',
      groups: const ['The Eternal Abyss'],
      rows: [for (var f = 1; f <= 5; f++) row('Floor $f', 'S$f')],
    );
    await show(tester, d, const Size(900, 800));
    final one = tester.getRect(find.byKey(const ValueKey('tile-1')));
    final five = tester.getRect(find.byKey(const ValueKey('tile-5')));
    expect(one.top, lessThan(five.top));
    // the band of floor 1 stands beside floor 1's tile
    expect(tester.getRect(find.text('S1')).center.dy, inInclusiveRange(one.top, one.bottom));
  });

  testWidgets('the band beside a rainbow floor shifts through the rainbow with its tile, in white', (tester) async {
    const grey = Color(0xFF635F62);
    final d = TowerDetail(
      tower: const TowerSummary(id: 'tea:1307', game: 'tea', title: 'Citadel of Void', floors: 2, difficultyName: 'Hard',
          floorColours: [[grey], [grey]], rainbowFloors: {2}),
      gameName: 'TEA',
      groups: const ['The Eternal Abyss'],
      rows: [row('Floor 1', 'S1'), row('Floor 2', 'S2')],
    );
    await show(tester, d, const Size(900, 800), settle: false);
    final band = find.byKey(const ValueKey('rainbow-band-2'));
    expect(band, findsOneWidget);
    Color now() => tester.widget<ColoredBox>(find.descendant(of: band, matching: find.byType(ColoredBox)).first).color;
    final before = now();
    await tester.pump(const Duration(milliseconds: 700));
    expect(now(), isNot(before));
    // in step with its tile
    final tile = find.byKey(const ValueKey('rainbow-floor-2'));
    expect(tester.widget<ColoredBox>(find.descendant(of: tile, matching: find.byType(ColoredBox)).first).color, now());
    // the title reads in white on the moving colours
    expect(tester.widget<Text>(find.text('S2')).style!.color, Colors.white);
    expect(find.byKey(const ValueKey('rainbow-band-1')), findsNothing);
  });

  testWidgets('the big tower has a 2 px outline round it, light on a dark tower', (tester) async {
    final d = TowerDetail(
      tower: const TowerSummary(id: 'etoh:9', game: 'etoh', title: 'Tower of Dark', floors: 5, difficultyName: 'Intense'),
      gameName: 'EToH',
      groups: const ['Ring 1'],
      rows: [row('Floor 1', 'S1')],
    );
    await show(tester, d, const Size(900, 800));
    final box = tester.widget<DecoratedBox>(find.byKey(const ValueKey('tower-outline')));
    final border = (box.decoration as BoxDecoration).border! as Border;
    expect(border.top.width, 2);
    expect(border.top.color.computeLuminance(), greaterThan(.5));
  });

  testWidgets('a band speaks English: Play and More songs from this floor', (tester) async {
    await show(tester, detail(3, [row('Floor 1', 'A'), row('Floor 1', 'B'), row('Floor 2', 'C'), row('Floor 3', 'D')]),
        const Size(600, 800));
    expect(find.byTooltip('Play'), findsWidgets);
    expect(find.byTooltip('More songs from this floor'), findsOneWidget);
  });

  test('a song button pauses it while it plays, resumes it when paused, else plays it', () {
    expect(songButtonState(trackId: 'a', currentId: 'b', playing: true), SongButtonState.play);
    expect(songButtonState(trackId: 'a', currentId: null, playing: false), SongButtonState.play);
    expect(songButtonState(trackId: 'a', currentId: 'a', playing: true), SongButtonState.pause);
    expect(songButtonState(trackId: 'a', currentId: 'a', playing: false), SongButtonState.resume);
  });

  test('a song lights its own floors: an earlier one its own, else the band\'s', () {
    final band = TowerBand(2, 10);
    expect(songFloors(band, row('Floor 10', 'Old', section: 'Previously')), (10, 10));
    expect(songFloors(band, row('Floors 2-10', 'Main')), (2, 10));
  });

  testWidgets('the mouse on a song tile lights its floors on the tower', (tester) async {
    await show(tester, detail(10, [row('Floors 3-5', 'Main')]), const Size(600, 800));
    expect(find.byKey(const ValueKey('floor-hover')), findsNothing);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.text('Main')));
    await tester.pumpAndSettle();
    final lit = tester.getRect(find.byKey(const ValueKey('floor-hover')));
    final f3 = tester.getRect(find.byKey(const ValueKey('tile-3'))), f5 = tester.getRect(find.byKey(const ValueKey('tile-5')));
    expect(lit.top, lessThan(f5.top));
    expect(lit.bottom, greaterThan(f3.bottom));
    await mouse.moveTo(const Offset(1, 1));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('floor-hover')), findsNothing);
  });
}
