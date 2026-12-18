import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../data/library_view.dart';
import '../services.dart';
import 'drag_select.dart';
import 'appearance.dart';
import 'app_keys.dart';
import 'list_parts.dart';
import 'theme.dart';
import 'track_actions.dart';
import '../l10n/l10n.dart';
import 'welcome/tour_keys.dart';
import 'top_bar.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final _search = TextEditingController();
  Timer? _searchPause;
  String _query = '';
  LibrarySort _sort = LibrarySort.title;
  final _selection = Selection();
  List<Track> _shown = const [];
  Stream<Map<String, int>>? _plays;
  Stream<Set<String>>? _favorites;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final db = Services.of(context).db;
    _plays ??= db.watchPlayCounts();
    _favorites ??= db.watchFavoriteIds();
  }

  @override
  void dispose() {
    _searchPause?.cancel();
    _search.dispose();
    _selection.dispose();
    super.dispose();
  }

  Future<void> _rescan() async {
    final services = Services.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final result = await services.scanner.scan();
    await services.sync.syncNow();
    messenger.showSnackBar(
      SnackBar(content: Text(l10n.scanSummary(result.total, result.added, result.updated, result.removed))),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _selection,
      builder: (context, _) => PopScope(
        canPop: !_selection.active,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _selection.clear();
        },
        child: _build(context),
      ),
    );
  }

  Widget _build(BuildContext context) {
    final services = Services.of(context);
    return ListKeys(
      onSelectAll: () => _selection.selectAll(_shown.length),
      onDelete: () async {
        final tracks = [
          for (final i in _selection.rows)
            if (i < _shown.length) _shown[i],
        ];
        if (!_selection.active || tracks.isEmpty) return;
        if (await confirmDeleteTracks(context, tracks)) _selection.clear();
      },
      child: PageFrame(
        child: Scaffold(
          body: HidingTopBar(
            keepShown: _selection.active,
            bar: _selection.active
                ? selectionAppBar(
                    context,
                    selection: _selection,
                    total: _shown.length,
                    selectedTracks: () => [
                      for (final i in _selection.rows)
                        if (i < _shown.length) _shown[i],
                    ],
                  )
                : AppTopBar(
                    icon: Icons.library_music,
                    title: Text(l10n.navLibrary),
                    subtitle: StreamBuilder<List<Track>>(
                      stream: services.db.watchTracks(),
                      builder: (context, snap) =>
                          Text(snap.data == null ? '' : '${l10n.songsLabel(snap.data!.length)} · ${_sort.label}'),
                    ),
                    actions: [
                      PopupMenuButton<LibrarySort>(
                        tooltip: l10n.sort,
                        icon: const Icon(Icons.sort),
                        initialValue: _sort,
                        onSelected: (sort) => setState(() {
                          _sort = sort;
                          _selection.clear();
                        }),
                        itemBuilder: (_) => [
                          for (final sort in LibrarySort.values) PopupMenuItem(value: sort, child: Text(sort.label)),
                        ],
                      ),
                      ListenableBuilder(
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
                                tooltip: l10n.refreshAndSync,
                                icon: const Icon(Icons.refresh),
                                onPressed: _rescan,
                              ),
                      ),
                      IconButton(
                        key: TourKeys.librarySelect,
                        tooltip: l10n.selectSeveral,
                        icon: const Icon(Icons.checklist),
                        onPressed: _selection.begin,
                      ),
                    ],
                  ),
            child: StreamBuilder<List<Track>>(
              stream: services.db.watchTracks(),
              builder: (context, snapshot) {
                final all = snapshot.data;
                if (all == null) return const SkeletonList();
                if (all.isEmpty) return _EmptyLibrary(folder: services.storage.tracksDir.path, onRefresh: _rescan);
                return StreamBuilder<Map<String, int>>(
                  stream: _plays,
                  builder: (context, playsSnap) => StreamBuilder<Set<String>>(
                    stream: _favorites,
                    builder: (context, favSnap) =>
                        _list(context, all, playsSnap.data ?? const {}, favSnap.data ?? const {}),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  /// Filters as you type, after a short pause rather than on every key.
  void _onSearch(String value) {
    _searchPause?.cancel();
    _searchPause = Timer(const Duration(milliseconds: 150), () {
      if (!mounted) return;
      setState(() {
        _query = value;
        _selection.clear();
      });
    });
  }

  Widget _searchField() => TextField(
    controller: _search,
    onChanged: _onSearch,
    decoration: searchDecoration(
      hint: l10n.searchLibraryHint,
      suffixIcon: _query.isEmpty
          ? null
          : IconButton(
              icon: const Icon(Icons.clear),
              onPressed: () => setState(() {
                _searchPause?.cancel();
                _search.clear();
                _query = '';
              }),
            ),
    ),
  );

  /// The last filtered list, kept while its inputs stay the same: selecting rows, the playing
  /// song changing or favourites changing rebuild the page without filtering and sorting again.
  ({List<Track> all, String query, LibrarySort sort, Map<String, int>? plays, List<Track> shown})? _filtered;

  List<Track> _filter(List<Track> all, Map<String, int> plays) {
    final f = _filtered;
    // play counts matter only to the "most played" order
    final usedPlays = _sort == LibrarySort.mostPlayed ? plays : null;
    if (f != null && identical(f.all, all) && f.query == _query && f.sort == _sort && identical(f.plays, usedPlays)) {
      return f.shown;
    }
    final shown = filterAndSort(all, _query, _sort, plays: plays);
    _filtered = (all: all, query: _query, sort: _sort, plays: usedPlays, shown: shown);
    return shown;
  }

  Widget _list(BuildContext context, List<Track> all, Map<String, int> plays, Set<String> favorites) {
    final services = Services.of(context);
    final tracks = _filter(all, plays);
    _shown = tracks;
    final search = Padding(
      // A little room from the top bar above it and the list below it.
      padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.sm),
      child: FrostedField(child: _searchField()),
    );
    final overGradient = appAppearance.value.background != null;
    final playAll = PlayAllBar(
      label: l10n.songsLabel(tracks.length),
      onShuffle: tracks.isEmpty ? null : () => playList(context, tracks, shuffle: true),
      onPlay: tracks.isEmpty ? null : () => playList(context, tracks),
    );
    // The search field stays at the top and the songs scroll on under it: over a background
    // gradient they show through the field blurred; on the plain background a strip of the
    // page hides them.
    return StreamBuilder<MediaItem?>(
      stream: services.player.mediaItem,
      builder: (context, current) {
        final playingId = current.data?.extras?['trackId'] as String?;
        return RefreshIndicator(
          onRefresh: _rescan,
          edgeOffset: MediaQuery.paddingOf(context).top,
          child: DragSelect(
            selection: _selection,
            child: CustomScrollView(
              slivers: [
                // under the top bar's room; it rides up into the bar's place as the bar goes
                PinnedHeaderSliver(
                  child: RideWithBar(
                    child: Padding(
                      padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
                      child: overGradient ? search : ColoredBox(color: AppColors.background, child: search),
                    ),
                  ),
                ),
                SliverToBoxAdapter(child: playAll),
                if (tracks.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyState(icon: Icons.search_off_rounded, text: l10n.noSearchMatches),
                  )
                else
                  SliverPadding(
                    // on a phone the mini player floats over the end of the list: room for it
                    padding: EdgeInsets.fromLTRB(AppSpace.xs, 0, AppSpace.xs, AppSpace.endOf(context, AppSpace.lg)),
                    sliver: SliverList.builder(
                      itemCount: tracks.length,
                      itemBuilder: (context, i) => DragSelectRow(
                        index: i,
                        child: TrackTile(
                          track: tracks[i],
                          isPlaying: tracks[i].id == playingId,
                          subtitleExtra: _sort == LibrarySort.mostPlayed
                              ? _timesPlayed(plays[tracks[i].id] ?? 0)
                              : null,
                          trailing: TrackRowActions(track: tracks[i], favorite: favorites.contains(tracks[i].id)),
                          favoriteMark: TrackRowActions.narrow(context) && favorites.contains(tracks[i].id),
                          selected: _selection.active ? _selection.contains(i) : null,
                          onTap: () => _selection.active ? _selection.toggle(i) : playList(context, tracks, start: i),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

String _timesPlayed(int n) => n == 0 ? l10n.neverPlayed : l10n.timesPlayed(n);

class _EmptyLibrary extends StatelessWidget {
  const _EmptyLibrary({required this.folder, required this.onRefresh});

  final String folder;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final hint = Platform.isAndroid ? l10n.libraryHintPhone : l10n.libraryHintPc;
    return EmptyState(
      icon: Icons.library_music_outlined,
      text: l10n.libraryEmpty,
      detail: l10n.libraryFolderHint(hint, folder),
      action: OutlinedButton.icon(onPressed: onRefresh, icon: const Icon(Icons.refresh), label: Text(l10n.refresh)),
    );
  }
}
