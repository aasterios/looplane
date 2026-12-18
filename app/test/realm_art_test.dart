import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:looplane/logic/realms.dart';
import 'package:looplane/net/towers_api.dart';
import 'package:looplane/ui/realm_art.dart';
import 'package:looplane/ui/realm_chrome.dart';
import 'package:looplane/ui/theme.dart';

final missing = Realm(
    game: 'etoh',
    group: 'Nowhere',
    title: 'Nowhere',
    tag: 'Nowhere',
    world: 1,
    slug: 'no-such-realm',
    look: realmsFor('etoh').of('Ring 1')!.look);

void main() {
  testWidgets('missing realm picture shows the drawn landscape', (tester) async {
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: SizedBox(width: 400, height: 200, child: RealmBackdrop(realm: missing)),
    ));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();
    final painters = tester.widgetList<CustomPaint>(find.byType(CustomPaint)).map((p) => p.painter);
    expect(painters.whereType<LandscapePainter>(), isNotEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('missing emblem takes no space', (tester) async {
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: Center(child: RealmEmblem(realm: missing)),
    ));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(RealmEmblem)), Size.zero);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a tea area shows its picture', (tester) async {
    final area = realmsFor('tea').of('Starry Night')!;
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: SizedBox(width: 400, height: 200, child: RealmBackdrop(realm: area)),
    ));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();
    final image = tester.widget<Image>(find.byType(Image));
    expect((image.image as AssetImage).assetName, 'assets/realms/tea-starry-night.webp');
    expect(tester.takeException(), isNull);
  });

  test('Ukraine Tower gets the IKEA sign beside its miniature, other towers none', () {
    const ut = TowerSummary(id: 'tea:824', game: 'tea', title: 'Ukraine Tower', floors: 10);
    expect(hasIkeaSign(ut), isTrue);
    expect(hasIkeaSign(const TowerSummary(id: 'tea:1', game: 'tea', title: 'Tower of Up', floors: 10)), isFalse);
    final sign = ikeaSignRect(ut, 10, const Offset(100, 200))!;
    expect(sign.left, greaterThan(105)); // right of the 10 px wide tower
    expect(sign.bottom, 200); // on the ground
    expect(sign.height, lessThan(100)); // lower than the tower's ten floors
    expect(ikeaSignRect(const TowerSummary(id: 'tea:1', game: 'tea', title: 'T', floors: 10), 10, Offset.zero), isNull);
  });

  test('every outline is white, but dark round a tower nearly white itself', () {
    const intense = TowerSummary(id: 'a', game: 'etoh', title: 'A', floors: 10, difficultyName: 'Intense');
    const easy = TowerSummary(id: 'b', game: 'etoh', title: 'B', floors: 10, difficultyName: 'Easy');
    final white = TowerSummary(id: 'c', game: 'etoh', title: 'C', floors: 2,
        floorColours: const [[Color(0xFFF8F8F8)], [Color(0xFFFFFFFF)]]);
    expect(towerOutline(intense).computeLuminance(), greaterThan(.5));
    expect(towerOutline(easy).computeLuminance(), greaterThan(.5));
    expect(towerOutline(white).computeLuminance(), lessThan(.1));
  });

  test('every miniature has a clear outline: at least 1 px, thicker on big tiles, at most 2', () {
    expect(towerOutlineWidth(4), 1);
    expect(towerOutlineWidth(15), closeTo(1.2, .01));
    expect(towerOutlineWidth(40), 2);
  });

  test('a sideways tower stands as the classic column', () {
    final side = TowerSummary(id: 'tea:2', game: 'tea', title: 'Side', floors: 10, progression: Progression.horizontal);
    expect(TowerMiniaturePainter.heightOf(side, 12), 120);
  });


  test('play discs take the accent, white only on a floor of a colour close to it', () {
    // a pink accent shows on a green floor, and goes white on a pink one
    const pink = Color(0xFFEC4899);
    expect(playDisc(const [Color(0xFF18A957)], accent: pink), pink);
    expect(playDisc(const [Color(0xFFFF3FA0)], accent: pink), Colors.white);
    expect(playDisc(const [Color(0xFFFF0000), Color(0xFF0000FF)], accent: const Color(0xFF3B82F6)), Colors.white);
  });

  test('play discs are the app green, white on a green-ish or changing floor', () {
    expect(playDisc(const [Color(0xFFFF0000), Color(0xFF0000FF)]), AppColors.accent);
    expect(playDisc(const [Color(0xFF18A957)]), Colors.white);
    expect(playDisc(const [Color(0xFF00FF00)]), Colors.white);
    expect(playDisc(const [Color(0xFF111111)]), AppColors.accent);
    expect(playDisc(const [Color(0xFFFF0000)], changing: true), Colors.white);
  });
}
