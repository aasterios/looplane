import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../net/downloads.dart';
import '../services.dart';
import '../sync/sync_engine.dart';
import '../util/text.dart';
import 'list_parts.dart';
import 'radio_screen.dart';
import 'tower_places_sheet.dart';
import 'stats_screen.dart';
import 'player_bar.dart' show kWideLayout;
import 'theme.dart';
import '../l10n/l10n.dart';
import 'top_bar.dart';

/// "3 songs", "1 song" (in Polish: "3 utwory", "1 utwór", "12 utworów").
String tracksCount(int n) => l10n.trackCount(n);

void _snack(ScaffoldMessengerState messenger, String text) =>
    messenger.showSnackBar(SnackBar(content: Text(text), duration: const Duration(seconds: 3)));

/// Tracks that can play right now: all of them online (missing ones stream from the
/// server), only those on this device offline.
List<Track> playable(BuildContext context, List<Track> tracks) {
  final online = Services.of(context).connection.isOnline;
  return online ? tracks : tracks.where((t) => t.downloaded).toList();
}

void showNotHere(BuildContext context) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(l10n.songNotHere)),
  );
}

/// Play [tracks] from [start] (an index into [tracks]), skipping what can't play offline.
void playList(BuildContext context, List<Track> tracks, {int start = 0, bool? shuffle, String? playlistId}) {
  final services = Services.of(context);
  final list = playable(context, tracks);
  if (list.isEmpty) {
    showNotHere(context);
    return;
  }
  var at = start < tracks.length ? list.indexOf(tracks[start]) : 0;
  if (at < 0) {
    showNotHere(context);
    return;
  }
  services.player.playTracks(list, start: at, shuffle: shuffle ?? services.player.shuffled, playlistId: playlistId);
}

// -- dialogs ----------------------------------------------------------------------------

Future<String?> askPlaylistName(BuildContext context, {String? title, String initial = ''}) {
  final controller = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (context) {
      void done() {
        final name = controller.text.trim();
        if (name.isNotEmpty) Navigator.pop(context, name);
      }

      return AlertDialog(
        title: Text(title ?? l10n.newPlaylist),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 100,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(hintText: l10n.playlistNameHint),
          onSubmitted: (_) => done(),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.cancel)),
          FilledButton(onPressed: done, child: Text(l10n.save)),
        ],
      );
    },
  );
}

/// Pick a playlist from a bottom sheet: its id, '' for "Nowa playlista…", or null.
Future<String?> _pickPlaylistId(BuildContext context, String heading) {
  final services = Services.of(context);
  return showModalBottomSheet<String>(
    useRootNavigator: true,
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      maxChildSize: 0.9,
      builder: (context, scroll) => StreamBuilder<List<(PlaylistRow, int)>>(
        stream: services.db.watchPlaylistsWithCounts(),
        builder: (context, snap) {
          final rows = snap.data ?? const [];
          final others = rows.where((r) => r.$1.id != kFavoritesId).toList();
          final favCount = rows.where((r) => r.$1.id == kFavoritesId).firstOrNull?.$2 ?? 0;
          return ListView(
            controller: scroll,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.lg, 0, AppSpace.lg, AppSpace.xs),
                child: Text(heading, style: Theme.of(context).textTheme.titleMedium),
              ),
              ListTile(
                leading: const CircleAvatar(child: Icon(Icons.add)),
                title: Text(l10n.newPlaylistDots),
                onTap: () => Navigator.pop(context, ''),
              ),
              ListTile(
                leading: CircleAvatar(child: Icon(Icons.favorite, color: AppColors.accent)),
                title: Text(l10n.favorites),
                subtitle: Text(tracksCount(favCount)),
                onTap: () => Navigator.pop(context, kFavoritesId),
              ),
              for (final (p, count) in others)
                ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.queue_music)),
                  title: Text(p.name),
                  subtitle: Text(tracksCount(count)),
                  onTap: () => Navigator.pop(context, p.id),
                ),
            ],
          );
        },
      ),
    ),
  );
}

/// Pick a playlist, or name a new (empty) one: its id and name, or null when cancelled.
Future<({String id, String name})?> choosePlaylist(BuildContext context, String heading) async {
  final services = Services.of(context);
  final target = await _pickPlaylistId(context, heading);
  if (target == null || !context.mounted) return null;
  if (target.isEmpty) {
    final name = await askPlaylistName(context);
    if (name == null) return null;
    return (id: await services.sync.createPlaylist(name), name: name.trim());
  }
  final name = target == kFavoritesId ? l10n.favorites : (await services.db.playlistById(target))?.playlist.name ?? '';
  return (id: target, name: name);
}

