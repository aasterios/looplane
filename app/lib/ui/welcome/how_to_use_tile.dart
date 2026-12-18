import 'package:material_ui/material_ui.dart';

import '../theme.dart';

import '../../l10n/l10n.dart';
import 'setup_screen.dart';
import 'tour.dart';

/// Settings: the guided tour of the app again.
class HowToUseTile extends StatelessWidget {
  const HowToUseTile({super.key});

  @override
  Widget build(BuildContext context) => ListTile(
        leading: const Icon(Icons.help_outline),
        title: Text(l10n.howToUse),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => AppTour.start(context),
      );
}

/// Settings: setting up the server and connecting a phone, step by step.
class ServerGuideTile extends StatelessWidget {
  const ServerGuideTile({super.key});

  @override
  Widget build(BuildContext context) => ListTile(
        leading: const Icon(Icons.dns_outlined),
        title: Text(l10n.serverGuide),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context, rootNavigator: true).push(SetupScreen.route()),
      );
}

/// Settings on a PC: the keyboard shortcuts, in a small sheet.
class KeyboardShortcutsTile extends StatelessWidget {
  const KeyboardShortcutsTile({super.key});

  static List<(String, String)> get _keys => [
    (l10n.keySpaceName, l10n.keyPlayPause),
    ('Ctrl + → / ←', l10n.keyNextPrev),
    ('Ctrl + ↑ / ↓', l10n.keyVolume),
    ('Ctrl + F', l10n.keySearch),
    ('Ctrl + L', l10n.keyFavorite),
    ('Ctrl + A', l10n.keySelectAll),
    (l10n.keyDeleteName, l10n.keyDelete),
  ];

  @override
  Widget build(BuildContext context) => ListTile(
        leading: const Icon(Icons.keyboard_outlined),
        title: Text(l10n.keyboardShortcuts),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(l10n.keyboardShortcuts),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final (keys, what) in _keys)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 130,
                            child: Text(
                              keys,
                              style: Theme.of(context).textTheme.labelLarge?.copyWith(color: AppColors.accent),
                            ),
                          ),
                          Expanded(child: Text(what)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.orderDone))],
          ),
        ),
      );
}
