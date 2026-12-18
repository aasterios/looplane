import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../net/downloads.dart';
import '../net/server_api.dart';
import '../services.dart';
import '../util/text.dart';
import 'search_screen.dart';
import 'list_parts.dart';
import 'theme.dart';
import 'track_actions.dart';
import '../l10n/l10n.dart';
import 'top_bar.dart';

String _date(int? ms) {
  if (ms == null) return '';
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return l10n.dateNumeric(d.day, d.month.toString().padLeft(2, '0'), d.year);
}

String _episodeCount(int n) => l10n.episodeCount(n);

Widget _message(BuildContext context, IconData icon, String text, {Widget? action}) => EmptyState(
  icon: icon,
  text: text,
  action: action,
  color: icon == Icons.cloud_off ? AppColors.warning : AppColors.indigo,
);

/// Podcast subscriptions. They live on the server, which checks the feeds every hour
/// and downloads new episodes; the episodes then sync like any other track.
class PodcastsScreen extends StatefulWidget {
  const PodcastsScreen({super.key});

  static Route<void> route() => MaterialPageRoute(builder: (_) => const PageFrame(child: PodcastsScreen()));

  @override
  State<PodcastsScreen> createState() => _PodcastsScreenState();
}

class _PodcastsScreenState extends State<PodcastsScreen> {
  List<Podcast>? _podcasts;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final api = Services.of(context).connection.api;
    if (api == null) {
      setState(
        () => _error =
            l10n.podcastsNeedServer,
      );
      return;
    }
    try {
      final list = await api.podcasts();
      if (mounted) {
        setState(() {
          _podcasts = list;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _add() async {
    final added = await Navigator.of(context).push(AddPodcastScreen.route());
    if (added != null && mounted) {
      await _load();
      if (mounted) await Navigator.of(context).push(PodcastScreen.route(added));
      if (mounted) await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final podcasts = _podcasts;
    return Scaffold(
      appBar: AppTopBar(title: Text(l10n.podcasts)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _error != null && podcasts == null ? null : _add,
        icon: const Icon(Icons.add),
        label: Text(l10n.addPodcast),
      ),
      body: _error != null
          ? _message(
              context,
              Icons.cloud_off,
              _error!,
              action: OutlinedButton(onPressed: _load, child: Text(l10n.tryAgain)),
            )
          : podcasts == null
          ? const SkeletonList()
          : podcasts.isEmpty
          ? _message(
              context,
              Icons.podcasts,
              l10n.noPodcasts,
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: EdgeInsets.fromLTRB(AppSpace.xs, 0, AppSpace.xs, AppSpace.endOf(context)),
                children: [
                  for (final p in podcasts)
                    ListTile(
                      leading: NetworkCover(url: p.imageUrl, size: AppSize.coverMd),
                      title: Text(p.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(
                        [
                          _episodeCount(p.episodes),
                          l10n.downloadedCount(p.downloaded),
                          if (p.latestAtMs != null) l10n.latestOn(_date(p.latestAtMs)),
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: p.lastError != null
                          ? Tooltip(
                              message: p.lastError!,
                              child: const Icon(Icons.warning_amber, color: AppColors.warning),
                            )
                          : (p.autoDownload
                                ? Tooltip(
                                    message: l10n.autoDownloads,
                                    child: Icon(Icons.autorenew),
                                  )
                                : null),
                      onTap: () async {
                        await Navigator.of(context).push(PodcastScreen.route(p));
                        if (mounted) await _load();
                      },
                    ),
                ],
              ),
            ),
    );
  }
}

/// Find a podcast by name (Apple Podcasts directory) or paste its RSS address.
class AddPodcastScreen extends StatefulWidget {
  const AddPodcastScreen({super.key});

  static Route<Podcast> route() => MaterialPageRoute(builder: (_) => const PageFrame(child: AddPodcastScreen()));

  @override
  State<AddPodcastScreen> createState() => _AddPodcastScreenState();
}

class _AddPodcastScreenState extends State<AddPodcastScreen> {
  final _text = TextEditingController();
  List<PodcastHit>? _results;
  bool _busy = false;
  String? _error;
  bool _autoDownload = true;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  bool get _isUrl => RegExp(r'^https?://', caseSensitive: false).hasMatch(_text.text.trim());

  Future<void> _submit() async {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    if (_isUrl) return _subscribe(text);
    final api = Services.of(context).connection.api;
    if (api == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final results = await api.searchPodcasts(text);
      if (mounted) setState(() => _results = results);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _subscribe(String feedUrl) async {
    final api = Services.of(context).connection.api;
    if (api == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final podcast = await api.subscribe(feedUrl, autoDownload: _autoDownload);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _autoDownload
                ? l10n.followingDownloading(podcast.title)
                : l10n.following(podcast.title),
          ),
        ),
      );
      Navigator.of(context).pop(podcast);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    }
  }

  Future<void> _paste() async {
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text?.trim();
    if (text == null || text.isEmpty) return;
    setState(() => _text.text = text);
  }

  @override
  Widget build(BuildContext context) {
    final results = _results;
    return Scaffold(
      appBar: AppTopBar(title: Text(l10n.addPodcast)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, 0),
            child: TextField(
              controller: _text,
              autofocus: true,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _submit(),
              textInputAction: TextInputAction.search,
              decoration: searchDecoration(
                hint: l10n.podcastHint,
                prefixIcon: Icon(_isUrl ? Icons.rss_feed : Icons.search),
                suffixIcon: IconButton(tooltip: l10n.paste, icon: const Icon(Icons.content_paste), onPressed: _paste),
              ),
            ),
          ),
          SwitchListTile(
            title: Text(l10n.autoDownloadEpisodes),
            subtitle: Text(l10n.checksHourly),
            value: _autoDownload,
            onChanged: (v) => setState(() => _autoDownload = v),
          ),
          if (_isUrl)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _busy ? null : _submit,
                  icon: const Icon(Icons.rss_feed),
                  label: Text(l10n.followFeed),
                ),
              ),
            ),
          if (_busy) const LinearProgressIndicator(),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.all(AppSpace.md),
              child: Text(_error!, style: const TextStyle(color: AppColors.warning)),
            ),
          Expanded(
            child: results == null
                ? const SizedBox.shrink()
                : results.isEmpty
                ? _message(context, Icons.search_off, l10n.nothingFoundPodcast)
                : ListView(
                    padding: EdgeInsets.fromLTRB(AppSpace.xs, 0, AppSpace.xs, AppSpace.endOf(context, AppSpace.lg)),
                    children: [
                      for (final hit in results)
                        ListTile(
                          leading: NetworkCover(url: hit.imageUrl, size: AppSize.coverMd),
                          title: Text(hit.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Text(
                            [
                              if (hit.author != null) hit.author!,
                              if (hit.episodes != null) _episodeCount(hit.episodes!),
                            ].join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: FilledButton.tonal(
                            onPressed: _busy ? null : () => _subscribe(hit.feedUrl),
                            child: Text(l10n.follow),
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

/// One podcast: its episodes, with download and play buttons.
class PodcastScreen extends StatefulWidget {
  const PodcastScreen({super.key, required this.podcast});

  final Podcast podcast;

  static Route<void> route(Podcast podcast) => MaterialPageRoute(builder: (_) => PageFrame(child: PodcastScreen(podcast: podcast)));

  @override
  State<PodcastScreen> createState() => _PodcastScreenState();
}

class _PodcastScreenState extends State<PodcastScreen> {
  late Podcast _podcast = widget.podcast;
  List<PodcastEpisode>? _episodes;
  String? _error;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  ServerApi? get _api => Services.of(context).connection.api;

  Future<void> _load() async {
    final api = _api;
    if (api == null) {
      setState(() => _error = l10n.noServerConnection);
      return;
    }
    try {
      final (podcast, episodes) = await api.episodes(_podcast.id);
      if (mounted) {
        setState(() {
          _podcast = podcast;
          _episodes = episodes;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _refresh() async {
    final api = _api;
    if (api == null) return;
    setState(() => _refreshing = true);
    try {
      final found = await api.refreshPodcast(_podcast.id);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(found == 0 ? l10n.noNewEpisodes : l10n.newEpisodes(found))));
      }
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
    if (mounted) setState(() => _refreshing = false);
  }

  Future<void> _setAuto(bool on) async {
    final api = _api;
    if (api == null) return;
    try {
      final podcast = await api.setAutoDownload(_podcast.id, on);
      if (mounted) setState(() => _podcast = podcast);
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _unsubscribe() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.unfollowTitle),
        content: Text(l10n.unfollowText(_podcast.title)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cancel)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(l10n.stopFollowing)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await _api?.unsubscribe(_podcast.id);
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _play(PodcastEpisode episode) async {
    final services = Services.of(context);
    final track = await services.db.trackById(episode.trackId);
    if (!mounted) return;
    if (track == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.episodeNotHere)),
      );
      return;
    }
    playList(context, [track]);
  }

  @override
  Widget build(BuildContext context) {
    final services = Services.of(context);
    final episodes = _episodes;
    return Scaffold(
      appBar: AppTopBar(
        title: Text(_podcast.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: l10n.checkEpisodes,
            icon: const Icon(Icons.refresh),
            onPressed: _refreshing ? null : _refresh,
          ),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'unsubscribe') _unsubscribe();
              if (v == 'copy') {
                Clipboard.setData(ClipboardData(text: _podcast.feedUrl));
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.rssCopied)));
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'copy',
                child: ListTile(leading: Icon(Icons.rss_feed), title: Text(l10n.copyRss)),
              ),
              PopupMenuItem(
                value: 'unsubscribe',
                child: ListTile(leading: Icon(Icons.remove_circle_outline), title: Text(l10n.stopFollowing)),
              ),
            ],
          ),
        ],
      ),
      body: _error != null && episodes == null
          ? _message(context, Icons.cloud_off, _error!)
          : episodes == null
          ? const SkeletonList()
          : RefreshIndicator(
              onRefresh: _refresh,
              child: ListenableBuilder(
                listenable: services.downloads,
                builder: (context, _) => ListView.builder(
                  padding: EdgeInsets.fromLTRB(AppSpace.xs, 0, AppSpace.xs, AppSpace.endOf(context)),
                  itemCount: episodes.length + 1,
                  itemBuilder: (context, i) => i == 0 ? _header() : _episodeTile(services.downloads, episodes[i - 1]),
                ),
              ),
            ),
    );
  }

  Widget _header() => Padding(
    padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DecoratedBox(
              decoration: const BoxDecoration(borderRadius: AppRadius.mdAll, boxShadow: AppShadows.raised),
              child: NetworkCover(url: _podcast.imageUrl, size: 112, radius: AppRadius.md),
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_podcast.title, style: Theme.of(context).textTheme.headlineSmall, maxLines: 3),
                  const SizedBox(height: AppSpace.xxs),
                  if (_podcast.author != null)
                    Text(_podcast.author!,
                        maxLines: 1, style: Theme.of(context).textTheme.titleSmall?.copyWith(color: AppColors.textMuted)),
                  const SizedBox(height: AppSpace.xxs),
                  Text(
                    l10n.episodesDownloaded(_episodeCount(_podcast.episodes), _podcast.downloaded),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
        if (_podcast.description != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.xs),
            child: Text(
              _podcast.description!,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        if (_podcast.lastError != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.xs),
            child: Text(l10n.lastCheck(_podcast.lastError!), style: const TextStyle(color: AppColors.warning)),
          ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.autoDownloadEpisodes),
          value: _podcast.autoDownload,
          onChanged: _setAuto,
        ),
        const Divider(height: 1),
        const SizedBox(height: AppSpace.xs),
      ],
    ),
  );

  Widget _episodeTile(DownloadManager downloads, PodcastEpisode episode) {
    final task = downloads.taskFor(episode.trackId);
    final downloading = task != null && task.isActive;
    final inLibrary = episode.inLibrary || task?.phase == DownloadPhase.done;
    final queuedOnServer = episode.jobId != null && task == null;
    final Widget trailing;
    if (inLibrary) {
      trailing = IconButton(
        tooltip: l10n.playAction,
        icon: Icon(Icons.play_circle, color: AppColors.accent),
        onPressed: () => _play(episode),
      );
    } else if (downloading) {
      trailing = SizedBox(
        width: 28,
        height: 28,
        child: Tooltip(
          message: task.label,
          child: CircularProgressIndicator(value: task.progress > 0 ? task.progress : null),
        ),
      );
    } else if (queuedOnServer) {
      trailing = Tooltip(message: l10n.serverDownloading, child: Icon(Icons.hourglass_top));
    } else {
      trailing = IconButton(
        tooltip: task?.phase == DownloadPhase.failed ? l10n.tryAgain : l10n.download,
        icon: Icon(task?.phase == DownloadPhase.failed ? Icons.refresh : Icons.download),
        onPressed: () => unawaited(downloads.addEpisode(_podcast, episode)),
      );
    }
    return ListTile(
      title: Text(episode.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        [
          if (episode.publishedAtMs != null) _date(episode.publishedAtMs),
          if (episode.durationS != null) formatDuration(Duration(seconds: episode.durationS!)),
          if (task?.phase == DownloadPhase.failed && task?.error != null) task!.error!,
        ].join(' · '),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: trailing,
      onTap: inLibrary ? () => _play(episode) : null,
    );
  }
}