/// Pick a playlist (or make a new one) and add [trackIds] to it.
Future<void> addToPlaylistSheet(BuildContext context, List<String> trackIds) async {
  if (trackIds.isEmpty) return;
  final services = Services.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final target = await _pickPlaylistId(context, l10n.addCountToPlaylist(tracksCount(trackIds.length)));
  if (target == null || !context.mounted) return;
  if (target.isEmpty) {
    final name = await askPlaylistName(context);
    if (name == null) return;
    await services.sync.createPlaylist(name, trackIds);
    _snack(messenger, l10n.createdPlaylist(name, tracksCount(trackIds.toSet().length)));
    return;
  }
  final outcome = await services.sync.addToPlaylist(target, trackIds);
  final name = target == kFavoritesId ? l10n.favorites : (await services.db.playlistById(target))?.playlist.name ?? '';
  final skipped = outcome.skipped > 0 ? l10n.skippedAlready(outcome.skipped) : '';
  _snack(
    messenger,
    outcome.added > 0
        ? l10n.addedCountTo(tracksCount(outcome.added), name, skipped)
        : trackIds.toSet().length == 1
        ? l10n.songAlreadyOn(name)
        : l10n.allAlreadyOn(name),
  );
}

/// Ask, then delete tracks from the library everywhere (server and every device).
Future<bool> confirmDeleteTracks(BuildContext context, List<Track> tracks) async {
  if (tracks.isEmpty) return false;
  final services = Services.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final what = tracks.length == 1 ? '„${tracks.first.title}”' : tracksCount(tracks.length);
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      icon: const Icon(Icons.delete_outline),
      title: Text(l10n.deleteFromLibraryTitle),
      content: Text(
        l10n.deleteFromLibraryText(what),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cancel)),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
          onPressed: () => Navigator.pop(context, true),
          child: Text(tracks.length == 1 ? l10n.delete : l10n.deleteCount(tracks.length)),
        ),
      ],
    ),
  );
  if (ok != true) return false;
  await services.sync.deleteTracks(tracks.map((t) => t.id));
  final note = services.connection.isOnline ? '' : l10n.serverWillLearn;
  _snack(messenger, l10n.deletedWhat(what, note));
  return true;
}

Future<void> confirmDeleteTrack(BuildContext context, Track track) => confirmDeleteTracks(context, [track]);

void queueTracks(BuildContext context, List<Track> tracks, {required bool next}) {
  final services = Services.of(context);
  final list = playable(context, tracks);
  if (list.isEmpty) {
    showNotHere(context);
    return;
  }
  services.player.addTracksToQueue(list, next: next);
  final what = list.length == 1 ? list.first.title : tracksCount(list.length);
  _snack(ScaffoldMessenger.of(context), next ? l10n.willPlayNext(what) : l10n.addedToQueue(what));
}

Future<void> setFavorites(BuildContext context, List<Track> tracks, bool favorite) async {
  final messenger = ScaffoldMessenger.of(context);
  await Services.of(context).sync.setFavorite(tracks.map((t) => t.id), favorite);
  final what = tracks.length == 1 ? '„${tracks.first.title}”' : tracksCount(tracks.length);
  _snack(messenger, favorite ? l10n.addedToFavorites(what) : l10n.removedFromFavorites(what));
}

// -- one track: heart and the ⋮ menu ------------------------------------------------------

/// One-tap "Ulubione" toggle shown next to the ⋮ menu. [favorite] comes from the
/// screen (one stream for the whole list, not one per row).
class TrackFavoriteButton extends StatelessWidget {
  const TrackFavoriteButton({super.key, required this.track, required this.favorite});

  final Track track;
  final bool favorite;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: favorite ? l10n.removeFromFavorites : l10n.addToFavorites,
      isSelected: favorite,
      // Like the heart in the player: the icon itself is the feedback, no snack bar.
      onPressed: () => Services.of(context).sync.setFavorite([track.id], !favorite),
      icon: AnimatedSwitcher(
        duration: AppMotion.of(context, AppMotion.fast),
        transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: child),
        child: favorite
            ? Icon(Icons.favorite, key: ValueKey('on'), color: AppColors.accent)
            : const Icon(Icons.favorite_border, key: ValueKey('off')),
      ),
    );
  }
}

