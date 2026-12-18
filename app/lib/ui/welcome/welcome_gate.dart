import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../data/database.dart';
import '../../l10n/l10n.dart';
import 'setup_screen.dart';
import 'tour.dart';
import 'welcome_screen.dart';

const tutorialDoneSetting = 'tutorial_done';

/// What still has to be shown before the app itself.
class FirstRun {
  const FirstRun({this.askLanguage = false, this.showTutorial = false});

  final bool askLanguage;
  final bool showTutorial;

  static Future<FirstRun> read(AppDatabase db) async => FirstRun(
        askLanguage: await db.getSetting(kLanguageSetting) == null,
        showTutorial: await db.getSetting(tutorialDoneSetting) == null,
      );
}

/// The first start: welcome and the language, then setting up the server in that language,
/// then [child] with the guided tour over it.
class WelcomeGate extends StatefulWidget {
  const WelcomeGate({super.key, required this.db, required this.firstRun, required this.child});

  final AppDatabase db;
  final FirstRun firstRun;
  final Widget child;

  @override
  State<WelcomeGate> createState() => _WelcomeGateState();
}

class _WelcomeGateState extends State<WelcomeGate> {
  late bool _askLanguage = widget.firstRun.askLanguage;
  late bool _showTutorial = widget.firstRun.showTutorial;

  @override
  Widget build(BuildContext context) {
    if (_askLanguage) {
      return WelcomeScreen(onDone: () {
        unawaited(chooseLanguage(widget.db, appLanguage.value));
        setState(() => _askLanguage = false);
      });
    }
    if (_showTutorial) {
      return SetupScreen(onDone: () {
        // Done once set up: a tour cut short is not worth setting up again for.
        unawaited(widget.db.putSetting(tutorialDoneSetting, '1'));
        setState(() => _showTutorial = false);
        // The app is laid out after the next frame; the tour points at it.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) AppTour.start(context);
        });
      });
    }
    return widget.child;
  }
}
