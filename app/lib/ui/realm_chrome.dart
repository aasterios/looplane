/// The look of the EToH realm screens, taken from the approved mockup: the pill toggle, the round back
/// button and the see-through top bar, the action pills, the difficulty chip and the round song buttons.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../logic/realms.dart';
import '../net/towers_api.dart';
import '../l10n/l10n.dart';
import 'theme.dart';

/// The page colour under every realm screen.
const realmInk = Color(0xFF0B0B14);
const realmAccent = Color(0xFF6C6CFF);
const realmMuted = Color(0xFFA4A4BC);
const textShadow = [Shadow(color: Color(0xCC000000), blurRadius: 3, offset: Offset(0, 1))];

/// The corners of every pill, band and panel on the realm screens (strips and pages: 16).
const realmRadius = 12.0;

/// The least a control of the realm screens may be, either way, so a finger or the mouse finds it.
const minTarget = 40.0;

/// A row of choices on a faint pill; the chosen one is indigo.
class PillToggle<T> extends StatelessWidget {
  const PillToggle({
    super.key,
    required this.choices,
    required this.value,
    required this.onChanged,
    this.background = const Color(0x12FFFFFF),
  });

  final Color background;

  final List<(T, String, IconData?)> choices;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(realmRadius)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (choice, label, icon) in choices)
          Semantics(
            button: true,
            selected: choice == value,
            child: Material(
              color: choice == value ? realmAccent : Colors.transparent,
              borderRadius: BorderRadius.circular(9),
              child: InkWell(
                borderRadius: BorderRadius.circular(9),
                onTap: () => onChanged(choice),
                child: Container(
                  constraints: const BoxConstraints(minHeight: minTarget),
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 6,
                    children: [
                      if (icon != null) Icon(icon, size: 16, color: choice == value ? Colors.white : realmMuted),
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: choice == value ? Colors.white : realmMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// The 40 px round back button on a faint white disc.
class RoundBack extends StatelessWidget {
  const RoundBack({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 40,
    child: Material(
      color: const Color(0x1CFFFFFF),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed,
        child: Tooltip(message: l10n.towerBack, child: Icon(Icons.chevron_left_rounded, color: Colors.white, size: 26)),
      ),
    ),
  );
}

/// The bar laid over a realm or tower: back, an optional emblem, title and subtitle, and [actions], on
/// a shade that fades from black at the top. Under [narrowWidth] (a phone) the actions go to a second
/// line, wrapping when even that is too short.
class OverlayBar extends StatelessWidget {
  const OverlayBar({
    super.key,
    required this.onBack,
    required this.title,
    this.subtitle,
    this.leading,
    this.actions = const [],
    this.besideTitle,
    this.darker = false,
  });

  static const narrowWidth = 600.0;

  /// What a one-line bar keeps for back, emblem and title; the actions shrink to leave it.
  static const _headRoom = 200.0;

  final VoidCallback onBack;
  final String title;

  /// Shown right after the title on its line (a tower's difficulty).
  final Widget? besideTitle;
  final String? subtitle;
  final Widget? leading;
  final List<Widget> actions;
  final bool darker;

  Widget _bar(BoxConstraints box) {
    final head = [RoundBack(onPressed: onBack), ?leading, Expanded(child: _titles())];
    if (actions.isEmpty) return Row(spacing: 10, children: head);
    if (box.maxWidth < narrowWidth) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          Row(spacing: 10, children: head),
          Align(
            alignment: Alignment.centerRight,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: actions,
            ),
          ),
        ],
      );
    }
    return Row(
      spacing: 10,
      children: [
        ...head,
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: math.max(0, box.maxWidth - _headRoom)),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(mainAxisSize: MainAxisSize.min, spacing: 8, children: actions),
          ),
        ),
      ],
    );
  }

  Widget _titles() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Row(
        spacing: 10,
        children: [
          Flexible(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                shadows: textShadow,
              ),
            ),
          ),
          ?besideTitle,
        ],
      ),
      if (subtitle != null && subtitle!.isNotEmpty)
        Text(
          subtitle!,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12, color: Color(0xCCFFFFFF), shadows: textShadow),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [darker ? const Color(0xDD000000) : const Color(0xCC000000), const Color(0x00000000)],
      ),
    ),
    child: SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: LayoutBuilder(builder: (context, box) => _bar(box)),
      ),
    ),
  );
}

