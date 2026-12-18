import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../logic/tower_actions.dart';
import '../net/downloads.dart';
import '../net/server_api.dart';
import '../net/towers_api.dart';
import '../services.dart';
import 'song_pick.dart';
import 'song_picker.dart';
import 'theme.dart';
import 'track_actions.dart';
import '../l10n/l10n.dart';

final _offline = l10n.towerMusicOffline;

/// What a tower page does with its songs: play the tower from a floor on, make its playlist, download
/// it, and find songs for floors without a working link. Shared by the tower page and the zoomed tower.
mixin TowerActions<T extends StatefulWidget> on State<T> {
  String get towerId;
  String get gameName;

  /// Shows the tower again after songs were kept.
  void reloadTower();

  /// Floors being searched right now, by [rowKey].
  final Set<String> finding = {};

  String rowKey(TowerRow row) => '${row.section}/${row.position}';

  /// Searches a song for each floor without a working link. Nothing is kept yet: the user looks
  /// at the suggestions first ([keep]). Returns the suggestions and the last problem, if any.
  Future<({List<TowerRow> found, String? problem})> suggest(List<TowerRow> rows) async {
    final api = Services.of(context).connection.api;
    if (api == null) return (found: const <TowerRow>[], problem: _offline);
    setState(() => finding.addAll(rows.map(rowKey)));
    final found = <TowerRow>[];
    String? problem;
    for (final row in rows) {
      try {
        final suggested = await api.suggestTowerSong(towerId, row.section, row.position);
        if (suggested.hit != null) found.add(suggested);
      } catch (e) {
        problem = friendlyError(e);
      }
    }
    if (mounted) setState(() => finding.removeAll(rows.map(rowKey)));
    return (found: found, problem: problem);
  }

  /// Keeps the songs the user accepted, then shows the page again with them.
  Future<List<TowerRow>> keep(List<TowerRow> suggested) async {
    final api = Services.of(context).connection.api;
    final messenger = ScaffoldMessenger.of(context);
    if (api == null) {
      messenger.showSnackBar(SnackBar(content: Text(_offline)));
      return const [];
    }
    final kept = <TowerRow>[];
    for (final row in suggested) {
      try {
        kept.add(await api.keepTowerSong(towerId, row));
      } catch (e) {
        messenger.showSnackBar(SnackBar(content: Text(friendlyError(e))));
      }
    }
    if (mounted) reloadTower();
    return kept;
  }

  /// "Find song" on one floor: search, show what was found, keep it only when the user agrees.
  Future<void> findOne(TowerRow row) async {
    final messenger = ScaffoldMessenger.of(context);
    final (:found, :problem) = await suggest([row]);
    if (!mounted) return;
    if (found.isEmpty) {
      messenger.showSnackBar(SnackBar(content: Text(problem ?? l10n.couldNotFindSong)));
      return;
    }
    final answer = await review(found, 1, keepLabel: l10n.keep, canSearch: true);
    if (!mounted) return;
    if (answer == true) {
      await keep(found);
    } else if (answer == _searchMyself) {
      await changeSong(row);
    }
  }

  /// "Change song": the user searches YouTube Music or YouTube and picks the floor's song by hand.
  Future<void> changeSong(TowerRow row) async {
    final api = Services.of(context).connection.api;
    final messenger = ScaffoldMessenger.of(context);
    if (api == null) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.changingNeedsServer)));
      return;
    }
    final query = row.text.trim().isNotEmpty
        ? row.text
        : [row.hit?.artist, row.hit?.title].whereType<String>().join(' - ');
    final hit = await pickSong(context, query: query, search: (q, type) => api.search(q, type));
    if (hit == null || !mounted) return;
    try {
      await api.keepTowerHit(towerId, row.section, row.position, hit);
      messenger.showSnackBar(SnackBar(content: Text('${row.label}: ${hit.title}')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
    if (mounted) reloadTower();
  }

  static const _searchMyself = 'search';

  /// Lists the suggestions; true when the user accepts them, [_searchMyself] when they want to search.
  Future<Object?> review(List<TowerRow> found, int asked, {required String keepLabel, bool canSearch = false}) =>
      showDialog<Object>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(asked == 1 ? l10n.foundASong : l10n.foundOf(found.length, asked)),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final row in found)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.xs),
                child: Text(
                  '${row.label}: ${row.text} → '
                  '${[row.hit?.artist, row.hit?.title].whereType<String>().join(' - ')}',
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cancel)),
        if (canSearch)
          TextButton(onPressed: () => Navigator.pop(context, _searchMyself), child: Text(l10n.searchMyselfButton)),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(keepLabel)),
      ],
    ),
  );

  // -- whole-tower actions ----------------------------------------------------

  /// Bumped by every play started here, so a slow load of the rest of a tower is dropped when
  /// something else was started meanwhile.
  int playToken = 0;

  /// A hit as a queue item: from the library, or streamed without joining it. Null when it fails.
  Future<(Track, String?)?> queueItem(SearchHit hit) async {
    final services = Services.of(context);
    final local = await services.db.trackById(hit.trackId);
    if (local != null) return (local, null);
    try {
      return (await services.downloads.previewTrack(hit), hit.url);
    } catch (e) {
      debugPrint('preview of ${hit.trackId} failed: $e');
      return null;
    }
  }

  /// Plays the tower in page order from [from] on (null: from the start), so when a song ends the
  /// next floor follows. The first song starts at once; the rest joins the queue as it loads.
  Future<void> playFrom(TowerDetail tower, List<TowerRow> rows, {SearchHit? from}) async {
    final services = Services.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final (:hits, :skipped) = towerActionHits(rows);
    if (hits.isEmpty) return reportSkipped(tower, rows, skipped, (more) => playFrom(tower, more));
    if (!services.connection.isOnline) {
      messenger.showSnackBar(SnackBar(content: Text(_offline)));
      return;
    }
    final start = from == null ? 0 : hits.indexWhere((h) => h.trackId == from.trackId);
    final order = hits.sublist(start < 0 ? 0 : start);
    final token = ++playToken;
    messenger.showSnackBar(SnackBar(content: Text(l10n.loadingPreview(order.first.title))));
    final first = await queueItem(order.first);
    if (first == null || token != playToken) return;
    await services.player.playOnlineMany([first]);
    if (from == null && skipped > 0 && mounted) reportSkipped(tower, rows, skipped, null);
    if (order.length == 1) return;
    final rest = await Future.wait(order.skip(1).map(queueItem));
    // Something else was started meanwhile: leave its queue alone.
    if (token != playToken || !services.player.isQueued(first.$1.id)) return;
    await services.player.addOnlineMany([for (final item in rest) ?item]);
  }

  Future<PlaylistTarget?> existingPlaylist(String name) async {
    final playlists = await Services.of(context).db.livePlaylists();
    final match = playlists.where((p) => p.name == name).firstOrNull;
    return match == null ? null : (id: match.id, name: match.name);
  }

  Future<void> makePlaylist(TowerDetail tower, List<TowerRow> rows, {String? suffix}) async {
    final services = Services.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final (:hits, :skipped) = towerActionHits(rows);
    if (hits.isEmpty) {
      return reportSkipped(tower, rows, skipped, (more) => makePlaylist(tower, more, suffix: suffix));
    }
    final name = towerPlaylistName(gameName, tower.tower.title) + (suffix == null ? '' : ' ($suffix)');
    try {
      final target = await existingPlaylist(name) ?? (id: await services.sync.createPlaylist(name), name: name);
      await services.downloads.addHitsOnline(hits, playlist: target);
      messenger.showSnackBar(SnackBar(content: Text(l10n.playlistWithSongs(name, l10n.playlistSongsCount(hits.length)))));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
    if (skipped > 0 && mounted) {
      reportSkipped(tower, rows, skipped, (more) => makePlaylist(tower, more, suffix: suffix));
    }
  }

  /// Adds the picked songs to a playlist the user chooses (or a new one), online, then lets them go.
  Future<void> addPickedToPlaylist(SongPick pick) async {
    final hits = pick.hits;
    if (hits.isEmpty) return;
    final services = Services.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final target = await choosePlaylist(context, l10n.addSongsToPlaylistTitle(hits.length));
    if (target == null) return;
    pick.clear();
    messenger.showSnackBar(SnackBar(content: Text(l10n.addingSongsTo(hits.length, target.name))));
    try {
      await services.downloads.addHitsOnline(hits, playlist: target);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyError(e))));
    }
  }

  Future<void> downloadAll(TowerDetail tower, List<TowerRow> rows) async {
    final services = Services.of(context);
    final (:hits, :skipped) = towerActionHits(rows);
    if (hits.isEmpty) return reportSkipped(tower, rows, skipped, (more) => downloadAll(tower, more));
    final mb = estimateMb(hits);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.downloadHitsTitle(hits.length, mb == null ? '' : l10n.aboutMb(mb.round()))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cancel)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(l10n.download)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final target = await existingPlaylist(towerPlaylistName(gameName, tower.tower.title));
    for (final hit in hits) {
      unawaited(services.downloads.addHit(hit, playlist: target));
    }
    if (skipped > 0 && mounted) reportSkipped(tower, rows, skipped, (more) => downloadAll(tower, more));
  }

  /// Tells how many floors had no song; "Find them" searches for them and, after a look, repeats the action.
  void reportSkipped(
    TowerDetail tower,
    List<TowerRow> rows,
    int skipped,
    Future<void> Function(List<TowerRow> found)? repeat,
  ) {
    if (skipped == 0) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(skippedMessage(skipped)),
        action: SnackBarAction(
          label: l10n.findThem,
          onPressed: () async {
            if (!mounted) return; // the page was closed while the message was showing
            final messenger = ScaffoldMessenger.of(context);
            final missing = rows.where(needsSong).toList();
            final (:found, :problem) = await suggest(missing);
            if (!mounted) return;
            if (found.isEmpty) {
              messenger.showSnackBar(SnackBar(content: Text(problem ?? l10n.couldNotFindSongs)));
              return;
            }
            final ok = await review(found, missing.length, keepLabel: repeat == null ? l10n.keep : l10n.add);
            if (ok != true || !mounted) return;
            final kept = await keep(found);
            if (kept.isNotEmpty && repeat != null) await repeat(kept);
          },
        ),
      ),
    );
  }
}
