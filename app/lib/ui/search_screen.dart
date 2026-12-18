import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../net/downloads.dart';
import 'downloads_panel.dart';
import '../net/server_api.dart';
import '../net/server_connection.dart';
import 'discover_section.dart';
import '../services.dart';
import '../util/text.dart';
import 'server_screens.dart';
import 'spotify_import_screen.dart';
import 'drag_select.dart';
import 'appearance.dart';
import 'list_parts.dart';
import 'theme.dart';
import 'track_actions.dart';
import '../l10n/l10n.dart';
import 'welcome/tour_keys.dart';
import 'top_bar.dart';

enum SearchSource {
  ytMusic('songs'),
  ytVideos('videos'),
  soundcloud('soundcloud'),
  spotify(null);

  const SearchSource(this.apiType);

  /// Server search type; null for Spotify, which works from links only.
  final String? apiType;

  String get label => switch (this) {
    SearchSource.ytMusic => 'YouTube Music',
    SearchSource.ytVideos => l10n.searchSourceVideos,
    SearchSource.soundcloud => 'SoundCloud',
    SearchSource.spotify => 'Spotify',
  };

  String get hint => switch (this) {
    SearchSource.ytMusic => l10n.searchHintMusic,
    SearchSource.ytVideos => l10n.searchHintVideos,
    SearchSource.soundcloud => l10n.searchHintSoundcloud,
    SearchSource.spotify => l10n.searchHintSpotify,
  };

  IconData get icon => switch (this) {
    SearchSource.ytMusic => Icons.music_note_rounded,
    SearchSource.ytVideos => Icons.smart_display_outlined,
    SearchSource.soundcloud => Icons.cloud_outlined,
    SearchSource.spotify => Icons.link_rounded,
  };
}


