import 'package:flutter_test/flutter_test.dart';
import 'package:looplane/data/database.dart';
import 'package:looplane/data/library_view.dart';

Track track(String id, String title) => Track(
      online: false,
      id: id,
      title: title,
      filePath: '/music/$id.m4a',
      sizeBytes: 1,
      fileModifiedMs: 0,
      addedAtMs: 0,
      searchKey: title.toLowerCase(),
      downloaded: true,
    );

void main() {
  test('most played first; never played ones last, by title', () {
    final tracks = [track('a', 'Ćma'), track('b', 'Bez'), track('c', 'Alfa'), track('d', 'Dym')];
    final sorted = filterAndSort(tracks, '', LibrarySort.mostPlayed, plays: {'b': 2, 'd': 7});
    expect([for (final t in sorted) t.id], ['d', 'b', 'c', 'a']);
  });
}
