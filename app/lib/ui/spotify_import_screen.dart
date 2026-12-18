import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../net/server_api.dart';
import '../services.dart';
import '../util/text.dart';
import 'search_screen.dart';
import 'list_parts.dart';
import 'theme.dart';
import '../l10n/l10n.dart';
import 'top_bar.dart';

/// A Spotify playlist or album: read the track list (names only), find each track
/// on YouTube Music, let the user check the matches, then download the chosen ones.
class SpotifyImportScreen extends StatefulWidget {
  const SpotifyImportScreen({super.key, required this.link});

  final String link;

  static Route<void> route(String link) => MaterialPageRoute(builder: (_) => PageFrame(child: SpotifyImportScreen(link: link)));

  @override
  State<SpotifyImportScreen> createState() => _SpotifyImportScreenState();
}

class _Row {
  _Row(this.spotify);

  final Map<String, dynamic> spotify;
  SpotifyInfo get info => SpotifyInfo.fromJson(spotify);
  List<SearchHit>? candidates;
  SearchHit? chosen;
  bool selected = false;
  String? error;
}

/// Matches at least this sure are ticked from the start.
const kAutoSelect = 0.6;

class _SpotifyImportScreenState extends State<SpotifyImportScreen> {
  SpotifyCollection? _collection;
  final _rows = <_Row>[];
  String? _error;
  bool _matching = false;
  bool _makePlaylist = true;
  bool _cancelled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _cancelled = true;
    super.dispose();
  }

  ServerApi? get _api => Services.of(context).connection.api;

  Future<void> _load() async {
    final api = _api;
    if (api == null) {
      setState(() => _error = l10n.noServerConnection);
      return;
    }
    try {
      final collection = await api.spotifyCollection(widget.link);
      if (!mounted) return;
      setState(() {
        _collection = collection;
        _rows.addAll(collection.tracks.map(_Row.new));
        _matching = true;
      });
      // Ten at a time, so the first matches show up quickly.
      for (var i = 0; i < _rows.length && !_cancelled; i += 10) {
        final batch = _rows.sublist(i, (i + 10).clamp(0, _rows.length));
        try {
          final results = await api.spotifyMatchMany([for (final r in batch) r.spotify]);
          for (var j = 0; j < batch.length && j < results.length; j++) {
            final row = batch[j];
            row.candidates = results[j].candidates;
            row.chosen = row.candidates!.firstOrNull;
            row.selected = (row.chosen?.score ?? 0) >= kAutoSelect;
          }
        } on ApiException catch (e) {
          for (final row in batch) {
            row.candidates = const [];
            row.error = e.message;
          }
        }
        if (mounted) setState(() {});
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
    if (mounted) setState(() => _matching = false);
  }

  int get _selectedCount => _rows.where((r) => r.selected && r.chosen != null).length;

  Future<void> _download() async {
    final services = Services.of(context);
    final collection = _collection!;
    final chosen = _rows.where((r) => r.selected && r.chosen != null).toList();
    for (final row in chosen) {
      unawaited(services.downloads.addSpotifyChoice(row.info, row.chosen!, quiet: true));
    }
    String message = l10n.downloadingSongsNumber(chosen.length);
    if (_makePlaylist) {
      await services.sync.createImportedPlaylist(collection.name, [for (final r in chosen) r.chosen!.trackId]);
      message =
          l10n.downloadingIntoPlaylist(chosen.length, collection.name);
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    Navigator.of(context).pop();
  }

  Future<void> _pickCandidate(_Row row) async {
    final picked = await showModalBottomSheet<SearchHit>(
      useRootNavigator: true,
      context: context,
      showDragHandle: true,
      builder: (context) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.only(bottom: AppSpace.md),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
            child: Text(l10n.chooseVersion(row.info.title), style: Theme.of(context).textTheme.titleMedium),
          ),
          for (final c in row.candidates ?? const <SearchHit>[])
            ListTile(
              leading: NetworkCover(url: c.thumbnail, size: 48),
              title: Text(c.title, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                [if (c.artist != null) c.artist!, formatDuration(c.duration), matchLabel(c.score ?? 0)].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              selected: c.trackId == row.chosen?.trackId,
              onTap: () => Navigator.of(context).pop(c),
            ),
        ],
      ),
    );
    if (picked != null) {
      setState(() {
        row.chosen = picked;
        row.selected = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final collection = _collection;
    final matched = _rows.where((r) => r.candidates != null).length;
    final allSelected = _rows.isNotEmpty && _rows.every((r) => r.selected || r.chosen == null);
    return Scaffold(
      appBar: AppTopBar(
        title: Text(collection == null ? l10n.spotifyImport : collection.name),
        actions: [
          if (_rows.isNotEmpty)
            IconButton(
              tooltip: allSelected ? l10n.deselectAll : l10n.selectAll,
              icon: Icon(allSelected ? Icons.deselect : Icons.select_all),
              onPressed: () => setState(() {
                for (final r in _rows) {
                  r.selected = !allSelected && r.chosen != null;
                }
              }),
            ),
        ],
      ),
      body: _error != null
          ? ErrorState(text: _error!)
          : collection == null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [CircularProgressIndicator(), SizedBox(height: AppSpace.md), Text(l10n.spotifyReadingList)],
              ),
            )
          : ListView.builder(
              padding: EdgeInsets.fromLTRB(AppSpace.xs, 0, AppSpace.xs, AppSpace.endOf(context, AppSpace.lg)),
              itemCount: _rows.length + 1,
              itemBuilder: (context, i) => i == 0 ? _header(collection, matched) : _tile(_rows[i - 1]),
            ),
      bottomNavigationBar: collection == null || _rows.isEmpty
          ? null
          : SafeArea(
              child: Container(
                margin: const EdgeInsets.fromLTRB(AppSpace.xs, 0, AppSpace.xs, AppSpace.xs),
                padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xxs, AppSpace.md, AppSpace.sm),
                decoration: BoxDecoration(
                  color: AppColors.surface1,
                  borderRadius: AppRadius.lgAll,
                  border: Border.all(color: AppColors.outline),
                  boxShadow: AppShadows.floating,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.createNamedPlaylist(collection.name)),
                      value: _makePlaylist,
                      onChanged: (v) => setState(() => _makePlaylist = v),
                    ),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _selectedCount == 0 ? null : _download,
                        icon: const Icon(Icons.download),
                        label: Text(l10n.downloadSelectedCount(_selectedCount)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _header(SpotifyCollection collection, int matched) => Padding(
    padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, AppSpace.xs),
    child: Row(
      children: [
        DecoratedBox(
          decoration: const BoxDecoration(borderRadius: AppRadius.mdAll, boxShadow: AppShadows.raised),
          child: NetworkCover(url: collection.image, size: 112, radius: AppRadius.md),
        ),
        const SizedBox(width: AppSpace.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(collection.isAlbum ? l10n.albumWord : l10n.playlistWord,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(color: AppColors.textMuted)),
              Text(collection.name, style: Theme.of(context).textTheme.headlineSmall, maxLines: 2),
              if (collection.owner != null)
                Text(collection.owner!,
                    maxLines: 1, style: Theme.of(context).textTheme.titleSmall?.copyWith(color: AppColors.textMuted)),
              const SizedBox(height: AppSpace.xxs),
              Text(
                _matching
                    ? l10n.searchingYtMusic(matched, _rows.length)
                    : l10n.matchedSummary(_rows.length),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              if (_matching) const Padding(padding: EdgeInsets.only(top: AppSpace.xs), child: LinearProgressIndicator()),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _tile(_Row row) {
    final info = row.info;
    final chosen = row.chosen;
    final subtitle = row.candidates == null
        ? Text([if (info.artist != null) info.artist!, formatDuration(info.duration)].join(' · '))
        : chosen == null
        ? Text(row.error ?? l10n.notFoundYtMusic, style: const TextStyle(color: AppColors.warning))
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '→ ${chosen.title}${chosen.artist != null ? ' · ${chosen.artist}' : ''}'
                ' · ${formatDuration(chosen.duration)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              StatusPill(
                text: chosen.inLibrary ? l10n.alreadyThere : matchLabel(chosen.score ?? 0),
                color: matchColor(chosen.score ?? 0),
              ),
            ],
          );
    return ListTile(
      leading: Checkbox(
        value: row.selected,
        onChanged: chosen == null ? null : (v) => setState(() => row.selected = v ?? false),
      ),
      title: Text(
        '${info.title}${info.artist != null ? ' — ${info.artist}' : ''}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: subtitle,
      isThreeLine: chosen != null,
      trailing: (row.candidates?.length ?? 0) > 1
          ? IconButton(tooltip: l10n.otherVersion, icon: const Icon(Icons.swap_horiz), onPressed: () => _pickCandidate(row))
          : null,
      onTap: chosen == null ? null : () => setState(() => row.selected = !row.selected),
    );
  }
}

String matchLabel(double score) => score >= 0.85
    ? l10n.matchSure
    : score >= kAutoSelect
    ? l10n.matchPossible
    : l10n.matchWeak;

Color matchColor(double score) => score >= 0.85
    ? AppColors.accent
    : score >= kAutoSelect
    ? AppColors.caution
    : AppColors.warning;
