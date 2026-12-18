import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../services.dart';
import 'history_screen.dart';
import 'list_parts.dart';
import 'playlist_screen.dart';
import 'podcasts_screen.dart';
import 'theme.dart';
import 'track_actions.dart';
import '../l10n/l10n.dart';
import 'top_bar.dart';

class PlaylistsScreen extends StatelessWidget {
  const PlaylistsScreen({super.key});

  Future<void> _create(BuildContext context) async {
    final services = Services.of(context);
    final navigator = Navigator.of(context);
    final name = await askPlaylistName(context);
    if (name == null) return;
    final id = await services.sync.createPlaylist(name);
    await navigator.push(PlaylistScreen.route(id, addRightAway: true));
  }

  @override
  Widget build(BuildContext context) {
    final services = Services.of(context);
    return PageFrame(
      child: Scaffold(
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _create(context),
          icon: const Icon(Icons.add),
          label: Text(l10n.newPlaylist),
        ),
        body: HidingTopBar(
          bar: AppTopBar(
            icon: Icons.queue_music,
            title: Text(l10n.navPlaylists),
            subtitle: StreamBuilder<List<(PlaylistRow, int)>>(
              stream: services.db.watchPlaylistsWithCounts(),
              builder: (context, snap) => Text(snap.data == null ? '' : l10n.playlistCount(snap.data!.length)),
            ),
          ),
          child: StreamBuilder<Map<String, ({int count, int bytes})>>(
          stream: services.db.watchMissingFiles(),
          builder: (context, missingSnap) => StreamBuilder<List<(PlaylistRow, int)>>(
            stream: services.db.watchPlaylistsWithCounts(),
            builder: (context, snap) {
              final missing = missingSnap.data ?? const <String, ({int count, int bytes})>{};
              final shared = services.sync.engine.sharedFolder;
              String onDevice(String id, int count) {
                final m = missing[id]?.count ?? 0;
                return shared || m == 0 || count == 0
                    ? tracksCount(count)
                    : l10n.onDeviceCount(tracksCount(count), count - m, count);
              }

              final rows = snap.data ?? const [];
              final favorites = rows.where((r) => r.$1.id == kFavoritesId).firstOrNull;
              final others = rows.where((r) => r.$1.id != kFavoritesId).toList();
              return ListView(
                padding: EdgeInsets.fromLTRB(AppSpace.xs, MediaQuery.paddingOf(context).top, AppSpace.xs, AppSpace.endOf(context)),
                children: [
                  _Tile(
                    icon: Icons.favorite,
                    gradient: [AppColors.accent, AppColors.indigo],
                    title: l10n.favorites,
                    subtitle: onDevice(kFavoritesId, favorites?.$2 ?? 0),
                    onTap: () => Navigator.of(context).push(PlaylistScreen.route(kFavoritesId)),
                    trailing: PlaylistDownloadButton(
                      playlistId: kFavoritesId,
                      name: l10n.favorites,
                      total: favorites?.$2 ?? 0,
                      missing: missing[kFavoritesId]?.count ?? 0,
                      missingBytes: missing[kFavoritesId]?.bytes ?? 0,
                    ),
                  ),
                  _Tile(
                    icon: Icons.history,
                    title: l10n.listeningHistory,
                    subtitle: l10n.historySubtitle,
                    onTap: () => Navigator.of(context).push(HistoryScreen.route()),
                  ),
                  _Tile(
                    icon: Icons.podcasts,
                    title: l10n.podcasts,
                    subtitle: l10n.podcastsSubtitle,
                    onTap: () => Navigator.of(context).push(PodcastsScreen.route()),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xs),
                    child: Divider(),
                  ),
                  if (others.isEmpty)
                    Padding(
                      padding: EdgeInsets.all(AppSpace.lg),
                      child: Column(
                        children: [
                          Icon(Icons.playlist_add_rounded, size: 40, color: AppColors.indigo),
                          SizedBox(height: AppSpace.sm),
                          Text(
                            l10n.noPlaylists,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppColors.textMuted),
                          ),
                        ],
                      ),
                    ),
                  for (final (p, count) in others)
                    _Tile(
                      icon: Icons.queue_music,
                      seed: p.id,
                      title: p.name,
                      subtitle: onDevice(p.id, count),
                      onTap: () => Navigator.of(context).push(PlaylistScreen.route(p.id)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PlaylistDownloadButton(
                            playlistId: p.id,
                            name: p.name,
                            total: count,
                            missing: missing[p.id]?.count ?? 0,
                            missingBytes: missing[p.id]?.bytes ?? 0,
                          ),
                          PlaylistMenuButton(playlist: p),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing,
    this.seed,
    this.gradient,
  });

  final IconData icon;
  final String? seed;
  final List<Color>? gradient;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: IconTile(icon: icon, seed: seed, gradient: gradient),
    title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
    subtitle: Text(subtitle),
    trailing: trailing,
    onTap: onTap,
  );
}

/// Rename, duplicate or delete a playlist.
class PlaylistMenuButton extends StatelessWidget {
  const PlaylistMenuButton({super.key, required this.playlist, this.afterDelete, this.onSelectSeveral});

  final PlaylistRow playlist;
  final VoidCallback? afterDelete;

  /// Shown as "Select several" when set (on the playlist's own page).
  final VoidCallback? onSelectSeveral;

  @override
  Widget build(BuildContext context) {
    final sync = Services.of(context).sync;
    final error = Theme.of(context).colorScheme.error;
    return PopupMenuButton<String>(
      tooltip: l10n.more,
      onSelected: (action) async {
        final messenger = ScaffoldMessenger.of(context);
        switch (action) {
          case 'select':
            onSelectSeveral?.call();
          case 'offline':
            final why = await sync.removePlaylistFromDevice(playlist.id);
            messenger.showSnackBar(
              SnackBar(
                content: Text(
                  why ??
                      l10n.removeFilesText(playlist.name),
                ),
              ),
            );
          case 'rename':
            final name = await askPlaylistName(context, title: l10n.rename, initial: playlist.name);
            if (name != null) await sync.renamePlaylist(playlist.id, name);
          case 'copy':
            await sync.duplicatePlaylist(playlist.id);
            messenger.showSnackBar(SnackBar(content: Text(l10n.copyMade(playlist.name))));
          case 'delete':
            if (!context.mounted) return;
            final ok = await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: Text(l10n.deletePlaylistTitle),
                content: Text(
                  l10n.deletePlaylistText(playlist.name),
                ),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cancel)),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
                    onPressed: () => Navigator.pop(context, true),
                    child: Text(l10n.delete),
                  ),
                ],
              ),
            );
            if (ok != true) return;
            await sync.deletePlaylist(playlist.id);
            messenger.showSnackBar(SnackBar(content: Text(l10n.playlistDeleted(playlist.name))));
            afterDelete?.call();
        }
      },
      itemBuilder: (context) => [
        if (onSelectSeveral != null)
          PopupMenuItem(
            value: 'select',
            child: ListTile(leading: const Icon(Icons.checklist), title: Text(l10n.selectSeveral)),
          ),
        if (playlist.id != kFavoritesId)
          PopupMenuItem(
            value: 'rename',
            child: ListTile(leading: Icon(Icons.edit), title: Text(l10n.rename)),
          ),
        PopupMenuItem(
          value: 'copy',
          child: ListTile(leading: Icon(Icons.copy), title: Text(l10n.makeCopy)),
        ),
        if (!sync.engine.sharedFolder)
          PopupMenuItem(
            value: 'offline',
            child: ListTile(leading: Icon(Icons.file_download_off_outlined), title: Text(l10n.removeFromDevice)),
          ),
        if (playlist.id != kFavoritesId)
          PopupMenuItem(
            value: 'delete',
            child: ListTile(
              leading: Icon(Icons.delete_outline, color: error),
              title: Text(l10n.deletePlaylist, style: TextStyle(color: error)),
            ),
          ),
      ],
    );
  }
}
