import 'package:material_ui/material_ui.dart';

import 'smooth_scroll.dart';

import '../logic/changelog.dart';
import '../net/app_update.dart' show kBuildVersion;
import 'list_parts.dart' show PageFrame;
import 'theme.dart';
import '../l10n/l10n.dart';
import 'top_bar.dart';

/// "Co nowego": what changed in each version, newest first.
class ChangelogScreen extends StatelessWidget {
  const ChangelogScreen({super.key});

  static Route<void> route() => MaterialPageRoute(builder: (_) => const ChangelogScreen());

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    // A released build lists released versions only; the notes for the next one are for
    // development builds.
    final releases = [
      for (final r in changelog)
        if (r.version != null || kBuildVersion.isEmpty) r,
    ];
    return PageFrame(
      // long lines are hard to read across a whole PC window
      child: SmoothScroll(
        // the mouse wheel glides, as on every other page
        child: Scaffold(
          appBar: AppTopBar(title: Text(l10n.whatsNew)),
          body: ListView(
            padding: EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, AppSpace.endOf(context)),
            children: [
              for (final release in releases) ...[
                Padding(
                  padding: const EdgeInsets.only(top: AppSpace.md, bottom: AppSpace.xs),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    spacing: AppSpace.xs,
                    children: [
                      Text(
                        release.version == null ? l10n.nextVersion : l10n.versionNumber(release.version!),
                        style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      if (release.dateText case final date?)
                        Text(date, style: text.bodySmall?.copyWith(color: AppColors.textMuted)),
                    ],
                  ),
                ),
                for (final change in release.changes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.xxs),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: EdgeInsets.only(top: 7, right: AppSpace.xs),
                          child: Icon(Icons.circle, size: 6, color: AppColors.accent),
                        ),
                        Expanded(child: Text(change, style: text.bodyMedium)),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
