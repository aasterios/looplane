import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:looplane/logic/realms.dart';
import 'package:looplane/net/towers_api.dart';

TowerSummary tower({int? floors, String? difficulty, List<List<Color>>? colours, String? type}) => TowerSummary(
      id: 'etoh:1',
      game: 'etoh',
      title: 'T',
      floors: floors,
      difficultyName: difficulty,
      floorColours: colours,
      towerType: type,
    );

final etoh = realmsFor('etoh');
final tea = realmsFor('tea');

void main() {
  test('realms cover both worlds', () {
    final w1 = etoh.ofWorld(1);
    expect(w1.first.group, 'Ring 0');
    final limbo = w1.indexWhere((r) => r.group == 'Ring 1');
    expect(w1[limbo + 1].group, 'Forgotten Ridge');
    expect(w1[limbo + 1].parent, 'Ring 1');
    final w2 = etoh.ofWorld(2);
    expect(w2.where((r) => r.parent == null).length, 10);
    expect(w2.where((r) => r.parent != null).length, 4);
    expect(etoh.of('Garden of Eeshöl')!.slug, 'garden-of-eeshol');
    expect(etoh.of('Ring 1')!.title, 'Limbo');
    expect(etoh.of('Monthly towers'), isNull);
  });

  test('colours are stretched or trimmed to the floor count', () {
    const a = Color(0xFF000001), b = Color(0xFF000002), c = Color(0xFF000003);
    final six = towerFloorColours(tower(floors: 6, colours: [[a], [b], [c]]));
    expect(six.map((f) => f.first).toList(), [a, a, b, b, c, c]);
    final twelve = [for (var i = 0; i < 12; i++) [Color(0xFF000000 + i)]];
    expect(towerFloorColours(tower(floors: 10, colours: twelve)).length, 10);
  });

  test('no colours gives difficulty shades', () {
    final shades = towerFloorColours(tower(floors: 5, difficulty: 'Hard'));
    expect(shades.length, 5);
    expect(shades.map((f) => f.first).toSet().length, 5);
    expect(shades[2].first, const Color(0xFFFE7C00));
  });

  test('intense glows black', () {
    expect(glowColour(tower(difficulty: 'Intense')), const Color(0xFF000000));
    expect(glowColour(tower(difficulty: 'Hard')), const Color(0xFFFE7C00));
    expect(inkOn(const Color(0xFFFFFF00)), const Color(0xFF111118));
    expect(inkOn(const Color(0xFF19232D)), const Color(0xFFFFFFFF));
    expect(isCitadel(tower(type: 'Citadel')), isTrue);
    expect(isMiniTower(tower(type: 'Mini Tower')), isTrue);
    expect(isCitadel(tower(type: 'Great Citadel')), isTrue);
    expect(isMiniTower(tower(type: 'Mini Steeple')), isTrue);
    expect(isCitadel(tower(type: 'Steeple')), isFalse);
  });

  group('realmLinks', () {
    final all = {for (final r in etoh.realms) r.group};

    test('a zone goes back and on within its world, and offers its subrealm', () {
      final links = etoh.links(etoh.of('Zone 5')!, all);
      expect(links.previous?.group, 'Zone 4');
      expect(links.next?.group, 'Zone 6');
      expect(links.subrealms.map((r) => r.group), ['Dark Side of the Moon']);
      expect(links.parent, isNull);
    });

    test('the ends of a world have no neighbour past them', () {
      expect(etoh.links(etoh.of('Ring 0')!, all).previous, isNull);
      expect(etoh.links(etoh.of('Ring 9')!, all).next, isNull);
      expect(etoh.links(etoh.of('Zone 1')!, all).previous, isNull);
    });

    test('a subrealm leads back to its ring and on to the ring\'s neighbours', () {
      final links = etoh.links(etoh.of('Forgotten Ridge')!, all);
      expect(links.parent?.group, 'Ring 1');
      expect(links.previous?.group, 'Ring 0');
      expect(links.next?.group, 'Ring 2');
      expect(links.subrealms, isEmpty);
    });

    test('realms without towers are skipped', () {
      final links = etoh.links(etoh.of('Zone 5')!, all.difference({'Zone 6', 'Dark Side of the Moon'}));
      expect(links.next?.group, 'Zone 7');
      expect(links.subrealms, isEmpty);
    });
  });

  test('etoh keeps two worlds and its ring tags', () {
    expect(etoh.worlds, 2);
    expect(etoh.terraces, isFalse);
    expect(etoh.of('Ring 1')!.tag, 'Ring 1');
    expect(etoh.of('Ring 1')!.wikiPage, 'Ring 1');
    expect(etoh.of('Ring 1')!.game, 'etoh');
  });

  test('tea has five areas in Template:Area order', () {
    expect(tea.realms.map((r) => r.group),
        ['The Eternal Abyss', 'Pit of Misery', 'Timeless Manor', 'Starry Night', 'The Final Horizon']);
    expect(tea.worlds, 1);
    expect(tea.terraces, isTrue);
    expect(tea.noun, 'area');
    expect(tea.realms.map((r) => r.tag), ['Area 1', 'Area 2', 'Area 3', 'Area 4', 'Area 5']);
    expect(tea.realms.map((r) => r.slug), [
      'tea-the-eternal-abyss',
      'tea-pit-of-misery',
      'tea-timeless-manor',
      'tea-starry-night',
      'tea-the-final-horizon',
    ]);
    expect(tea.realms.every((r) => r.game == 'tea' && !r.isSub), isTrue);
  });

  test('the hub opens its own wiki page', () {
    expect(tea.of('The Eternal Abyss')!.wikiPage, 'The Eternal Abyss (Area)');
    expect(tea.of('Pit of Misery')!.wikiPage, 'Pit of Misery');
  });

  test('tea areas step through all five', () {
    final all = {for (final r in tea.realms) r.group};
    final pit = tea.links(tea.of('Pit of Misery')!, all);
    expect(pit.previous?.group, 'The Eternal Abyss');
    expect(pit.next?.group, 'Timeless Manor');
    expect(pit.subrealms, isEmpty);
    expect(tea.links(tea.of('The Final Horizon')!, all).next, isNull);
    expect(tea.links(tea.of('The Eternal Abyss')!, all).previous, isNull);
  });

  test('a game without realms has none', () {
    expect(realmsFor('other').isEmpty, isTrue);
    expect(realmsFor('other').of('Ring 1'), isNull);
    expect(tea.isEmpty, isFalse);
  });

  test('tea strips skip citadels and obelisks', () {
    expect(tea.onStrip(tower(type: 'Obelisk')), isFalse);
    expect(tea.onStrip(tower(type: 'Great Citadel')), isFalse);
    expect(tea.onStrip(tower(type: 'Steeple')), isTrue);
    expect(etoh.onStrip(tower(type: 'Obelisk')), isTrue);
    expect(etoh.onStrip(tower(type: 'Citadel')), isFalse);
    expect(isObelisk(tower(type: 'obelisk')), isTrue);
  });

  test('nil is grey and glows black', () {
    expect(difficultyColour(tower(difficulty: 'nil')), const Color(0xFF65666D));
    expect(glowColour(tower(difficulty: 'Nil')), const Color(0xFF000000));
  });

  test('a game screen opens on realms when the game has them', () {
    expect(usesRealms('etoh'), isTrue);
    expect(usesRealms('tea'), isTrue);
    expect(usesRealms('other'), isFalse);
    expect(realmsFor('etoh').worlds > 1, isTrue);
    expect(realmsFor('tea').worlds > 1, isFalse);
  });
}
