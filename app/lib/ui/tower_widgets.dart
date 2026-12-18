import 'package:material_ui/material_ui.dart';

import '../logic/tower_actions.dart';
import '../net/towers_api.dart';
import 'theme.dart';
import '../l10n/l10n.dart';

/// Pieces shared by the tower pages: names in their difficulty colour, tower rows.

List<String> get _months => l10n.monthAbbr.split(',');

String shortDate(DateTime date) => l10n.shortDateFormat(_months[date.month - 1], date.day, date.year);

String monthYear(DateTime date) => '${_months[date.month - 1]} ${date.year}';

/// A tower's name in the colour of its difficulty, exactly as on the wiki.
class TowerName extends StatelessWidget {
  const TowerName(this.tower, {super.key, this.style, this.maxLines = 2});

  final TowerSummary tower;
  final TextStyle? style;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final base = style ?? Theme.of(context).textTheme.titleMedium ?? const TextStyle();
    final color = difficultyColor(tower.difficultyName);
    final fill = Text(
      tower.title,
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      style: base.copyWith(color: color, fontWeight: FontWeight.w600),
    );
    if (!needsOutline(tower.difficultyName)) return fill;
    // "Sticker": a white stroke drawn under the same text, so about 1.5 px of white shows
    // around the letters, no blur.
    return Stack(
      children: [
        Text(
          tower.title,
          maxLines: maxLines,
          overflow: TextOverflow.ellipsis,
          style: base.copyWith(
            fontWeight: FontWeight.w600,
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3
              ..strokeJoin = StrokeJoin.round
              ..color = const Color(0xFFFFFFFF),
          ),
        ),
        fill,
      ],
    );
  }
}

/// "ToH · Baseline Unreal (13.00) · 10 floors"
String towerFacts(TowerSummary tower) => [
  if (tower.acronym != null) tower.acronym!,
  ?difficultyLine(tower.difficultyName, tower.difficultyDivision, tower.difficultyNum),
  if (tower.floors != null) '${tower.floors} ${tower.floors == 1 ? 'floor' : 'floors'}',
].join(' · ');

class TowerTile extends StatelessWidget {
  const TowerTile({super.key, required this.tower, required this.onTap});

  final TowerSummary tower;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.textMuted);
    final notes = [if (!tower.hasMusic) l10n.noWikiMusic, if (tower.removedFromWiki) l10n.goneFromWiki];
    return ListTile(
      onTap: onTap,
      title: TowerName(tower, maxLines: 1),
      subtitle: Text([towerFacts(tower), ...notes].where((s) => s.isNotEmpty).join(' · '), style: muted),
      trailing: const Icon(Icons.chevron_right),
    );
  }
}

/// When a group opens, glide the list so its header sits at the top and its towers come into view.
void revealOnOpen(BuildContext context, bool open) {
  if (!open) return;
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!context.mounted) return;
    Scrollable.ensureVisible(
      context,
      duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
    );
  });
}
