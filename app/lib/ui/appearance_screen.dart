import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';
import '../services.dart';
import 'appearance.dart';
import 'list_parts.dart';
import 'theme.dart';
import 'top_bar.dart';

/// Settings: the tile that opens [AppearanceScreen], with what is chosen now.
class AppearanceTile extends StatelessWidget {
  const AppearanceTile({super.key});

  @override
  Widget build(BuildContext context) {
    final look = appAppearance.value;
    return ListTile(
      leading: const Icon(Icons.palette_outlined),
      title: Text(l10n.appearance),
      subtitle: Text([look.theme.label, look.background?.label ?? l10n.gradientPlain, look.accent.label].join(' · ')),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => Navigator.of(context).push(AppearanceScreen.route()),
    );
  }
}

/// How the app looks: theme, background gradient, accent colour, text size, density.
/// Every change shows at once, in the preview and in the whole app.
class AppearanceScreen extends StatelessWidget {
  const AppearanceScreen({super.key});

  static Route<void> route() => MaterialPageRoute(builder: (_) => const AppearanceScreen());

  @override
  Widget build(BuildContext context) {
    final db = Services.of(context).db;
    return ValueListenableBuilder(
      valueListenable: appAppearance,
      builder: (context, look, _) {
        void choose(Appearance next) => unawaited(chooseAppearance(db, next));
        final text = Theme.of(context).textTheme;
        return PageFrame(
          child: Scaffold(
            appBar: AppTopBar(title: Text(l10n.appearance)),
            body: ListView(
              padding: EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xxs, AppSpace.md, AppSpace.endOf(context, AppSpace.xl)),
              children: [
                const _Preview(),
                _Section(
                  title: l10n.appearanceTheme,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final theme in AppThemeChoice.values)
                        _ThemeCard(
                          theme: theme,
                          selected: theme == look.theme,
                          onTap: () => choose(look.copyWith(theme: theme)),
                        ),
                    ],
                  ),
                ),
                _Section(
                  title: l10n.appearanceBackground,
                  child: _SwatchGrid(
                    children: [
                      _Swatch(
                        name: l10n.gradientPlain,
                        selected: look.gradient == null,
                        onTap: () => choose(look.copyWith(gradient: () => null)),
                      ),
                      for (final gradient in appGradients)
                        _Swatch(
                          name: gradient.label,
                          gradient: gradient.swatch,
                          selected: look.gradient == gradient.id,
                          onTap: () => choose(look.copyWith(gradient: () => gradient.id)),
                        ),
                    ],
                  ),
                ),
                _Section(
                  title: l10n.appearanceStrength,
                  child: SegmentedButton<GradientStrength>(
                    showSelectedIcon: false,
                    segments: [
                      for (final strength in GradientStrength.values)
                        ButtonSegment(value: strength, label: Text(strength.label, maxLines: 1)),
                    ],
                    selected: {look.strength},
                    onSelectionChanged:
                        look.background == null ? null : (picked) => choose(look.copyWith(strength: picked.single)),
                  ),
                ),
                _Section(
                  title: l10n.appearanceTiles,
                  trailing: l10n.tilesSeeThrough(((1 - look.tiles) * 100).round()),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Slider(
                        value: look.tiles,
                        min: Appearance.minTiles,
                        divisions: ((1 - Appearance.minTiles) * 20).round(),
                        label: l10n.tilesSeeThrough(((1 - look.tiles) * 100).round()),
                        // Shown at once while sliding; kept when let go.
                        onChanged: look.background == null
                            ? null
                            : (value) => appAppearance.value = look.copyWith(tiles: value),
                        onChangeEnd: look.background == null ? null : (value) => choose(look.copyWith(tiles: value)),
                      ),
                      Text(l10n.appearanceTilesHint, style: text.bodySmall),
                    ],
                  ),
                ),
                _Section(
                  title: l10n.appearancePlayerBar,
                  child: SeeThroughChips(
                    child: Wrap(
                    spacing: AppSpace.xs,
                    runSpacing: AppSpace.xs,
                    children: [
                      for (final bar in PlayerBarLook.values)
                        ChoiceChip(
                          label: Text(bar.label),
                          selected: look.playerBar == bar,
                          onSelected: (_) => choose(look.copyWith(playerBar: bar)),
                        ),
                      // How see-through the see-through bar is.
                      if (look.playerBar == PlayerBarLook.clear)
                        Row(
                          children: [
                            Expanded(
                              child: Slider(
                                value: look.playerTint,
                                divisions: 20,
                                label: l10n.tilesSeeThrough(((1 - look.playerTint) * 100).round()),
                                onChanged: (value) => appAppearance.value = look.copyWith(playerTint: value),
                                onChangeEnd: (value) => choose(look.copyWith(playerTint: value)),
                              ),
                            ),
                            Text(l10n.tilesSeeThrough(((1 - look.playerTint) * 100).round()), style: text.bodySmall),
                          ],
                        ),
                    ],
                  ),
                  ),
                ),
                _Section(
                  title: l10n.appearanceAccent,
                  trailing: look.accent.label,
                  child: Wrap(
                    spacing: AppSpace.sm,
                    runSpacing: AppSpace.sm,
                    children: [
                      for (final accent in AccentChoice.values)
                        _AccentDot(
                          accent: accent,
                          selected: accent == look.accent,
                          onTap: () => choose(look.copyWith(accent: accent)),
                        ),
                    ],
                  ),
                ),
                _Section(
                  title: l10n.appearanceTextSize,
                  trailing: look.textSize.label,
                  child: SegmentedButton<TextSizeChoice>(
                    showSelectedIcon: false,
                    segments: [
                      for (final (i, size) in TextSizeChoice.values.indexed)
                        ButtonSegment(
                          value: size,
                          tooltip: size.label,
                          label: Semantics(
                            label: size.label,
                            child: ExcludeSemantics(
                              child: Text('A', style: TextStyle(fontSize: 12.0 + 3 * i, fontWeight: FontWeight.w600)),
                            ),
                          ),
                        ),
                    ],
                    selected: {look.textSize},
                    onSelectionChanged: (picked) => choose(look.copyWith(textSize: picked.single)),
                  ),
                ),
                const SizedBox(height: AppSpace.lg),
                SettingsGroup(
                  children: [
                    SwitchListTile(
                      secondary: const Icon(Icons.density_small),
                      title: Text(l10n.appearanceCompact),
                      subtitle: Text(l10n.appearanceCompactHint),
                      value: look.compact,
                      onChanged: (on) => choose(look.copyWith(compact: on)),
                    ),
                  ],
                ),
                _Section(
                  title: l10n.appearanceFont,
                  child: SeeThroughChips(
                    child: Wrap(
                    spacing: AppSpace.xs,
                    runSpacing: AppSpace.xs,
                    children: [
                      for (final font in FontChoice.values)
                        ChoiceChip(
                          // each name in its own font
                          label: Text(font.label, style: TextStyle(fontFamily: font.body)),
                          selected: look.font == font,
                          onSelected: (_) => choose(look.copyWith(font: font)),
                        ),
                    ],
                  ),
                  ),
                ),
                const SizedBox(height: AppSpace.lg),
                Center(
                  child: OutlinedButton.icon(
                    onPressed: look.isDefault ? null : () => choose(Appearance.defaults),
                    icon: const Icon(Icons.restart_alt),
                    label: Text(l10n.appearanceReset),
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

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child, this.trailing});

  final String title;
  final Widget child;

  /// What is chosen, beside the title.
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: text.titleSmall)),
              if (trailing != null)
                Flexible(
                  child: Text(trailing!, style: text.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.end),
                ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          child,
        ],
      ),
    );
  }
}

