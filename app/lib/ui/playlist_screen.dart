import 'dart:io' show Platform;

import 'package:audio_service/audio_service.dart';
import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../logic/stats.dart';
import '../services.dart';
import '../util/text.dart';
import 'player_bar.dart' show kWideLayout;
import 'playlists_screen.dart';
import 'drag_select.dart';
import 'app_keys.dart';
import 'list_parts.dart';
import 'theme.dart';
import 'track_actions.dart';
import 'track_picker_screen.dart';
import '../l10n/l10n.dart';
import 'top_bar.dart';

/// One playlist: play it, add songs, and in Edit rename it, remove songs and reorder them
/// (on a PC the grips also show on mouse-over; many songs at once through selection).
class PlaylistScreen extends StatefulWidget {
  const PlaylistScreen({super.key, required this.playlistId, this.addRightAway = false});

  final String playlistId;

  /// Open the track picker at once (a playlist was just created).
  final bool addRightAway;

  static Route<void> route(String id, {bool addRightAway = false}) => MaterialPageRoute(
    builder: (_) => PlaylistScreen(playlistId: id, addRightAway: addRightAway),
  );

  @override
  State<PlaylistScreen> createState() => _PlaylistScreenState();
}

class _PlaylistScreenState extends State<PlaylistScreen> {
  final _selection = Selection();

  /// Edit is on: rename the playlist, remove songs (−) and reorder them (grips) in one place.
  bool _editing = false;

  void _setEditing(bool on) => setState(() {
    _editing = on;
    if (on) _selection.clear();
  });

  /// Rows on screen: (position in the playlist, track). Missing tracks are skipped.
  List<(int, Track)> _rows = const [];

