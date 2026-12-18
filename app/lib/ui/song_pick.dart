import 'package:material_ui/material_ui.dart';

import '../net/server_api.dart';
import '../net/towers_api.dart';
import 'realm_chrome.dart';
import '../l10n/l10n.dart';

/// The songs picked on a tower page, to add to a playlist together: hold one song to start, then
/// tap the others. Floors, earlier music (alternatives, old music) and the winroom all count.
class SongPick extends ChangeNotifier {
  final _hits = <String, SearchHit>{};

  /// Picking has started: a tap on a song picks it (or lets it go) instead of playing it.
  bool get active => _hits.isNotEmpty;

  int get count => _hits.length;

  /// The picked songs, in the order they were picked; one song picked on two floors counts once.
  List<SearchHit> get hits => List.unmodifiable(_hits.values);

  bool has(SearchHit hit) => _hits.containsKey(hit.trackId);

  void toggle(SearchHit hit) {
    if (_hits.remove(hit.trackId) == null) _hits[hit.trackId] = hit;
    notifyListeners();
  }

  void clear() {
    if (_hits.isEmpty) return;
    _hits.clear();
    notifyListeners();
  }
}

/// A song that can be picked: it has a working link.
SearchHit? pickableHit(TowerRow row) => row.match == TowerMatch.dead ? null : row.hit;

/// Gives the songs of a page their [SongPick].
class SongPickScope extends InheritedNotifier<SongPick> {
  const SongPickScope({super.key, required SongPick pick, required super.child}) : super(notifier: pick);

  static SongPick? of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<SongPickScope>()?.notifier;
}

/// "3 picked · Add to playlist · ✕": stands in for a tower's buttons while songs are picked.
class SongPickBar extends StatelessWidget {
  const SongPickBar({super.key, required this.pick, required this.onAdd});

  final SongPick pick;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final n = pick.count;
    return Row(
      key: const ValueKey('song-pick-bar'),
      spacing: 8,
      children: [
        Tooltip(
          message: l10n.towerClear,
          child: SizedBox.square(
            dimension: minTarget,
            child: Material(
              color: const Color(0x1CFFFFFF),
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: pick.clear,
                child: const Icon(Icons.close_rounded, color: Colors.white),
              ),
            ),
          ),
        ),
        Flexible(
          child: Text(
            l10n.songsPicked(n),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15),
          ),
        ),
        ActionPill(icon: Icons.playlist_add, label: l10n.towerAddToPlaylist, onPressed: onAdd, primary: true),
      ],
    );
  }
}
