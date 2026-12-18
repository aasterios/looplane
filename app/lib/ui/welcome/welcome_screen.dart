import 'package:material_ui/material_ui.dart';

import '../smooth_scroll.dart';

import '../../l10n/l10n.dart';
import '../list_parts.dart';
import '../theme.dart';

/// The very first screen: the app's name, and the language. Tapping one shows it at once.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SmoothScroll(
      // the mouse wheel glides, as on every other page
      child: Scaffold(
      backgroundColor: AppColors.background,
      body: WelcomeBackdrop(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpace.lg),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Rise(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Center(child: _GlowingMark()),
                      const SizedBox(height: AppSpace.lg),
                      Text('Looplane', textAlign: TextAlign.center, style: text.displaySmall),
                      const SizedBox(height: AppSpace.xs),
                      Text(
                        l10n.welcomeTagline,
                        textAlign: TextAlign.center,
                        style: text.bodyLarge?.copyWith(color: AppColors.textMuted),
                      ),
                      const SizedBox(height: AppSpace.xl),
                      Text(
                        l10n.languageTitle,
                        textAlign: TextAlign.center,
                        style: text.labelMedium?.copyWith(color: AppColors.textMuted),
                      ),
                      const SizedBox(height: AppSpace.sm),
                      for (final language in AppLanguage.values)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpace.xs),
                          child: _LanguageOption(
                            language: language,
                            selected: language == appLanguage.value,
                            onTap: () => appLanguage.value = language,
                          ),
                        ),
                      const SizedBox(height: AppSpace.md),
                      FilledButton(
                        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                        onPressed: onDone,
                        child: Text(l10n.continueButton),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
    );
  }
}

/// The first-start screens' background: the app's dark blue, lit softly from two corners.
class WelcomeBackdrop extends StatelessWidget {
  const WelcomeBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(-0.9, -1.1),
            radius: 1.3,
            colors: [AppColors.indigo.withValues(alpha: 0.18), AppColors.indigo.withValues(alpha: 0)],
          ),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(1.1, 1.2),
              radius: 1.2,
              colors: [AppColors.accent.withValues(alpha: 0.12), AppColors.accent.withValues(alpha: 0)],
            ),
          ),
          child: child,
        ),
      );
}

/// Fades its child in and lifts it a little into place, once.
class Rise extends StatelessWidget {
  const Rise({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: still ? 1 : 0, end: 1),
      duration: const Duration(milliseconds: 500),
      curve: AppMotion.enter,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, 16 * (1 - t)), child: child),
      ),
      child: child,
    );
  }
}

class _GlowingMark extends StatelessWidget {
  const _GlowingMark();

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          borderRadius: AppRadius.xlAll,
          boxShadow: [BoxShadow(color: AppColors.accent.withValues(alpha: 0.35), blurRadius: 40, spreadRadius: 2)],
        ),
        child: const AppMark(size: 88),
      );
}

class _LanguageOption extends StatelessWidget {
  const _LanguageOption({required this.language, required this.selected, required this.onTap});

  final AppLanguage language;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: AnimatedContainer(
        duration: AppMotion.medium,
        curve: AppMotion.standard,
        decoration: BoxDecoration(
          color: selected ? AppColors.accent.withValues(alpha: 0.12) : AppColors.surface1,
          borderRadius: AppRadius.mdAll,
          border: Border.all(color: selected ? AppColors.accent : AppColors.outline, width: selected ? 1.5 : 1),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: AppRadius.mdAll,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
                    decoration: BoxDecoration(
                      color: selected ? AppColors.accent : AppColors.surface3,
                      borderRadius: AppRadius.smAll,
                    ),
                    child: Text(
                      language.name.toUpperCase(),
                      textAlign: TextAlign.center,
                      style: text.labelSmall?.copyWith(
                        color: selected ? AppColors.onAccent : AppColors.textMuted,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(child: Text(language.ownName, style: text.titleMedium)),
                  AnimatedSwitcher(
                    duration: AppMotion.fast,
                    child: Icon(
                      selected ? Icons.check_circle : Icons.radio_button_unchecked,
                      key: ValueKey(selected),
                      color: selected ? AppColors.accent : AppColors.textFaint,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
