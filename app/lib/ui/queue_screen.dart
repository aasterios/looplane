import 'dart:io' show Platform;

import 'package:audio_service/audio_service.dart';
import 'package:material_ui/material_ui.dart';

import '../services.dart';
import '../util/text.dart';
import 'list_parts.dart';
import 'player_extras.dart';
import 'player_widgets.dart';
import 'theme.dart';
import '../l10n/l10n.dart';
import 'top_bar.dart';

/// The play queue: drag to reorder, swipe left to remove, tap to jump.
class QueueScreen extends StatelessWidget {
  const QueueScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final player = Services.of(context).player;
    return PageFrame(
      child: Scaffold(
        appBar: AppTopBar(
          title: Text(l10n.queueTitle),
          actions: [
            IconButton(
              tooltip: l10n.saveAsPlaylist,
              icon: const Icon(Icons.playlist_add),
              onPressed: () => saveQueueAsPlaylist(context),
            ),
            const EndlessButton(),
          ],
        ),
        body: StreamBuilder<List<MediaItem>>(
          stream: player.queue,
          builder: (context, queueSnap) {
            final items = queueSnap.data ?? const <MediaItem>[];
            if (items.isEmpty) return EmptyState(icon: Icons.queue_music_rounded, text: l10n.queueEmpty);
            return StreamBuilder<PlaybackState>(
              stream: player.playbackState,
              builder: (context, stateSnap) {
                final current = stateSnap.data?.queueIndex ?? -1;
                return ReorderableListView.builder(
                  itemCount: items.length,
                  buildDefaultDragHandles: false,
                  padding: EdgeInsets.fromLTRB(AppSpace.xs, AppSpace.xxs, AppSpace.xs, AppSpace.endOf(context)),
                  proxyDecorator: (child, _, _) => Material(
                    color: AppColors.surface2,
                    borderRadius: AppRadius.mdAll,
                    elevation: 0,
                    child: DecoratedBox(
                      decoration: const BoxDecoration(borderRadius: AppRadius.mdAll, boxShadow: AppShadows.floating),
                      child: child,
                    ),
                  ),
                  onReorderItem: (oldIndex, newIndex) => player.moveQueueItem(oldIndex, newIndex),
                  itemBuilder: (context, i) {
                    final item = items[i];
                    final isCurrent = i == current;
                    // On a PC a row's grip shows while the mouse is over it; a phone always shows it.
                    final tile = GripHover(
                      key: ValueKey('tile-${item.id}'),
                      child: ListTile(
                        onTap: () => player.skipToQueueItem(i),
                        selected: isCurrent,
                        selectedTileColor: AppColors.surface1,
                        leading: TrackCover(
                          path: coverPathOf(item),
                          playing: isCurrent,
                          title: item.title,
                          seed: item.artist,
                        ),
                        title: Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: isCurrent ? TextStyle(color: AppColors.accent, fontWeight: FontWeight.w600) : null,
                        ),
                        subtitle: Text(
                          [if (item.artist != null) item.artist!, formatDuration(item.duration)].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // A PC has no swipe: ✕ shows with the grip while the mouse is over the row.
                            if (!isCurrent && !Platform.isAndroid)
                              _RemoveButton(onPressed: () => player.removeQueueItemAt(i)),
                            ReorderableDragStartListener(index: i, child: const DragGrip()),
                          ],
                        ),
                      ),
                    );
                    if (isCurrent) return KeyedSubtree(key: ValueKey(item.id), child: tile);
                    return Dismissible(
                      key: ValueKey(item.id),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: AppSpace.lg),
                        decoration: const BoxDecoration(
                          color: AppColors.dangerContainer,
                          borderRadius: AppRadius.mdAll,
                        ),
                        child: const Icon(Icons.delete_outline, color: AppColors.danger),
                      ),
                      onDismissed: (_) => player.removeQueueItemAt(i),
                      child: tile,
                    );
                  },
                );
              },
            );
          },
        ),
      ),
    );
  }
}

/// "Remove from the queue", seen only while the mouse is over its row.
class _RemoveButton extends StatelessWidget {
  const _RemoveButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final shown = GripHover.shownOf(context) ?? true;
    return AnimatedOpacity(
      opacity: shown ? 1 : 0,
      duration: AppMotion.of(context, AppMotion.fast),
      child: IconButton(
        tooltip: l10n.removeFromQueue,
        iconSize: AppSize.iconSm,
        icon: const Icon(Icons.close),
        onPressed: onPressed,
      ),
    );
  }
}
