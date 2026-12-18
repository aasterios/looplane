import 'dart:convert';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:looplane/net/server_api.dart';
import 'package:looplane/net/towers_api.dart';

http.Response jsonResponse(Object body, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

Map<String, dynamic> summary({String id = 'etoh:42', String title = 'Tower of Hecc'}) => {
      'id': id, 'game': 'etoh', 'title': title, 'acronym': 'ToH', 'tower_type': 'Tower',
      'difficulty_name': 'Hard', 'difficulty_num': 3.3, 'difficulty_division': 'Low', 'floors': 10,
      'scope': null, 'has_music': true, 'removed_from_wiki': false, 'creators': ['Obren'],
    };

Map<String, dynamic> row(String label, String match, {String section = 'current', int position = 1}) => {
      'source': match == 'none' ? '' : 'yt', 'source_id': match == 'none' ? '' : 'abcabcabcab',
      'url': match == 'none' ? '' : 'https://www.youtube.com/watch?v=abcabcabcab', 'title': 'Song',
      'artist': 'Band', 'album': null, 'duration_s': 120, 'thumbnail': null, 'kind': 'video',
      'track_id': match == 'none' ? '' : 'yt_abcabcabcab', 'in_library': false, 'online': false,
      'label': label, 'section': section, 'position': position, 'match': match, 'wiki_text': 'Band - Song',
    };

ServerApi apiReturning(Object body, {void Function(http.Request)? seen}) =>
    ServerApi('http://pc:5000', 't', client: MockClient((request) async {
      seen?.call(request);
      return jsonResponse(body);
    }));

void main() {
  test('summary reads floor colours and featured', () {
    final t = TowerSummary.fromJson({
      'id': 'etoh:1',
      'floor_colours': ['#ff0000', ['#0a0a0a', '#141414'], 'nonsense'],
      'featured': true,
    });
    expect(t.floorColours![0], [const Color(0xFFFF0000)]);
    expect(t.floorColours![1].length, 2);
    expect(t.floorColours!.length, 2);
    expect(t.featured, isTrue);
    final bare = TowerSummary.fromJson({'id': 'etoh:2'});
    expect(bare.floorColours, isNull);
    expect(bare.featured, isFalse);
    expect(hexColour('#19232d'), const Color(0xFF19232D));
    expect(hexColour('blue'), isNull);
  });

  test('a floor with a fill and an edge: the fill is its colour, the edge outlines the tower', () {
    final t = TowerSummary.fromJson({
      'id': 'tea:824',
      'floor_colours': [for (var i = 0; i < 3; i++) {'fill': '#0051ba', 'edge': '#ffda1a'}],
    });
    expect(t.floorColours, [for (var i = 0; i < 3; i++) [const Color(0xFF0051BA)]]);
    expect(t.floorEdge, const Color(0xFFFFDA1A));
    expect(TowerSummary.fromJson({'id': 'etoh:1', 'floor_colours': ['#ff0000']}).floorEdge, isNull);
  });

  test('rainbow floors are known by number, their fill is their colour', () {
    final t = TowerSummary.fromJson({
      'id': 'tea:1307',
      'floor_colours': ['#ff0000', {'fill': '#635f62', 'rainbow': true}],
    });
    expect(t.floorColours![1], [const Color(0xFF635F62)]);
    expect(t.rainbowFloors, {2});
    expect(TowerSummary.fromJson({'id': 'etoh:1', 'floor_colours': ['#ff0000']}).rainbowFloors, isEmpty);
  });

  test('descending', () {
    expect(TowerSummary.fromJson({'id': 'tea:5', 'descending': true}).descending, isTrue);
    expect(TowerSummary.fromJson({'id': 'tea:6'}).descending, isFalse);
  });

  test('games list', () async {
    final games = await apiReturning({
      'games': [
        {'id': 'etoh', 'name': 'EToH', 'refreshed_at': 1700000000000, 'last_error': null, 'tower_count': 640},
        {'id': 'tea', 'name': 'TEA', 'refreshed_at': null, 'last_error': 'Wiki nie odpowiada.', 'tower_count': 0},
      ]
    }).towerGames();
    expect(games.first.towerCount, 640);
    expect(games.first.refreshedAt, DateTime.fromMillisecondsSinceEpoch(1700000000000));
    expect(games.last.lastError, 'Wiki nie odpowiada.');
  });

  test('groups of a game', () async {
    final groups = await apiReturning({
      'game': {'id': 'etoh'},
      'groups': [
        {'name': 'Ring 1', 'kind': 'ring', 'towers': [summary()]}
      ]
    }).towerGroups('etoh');
    expect(groups.single.kind, 'ring');
    expect(groups.single.towers.single.difficultyDivision, 'Low');
    expect(groups.single.towers.single.creators, ['Obren']);
  });

  test('tower detail with rows, dead and unlinked rows, archive order', () async {
    http.Request? request;
    final tower = await apiReturning({
      ...summary(),
      'game_name': 'EToH',
      'groups': ['Ring 1'],
      'rows': [
        row('Floor 1', 'wiki'),
        row('Floor 2', 'none', position: 2),
        row('Floor 3', 'dead', position: 3),
        row('Floor 1', 'wiki', section: 'previously', position: 4),
        row('Floor 1', 'wiki', section: 'temporarily', position: 5),
        row('Floor 2', 'wiki', section: 'previously', position: 6),
      ],
    }, seen: (r) => request = r).tower('etoh:42');
    expect(request!.url.toString(), 'http://pc:5000/api/towers/etoh%3A42');
    expect(tower.current.map((r) => r.match), [TowerMatch.wiki, TowerMatch.none, TowerMatch.dead]);
    expect(tower.current[1].hit, isNull);
    expect(tower.current[0].hit!.trackId, 'yt_abcabcabcab');
    expect(tower.archive.keys, ['previously', 'temporarily']);
    expect(tower.archive['previously']!.length, 2);
    expect(tower.gameName, 'EToH');
  });

  test('suggest sends the floor in the body; keep sends the chosen song', () async {
    http.Request? request;
    final suggested = await apiReturning(row('Floor 2', 'search', section: 'old/pre', position: 2), seen: (r) => request = r)
        .suggestTowerSong('etoh:42', 'old/pre', 2);
    expect(request!.method, 'POST');
    expect(request!.url.path, '/api/towers/etoh%3A42/rows/resolve');
    expect(jsonDecode(request!.body), {'section': 'old/pre', 'position': 2});
    expect(suggested.match, TowerMatch.search);

    await apiReturning(row('Floor 2', 'search', section: 'old/pre', position: 2), seen: (r) => request = r)
        .keepTowerSong('etoh:42', suggested);
    expect(request!.url.path, '/api/towers/etoh%3A42/rows/resolution');
    final body = jsonDecode(request!.body) as Map<String, dynamic>;
    expect(body['section'], 'old/pre');
    expect(body['position'], 2);
    expect(body['video_id'], suggested.hit!.sourceId);
  });

  test('history: running and ready', () async {
    final running = await apiReturning({'status': 'running', 'done': 50, 'total': null}).startTowerHistory('etoh:42');
    expect(running.status, 'running');
    expect(running.done, 50);
    final ready = await apiReturning({
      'status': 'ready',
      'timeline': [
        {
          'label': 'Floor 1',
          'spans': [
            {'from': 2000, 'to': null, 'text': 'B', 'artist': null, 'title': 'B', 'url': null, 'video_id': 'bbbbbbbbbbb'},
            {'from': 1000, 'to': 2000, 'text': 'A', 'artist': 'X', 'title': 'A', 'url': null, 'video_id': null},
          ]
        }
      ]
    }).towerHistory('etoh:42');
    expect(ready.floors.single.label, 'Floor 1');
    expect(ready.floors.single.spans.first.to, isNull);
    expect(ready.floors.single.spans.first.hit!.trackId, 'yt_bbbbbbbbbbb');
    expect(ready.floors.single.spans.last.hit, isNull);
  });

  test('search and places', () async {
    final found = await apiReturning({
      'towers': [summary()],
      'music': [
        {'tower': summary(), 'rows': [row('Floor 1', 'wiki')]}
      ],
    }).searchTowers('hecc');
    expect(found.towers.single.title, 'Tower of Hecc');
    expect(found.music.single.rows.single.label, 'Floor 1');
    final places = await apiReturning({
      'places': [
        {'game': 'etoh', 'tower_id': 'etoh:42', 'tower_title': 'Tower of Hecc', 'label': 'Floor 1', 'section': 'current'}
      ]
    }).towersForTrack('yt_x');
    expect(places.single.towerId, 'etoh:42');
  });

  test('refresh returns status', () async {
    expect(await apiReturning({'status': 'fresh'}).refreshTowers('etoh'), 'fresh');
  });
}