/// Heart and ⋮ side by side, for rows in the library. On a phone only the ⋮: a heart on every
/// row left the title a dozen letters, so a favourite shows a small heart in the row instead
/// ([TrackTile.favoriteMark]) and the ⋮ adds or removes it.
class TrackRowActions extends StatelessWidget {
  const TrackRowActions({super.key, required this.track, required this.favorite});

  final Track track;
  final bool favorite;

  /// Rows this narrow leave the heart out.
  static bool narrow(BuildContext context) => MediaQuery.sizeOf(context).width < kWideLayout;

  @override
  Widget build(BuildContext context) => narrow(context)
      ? TrackMenuButton(track: track)
      : Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TrackFavoriteButton(track: track, favorite: favorite),
            TrackMenuButton(track: track),
          ],
        );
}

/// The ⋮ menu of a track. Inside a playlist, [onRemoveFromPlaylist] adds "Usuń z playlisty".
class TrackMenuButton extends StatelessWidget {
  const TrackMenuButton({super.key, required this.track, this.onRemoveFromPlaylist});

  final Track track;
  final VoidCallback? onRemoveFromPlaylist;

  @override
  Widget build(BuildContext context) {
    final services = Services.of(context);
    return StreamBuilder<Set<String>>(
      stream: services.db.watchFavoriteIds(),
      builder: (context, snap) {
        final favorite = snap.data?.contains(track.id) ?? false;
        final error = Theme.of(context).colorScheme.error;
        return PopupMenuButton<String>(
          tooltip: l10n.more,
          icon: const Icon(Icons.more_vert),
          onSelected: (action) {
            switch (action) {
              case 'next':
                queueTracks(context, [track], next: true);
              case 'queue':
                queueTracks(context, [track], next: false);
              case 'playlist':
                addToPlaylistSheet(context, [track.id]);
              case 'fav':
                setFavorites(context, [track], !favorite);
              case 'radio':
                Navigator.of(context).push(RadioScreen.route(track));
              case 'stats':
                showTrackStats(context, track);
              case 'towers':
                showTowerPlaces(context, trackId: track.id, title: track.title);
              case 'download':
                services.downloads.downloadOnline(track);
                _snack(ScaffoldMessenger.of(context), l10n.downloadingTitle(track.title));
              case 'remove':
                onRemoveFromPlaylist?.call();
              case 'delete':
                confirmDeleteTrack(context, track);
            }
          },
          itemBuilder: (context) => [
            PopupMenuItem(
              value: 'next',
              child: ListTile(leading: Icon(Icons.playlist_play), title: Text(l10n.playNext)),
            ),
            PopupMenuItem(
              value: 'queue',
              child: ListTile(leading: Icon(Icons.queue_music), title: Text(l10n.addToQueue)),
            ),
            PopupMenuItem(
              value: 'playlist',
              child: ListTile(leading: Icon(Icons.playlist_add), title: Text(l10n.addToPlaylistDots)),
            ),
            PopupMenuItem(
              value: 'fav',
              child: ListTile(
                leading: Icon(
                  favorite ? Icons.favorite : Icons.favorite_border,
                  color: favorite ? AppColors.accent : null,
                ),
                title: Text(favorite ? l10n.removeFromFavorites : l10n.addToFavorites),
              ),
            ),
            PopupMenuItem(
              value: 'radio',
              enabled: services.connection.isOnline,
              child: ListTile(leading: Icon(Icons.radio), title: Text(l10n.similarRadio)),
            ),
            PopupMenuItem(
              value: 'towers',
              enabled: services.connection.isOnline,
              child: ListTile(leading: Icon(Icons.domain), title: Text(l10n.inTowers)),
            ),
            PopupMenuItem(
              value: 'stats',
              child: ListTile(leading: Icon(Icons.insights_outlined), title: Text(l10n.songStats)),
            ),
            if (track.online)
              PopupMenuItem(
                value: 'download',
                enabled: services.connection.isOnline,
                child: ListTile(
                  leading: Icon(Icons.download),
                  title: Text(l10n.download),
                  subtitle: Text(l10n.onlineOnlyNow),
                ),
              ),
            const PopupMenuDivider(),
            if (onRemoveFromPlaylist != null)
              PopupMenuItem(
                value: 'remove',
                child: ListTile(leading: Icon(Icons.playlist_remove), title: Text(l10n.removeFromThisPlaylist)),
              ),
            PopupMenuItem(
              value: 'delete',
              child: ListTile(
                leading: Icon(Icons.delete_outline, color: error),
                title: Text(l10n.deleteFromLibrary, style: TextStyle(color: error)),
              ),
            ),
          ],
        );
      },
    );
  }
}