  /// When each track was put on this playlist.
  Stream<Map<String, int>>? _addedAt;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _addedAt ??= Services.of(context).db.watchPlaylistAddedDates(widget.playlistId);
  }

  @override
  void initState() {
    super.initState();
    if (widget.addRightAway) WidgetsBinding.instance.addPostFrameCallback((_) => _addTracks());
  }

  @override
  void dispose() {
    _selection.dispose();
    super.dispose();
  }

  bool get _isFavorites => widget.playlistId == kFavoritesId;

  Future<void> _addTracks() async {
    final services = Services.of(context);
    final current = await services.db.playlistById(widget.playlistId);
    if (!mounted) return;
    final picked = await Navigator.of(context).push(
      TrackPickerScreen.route(
        title: current == null ? l10n.favorites : playlistName(widget.playlistId, current.playlist.name),
        already: current?.trackIds.toSet() ?? const {},
      ),
    );
    if (picked == null || picked.isEmpty || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final outcome = await services.sync.addToPlaylist(widget.playlistId, picked);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          outcome.added > 0
              ? l10n.addedSongs(tracksCount(outcome.added))
              : picked.toSet().length == 1
              ? l10n.songAlreadyInThis
              : l10n.allAlreadyInThis,
        ),
      ),
    );
  }

  Future<void> _removePositions(Set<int> positions) async {
    final services = Services.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final before = await services.db.playlistById(widget.playlistId);
    await services.sync.removeFromPlaylist(widget.playlistId, positions);
    _selection.clear();
    messenger.showSnackBar(
      SnackBar(
        content: Text(l10n.removedFromPlaylist(tracksCount(positions.length))),
        action: before == null
            ? null
            : SnackBarAction(
                label: l10n.undo,
                onPressed: () => services.sync.engine
                    .savePlaylist(widget.playlistId, before.playlist.name, before.trackIds)
                    .then((_) => services.sync.syncNow()),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final services = Services.of(context);
    return StreamBuilder<PlaylistWithItems?>(
      stream: services.db.watchPlaylist(widget.playlistId),
      builder: (context, playlistSnap) => StreamBuilder<List<Track>>(
        stream: services.db.watchTracks(),
        builder: (context, tracksSnap) {
          final playlist = playlistSnap.data;
          final byId = {for (final t in tracksSnap.data ?? const <Track>[]) t.id: t};
          final ids = playlist?.trackIds ?? const <String>[];
          _rows = [
            for (var i = 0; i < ids.length; i++)
              if (byId[ids[i]] != null) (i, byId[ids[i]]!),
          ];
          final name = _isFavorites ? l10n.favorites : playlist?.playlist.name ?? '';
          if (playlist != null && playlist.playlist.deleted && !_isFavorites) {
            return Scaffold(
              appBar: AppTopBar(),
              body: EmptyState(icon: Icons.playlist_remove_rounded, text: l10n.playlistGone),
            );
          }
          return ListenableBuilder(
            listenable: _selection,
            builder: (context, _) => PopScope(
              canPop: !_selection.active && !_editing,
              onPopInvokedWithResult: (didPop, _) {
                if (didPop) return;
                if (_editing) {
                  _setEditing(false);
                } else {
                  _selection.clear();
                }
              },
              child: ListKeys(
                onSelectAll: () {
                  if (!_editing) _selection.selectAll(_rows.length);
                },
                onDelete: () {
                  if (!_selection.active || _selection.count == 0) return;
                  _removePositions({
                    for (final i in _selection.rows)
                      if (i < _rows.length) _rows[i].$1,
                  });
                },
                child: PageFrame(
                  child: Scaffold(
                    appBar: _editing
                        ? _editBar(context)
                        : _selection.active
                        ? _selectionBar(context)
                        : _normalBar(context, name, playlist),
                    body: _body(context, name, playlist),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  PreferredSizeWidget _normalBar(BuildContext context, String name, PlaylistWithItems? playlist) => AppTopBar(
    // A phone has room for about ten letters beside the buttons: a long name takes two
    // smaller lines instead of "My very lo…".
    title: MediaQuery.sizeOf(context).width < kWideLayout
        ? Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleMedium)
        : Text(name),
    actions: [
      PlaylistDownloadButton(
        playlistId: widget.playlistId,
        name: name,
        total: _rows.length,
        missing: _rows.where((r) => !r.$2.downloaded).length,
        missingBytes: _rows.where((r) => !r.$2.downloaded).fold(0, (sum, r) => sum + r.$2.sizeBytes),
      ),
      IconButton(tooltip: l10n.editPlaylist, icon: const Icon(Icons.edit_outlined), onPressed: () => _setEditing(true)),
      if (playlist != null)
        PlaylistMenuButton(
          playlist: playlist.playlist,
          afterDelete: () => Navigator.of(context).maybePop(),
          onSelectSeveral: _rows.isEmpty ? null : _selection.begin,
        ),
    ],
  );

  PreferredSizeWidget _editBar(BuildContext context) => AppTopBar(
    title: Text(l10n.editPlaylist),
    actions: [
      Padding(
        padding: const EdgeInsets.only(right: AppSpace.xs),
        child: FilledButton(onPressed: () => _setEditing(false), child: Text(l10n.orderDone)),
      ),
    ],
  );

  PreferredSizeWidget _selectionBar(BuildContext context) => selectionAppBar(
    context,
    selection: _selection,
    total: _rows.length,
    selectedTracks: () => [
      for (final i in _selection.rows)
        if (i < _rows.length) _rows[i].$2,
    ],
    extraActions: [
      IconButton(
        tooltip: _isFavorites ? l10n.removeFromFavorites : l10n.removeFromPlaylist,
        icon: const Icon(Icons.playlist_remove),
        onPressed: _selection.count == 0
            ? null
            : () => _removePositions({
                for (final i in _selection.rows)
                  if (i < _rows.length) _rows[i].$1,
              }),
      ),
    ],
  );

  Future<void> _rename(PlaylistWithItems playlist) async {
    final sync = Services.of(context).sync;
    final name = await askPlaylistName(context, title: l10n.rename, initial: playlist.playlist.name);
    if (name != null && name.trim().isNotEmpty) await sync.renamePlaylist(widget.playlistId, name.trim());
  }

  /// The top of the list: the name to change (editing), or "Add songs".
  Widget _header(BuildContext context, String name, PlaylistWithItems? playlist) {
    if (_editing) {
      return Column(
        key: const ValueKey('edit-header'),
        children: [
          if (!_isFavorites && playlist != null)
            ListTile(
              leading: const Icon(Icons.drive_file_rename_outline),
              title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(l10n.rename),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _rename(playlist),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, AppSpace.xs),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                l10n.editPlaylistHint,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.textMuted),
              ),
            ),
          ),
        ],
      );
    }
    return ListTile(
      key: const ValueKey('add-songs'),
      enabled: !_selection.active,
      leading: const IconTile(icon: Icons.add, size: AppSize.coverSm),
      title: Text(l10n.addSongs),
      onTap: _addTracks,
    );
  }

  Widget _body(BuildContext context, String name, PlaylistWithItems? playlist) {
    final services = Services.of(context);
    final tracks = [for (final r in _rows) r.$2];
    final totalMs = tracks.fold<int>(0, (sum, t) => sum + (t.durationMs ?? 0));
    if (_rows.isEmpty) {
      return EmptyState(
        icon: _isFavorites ? Icons.favorite_border : Icons.queue_music,
        color: _isFavorites ? AppColors.accent : AppColors.indigo,
        text: _isFavorites ? l10n.noFavorites : l10n.playlistEmpty,
        action: FilledButton.icon(onPressed: _addTracks, icon: const Icon(Icons.add), label: Text(l10n.addSongs)),
      );
    }
    return Column(
      children: [
        if (!_editing)
          PlayAllBar(
            label: '${tracksCount(tracks.length)} · ${formatDuration(Duration(milliseconds: totalMs))}',
            onShuffle: () => playList(context, tracks, shuffle: true, playlistId: widget.playlistId),
            onPlay: () => playList(context, tracks, shuffle: false, playlistId: widget.playlistId),
          ),
        Expanded(
          child: StreamBuilder<Map<String, int>>(
            stream: _addedAt,
            builder: (context, datesSnap) => StreamBuilder<MediaItem?>(
              stream: services.player.mediaItem,
              builder: (context, current) {
                final dates = datesSnap.data ?? const <String, int>{};
                final playingId = current.data?.extras?['trackId'] as String?;
                // A PC shows each row's grip while the mouse is over it; a phone reorders in
                // Edit (a long press there selects rows). Removing is in Edit and in the
                // selection bar, not in each row's menu.
                final hoverGrips = !Platform.isAndroid;
                // On a phone the date a song was added would push the artist off the row.
                final showDates = MediaQuery.sizeOf(context).width >= kWideLayout;
                Widget tile(int i) {
                  final (position, track) = _rows[i];
                  final grip = ReorderableDragStartListener(index: i, child: const DragGrip());
                  final menu = TrackMenuButton(track: track);
                  final added = dates[track.id];
                  final row = TrackTile(
                    track: track,
                    isPlaying: track.id == playingId,
                    subtitleExtra: added == null || _editing || !showDates
                        ? null
                        : l10n.addedOn(formatDate(DateTime.fromMillisecondsSinceEpoch(added))),
                    selected: _selection.active && !_editing ? _selection.contains(i) : null,
                    onTap: _editing
                        ? () {}
                        : () => _selection.active
                              ? _selection.toggle(i)
                              : playList(context, tracks, start: i, playlistId: widget.playlistId),
                    leadingExtra: _editing
                        ? IconButton(
                            tooltip: _isFavorites ? l10n.removeFromFavorites : l10n.removeFromPlaylist,
                            icon: const Icon(Icons.remove_circle_outline, color: AppColors.danger),
                            onPressed: () => _removePositions({position}),
                          )
                        : null,
                    trailing: _editing
                        ? grip
                        : hoverGrips && !_selection.active
                        ? Row(mainAxisSize: MainAxisSize.min, children: [menu, grip])
                        : menu,
                  );
                  return DragSelectRow(
                    key: ValueKey('$position-${track.id}'),
                    index: i,
                    // While editing, holding a row anywhere picks it up too (a phone).
                    child: _editing
                        ? ReorderableDelayedDragStartListener(index: i, child: row)
                        : hoverGrips
                        ? GripHover(child: row)
                        : row,
                  );
                }

                final list = ReorderableListView.builder(
                  buildDefaultDragHandles: false,
                  header: _header(context, name, playlist),
                  padding: EdgeInsets.fromLTRB(AppSpace.xs, 0, AppSpace.xs, AppSpace.endOf(context)),
                  proxyDecorator: (child, _, _) =>
                      Material(color: AppColors.surface2, borderRadius: AppRadius.mdAll, child: child),
                  itemCount: _rows.length,
                  onReorderItem: (from, to) {
                    // Rows map to playlist positions (tracks no longer in the library are hidden);
                    // the moved track lands where the row it replaces was.
                    if (from == to) return;
                    services.sync.reorderPlaylist(widget.playlistId, _rows[from].$1, _rows[to].$1);
                  },
                  itemBuilder: (context, i) => tile(i),
                );
                return _editing ? list : DragSelect(selection: _selection, child: list);
              },
            ),
          ),
        ),
      ],
    );
  }
}
