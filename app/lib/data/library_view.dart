import '../util/text.dart';
import 'database.dart';
import '../l10n/l10n.dart';

enum LibrarySort {
  title,
  artist,
  recent,
  duration,
  mostPlayed;

  String get label => switch (this) {
    LibrarySort.title => l10n.sortTitle,
    LibrarySort.artist => l10n.sortArtist,
    LibrarySort.recent => l10n.sortRecent,
    LibrarySort.duration => l10n.sortDuration,
    LibrarySort.mostPlayed => l10n.mostPlayed,
  };
}

/// A text's sort key: folded as for search; missing text sorts last.
String _sortKey(String? text) => foldForSearch(text ?? '￿');

/// Tracks matching [query] (every word, diacritics ignored), sorted. [plays] (track id ->
/// times played) is only needed for [LibrarySort.mostPlayed].
List<Track> filterAndSort(List<Track> tracks, String query, LibrarySort sort,
    {Map<String, int> plays = const {}}) {
  final words = queryWords(query);
  final matching = words.isEmpty ? tracks : tracks.where((t) => matchesWords(t.searchKey, words));
  // each track's folded title (and artist) worked out once, not on every comparison
  final rows = [
    for (final t in matching)
      (track: t, title: _sortKey(t.title), artist: sort == LibrarySort.artist ? _sortKey(t.artist) : ''),
  ];
  int byTitle(_Row a, _Row b) => a.title.compareTo(b.title);
  int then(int c, _Row a, _Row b) => c != 0 ? c : byTitle(a, b);
  switch (sort) {
    case LibrarySort.title:
      rows.sort(byTitle);
    case LibrarySort.artist:
      rows.sort((a, b) => then(a.artist.compareTo(b.artist), a, b));
    case LibrarySort.recent:
      rows.sort((a, b) => then(b.track.addedAtMs.compareTo(a.track.addedAtMs), a, b));
    case LibrarySort.duration:
      rows.sort((a, b) => then((a.track.durationMs ?? 0).compareTo(b.track.durationMs ?? 0), a, b));
    case LibrarySort.mostPlayed:
      rows.sort((a, b) => then((plays[b.track.id] ?? 0).compareTo(plays[a.track.id] ?? 0), a, b));
  }
  return [for (final r in rows) r.track];
}

typedef _Row = ({Track track, String title, String artist});