/// A small piece of the app as it looks with the choices: a list, the current song, play.
class _Preview extends StatelessWidget {
  const _Preview();

  @override
  Widget build(BuildContext context) {
    final look = appAppearance.value;
    final gradient = look.background;
    final text = Theme.of(context).textTheme;
    Widget cover(List<Color> colors) => Container(
          width: AppSize.coverSm,
          height: AppSize.coverSm,
          decoration: BoxDecoration(
            borderRadius: AppRadius.smAll,
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors),
          ),
        );
    return Semantics(
      label: l10n.appearancePreview,
      child: ExcludeSemantics(
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: AppColors.background,
            gradient: gradient == null
                ? null
                : LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: gradient.backgroundColors(look.strength),
                  ),
            borderRadius: AppRadius.lgAll,
            border: Border.all(color: AppColors.outline),
          ),
          // The sample rows are list tiles, so density shows; they need a Material of their own.
          child: Material(
            type: MaterialType.transparency,
            child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.sm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text(l10n.navLibrary, style: text.titleLarge)),
                        const Icon(Icons.sort, color: AppColors.textMuted),
                      ],
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: cover([AppColors.accent, AppColors.indigo]),
                      title: Text('Night Loop', style: TextStyle(color: AppColors.accent, fontWeight: FontWeight.w600)),
                      subtitle: const Text('Looplane'),
                      trailing: Icon(Icons.graphic_eq, color: AppColors.accent),
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: cover(const [Color(0xFFFF7E5F), Color(0xFF833AB4)]),
                      title: const Text('Golden Hour'),
                      subtitle: const Text('Looplane'),
                      trailing: Icon(Icons.favorite, color: AppColors.accent),
                    ),
                    const SizedBox(height: AppSpace.xs),
                    ClipRRect(
                      borderRadius: AppRadius.pillAll,
                      child: LinearProgressIndicator(value: 0.42, color: AppColors.accent, minHeight: 4),
                    ),
                  ],
                ),
              ),
              Positioned(
                right: AppSpace.md,
                top: AppSpace.sm,
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: AppColors.accent, shape: BoxShape.circle),
                  child: Icon(Icons.play_arrow_rounded, color: AppColors.onAccent),
                ),
              ),
            ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ThemeCard extends StatelessWidget {
  const _ThemeCard({required this.theme, required this.selected, required this.onTap});

  final AppThemeChoice theme;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        selected: selected,
        inMutuallyExclusiveGroup: true,
        child: Material(
          color: AppColors.surface1,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.mdAll,
            side: BorderSide(color: selected ? AppColors.accent : AppColors.outline, width: selected ? 1.5 : 1),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.sm),
              child: Row(
                children: [
                  // The theme's own colours, small: glass is a frosted pane over a gradient.
                  if (theme == AppThemeChoice.glass)
                    Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        gradient: appGradients.first.swatch,
                        borderRadius: AppRadius.smAll,
                      ),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: const Color(0x33FFFFFF),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0x4DFFFFFF)),
                        ),
                      ),
                    )
                  else
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: AppRadius.smAll,
                        border: Border.all(color: AppColors.outlineStrong),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        spacing: 3,
                        children: [
                          for (final c in [const Color(0xFF282848), AppColors.indigo, AppColors.accent])
                            Container(width: 8, height: 8, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
                        ],
                      ),
                    ),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(child: Text(theme.label, style: Theme.of(context).textTheme.titleMedium)),
                  if (selected) Icon(Icons.check_circle, color: AppColors.accent),
                ],
              ),
            ),
          ),
        ),
      );
}

