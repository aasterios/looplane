import 'package:material_ui/material_ui.dart';

import '../net/downloads.dart';
import '../services.dart';
import 'theme.dart';
import '../l10n/l10n.dart';

/// Always-visible download icon next to the search field. Its badge counts the tracks
/// being downloaded; a tap opens the list in a sheet, so nothing pushes the results down.
class DownloadsButton extends StatelessWidget {
  const DownloadsButton({super.key});

  @override
  Widget build(BuildContext context) {
    final downloads = Services.of(context).downloads;
    final scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: downloads,
      builder: (context, _) {
        final tasks = downloads.tasks.where((t) => t.phase != DownloadPhase.done).toList();
        final active = tasks.where((t) => t.isActive).length;
        final failed = tasks.length - active;
        final summary = downloadsSummary(tasks);
        return IconButton(
          tooltip: summary.isEmpty ? l10n.downloadsTooltip : summary,
          onPressed: () => showDownloadsSheet(context),
          icon: Badge(
            isLabelVisible: active > 0 || failed > 0,
            backgroundColor: active > 0 ? scheme.primary : scheme.error,
            textColor: active > 0 ? scheme.onPrimary : scheme.onError,
            label: Text(active > 0 ? '$active' : '!'),
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (active > 0) const SizedBox(width: 30, height: 30, child: CircularProgressIndicator(strokeWidth: 2)),
                Icon(active > 0 ? Icons.downloading : Icons.download_outlined),
              ],
            ),
          ),
        );
      },
    );
  }
}

Future<void> showDownloadsSheet(BuildContext context) => showModalBottomSheet<void>(
  useRootNavigator: true,
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  constraints: const BoxConstraints(maxWidth: 640),
  builder: (context) => const _DownloadsSheet(),
);

class _DownloadsSheet extends StatelessWidget {
  const _DownloadsSheet();

  @override
  Widget build(BuildContext context) {
    final downloads = Services.of(context).downloads;
    return ListenableBuilder(
      listenable: downloads,
      builder: (context, _) {
        final tasks = downloads.tasks.where((t) => t.phase != DownloadPhase.done).toList();
        final active = tasks.where((t) => t.isActive).toList();
        final failed = tasks.length - active.length;
        final progress = active.isEmpty ? null : active.map(overallProgress).reduce((a, b) => a + b) / active.length;
        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.md, 0, AppSpace.sm, AppSpace.xs),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        tasks.isEmpty ? l10n.nothingDownloading : downloadsSummary(tasks),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    if (failed > 0) TextButton(onPressed: downloads.dismissFailed, child: Text(l10n.hideFailed)),
                  ],
                ),
              ),
              if (progress != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
                  child: LinearProgressIndicator(value: progress, minHeight: 4),
                ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(AppSpace.xs, AppSpace.xs, AppSpace.xs, AppSpace.md),
                  children: [for (final task in tasks) _taskTile(context, downloads, task)],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _taskTile(BuildContext context, DownloadManager downloads, DownloadTask task) => ListTile(
    leading: Container(
      width: AppSize.coverSm,
      height: AppSize.coverSm,
      decoration: BoxDecoration(
        color: task.isActive ? AppColors.surface2 : AppColors.dangerContainer,
        borderRadius: AppRadius.mdAll,
      ),
      padding: const EdgeInsets.all(AppSpace.sm - 2),
      child: task.isActive
          ? CircularProgressIndicator(
              strokeWidth: 3,
              value: task.phase == DownloadPhase.starting || task.phase == DownloadPhase.queued
                  ? null
                  : overallProgress(task),
            )
          : const Icon(Icons.error_outline, color: AppColors.danger, size: AppSize.iconSm),
    ),
    title: Text(task.title, maxLines: 1, overflow: TextOverflow.ellipsis),
    subtitle: Text(task.label, maxLines: 2, overflow: TextOverflow.ellipsis),
    trailing: task.isActive
        ? null
        : IconButton(tooltip: l10n.hide, icon: const Icon(Icons.close), onPressed: () => downloads.dismiss(task.key)),
  );
}
