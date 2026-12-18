import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:looplane/net/server_api.dart';
import 'package:looplane/net/towers_api.dart';
import 'package:looplane/ui/song_pick.dart';
import 'package:looplane/ui/tower_zoom.dart';

import 'tower_section_widths_test.dart' show screen, sized, song, tower;

/// Hold a song in a tower to start picking, tap the others (floors, earlier music, the winroom),
/// then add them all to a playlist.

TowerRow earlier(String label, String title, String section) => TowerRow(
      label: label,
      section: section,
      position: 0,
      text: title,
      match: TowerMatch.wiki,
      hit: SearchHit(
          source: 'yt', sourceId: title, url: 'https://youtu.be/$title', title: title, trackId: 'yt_$title',
          artist: 'Band', durationS: 125),
    );

void main() {
  test('a song is picked once, in the order picked, and lets go on a second tap', () {
    final pick = SongPick();
    final a = song('Floor 1', 'A').hit!, b = song('Floor 2', 'B').hit!;
    expect(pick.active, isFalse);
    pick
      ..toggle(b)
      ..toggle(a);
    expect(pick.hits.map((h) => h.title), ['B', 'A']);
    pick.toggle(song('Floor 5', 'B').hit!); // the same song on another floor
    expect(pick.hits.map((h) => h.title), ['A']);
    pick.clear();
    expect(pick.active, isFalse);
  });

  test('a dead link cannot be picked', () {
    final dead = TowerRow(label: 'Floor 1', section: 'current', position: 0, text: 'x', match: TowerMatch.dead,
        hit: song('Floor 1', 'X').hit);
    expect(pickableHit(dead), isNull);
    expect(pickableHit(song('Floor 1', 'Y')), isNotNull);
  });

  testWidgets('hold a floor song, tap others and the winroom, then add them to a playlist', (tester) async {
    final added = <List<String>>[];
    // narrow enough that floor 2's earlier song waits under "+1"
    final size = screen(600);
    await sized(
      tester,
      size,
      Scaffold(
        body: TowerZoomBody(
          detail: TowerDetail(
            tower: tower('etoh', 'ToX', floors: 10),
            gameName: 'EToH',
            groups: const ['Ring 1'],
            rows: [
              for (var f = 1; f <= 10; f++) song('Floor $f', 'Song $f'),
              earlier('Floor 2', 'Old two', 'previously'),
              song('Winroom', 'Win'),
            ],
          ),
          size: size,
          songButtons: (_) => const SizedBox(width: 40, height: 40),
          onPlay: (_) {},
          onPlayAll: () {},
          onPlaylist: () {},
          onDownloadAll: () {},
          onAddPicked: (pick) async {
            added.add([for (final h in pick.hits) h.title]);
            pick.clear();
          },
        ),
      ),
    );
    expect(find.byKey(const ValueKey('song-pick-bar')), findsNothing);

    await tester.longPress(find.text('Song 3'));
    await tester.pump();
    expect(find.text('1 song picked'), findsOneWidget);
    // while picking, a tap picks instead of playing
    await tester.tap(find.text('Song 7'));
    await tester.pump();
    expect(find.text('2 songs picked'), findsOneWidget);
    await tester.tap(find.text('Song 7'));
    await tester.pump();
    expect(find.text('1 song picked'), findsOneWidget);

    // the floor's earlier song, from its "+1"
    await tester.tap(find.text('+1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Old two'));
    await tester.pump();
    await tester.tapAt(const Offset(5, 880)); // close the popover
    await tester.pumpAndSettle();

    // the winroom, from "Other music"
    await tester.tap(find.byTooltip('Other music (1)'), warnIfMissed: false);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Win'));
    await tester.pump();
    expect(find.text('3 songs picked'), findsOneWidget);

    await tester.tapAt(const Offset(5, 880));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add to playlist'));
    await tester.pumpAndSettle();
    expect(added, [
      ['Song 3', 'Old two', 'Win'],
    ]);
    expect(find.byKey(const ValueKey('song-pick-bar')), findsNothing);
  });

  testWidgets('back (Escape) first leaves picking songs, and only then the tower', (tester) async {
    final controller = TowerZoomController();
    final size = screen(600);
    await sized(
      tester,
      size,
      Scaffold(
        body: TowerZoomBody(
          controller: controller,
          detail: TowerDetail(
            tower: tower('etoh', 'ToX', floors: 3),
            gameName: 'EToH',
            groups: const ['Ring 1'],
            rows: [for (var f = 1; f <= 3; f++) song('Floor $f', 'Song $f')],
          ),
          size: size,
          songButtons: (_) => const SizedBox(width: 40, height: 40),
          onPlay: (_) {},
          onPlayAll: () {},
          onPlaylist: () {},
          onDownloadAll: () {},
          onAddPicked: (_) async {},
        ),
      ),
    );
    await tester.longPress(find.text('Song 2'));
    await tester.pump();
    expect(find.text('1 song picked'), findsOneWidget);
    expect(controller.closePopover(), isTrue);
    await tester.pump();
    expect(find.byKey(const ValueKey('song-pick-bar')), findsNothing);
    expect(controller.closePopover(), isFalse); // the next back leaves the tower
  });
}