// -- a track row ----------------------------------------------------------------------------

/// Green ⬇ next to the heart of a track listened to online: downloads it (with
/// progress in its place).
class OnlineMark extends StatelessWidget {
  const OnlineMark({super.key, required this.track});

  final Track track;

  @override
  Widget build(BuildContext context) {
    final services = Services.of(context);
    final downloads = services.downloads;
    return ListenableBuilder(
      listenable: downloads,
      builder: (context, _) {
        final task = downloads.taskFor(track.id);
        if (task != null && task.isActive) {
          return Tooltip(
            message: task.label,
            child: SizedBox.square(
              dimension: 48,
              child: Center(
                child: SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    value: task.phase == DownloadPhase.starting || task.phase == DownloadPhase.queued
                        ? null
                        : overallProgress(task),
                  ),
                ),
              ),
            ),
          );
        }
        return IconButton(
          tooltip: l10n.download,
          icon: Icon(Icons.download, color: AppColors.accent),
          onPressed: services.connection.isOnline ? () => downloads.downloadOnline(track) : null,
        );
      },
    );
  }
}

class TrackTile extends StatelessWidget {
  const TrackTile({
    super.key,
    required this.track,
    required this.isPlaying,
    required this.onTap,
    this.onLongPress,
    this.selected,
    this.trailing,
    this.leadingExtra,
    this.subtitleExtra,
    this.favoriteMark = false,
  });

  final Track track;
  final bool isPlaying;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  /// Non-null while selecting: shows a check box instead of the menu.
  final bool? selected;
  final Widget? trailing;
  final Widget? leadingExtra;
  final String? subtitleExtra;

  /// A small heart before the subtitle: a favourite, where the row has no heart button.
  final bool favoriteMark;

  @override
  Widget build(BuildContext context) {
    final duration = track.durationMs == null ? null : Duration(milliseconds: track.durationMs!);
    final subtitle = [if (track.artist != null) track.artist!, formatDuration(duration), ?subtitleExtra].join(' · ');
    final muted = Theme.of(context).textTheme.bodySmall?.color;
    final selecting = selected != null;
    return ListTile(
      onTap: onTap,
      onLongPress: onLongPress,
      selected: selected ?? false,
      leading: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ?leadingExtra,
          AnimatedSwitcher(
            duration: AppMotion.of(context, AppMotion.fast),
            child: selecting
                ? SizedBox(
                    key: const ValueKey('check'),
                    width: AppSize.coverSm,
                    height: AppSize.coverSm,
                    child: Checkbox(value: selected, onChanged: (_) => onTap()),
                  )
                : TrackCover(
                    key: const ValueKey('cover'),
                    path: track.coverPath,
                    playing: isPlaying,
                    title: track.title,
                    seed: track.artist,
                  ),
          ),
        ],
      ),
      title: Text(
        track.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: isPlaying ? TextStyle(color: AppColors.accent, fontWeight: FontWeight.w600) : null,
      ),
      subtitle: Row(
        children: [
          if (favoriteMark)
            Padding(
              padding: const EdgeInsets.only(right: AppSpace.xxs),
              child: Icon(Icons.favorite, size: 14, color: AppColors.accent, semanticLabel: l10n.favorites),
            ),
          if (track.online)
            Padding(
              padding: EdgeInsets.only(right: AppSpace.xxs),
              child: Tooltip(
                message: l10n.onlineSong,
                child: Icon(Icons.cloud, size: 14, color: AppColors.online),
              ),
            )
          else if (!track.downloaded)
            Padding(
              padding: const EdgeInsets.only(right: AppSpace.xxs),
              child: Tooltip(
                message: l10n.notOnDevice,
                child: Icon(Icons.cloud_outlined, size: 14, color: muted),
              ),
            ),
          Expanded(child: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis)),
        ],
      ),
      trailing: selecting
          ? null
          : track.online
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                OnlineMark(track: track),
                trailing ?? TrackMenuButton(track: track),
              ],
            )
          : (trailing ?? TrackMenuButton(track: track)),
    );
  }
}