/// Lays the swatches out in as many even columns as fit.
class _SwatchGrid extends StatelessWidget {
  const _SwatchGrid({required this.children});

  final List<Widget> children;

  static const _gap = AppSpace.sm;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final columns = ((constraints.maxWidth + _gap) / (80 + _gap)).floor().clamp(3, 8);
          final width = (constraints.maxWidth - (columns - 1) * _gap) / columns;
          return Wrap(
            spacing: _gap,
            runSpacing: _gap,
            children: [for (final child in children) SizedBox(width: width, child: child)],
          );
        },
      );
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.name, required this.selected, required this.onTap, this.gradient});

  final String name;
  final bool selected;
  final VoidCallback onTap;

  /// Null: the plain background.
  final Gradient? gradient;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      selected: selected,
      label: name,
      child: ExcludeSemantics(
        child: InkWell(
          borderRadius: AppRadius.mdAll,
          onTap: onTap,
          child: Column(
            children: [
              AnimatedContainer(
                duration: AppMotion.medium,
                height: 56,
                decoration: BoxDecoration(
                  color: AppColors.background,
                  gradient: gradient,
                  borderRadius: AppRadius.mdAll,
                  border: Border.all(
                    color: selected ? AppColors.text : AppColors.outlineStrong,
                    width: selected ? 2.5 : 1,
                  ),
                ),
                child: Center(
                  child: selected
                      ? const Icon(Icons.check_circle, color: AppColors.text, shadows: [Shadow(blurRadius: 8)])
                      : gradient == null
                          ? const Icon(Icons.format_color_reset_outlined, color: AppColors.textMuted)
                          : null,
                ),
              ),
              const SizedBox(height: AppSpace.xxs),
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: text.labelSmall?.copyWith(color: selected ? AppColors.text : AppColors.textMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A tile colour to pick: a dark dot with a light ring so it shows on the dark page.

class _AccentDot extends StatelessWidget {
  const _AccentDot({required this.accent, required this.selected, required this.onTap});

  final AccentChoice accent;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: accent.label,
        child: Semantics(
          button: true,
          selected: selected,
          label: accent.label,
          child: ExcludeSemantics(
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: AnimatedContainer(
                duration: AppMotion.medium,
                width: AppSize.touch,
                height: AppSize.touch,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: selected ? AppColors.text : Colors.transparent, width: 2),
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(color: accent.color, shape: BoxShape.circle),
                  child: selected ? Icon(Icons.check, size: 20, color: accent.onColor) : null,
                ),
              ),
            ),
          ),
        ),
      );
}
