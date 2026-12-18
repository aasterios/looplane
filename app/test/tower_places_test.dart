import 'package:flutter_test/flutter_test.dart';
import 'package:looplane/logic/tower_actions.dart';
import 'package:looplane/net/towers_api.dart';

TowerPlace p(String tower, String label, {String section = 'current', String game = 'etoh'}) =>
    TowerPlace(game: game, towerId: '$game:$tower', towerTitle: tower, label: label, section: section);

void main() {
  test('places group by tower, each with its floors in order', () {
    final grouped = groupPlaces([
      p('Tower of Hecc', 'Floor 2'),
      p('Tower of Hecc', 'Floor 7', section: 'previously'),
      p('Citadel of Laptops', 'Floor 31'),
      p('Tower of Hecc', 'Floor 9', game: 'tea'),
    ]);
    expect([for (final g in grouped) (g.game, g.towerTitle)], [
      ('etoh', 'Tower of Hecc'),
      ('etoh', 'Citadel of Laptops'),
      ('tea', 'Tower of Hecc'),
    ]);
    expect(grouped.first.floors, ['Floor 2', 'Floor 7 (Previously)']);
  });

  test('the count says how many floors play it', () {
    expect(placesCount([p('A', 'Floor 1'), p('A', 'Floor 2'), p('B', 'Floor 1')]), '3 floors in 2 towers');
    expect(placesCount([p('A', 'Floor 1')]), '1 floor in 1 tower');
  });
}