/// The search box; Ctrl+F puts the cursor in it.
final searchFieldFocus = FocusNode(debugLabel: 'search');

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  /// How tall the part over the results is: what scrolls under it starts below it.
  double _headerHeight = 0;

  final _text = TextEditingController();
  SearchSource _source = SearchSource.ytMusic;
  Timer? _debounce;
  int _requestId = 0;
  bool _loading = false;

  /// Worded when shown: this tab stays alive across a language change.
  String Function()? _error;
  List<SearchHit> _results = const [];

  /// Picking several results to download at once (indexes into [_results]).
  final _selection = Selection();

  /// Track ids with a file on this device, as last shown.
  Set<String> _local = const {};

  /// Tracks on the playlist chosen for downloads, kept up to date (one stream per playlist).
  String? _targetId;
  Stream<Set<String>>? _targetTracks;

  Stream<Set<String>> _tracksOn(String? playlistId) {
    if (playlistId == null) return Stream.value(const {});
    if (playlistId != _targetId || _targetTracks == null) {
      _targetId = playlistId;
      _targetTracks = Services.of(context).db
          .watchPlaylist(playlistId)
          .map((p) => p == null || p.playlist.deleted ? const <String>{} : p.trackIds.toSet());
    }
    return _targetTracks!;
  }

  @override
  void dispose() {
    _selection.dispose();
    _debounce?.cancel();
    _text.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    setState(() {});
    if (looksLikeLink(value) || _source.apiType == null) return;
    _debounce = Timer(const Duration(milliseconds: 500), () => _search(value));
  }

  void _selectSource(SearchSource source) {
    _selection.clear();
    setState(() {
      _source = source;
      _results = const [];
      _error = null;
    });
    if (_text.text.trim().isNotEmpty && !looksLikeLink(_text.text)) _search(_text.text);
  }

  Future<void> _search(String query) async {
    final type = _source.apiType;
    final api = Services.of(context).connection.api;
    query = query.trim();
    final id = ++_requestId;
    if (query.isEmpty || type == null || api == null) {
      setState(() {
        _results = const [];
        _loading = false;
        _error = null;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await api.search(query, type);
      if (id != _requestId || !mounted) return;
      setState(() {
        _results = results;
        _selection.clear();
        _loading = false;
        if (results.isEmpty) _error = () => l10n.searchNothing;
      });
    } catch (e) {
      if (id != _requestId || !mounted) return;
      setState(() {
        _loading = false;
        _results = const [];
        _error = () => e is ApiException ? e.message : l10n.searchFailed;
      });
    }
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (text == null || text.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.clipboardEmpty)));
      }
      return;
    }
    _text.text = text;
    _onChanged(text);
  }

  Future<void> _addLink({bool toPlaylist = false}) async {
    final link = _text.text.trim();
    final services = Services.of(context);
    if (isSpotifyCollectionLink(link)) {
      await Navigator.of(context).push(SpotifyImportScreen.route(link));
    } else if (isSpotifyLink(link)) {
      await showSpotifyMatch(context, link);
    } else {
      final playlist = toPlaylist ? await downloadTarget(context) : null;
      if (toPlaylist && playlist == null) return;
      unawaited(services.downloads.addLink(link, playlist: playlist));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.linkSent)));
      }
    }
    _text.clear();
    setState(() {});
  }

  List<SearchHit> get _picked => [
    for (final i in _selection.rows.toList()..sort())
      if (i < _results.length) _results[i],
  ];

  /// Download the picked results; with [toPlaylist], into the chosen playlist (tracks
  /// already here are just added to it).
  Future<void> _downloadPicked({bool toPlaylist = false}) async {
    final services = Services.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final picked = _picked;
    if (picked.isEmpty) return;
    final playlist = toPlaylist ? await downloadTarget(context) : null;
    if (toPlaylist && playlist == null) return;
    var started = 0;
    var added = 0;
    for (final hit in picked) {
      final here = _local.contains(hit.trackId);
      if (here) {
        if (playlist != null &&
            (await services.downloads.addToPlaylist?.call(playlist.id, hit.trackId))?.added == true) {
          added++;
        }
      } else {
        unawaited(services.downloads.addHit(hit, playlist: playlist));
        started++;
      }
    }
    _selection.clear();
    final parts = [
      if (started > 0)
        playlist == null
            ? l10n.downloadingCount(tracksCount(started))
            : l10n.downloadingCountTo(tracksCount(started), playlist.name),
      if (added > 0) l10n.addedTo(playlist!.name, tracksCount(added)),
      if (started == 0 && added == 0) playlist == null ? l10n.pickedInLibrary : l10n.pickedInPlaylist(playlist.name),
    ];
    messenger.showSnackBar(SnackBar(content: Text(parts.join(' '))));
  }

  /// Add the picked results to the library without downloading them; with [toPlaylist],
  /// also to the chosen playlist (tracks already here are just added to it).
  Future<void> _addPickedOnline({bool toPlaylist = false}) async {
    final services = Services.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final picked = _picked;
    if (picked.isEmpty) return;
    final playlist = toPlaylist ? await downloadTarget(context) : null;
    if (toPlaylist && playlist == null) return;
    final fresh = picked.where((hit) => !_local.contains(hit.trackId)).toList();
    var added = 0;
    if (playlist != null) {
      for (final hit in picked.where((hit) => _local.contains(hit.trackId))) {
        if ((await services.downloads.addToPlaylist?.call(playlist.id, hit.trackId))?.added == true) added++;
      }
    }
    _selection.clear();
    final parts = [
      if (fresh.isNotEmpty)
        playlist == null
            ? l10n.addingOnlineLibrary(tracksCount(fresh.length))
            : l10n.addingOnlineTo(playlist.name, tracksCount(fresh.length)),
      if (added > 0) l10n.addedTo(playlist!.name, tracksCount(added)),
      if (fresh.isEmpty && added == 0) playlist == null ? l10n.pickedInLibrary : l10n.pickedInPlaylist(playlist.name),
    ];
    messenger.showSnackBar(SnackBar(content: Text(parts.join(' '))));
    if (fresh.isNotEmpty) await services.downloads.addHitsOnline(fresh, playlist: playlist);
  }

  PreferredSizeWidget _selectionBar() => AppTopBar(
    backgroundColor: AppColors.indigoContainer,
    foregroundColor: AppColors.onIndigoContainer,
    leading: IconButton(tooltip: l10n.stopSelecting, icon: const Icon(Icons.close), onPressed: _selection.clear),
    title: Text(l10n.selectedCount(_selection.count)),
    actions: [
      IconButton(
        tooltip: _selection.count == _results.length ? l10n.deselectAll : l10n.selectAll,
        icon: Icon(_selection.count == _results.length ? Icons.deselect : Icons.select_all),
        onPressed: () =>
            _selection.count == _results.length ? _selection.clear() : _selection.selectAll(_results.length),
      ),
      IconButton(
        tooltip: l10n.addPickedToLibrary,
        icon: const _MarkedIcon(Icons.library_add_outlined, Icons.cloud),
        onPressed: _selection.count == 0 ? null : _addPickedOnline,
      ),
      IconButton(
        tooltip: l10n.addPickedToPlaylist,
        icon: const _MarkedIcon(Icons.playlist_add, Icons.cloud),
        onPressed: _selection.count == 0 ? null : () => _addPickedOnline(toPlaylist: true),
      ),
      IconButton(
        tooltip: l10n.downloadPickedToPlaylist,
        icon: const _MarkedIcon(Icons.playlist_add, Icons.download),
        onPressed: _selection.count == 0 ? null : () => _downloadPicked(toPlaylist: true),
      ),
      IconButton(
        tooltip: l10n.downloadPicked,
        icon: const Icon(Icons.download),
        onPressed: _selection.count == 0 ? null : _downloadPicked,
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final services = Services.of(context);
    return ListenableBuilder(
      listenable: _selection,
      builder: (context, _) => PopScope(
        canPop: !_selection.active,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _selection.clear();
        },
        child: _page(context, services),
      ),
    );
  }

  Widget _page(BuildContext context, AppServices services) {
    return PageFrame(
      child: Scaffold(
        body: HidingTopBar(
          keepShown: _selection.active,
          bar: _selection.active
              ? _selectionBar()
              : AppTopBar(
                  icon: Icons.explore,
                  title: Text(l10n.navDiscover),
                  subtitle: Text(_source.label, key: ValueKey(_source)),
                ),
          child: KeyedSubtree(
            key: TourKeys.discoverBody,
            // Laid out under the top bar's room; the header rides up into the bar's place as the
            // bar goes, and the results scroll on under it.
            // (read under the bar, where the page is told of its room)
            child: Builder(
              builder: (context) => Padding(
              padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                child: ListenableBuilder(
              listenable: services.connection,
              builder: (context, _) {
                final status = services.connection.status;
                if (status == ServerStatus.notConfigured || status == ServerStatus.unauthorized) {
                  return _NotPaired(unauthorized: status == ServerStatus.unauthorized);
                }
                final online = status == ServerStatus.online;
                return Column(
                  children: [
                    if (!online) const _OfflineBanner(),
                    Expanded(
                      child: IgnorePointer(
                        ignoring: !online,
                        child: Opacity(opacity: online ? 1 : 0.4, child: _content(context)),
                      ),
                    ),
                  ],
                );
              },
            ),
              ),
            ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _searchButtons(bool isLink) => [
    if (!isLink && _results.isNotEmpty && _source != SearchSource.spotify)
      IconButton(tooltip: l10n.selectSeveral, icon: const Icon(Icons.checklist), onPressed: _selection.begin),
    const DownloadsButton(),
  ];

  Widget _content(BuildContext context) {
    final text = _text.text.trim();
    final isLink = looksLikeLink(text);
    final header = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // a little room from the top bar
        const SizedBox(height: AppSpace.xs),
        // the search field first, the sources under it
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.xs, AppSpace.xs),
          child: Row(
            children: [
              Expanded(
                child: KeyedSubtree(
                  key: TourKeys.discoverSearch,
                  child: FrostedField(child: _searchField(text, isLink)),
                ),
              ),
              const SizedBox(width: AppSpace.xxs),
              ..._searchButtons(isLink),
            ],
          ),
        ),
        SizedBox(
          height: AppSize.touch,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
            children: [
              for (final source in SearchSource.values)
                Padding(
                  padding: const EdgeInsets.only(right: AppSpace.xs),
                  child: SeeThroughChips(
                    child: ChoiceChip(
                    avatar: Icon(
                      source.icon,
                      size: AppSize.iconSm,
                      color: source == _source ? AppColors.onIndigo : AppColors.textMuted,
                    ),
                    label: Text(source.label),
                    selected: source == _source,
                    onSelected: (_) => _selectSource(source),
                  ),
                  ),
                ),
            ],
          ),
        ),
        const _TargetChip(),
      ],
    );
    // The sources, the search field and the playlist chip stay at the top and what is found
    // scrolls on under them: over a background gradient it shows through; on the plain
    // background a strip of the page hides it.
    final overGradient = appAppearance.value.background != null;
    return Stack(
      children: [
        Positioned.fill(child: isLink ? _linkCard(text) : _resultsView()),
        Positioned(
          left: 0,
          top: 0,
          right: 0,
          child: RideWithBar(
            child: MeasureSize(
              onSize: (size) {
                if (mounted && size.height != _headerHeight) setState(() => _headerHeight = size.height);
              },
              child: overGradient ? header : ColoredBox(color: AppColors.background, child: header),
            ),
          ),
        ),
      ],
    );
  }

  Widget _searchField(String text, bool isLink) => TextField(
    controller: _text,
    focusNode: searchFieldFocus,
    onChanged: _onChanged,
    onSubmitted: (v) => isLink ? _addLink() : _search(v),
    textInputAction: TextInputAction.search,
    decoration: searchDecoration(
      hint: _source.hint,
      prefixIcon: Icon(_source == SearchSource.spotify ? Icons.link : Icons.search),
      suffixIcon: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (text.isNotEmpty)
            IconButton(
              tooltip: l10n.clearSearch,
              icon: const Icon(Icons.clear),
              onPressed: () {
                _text.clear();
                _onChanged('');
              },
            ),
          IconButton(tooltip: l10n.pasteLink, icon: const Icon(Icons.content_paste), onPressed: _paste),
        ],
      ),
    ),
  );

  Widget _linkCard(String link) {
    final spotify = isSpotifyLink(link);
    final collection = isSpotifyCollectionLink(link);
    return ListView(
      padding: EdgeInsets.fromLTRB(AppSpace.md, AppSpace.md + _headerHeight, AppSpace.md, AppSpace.endOf(context, AppSpace.md)),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  collection
                      ? l10n.spotifyCollection
                      : spotify
                      ? l10n.spotifyLink
                      : l10n.linkWord,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpace.xxs),
                Text(link, maxLines: 2, overflow: TextOverflow.ellipsis),
                const SizedBox(height: AppSpace.xs),
                Text(
                  collection
                      ? l10n.spotifyCollectionText
                      : spotify
                      ? l10n.spotifyTrackText
                      : l10n.otherLinkText,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpace.sm),
                Wrap(
                  spacing: AppSpace.xs,
                  runSpacing: AppSpace.xs,
                  children: [
                    FilledButton.icon(
                      onPressed: _addLink,
                      icon: Icon(spotify ? Icons.manage_search : Icons.download),
                      label: Text(
                        collection
                            ? l10n.showSongs
                            : spotify
                            ? l10n.findAndMatch
                            : l10n.download,
                      ),
                    ),
                    if (!spotify)
                      OutlinedButton.icon(
                        onPressed: () => _addLink(toPlaylist: true),
                        icon: const Icon(Icons.playlist_add),
                        label: Text(l10n.downloadToPlaylist),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _resultsView() {
    if (_source == SearchSource.spotify) {
      return Padding(
        padding: EdgeInsets.only(top: _headerHeight),
        child: _Hint(icon: Icons.link, text: l10n.spotifyNoSearch),
      );
    }
    if (_loading) {
      return Padding(
        padding: EdgeInsets.only(top: _headerHeight),
        child: const SkeletonList(),
      );
    }
    if (_error != null) {
      return Padding(
        padding: EdgeInsets.only(top: _headerHeight),
        child: _Hint(icon: Icons.info_outline, text: _error!()),
      );
    }
    if (_results.isEmpty) {
      return ListView(
        padding: EdgeInsets.only(top: _headerHeight, bottom: AppSpace.endOf(context)),
        children: [
          DiscoverSection(),
          _Hint(icon: Icons.search, text: l10n.searchPrompt),
        ],
      );
    }
    final services = Services.of(context);
    return StreamBuilder<List<Track>>(
      stream: services.db.watchTracks(),
      builder: (context, snapshot) {
        final local = {for (final t in snapshot.data ?? const <Track>[]) t.id};
        final online = {
          for (final t in snapshot.data ?? const <Track>[])
            if (t.online) t.id,
        };
        _local = local;
        return ListenableBuilder(
          listenable: services.downloads,
          builder: (context, _) => StreamBuilder<Set<String>>(
            stream: _tracksOn(services.downloads.target?.id),
            builder: (context, onTarget) => DragSelect(
              selection: _selection,
              child: ListView.builder(
                padding: EdgeInsets.fromLTRB(AppSpace.xs, AppSpace.xxs + _headerHeight, AppSpace.xs, AppSpace.endOf(context, AppSpace.lg)),
                itemCount: _results.length,
                itemBuilder: (context, i) => DragSelectRow(
                  index: i,
                  child: ResultTile(
                    hit: _results[i],
                    selected: _selection.active ? _selection.contains(i) : null,
                    onTap: _selection.active ? () => _selection.toggle(i) : null,
                    onDevice: local.contains(_results[i].trackId),
                    online: online.contains(_results[i].trackId),
                    onPlaylist:
                        services.downloads.target != null && (onTarget.data?.contains(_results[i].trackId) ?? false),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Play a search result online: from the library if it is there, otherwise streamed
/// by the server without adding it. [next] puts it after the current track instead.
Future<void> playHitOnline(BuildContext context, SearchHit hit, {bool next = false}) async {
  final services = Services.of(context);
  final messenger = ScaffoldMessenger.of(context);
  if (!services.connection.isOnline) {
    messenger.showSnackBar(SnackBar(content: Text(l10n.listeningNeedsServer)));
    return;
  }
  final local = await services.db.trackById(hit.trackId);
  if (local != null) {
    if (next) {
      await services.player.addTracksToQueue([local], next: true);
    } else {
      await services.player.playTracks([local]);
    }
  } else {
    messenger.showSnackBar(
      SnackBar(content: Text(next ? l10n.willPlayNextHit(hit.title) : l10n.loadingTitle(hit.title))),
    );
    final track = await services.downloads.previewTrack(hit);
    await services.player.playOnline(track, hit.url, next: next);
  }
}

class ResultTile extends StatelessWidget {
  const ResultTile({
    super.key,
    required this.hit,
    required this.onDevice,
    this.online = false,
    this.onPlaylist = false,
    this.selected,
    this.onTap,
    this.onLongPress,
  });

  final SearchHit hit;

  /// In the library here (downloaded or not).
  final bool onDevice;

  /// In the library for listening online (no file on the server).
  final bool online;

  /// Null when not selecting; otherwise whether this result is picked (a check box
  /// replaces the buttons).
  final bool? selected;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// Already on the playlist chosen in Szukaj.
  final bool onPlaylist;

  @override
  Widget build(BuildContext context) {
    final subtitle = [
      if (hit.artist != null) hit.artist!,
      if (hit.album != null) hit.album!,
      formatDuration(hit.duration),
    ].join(' · ');
    final picking = selected != null;
    final text = Row(
      children: [
        if (online)
          Padding(
            padding: EdgeInsets.only(right: AppSpace.xxs),
            child: Tooltip(
              message: l10n.inLibraryNotDownloaded,
              child: Icon(Icons.cloud, size: 14, color: AppColors.online),
            ),
          ),
        Expanded(child: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis)),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        // On a phone the buttons get a line of their own under the title.
        final narrow = constraints.maxWidth < 620;
        final actions = picking
            ? null
            : ResultActions(hit: hit, onDevice: onDevice, online: online, onPlaylist: onPlaylist);
        return ListTile(
          selected: selected ?? false,
          selectedTileColor: AppColors.indigoContainer.withValues(alpha: 0.5),
          // Tapping a result plays it online.
          onTap: onTap ?? () => playHitOnline(context, hit),
          onLongPress: onLongPress,
          isThreeLine: narrow && actions != null,
          leading: Stack(
            alignment: Alignment.center,
            children: [
              NetworkCover(url: hit.thumbnail, size: 52, wide: hit.kind == 'video'),
              if (!picking)
                const DecoratedBox(
                  decoration: BoxDecoration(color: Color(0x99000000), shape: BoxShape.circle),
                  child: Padding(
                    padding: EdgeInsets.all(2),
                    child: Icon(Icons.play_arrow_rounded, size: 20, color: Colors.white),
                  ),
                ),
            ],
          ),
          title: Text(hit.title, maxLines: 2, overflow: TextOverflow.ellipsis),
          subtitle: narrow && actions != null
              ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [text, actions])
              : text,
          trailing: picking
              ? Checkbox(value: selected, onChanged: (_) => onTap?.call())
              : narrow
              ? _ResultMenu(hit: hit)
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    actions!,
                    _ResultMenu(hit: hit),
                  ],
                ),
        );
      },
    );
  }
}

/// An action icon with a small mark in its corner: ☁ for online, ⬇ for downloading.
/// ☁ is blue (online, no download), ⬇ green (downloads).
Color? _markColor(IconData mark) => switch (mark) {
  Icons.cloud => AppColors.online,
  Icons.download => AppColors.accent,
  _ => null,
};

class _MarkedIcon extends StatelessWidget {
  const _MarkedIcon(this.icon, this.mark);

  final IconData icon;
  final IconData mark;

  @override
  Widget build(BuildContext context) {
    final color = IconTheme.of(context).color;
    // The mark sits on what is behind the button, so it cuts cleanly into the icon.
    final behind = Material.maybeOf(context)?.color ?? Theme.of(context).colorScheme.surface;
    return SizedBox(
      width: 26,
      height: 24,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Icon(icon, color: color),
          Positioned(
            right: -2,
            bottom: -3,
            child: DecoratedBox(
              decoration: BoxDecoration(color: behind, shape: BoxShape.circle),
              child: Padding(
                padding: const EdgeInsets.all(1),
                child: Icon(mark, size: 12, color: _markColor(mark) ?? color),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The buttons of a search result: online to the library, online to a playlist,
/// download to a playlist, download.
class ResultActions extends StatelessWidget {
  const ResultActions({
    super.key,
    required this.hit,
    required this.onDevice,
    required this.online,
    required this.onPlaylist,
  });

  final SearchHit hit;
  final bool onDevice;
  final bool online;
  final bool onPlaylist;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        OnlineLibraryButton(hit: hit, onDevice: onDevice, online: online),
        OnlinePlaylistButton(hit: hit, onDevice: onDevice, onPlaylist: onPlaylist),
        Container(
          width: 1,
          height: 20,
          margin: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
          color: AppColors.outlineStrong,
        ),
        DownloadButton(hit: hit, onDevice: onDevice, online: online),
        ToPlaylistButton(hit: hit, onDevice: onDevice, online: online, onPlaylist: onPlaylist),
      ],
    );
  }
}

/// Every button of a result is the same square, so the gaps between them are even.
const _side = 44.0;
final _square = IconButton.styleFrom(
  fixedSize: const Size.square(_side),
  minimumSize: const Size.square(_side),
  padding: EdgeInsets.zero,
  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
);

/// A state shown in a button's place (progress, done), the same size as the buttons.
class _Slot extends StatelessWidget {
  const _Slot({required this.tooltip, required this.child});

  final String tooltip;
  final Widget child;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: SizedBox.square(
      dimension: _side,
      child: Center(child: child),
    ),
  );
}

/// "Dodaj do Biblioteki (online)": in the library without downloading.
class OnlineLibraryButton extends StatelessWidget {
  const OnlineLibraryButton({super.key, required this.hit, required this.onDevice, required this.online});

  final SearchHit hit;
  final bool onDevice;
  final bool online;

  @override
  Widget build(BuildContext context) {
    final downloads = Services.of(context).downloads;
    return ListenableBuilder(
      listenable: downloads,
      builder: (context, _) {
        if (onDevice) {
          return IconButton(
            style: _square,
            tooltip: online ? l10n.inLibraryOnline : l10n.inLibrary,
            icon: Icon(Icons.library_add_check, color: online ? AppColors.online : AppColors.accent),
            onPressed: () => ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(online ? l10n.alreadyInLibraryOnline : l10n.alreadyInLibrary))),
          );
        }
        if (downloads.isAddingOnline(hit.trackId)) return const _Busy();
        return IconButton(
          style: _square,
          tooltip: l10n.addToLibraryNoDownload,
          icon: const _MarkedIcon(Icons.library_add_outlined, Icons.cloud),
          onPressed: () => downloads.addHitsOnline([hit]),
        );
      },
    );
  }
}

/// "Dodaj do playlisty (online)": adds to the playlist chosen in Szukaj (asked for the
/// first time) without downloading.
class OnlinePlaylistButton extends StatelessWidget {
  const OnlinePlaylistButton({super.key, required this.hit, required this.onDevice, required this.onPlaylist});

  final SearchHit hit;
  final bool onDevice;
  final bool onPlaylist;

  @override
  Widget build(BuildContext context) {
    final downloads = Services.of(context).downloads;
    return ListenableBuilder(
      listenable: downloads,
      builder: (context, _) {
        final target = downloads.target;
        if (onPlaylist && target != null) return _OnTarget(name: target.name);
        if (downloads.isAddingOnline(hit.trackId)) return const _Busy();
        return IconButton(
          style: _square,
          tooltip: target == null ? l10n.addToAPlaylistOnline : l10n.addToNamedOnline(target.name),
          icon: const _MarkedIcon(Icons.playlist_add, Icons.cloud),
          onPressed: () async {
            final playlist = await downloadTarget(context);
            if (playlist == null || !context.mounted) return;
            if (onDevice) {
              await _addHere(context, playlist, hit);
            } else {
              await downloads.addHitsOnline([hit], playlist: playlist);
            }
          },
        );
      },
    );
  }
}

/// Add a track that is already in the library to a playlist, and say so.
Future<void> _addHere(BuildContext context, PlaylistTarget playlist, SearchHit hit) async {
  final messenger = ScaffoldMessenger.of(context);
  final result = await Services.of(context).downloads.addToPlaylist?.call(playlist.id, hit.trackId);
  messenger.showSnackBar(
    SnackBar(
      content: Text(
        result == null
            ? l10n.playlistGoneNamed(playlist.name)
            : result.added
            ? l10n.addedHit(result.name, hit.title)
            : l10n.songInPlaylistNamed(result.name),
      ),
    ),
  );
}

/// Green check: the track is on the playlist chosen in Szukaj.
class _OnTarget extends StatelessWidget {
  const _OnTarget({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) => IconButton(
    style: _square,
    tooltip: l10n.isOn(name),
    icon: Icon(Icons.playlist_add_check, color: AppColors.accent),
    onPressed: () => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.songAlreadyOn(name)))),
  );
}

class _Busy extends StatelessWidget {
  const _Busy();

  @override
  Widget build(BuildContext context) => const SizedBox.square(
    dimension: _side,
    child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5))),
  );
}

/// ⋮ of a search result: listen online now or next.
class _ResultMenu extends StatelessWidget {
  const _ResultMenu({required this.hit});

  final SearchHit hit;

  @override
  Widget build(BuildContext context) {
    final services = Services.of(context);
    return PopupMenuButton<String>(
      tooltip: l10n.more,
      icon: const Icon(Icons.more_vert),
      style: _square,
      enabled: services.connection.isOnline,
      onSelected: (action) => playHitOnline(context, hit, next: action == 'next'),
      itemBuilder: (context) => [
        PopupMenuItem(
          value: 'play',
          child: ListTile(leading: Icon(Icons.play_arrow_rounded), title: Text(l10n.listenOnline)),
        ),
        PopupMenuItem(
          value: 'next',
          child: ListTile(leading: Icon(Icons.playlist_play), title: Text(l10n.playNext)),
        ),
      ],
    );
  }
}

/// The playlist chosen in Szukaj, or ask for one first (and keep it). The playlist
/// buttons of every result add to it straight away, downloading or online.
Future<PlaylistTarget?> downloadTarget(BuildContext context) async {
  final downloads = Services.of(context).downloads;
  if (downloads.target != null) return downloads.target;
  final chosen = await choosePlaylist(context, l10n.addingPlaylistTitle);
  if (chosen != null) downloads.target = chosen;
  return chosen;
}

/// Over the results: which playlist the playlist buttons add to; tap to change, ✕ to forget.
class _TargetChip extends StatelessWidget {
  const _TargetChip();

  @override
  Widget build(BuildContext context) {
    final downloads = Services.of(context).downloads;
    Future<void> change() async {
      final chosen = await choosePlaylist(context, l10n.addingPlaylistTitle);
      if (chosen != null) downloads.target = chosen;
    }

    return ListenableBuilder(
      listenable: downloads,
      builder: (context, _) {
        final target = downloads.target;
        return Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.md, 0, AppSpace.md, AppSpace.xxs),
          child: Align(
            alignment: Alignment.centerLeft,
            child: SeeThroughChips(
              child: target == null
                ? ActionChip(
                    avatar: const Icon(Icons.playlist_add, size: AppSize.iconSm),
                    label: Text(l10n.choosePlaylistForClicks),
                    tooltip: l10n.choosePlaylistTooltip,
                    onPressed: change,
                  )
                : InputChip(
                    avatar: const Icon(Icons.queue_music, size: AppSize.iconSm),
                    label: Text(l10n.addingToNamed(target.name), overflow: TextOverflow.ellipsis),
                    tooltip: l10n.changePlaylist,
                    onPressed: change,
                    deleteButtonTooltipMessage: l10n.stopAddingToPlaylist,
                    onDeleted: () => downloads.target = null,
                  ),
            ),
          ),
        );
      },
    );
  }
}

/// "Pobierz do playlisty": downloads the track and adds it to the chosen playlist; a
/// downloaded track is added straight away, an online one is downloaded and added.
class ToPlaylistButton extends StatelessWidget {
  const ToPlaylistButton({
    super.key,
    required this.hit,
    required this.onDevice,
    this.online = false,
    this.onPlaylist = false,
  });

  final SearchHit hit;
  final bool onDevice;
  final bool online;

  /// Already on the chosen playlist: the button turns into a green check.
  final bool onPlaylist;

  @override
  Widget build(BuildContext context) {
    final services = Services.of(context);
    final downloads = services.downloads;
    return ListenableBuilder(
      listenable: downloads,
      builder: (context, _) {
        final task = downloads.taskFor(hit.trackId);
        final target = downloads.target;
        if (onPlaylist && target != null && !online) return _OnTarget(name: target.name);
        if (task != null && task.isActive && task.playlist != null) {
          return _Slot(
            tooltip: l10n.willGoTo(task.playlist!.name),
            child: const Icon(Icons.playlist_add_check, color: AppColors.textMuted),
          );
        }
        final here = (onDevice && !online) || task?.phase == DownloadPhase.done;
        return IconButton(
          style: _square,
          tooltip: target == null
              ? (here ? l10n.addToPlaylistDots : l10n.downloadToPlaylistDots)
              : (here ? l10n.addToNamed(target.name) : l10n.downloadToNamed(target.name)),
          icon: const _MarkedIcon(Icons.playlist_add, Icons.download),
          onPressed: () async {
            final playlist = await downloadTarget(context);
            if (playlist == null || !context.mounted) return;
            if (here) {
              await _addHere(context, playlist, hit);
            } else if (online) {
              final track = await services.db.trackById(hit.trackId);
              if (track != null) unawaited(downloads.downloadOnline(track));
              if (context.mounted) await _addHere(context, playlist, hit);
            } else {
              unawaited(downloads.addHit(hit, playlist: playlist));
            }
          },
        );
      },
    );
  }
}

/// "Dodaj do Biblioteki i pobierz" → progress → done, following the download manager.
class DownloadButton extends StatelessWidget {
  const DownloadButton({super.key, required this.hit, required this.onDevice, this.online = false, this.onPressed});

  final SearchHit hit;
  final bool onDevice;

  /// In the library for listening online: the button downloads it.
  final bool online;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final downloads = Services.of(context).downloads;
    return ListenableBuilder(
      listenable: downloads,
      builder: (context, _) {
        final task = downloads.taskFor(hit.trackId);
        if ((onDevice && !online) || task?.phase == DownloadPhase.done) {
          return _Slot(
            tooltip: l10n.downloadedInLibrary,
            child: Icon(Icons.download_done, color: AppColors.accent),
          );
        }
        if (task != null && task.isActive) {
          return _Slot(
            tooltip: task.label,
            child: SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                value: task.phase == DownloadPhase.starting || task.phase == DownloadPhase.queued
                    ? null
                    : overallProgress(task),
              ),
            ),
          );
        }
        Future<void> downloadOnline() async {
          final track = await Services.of(context).db.trackById(hit.trackId);
          if (track != null) await downloads.downloadOnline(track);
        }

        final action = onPressed ?? (online ? downloadOnline : () => downloads.addHit(hit));
        if (task?.phase == DownloadPhase.failed) {
          return IconButton(
            style: _square,
            tooltip: l10n.retryDownload(task!.error ?? l10n.didNotWork),
            icon: const Icon(Icons.refresh, color: AppColors.warning),
            onPressed: action,
          );
        }
        return IconButton(
          style: _square,
          tooltip: online
              ? l10n.downloadOnlineOnly
              : hit.inLibrary
              ? l10n.downloadToDevice
              : l10n.addAndDownload,
          icon: const _MarkedIcon(Icons.library_add_outlined, Icons.download),
          onPressed: action,
        );
      },
    );
  }
}