// -- many tracks: selection mode ------------------------------------------------------------

/// Which rows are selected (by index in the list on screen). Empty = not selecting.
class Selection extends ChangeNotifier {
  final Set<int> _rows = {};
  bool _active = false;

  bool get active => _active;
  Set<int> get rows => Set.unmodifiable(_rows);
  int get count => _rows.length;
  bool contains(int i) => _rows.contains(i);

  /// Selecting with nothing picked yet (the "Zaznacz kilka" button).
  void begin() {
    _active = true;
    notifyListeners();
  }

  void start(int i) {
    _active = true;
    _rows.add(i);
    notifyListeners();
  }

  void toggle(int i) {
    if (!_rows.remove(i)) _rows.add(i);
    if (_rows.isEmpty) _active = false;
    notifyListeners();
  }

  void selectAll(int length) {
    _active = true;
    _rows
      ..clear()
      ..addAll(List.generate(length, (i) => i));
    notifyListeners();
  }

  void clear() {
    _rows.clear();
    _active = false;
    notifyListeners();
  }

  // Selecting by holding a row and sliding (see DragSelect).
  Set<int>? _dragBase;
  int? _dragAnchor;
  bool _dragAdds = true;

  /// A row was held: sliding from it selects rows, or unselects them when it was selected.
  void dragStart(int i) {
    _active = true;
    _dragBase = {..._rows};
    _dragAnchor = i;
    _dragAdds = !_rows.contains(i);
    dragTo(i);
  }

  /// The finger is over row [i]: the rows from the held one to it follow the drag.
  void dragTo(int i) {
    final base = _dragBase;
    final anchor = _dragAnchor;
    if (base == null || anchor == null) return;
    final range = [for (var r = anchor < i ? anchor : i; r <= (anchor < i ? i : anchor); r++) r];
    _rows
      ..clear()
      ..addAll(base);
    _dragAdds ? _rows.addAll(range) : _rows.removeAll(range);
    notifyListeners();
  }

  void dragEnd() {
    _dragBase = null;
    _dragAnchor = null;
    if (_rows.isEmpty) _active = false;
    notifyListeners();
  }
}

/// The app bar shown while selecting: count, "select all" and the bulk actions.
///
/// [extraActions] go first (e.g. "Usuń z playlisty"); the rest work on any tracks.
PreferredSizeWidget selectionAppBar(
  BuildContext context, {
  required Selection selection,
  required List<Track> Function() selectedTracks,
  required int total,
  List<Widget> extraActions = const [],
  bool showDelete = true,
}) {
  final error = Theme.of(context).colorScheme.error;
  return AppTopBar(
    backgroundColor: AppColors.indigoContainer,
    foregroundColor: AppColors.onIndigoContainer,
    iconTheme: const IconThemeData(color: AppColors.onIndigoContainer),
    actionsIconTheme: const IconThemeData(color: AppColors.onIndigoContainer),
    leading: IconButton(tooltip: l10n.stopSelecting, icon: const Icon(Icons.close), onPressed: selection.clear),
    title: Text(
      l10n.selectedColon(selection.count),
      style: Theme.of(context).textTheme.titleLarge?.copyWith(color: AppColors.onIndigoContainer),
    ),
    actions: [
      IconButton(
        tooltip: selection.count == total ? l10n.deselectAll : l10n.selectAll,
        icon: Icon(selection.count == total ? Icons.deselect : Icons.select_all),
        onPressed: () => selection.count == total ? selection.clear() : selection.selectAll(total),
      ),
      ...extraActions,
      IconButton(
        tooltip: l10n.addToPlaylistAction,
        icon: const Icon(Icons.playlist_add),
        onPressed: () async {
          await addToPlaylistSheet(context, selectedTracks().map((t) => t.id).toList());
          selection.clear();
        },
      ),
      PopupMenuButton<String>(
        tooltip: l10n.more,
        onSelected: (action) async {
          final tracks = selectedTracks();
          switch (action) {
            case 'play':
              playList(context, tracks, shuffle: false);
            case 'shuffle':
              playList(context, tracks, shuffle: true);
            case 'next':
              queueTracks(context, tracks, next: true);
            case 'queue':
              queueTracks(context, tracks, next: false);
            case 'fav':
              await setFavorites(context, tracks, true);
            case 'unfav':
              await setFavorites(context, tracks, false);
            case 'delete':
              if (!await confirmDeleteTracks(context, tracks)) return;
          }
          selection.clear();
        },
        itemBuilder: (context) => [
          PopupMenuItem(
            value: 'play',
            child: ListTile(leading: Icon(Icons.play_arrow), title: Text(l10n.playAction)),
          ),
          PopupMenuItem(
            value: 'shuffle',
            child: ListTile(leading: Icon(Icons.shuffle), title: Text(l10n.playShuffled)),
          ),
          PopupMenuItem(
            value: 'next',
            child: ListTile(leading: Icon(Icons.playlist_play), title: Text(l10n.playNextMany)),
          ),
          PopupMenuItem(
            value: 'queue',
            child: ListTile(leading: Icon(Icons.queue_music), title: Text(l10n.addToQueue)),
          ),
          PopupMenuItem(
            value: 'fav',
            child: ListTile(leading: Icon(Icons.favorite_border), title: Text(l10n.addToFavorites)),
          ),
          PopupMenuItem(
            value: 'unfav',
            child: ListTile(leading: Icon(Icons.heart_broken_outlined), title: Text(l10n.removeFromFavorites)),
          ),
          if (showDelete) ...[
            const PopupMenuDivider(),
            PopupMenuItem(
              value: 'delete',
              child: ListTile(
                leading: Icon(Icons.delete_outline, color: error),
                title: Text(l10n.deleteFromLibrary, style: TextStyle(color: error)),
              ),
            ),
          ],
        ],
      ),
    ],
  );
}