/// A tower action: indigo when [primary], else a faint white pill. Icon only when [iconOnly].
class ActionPill extends StatelessWidget {
  const ActionPill({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.primary = false,
    this.iconOnly = false,
    this.tooltip,
    this.play = false,
  });

  /// A play button: the app's green.
  final bool play;

  final IconData? icon;
  final String label;

  /// Shown on hover; [label] when null.
  final String? tooltip;
  final VoidCallback onPressed;
  final bool primary, iconOnly;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip ?? label,
    child: Material(
      color: play ? AppColors.accent : (primary ? realmAccent : const Color(0x1AFFFFFF)),
      borderRadius: BorderRadius.circular(realmRadius),
      child: InkWell(
        borderRadius: BorderRadius.circular(realmRadius),
        onTap: onPressed,
        child: Container(
          constraints: const BoxConstraints(minHeight: minTarget, minWidth: minTarget),
          alignment: Alignment.center,
          padding: EdgeInsets.symmetric(horizontal: iconOnly ? 10 : 14, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              if (icon != null) Icon(icon, size: 16, color: play ? AppColors.onAccent : Colors.white),
              if (!iconOnly || icon == null)
                Text(label,
                    style: TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w600, color: play ? AppColors.onAccent : Colors.white)),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The difficulty as a round chip in its colour; Intense glows black.
class DifficultyChip extends StatelessWidget {
  const DifficultyChip({super.key, required this.tower, this.withValue = false});

  final TowerSummary tower;
  final bool withValue;

  @override
  Widget build(BuildContext context) {
    final colour = difficultyColour(tower);
    final intense = glowColour(tower) == const Color(0xFF000000);
    final value = withValue && tower.difficultyNum != null ? ' ${tower.difficultyNum!.toStringAsFixed(2)}' : '';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: colour,
        borderRadius: BorderRadius.circular(99),
        boxShadow: intense
            ? const [BoxShadow(color: Color(0xFF000000), blurRadius: 8), BoxShadow(color: Color(0x44FFFFFF), spreadRadius: 1)]
            : null,
      ),
      child: Text(
        '${tower.difficultyName ?? '?'}$value',
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: inkOn(colour)),
      ),
    );
  }
}

/// A round song button: the white play disc, or a faint dark disc for the others.
/// The user's accent for play buttons; white on a floor of a colour close to it (or one that
/// keeps changing), where the accent would not show. [accent] is the app's accent when null.
Color playDisc(Iterable<Color> behind, {bool changing = false, Color? accent}) {
  final mine = accent ?? AppColors.accent;
  if (changing) return Colors.white;
  final own = HSVColor.fromColor(mine);
  for (final c in behind) {
    final hsv = HSVColor.fromColor(c);
    if (hsv.saturation <= .3 || hsv.value <= .3) continue;
    final apart = (hsv.hue - own.hue).abs() % 360;
    if (math.min(apart, 360 - apart) <= 35) return Colors.white;
  }
  return mine;
}

class RoundSongButton extends StatelessWidget {
  const RoundSongButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.play = false,
    this.size = 34,
    this.colour,
    this.fill,
  });

  /// A play disc's fill: the app's green when null; see [playDisc].
  final Color? fill;

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool play;
  final double size;
  final Color? colour;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: Material(
      color: play ? fill ?? AppColors.accent : const Color(0x2E000000),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed,
        child: Tooltip(
          message: tooltip,
          child: Icon(
            icon,
            size: size / 2,
            color: play ? (fill == Colors.white ? const Color(0xFF111111) : AppColors.onAccent) : colour ?? Colors.white,
          ),
        ),
      ),
    ),
  );
}