/// Spotify link → show the track and the YouTube Music candidates; download the one the user picks.
Future<void> showSpotifyMatch(BuildContext context, String link) async {
  final services = Services.of(context);
  final api = services.connection.api;
  if (api == null) return;
  await showModalBottomSheet<void>(
    useRootNavigator: true,
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => FractionallySizedBox(
      heightFactor: 0.85,
      child: FutureBuilder<SpotifyMatch>(
        future: api.spotifyMatch(link),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            final error = snapshot.error;
            return _Hint(icon: Icons.error_outline, text: friendlyError(error!));
          }
          final match = snapshot.data;
          if (match == null) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: AppSpace.md),
                  Text(l10n.spotifyReading),
                ],
              ),
            );
          }
          final spotify = match.spotify;
          return ListView(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
            children: [
              Text(l10n.spotifySong, style: Theme.of(context).textTheme.labelLarge),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: NetworkCover(url: spotify.thumbnail, size: 56),
                title: Text(spotify.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(
                  [if (spotify.artist != null) spotify.artist!, formatDuration(spotify.duration)].join(' · '),
                ),
              ),
              const Divider(),
              Text(l10n.isThisTheSong, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: AppSpace.xs),
              if (match.candidates.isEmpty) Text(l10n.notOnYtMusic),
              for (final candidate in match.candidates)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: NetworkCover(url: candidate.thumbnail, size: 52),
                  title: Text(candidate.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        [
                          if (candidate.artist != null) candidate.artist!,
                          formatDuration(candidate.duration),
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      _MatchBadge(score: candidate.score ?? 0),
                    ],
                  ),
                  isThreeLine: true,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: l10n.downloadToPlaylist,
                        icon: const Icon(Icons.playlist_add),
                        onPressed: () async {
                          final navigator = Navigator.of(context);
                          final playlist = await downloadTarget(context);
                          if (playlist == null) return;
                          unawaited(services.downloads.addSpotifyChoice(spotify, candidate, playlist: playlist));
                          navigator.pop();
                        },
                      ),
                      FilledButton.tonal(
                        onPressed: () {
                          services.downloads.addSpotifyChoice(spotify, candidate);
                          Navigator.of(context).pop();
                        },
                        child: Text(l10n.download),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: AppSpace.md),
            ],
          );
        },
      ),
    ),
  );
}

