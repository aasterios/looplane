import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:looplane/logic/tower_actions.dart';
import 'package:looplane/net/server_api.dart';
import 'package:looplane/net/towers_api.dart';

SearchHit hit(String id, {int? durationS}) => SearchHit(
  source: 'yt',
  sourceId: id,
  url: 'https://www.youtube.com/watch?v=$id',
  title: id,
  trackId: 'yt_$id',
  durationS: durationS,
);

TowerRow row(SearchHit? h) => TowerRow(
  label: 'Floor',
  section: 'current',
  position: 1,
  text: 'x',
  match: h == null ? TowerMatch.none : TowerMatch.wiki,
  hit: h,
);

void main() {
  test('rows without a hit are skipped and repeats dropped', () {
    final r = towerActionHits([row(hit('a')), row(null), row(hit('a')), row(hit('b'))]);
    expect(r.hits.map((h) => h.trackId), ['yt_a', 'yt_b']);
    expect(r.skipped, 1);
  });

  test('a floor whose wiki link is dead counts as skipped and needs a song', () {
    final dead = TowerRow(
      label: 'Floor',
      section: 'current',
      position: 2,
      text: 'x',
      match: TowerMatch.dead,
      hit: hit('d'),
    );
    final r = towerActionHits([row(hit('a')), dead]);
    expect(r.hits.map((h) => h.trackId), ['yt_a']);
    expect(r.skipped, 1);
    expect(needsSong(dead), isTrue);
    expect(needsSong(row(null)), isTrue);
    expect(needsSong(row(hit('a'))), isFalse);
  });

  test('all rows unlinked: nothing to play, every row counted', () {
    final r = towerActionHits([row(null), row(null), row(null)]);
    expect(r.hits, isEmpty);
    expect(r.skipped, 3);
  });

  test('size estimate is 1 MB per minute, null without durations', () {
    expect(estimateMb([hit('a', durationS: 180), hit('b', durationS: 120)]), 5.0);
    expect(estimateMb([hit('a')]), isNull);
  });

  test('playlist name', () => expect(towerPlaylistName('EToH', 'Tower of Hecc'), 'EToH · Tower of Hecc'));

  test('skipped floors message', () {
    expect(skippedMessage(1), 'Skipped 1 floor without a link');
    expect(skippedMessage(5), 'Skipped 5 floors without a link');
  });

  test('difficulty colours from the wiki', () {
    expect(difficultyColor('Unreal'), const Color(0xFF4B00C8));
    expect(difficultyColor('Hard'), const Color(0xFFFE7C00));
    expect(difficultyColor('insane'), const Color(0xFF0000FF));
    expect(difficultyColor('Korn'), isNull);
    expect(difficultyColor(null), isNull);
  });

  test('only Intense gets an outline (its colour is almost the background)', () {
    expect(needsOutline('Intense'), isTrue);
    expect(needsOutline('intense '), isTrue);
    expect(needsOutline('Unreal'), isFalse);
    expect(needsOutline(null), isFalse);
  });

  test('difficulty line like the wiki', () {
    expect(difficultyLine('Unreal', 'Baseline', 13.0), 'Baseline Unreal (13.00)');
    expect(difficultyLine('Insane', 'Bottom', null), 'Bottom Insane');
    expect(difficultyLine('Hard', null, null), 'Hard');
    expect(difficultyLine(null, null, null), isNull);
  });

  test('place line', () {
    const p = TowerPlace(
      game: 'etoh',
      towerId: 'etoh:1',
      towerTitle: 'Tower of Hecc',
      label: 'Floor 6',
      section: 'current',
    );
    expect(placeLine(p, 'EToH'), 'EToH · Tower of Hecc · Floor 6');
    const old = TowerPlace(
      game: 'etoh',
      towerId: 'etoh:1',
      towerTitle: 'Tower of Hecc',
      label: 'Floor 6',
      section: 'previously',
    );
    expect(placeLine(old, 'EToH'), 'EToH · Tower of Hecc · Floor 6 (earlier)');
  });

  test('a floor the wiki marks "?" is an unknown song: not searched for, not counted as skipped', () {
    TowerRow unknown(String text) =>
        TowerRow(label: 'Floor 1', section: 'current', position: 1, text: text, match: TowerMatch.none);
    for (final text in ['?', ' ??? ', 'Unknown', 'TBA', 'N/A']) {
      expect(isUnknownSong(unknown(text)), isTrue, reason: text);
      expect(needsSong(unknown(text)), isFalse, reason: text);
    }
    expect(isUnknownSong(unknown('Some Song?')), isFalse);
    expect(isUnknownSong(row(null)), isFalse);
    final r = towerActionHits([row(hit('a')), unknown('?'), row(null)]);
    expect(r.hits.map((h) => h.trackId), ['yt_a']);
    expect(r.skipped, 1);
  });

  group('earlier music under its floor', () {
    TowerRow r(String section, String label, String id) =>
        TowerRow(label: label, section: section, position: 0, text: id, match: TowerMatch.wiki, hit: hit(id));

    test('the word shown before an earlier song', () {
      expect(sectionWord('previously'), 'Previously');
      expect(sectionWord('Old'), 'Previously');
      expect(sectionWord('Old Version/Pre-Revamp'), 'Previously');
      expect(sectionWord('originally'), 'Previously');
      expect(sectionWord('alternate'), 'Alternative');
      expect(sectionWord('Alternative Music?'), 'Alternative');
      expect(sectionWord('temporarily'), 'Temporarily');
      expect(sectionWord('Joke Version'), 'Joke Version');
      expect(sectionWord('secret'), 'Secret');
    });

    test('earlier songs join the floor with the same name; the rest stays apart', () {
      final rows = [
        r('current', 'Floor 1', 'a'),
        r('current', 'Floors 2–4', 'b'),
        r('current', 'Floor 5', 'c'),
        r('previously', 'Floor 1', 'a0'),
        r('Old', 'Floor 2-4', 'b0'),
        r('alternate', 'Floor 1', 'a1'),
        r('Old', 'Floor 9', 'z'),
      ];
      final (:floors, :apart) = towerFloors(rows);
      expect(floors.map((f) => f.label), ['Floor 1', 'Floors 2–4', 'Floor 5']);
      expect(floors[0].current.map((x) => x.text), ['a']);
      expect(floors[0].earlier.map((x) => x.text), ['a0', 'a1']);
      expect(floors[1].earlier.map((x) => x.text), ['b0']);
      expect(floors[2].earlier, isEmpty);
      expect(apart.keys, ['Old']);
      expect(apart['Old']!.map((x) => x.text), ['z']);
      expect(towerPlayOrder(rows).map((x) => x.text), ['a', 'a0', 'a1', 'b', 'b0', 'c', 'z']);
    });

    test('two current songs on one floor stay one floor', () {
      final (:floors, :apart) = towerFloors([r('current', 'Floor 1', 'a'), r('current', 'Floor 1', 'b')]);
      expect(floors.single.current.map((x) => x.text), ['a', 'b']);
      expect(apart, isEmpty);
    });
  });
}
