import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:looplane/net/server_api.dart';
import 'package:looplane/ui/song_picker.dart';

SearchHit _hit(String id, String title) => SearchHit(
      source: 'yt',
      sourceId: id,
      url: 'https://youtu.be/$id',
      title: title,
      trackId: 'yt:$id',
      artist: 'Someone',
    );

void main() {
  testWidgets('searches with the floor text, then returns the tapped song', (tester) async {
    final asked = <String>[];
    SearchHit? picked;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => picked = await pickSong(
            context,
            query: 'Razorrekker - Another World',
            search: (q, type) async {
              asked.add('$type:$q');
              return [_hit('a1', 'Another World'), _hit('b2', 'Other')];
            },
          ),
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(asked, ['songs:Razorrekker - Another World']);
    expect(find.text('Other'), findsOneWidget);

    await tester.tap(find.text('YouTube'));
    await tester.pumpAndSettle();
    expect(asked.last, 'videos:Razorrekker - Another World');

    await tester.tap(find.text('Other'));
    await tester.pumpAndSettle();
    expect(picked?.sourceId, 'b2');
  });

  testWidgets('Cancel returns nothing', (tester) async {
    SearchHit? picked = _hit('x', 'x');
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => picked = await pickSong(context, query: 'q', search: (_, _) async => []),
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Nothing found.'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(picked, isNull);
  });
}