class _MatchBadge extends StatelessWidget {
  const _MatchBadge({required this.score});

  final double score;

  @override
  Widget build(BuildContext context) {
    final (label, color) = score >= 0.85
        ? (l10n.matchSure, AppColors.accent)
        : score >= 0.6
        ? (l10n.matchPossible, AppColors.caution)
        : (l10n.matchWeak, AppColors.warning);
    return StatusPill(text: label, color: color);
  }
}

/// Thumbnail from the internet (search results), with a quiet placeholder.
class NetworkCover extends StatelessWidget {
  const NetworkCover({super.key, required this.url, required this.size, this.wide = false, this.radius = AppRadius.sm});

  final String? url;
  final double size;
  final bool wide;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final width = wide ? size * 16 / 9 : size;
    final placeholder = Container(
      width: width,
      height: size,
      color: AppColors.surface2,
      child: Icon(Icons.music_note, size: size * 0.45, color: AppColors.accent.withValues(alpha: 0.7)),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: url == null
          ? placeholder
          : Image.network(
              url!,
              width: width,
              height: size,
              fit: BoxFit.cover,
              cacheWidth: (width * MediaQuery.devicePixelRatioOf(context)).round(),
              errorBuilder: (_, _, _) => placeholder,
            ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => EmptyState(
    icon: icon,
    text: text,
    color: icon == Icons.error_outline || icon == Icons.info_outline ? AppColors.warning : AppColors.indigo,
  );
}

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner();

  @override
  Widget build(BuildContext context) {
    final connection = Services.of(context).connection;
    return MaterialBanner(
      leading: const Icon(Icons.cloud_off),
      content: Text(l10n.onlineOnly),
      actions: [TextButton(onPressed: connection.check, child: Text(l10n.checkAgain))],
    );
  }
}

class _NotPaired extends StatelessWidget {
  const _NotPaired({required this.unauthorized});

  final bool unauthorized;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.link_off, size: 64, color: AppColors.accent),
            const SizedBox(height: AppSpace.md),
            Text(
              unauthorized ? l10n.serverRejectsDevice : l10n.connectToSearch,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpace.md),
            FilledButton.icon(
              onPressed: () => Navigator.of(context).push(ServerSetupScreen.route()),
              icon: const Icon(Icons.link),
              label: Text(l10n.connectToServer),
            ),
          ],
        ),
      ),
    );
  }
}
