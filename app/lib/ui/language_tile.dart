import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/database.dart';
import '../l10n/l10n.dart';
import 'theme.dart';

/// Settings: the language of the app. The title names itself in all three, so it can be
/// found by someone who cannot read the current one.
class LanguageTile extends StatelessWidget {
  const LanguageTile(this.db, {super.key});

  final AppDatabase db;

  Future<void> _pick(BuildContext context) async {
    final chosen = await showDialog<AppLanguage>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(l10n.languageTitle),
        children: [
          for (final language in AppLanguage.values)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, language),
              child: Row(
                spacing: AppSpace.sm,
                children: [
                  Icon(
                    language == appLanguage.value ? Icons.radio_button_checked : Icons.radio_button_off,
                    color: language == appLanguage.value ? AppColors.accent : AppColors.textMuted,
                  ),
                  Text(language.ownName),
                ],
              ),
            ),
        ],
      ),
    );
    if (chosen != null) unawaited(chooseLanguage(db, chosen));
  }

  @override
  Widget build(BuildContext context) => ListTile(
    leading: const Icon(Icons.translate),
    title: Text(l10n.languageTitle),
    subtitle: Text(appLanguage.value.ownName),
    trailing: const Icon(Icons.chevron_right),
    onTap: () => _pick(context),
  );
}
