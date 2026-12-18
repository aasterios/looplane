import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:looplane/logic/tower_actions.dart';
import 'package:looplane/logic/tower_layout.dart';
import 'package:looplane/net/server_api.dart';
import 'package:looplane/net/towers_api.dart';

TowerRow row(String label) => TowerRow(label: label, section: 'current', position: 0, text: 'x', match: TowerMatch.none);

void main() {
  test('rowTint', () {
    const red = Color(0xFFFF0000), green = Color(0xFF00FF00), blue = Color(0xFF0000FF);
    const tower = TowerSummary(id: 'etoh:1', game: 'etoh', title: 'T', floors: 3, floorColours: [[red], [green], [blue]]);
    expect(rowTint(tower, row('Floors 2-3')), green);
    expect(rowTint(tower, row('Ending')), isNull);
    expect(rowTint(tower, row('Floor 9')), isNull);
    expect(rowTint(const TowerSummary(id: 'etoh:2', game: 'etoh', title: 'T', floors: 3), row('Floor 1')), isNull);
  });

  test('isFromYouTube marks songs found by search, not wiki songs', () {
    const hit = SearchHit(source: 'yt', sourceId: 'a', url: 'u', title: 't', trackId: 'yt:a');
    TowerRow r(TowerMatch m, {SearchHit? h = hit}) =>
        TowerRow(label: 'Floor 1', section: 'current', position: 0, text: 'x', match: m, hit: h);
    expect(isFromYouTube(r(TowerMatch.search)), isTrue);
    expect(isFromYouTube(r(TowerMatch.replaced)), isTrue);
    expect(isFromYouTube(r(TowerMatch.wiki)), isFalse);
    expect(isFromYouTube(r(TowerMatch.search, h: null)), isFalse);
  });
}