/// App bar button: sync with the server now (listening history, playlists, tracks); a
/// spinner while a sync runs.
class SyncButton extends StatelessWidget {
  const SyncButton({super.key});

  @override
  Widget build(BuildContext context) {
    final services = Services.of(context);
    return ListenableBuilder(
      listenable: services.sync,
      builder: (context, _) => services.sync.busy
          ? const Padding(
              padding: EdgeInsets.all((AppSize.touch - AppSize.iconSm) / 2),
              child: SizedBox(
                width: AppSize.iconSm,
                height: AppSize.iconSm,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          : IconButton(
              tooltip: l10n.refreshSyncServer,
              icon: const Icon(Icons.refresh),
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                await services.player.saveListening();
                if (!services.connection.isOnline) {
                  _snack(messenger, l10n.offlineShowing);
                  return;
                }
                await services.sync.syncNow();
              },
            ),
    );
  }
}

/// A playlist's files on this device: a button that fetches the missing ones, a spinner
/// while files download, and a check once every track is here.
class PlaylistDownloadButton extends StatelessWidget {
  const PlaylistDownloadButton({
    super.key,
    required this.playlistId,
    required this.name,
    required this.total,
    required this.missing,
    this.missingBytes = 0,
  });

  final String playlistId;
  final String name;
  final int total;
  final int missing;

  /// Size of the missing files.
  final int missingBytes;

  @override
  Widget build(BuildContext context) {
    if (total == 0) return const SizedBox.shrink();
    if (missing == 0) {
      return Tooltip(
        message: l10n.wholePlaylistHere,
        child: Padding(
          padding: EdgeInsets.all(AppSpace.sm),
          child: Icon(Icons.download_done_rounded, color: AppColors.accent),
        ),
      );
    }
    final services = Services.of(context);
    final size = formatSize(missingBytes);
    return ListenableBuilder(
      listenable: services.sync,
      builder: (context, _) {
        if (services.sync.busy && services.sync.progress.phase == SyncPhase.files) {
          return Tooltip(
            message: l10n.downloadingFiles,
            child: Padding(
              padding: EdgeInsets.all((AppSize.touch - AppSize.iconSm) / 2),
              child: SizedBox(
                width: AppSize.iconSm,
                height: AppSize.iconSm,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        }
        return IconButton(
          tooltip: l10n.downloadPlaylist(tracksCount(missing), size),
          icon: const Icon(Icons.download_for_offline_outlined),
          onPressed: () async {
            final messenger = ScaffoldMessenger.of(context);
            final online = services.connection.isOnline;
            final what = '${tracksCount(missing)}, $size';
            final now = await services.sync.downloadPlaylist(playlistId);
            _snack(
              messenger,
              !online
                  ? l10n.willDownloadLater(name)
                  : now
                  ? l10n.downloadingNamed(name, what)
                  : l10n.willDownloadWifi(name),
            );
          },
        );
      },
    );
  }
}
