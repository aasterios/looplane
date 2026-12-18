import 'package:flutter_test/flutter_test.dart';
import 'package:looplane/data/database.dart';
import 'package:looplane/data/library_view.dart';
import 'package:looplane/util/text.dart';

Track track(String id, String title, {String? artist, int? ms, int added = 0}) => Track(
      online: false,
      id: id,
      title: title,
      artist: artist,
      album: null,
      durationMs: ms,
      filePath: '$id.mp3',
      coverPath: null,
      sizeBytes: 1,
      fileModifiedMs: 0,
      addedAtMs: added,
      searchKey: foldForSearch('$title ${artist ?? ''}'),
      downloaded: true,
    );

void main() {
  group('text', () {
    test('foldForSearch drops Polish and other diacritics', () {
      expect(foldForSearch('Żółć Gęślą Jaźń'), 'zolc gesla jazn');
      expect(foldForSearch('Beyoncé'), 'beyonce');
    });

    test('matchesQuery needs every word, in any order', () {
      final key = foldForSearch('Déjà Vu Beyoncé');
      expect(matchesQuery(key, 'beyonce deja'), isTrue);
      expect(matchesQuery(key, 'BEYONCÉ'), isTrue);
      expect(matchesQuery(key, 'beyonce halo'), isFalse);
      expect(matchesQuery(key, '   '), isTrue);
    });

    test('formatDuration', () {
      expect(formatDuration(const Duration(seconds: 187)), '3:07');
      expect(formatDuration(const Duration(hours: 1, minutes: 2, seconds: 3)), '1:02:03');
      expect(formatDuration(null), '--:--');
    });
  });

  group('library view', () {
    final tracks = [
      track('a', 'Żółw', artist: 'Zespół', ms: 200000, added: 3),
      track('b', 'apteka', artist: 'Ania', ms: 100000, added: 1),
      track('c', 'Halo', artist: 'Beyoncé', ms: 220000, added: 2),
      track('d', 'Bez wykonawcy', ms: null, added: 4),
    ];

    List<String> ids(List<Track> list) => list.map((t) => t.id).toList();

    test('sort by title ignores case and diacritics', () {
      expect(ids(filterAndSort(tracks, '', LibrarySort.title)), ['b', 'd', 'c', 'a']);
    });

    test('sort by artist puts tracks without artist last', () {
      expect(ids(filterAndSort(tracks, '', LibrarySort.artist)), ['b', 'c', 'a', 'd']);
    });

    test('sort by recently added and by duration', () {
      expect(ids(filterAndSort(tracks, '', LibrarySort.recent)), ['d', 'a', 'c', 'b']);
      expect(ids(filterAndSort(tracks, '', LibrarySort.duration)), ['d', 'b', 'a', 'c']);
    });

    test('search filters by title and artist', () {
      expect(ids(filterAndSort(tracks, 'zolw', LibrarySort.title)), ['a']);
      expect(ids(filterAndSort(tracks, 'beyonce', LibrarySort.title)), ['c']);
      expect(filterAndSort(tracks, 'nic takiego', LibrarySort.title), isEmpty);
    });
  });
}
