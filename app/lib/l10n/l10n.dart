/// The words of the app in the chosen language.
library;

import 'package:flutter/widgets.dart';

import '../data/database.dart';
import 'app_strings.dart';

export 'app_strings.dart' show AppStrings;

/// What the app can be read in. The first is the default.
enum AppLanguage {
  en('English'),
  es('Español'),
  pl('Polski');

  const AppLanguage(this.ownName);

  /// The language's name in that language, as the picker shows it.
  final String ownName;

  Locale get locale => Locale(name);
}

/// The key of the choice in the settings table. It belongs to this device and does not sync.
const kLanguageSetting = 'language';

/// The language on screen.
final appLanguage = ValueNotifier(AppLanguage.en);

final _strings = <AppLanguage, AppStrings>{};

/// The words in [language].
AppStrings stringsFor(AppLanguage language) => _strings[language] ??= lookupAppStrings(language.locale);

/// The words in the chosen language, for code with or without a BuildContext. Read it when
/// the text is shown, never keep it: the language can change at any time.
AppStrings get l10n => stringsFor(appLanguage.value);

/// English unless the user picked another on this device.
Future<void> loadLanguage(AppDatabase db) async {
  final saved = await db.getSetting(kLanguageSetting);
  appLanguage.value = AppLanguage.values.asNameMap()[saved] ?? AppLanguage.en;
}

Future<void> chooseLanguage(AppDatabase db, AppLanguage language) async {
  appLanguage.value = language;
  await db.putSetting(kLanguageSetting, language.name);
}

/// Decimal numbers as the language writes them: "4.2" or "4,2".
String formatDecimal(num value, [int digits = 1]) {
  final text = value.toStringAsFixed(digits);
  return appLanguage.value == AppLanguage.en ? text : text.replaceAll('.', ',');
}

/// A playlist's name as shown. The favorites playlist keeps its stored (synced) name and is
/// shown under the chosen language's word for it.
String playlistName(String id, String stored) => id == kFavoritesId ? l10n.favorites : stored;

/// A sync log entry as shown. Entries are stored as Polish sentences (older ones always were);
/// the ones the app knows are read back and worded in the chosen language.
String logText(String stored) {
  if (appLanguage.value == AppLanguage.pl) return stored;
  final pl = stringsFor(AppLanguage.pl);
  for (final (pattern, words) in <(String, String Function(List<String>))>[
    (pl.logRemoved(_hole0), (v) => l10n.logRemoved(v[0])),
    (pl.logSyncedFailed(_hole0, _hole1), (v) => l10n.logSyncedFailed(v[0], v[1])),
    (pl.logSynced(_hole0), (v) => l10n.logSynced(v[0])),
    (pl.logSyncFailed(_hole0), (v) => l10n.logSyncFailed(_errorText(v[0]))),
    (pl.logServerNewer(_hole0), (v) => l10n.logServerNewer(v[0])),
    (pl.logReplaced(_hole0), (v) => l10n.logReplaced(v[0])),
    (pl.logSendFailed(_hole0, _hole1), (v) => l10n.logSendFailed(v[0], _errorText(v[1]))),
  ]) {
    final found = _match(pattern, stored);
    if (found != null) return words(found);
  }
  // "Title: what went wrong with its file"
  final colon = stored.lastIndexOf(': ');
  if (colon > 0) return '${stored.substring(0, colon)}: ${_errorText(stored.substring(colon + 2))}';
  return stored;
}

const _hole0 = '\u00000\u0000';
const _hole1 = '\u00001\u0000';

/// The values [text] has in the places of [pattern]'s holes, or null when it does not fit.
List<String>? _match(String pattern, String text) {
  final source = RegExp.escape(pattern).replaceAll(RegExp('\u0000\\d\u0000'), '(.*?)');
  final found = RegExp('^$source\$', dotAll: true).firstMatch(text);
  return found == null ? null : [for (var i = 1; i <= found.groupCount; i++) found[i]!];
}

/// An error sentence written while the app was in Polish, in the chosen language.
String _errorText(String text) {
  final pl = stringsFor(AppLanguage.pl);
  for (final (before, now) in [
    (pl.noServerConnection, l10n.noServerConnection),
    (pl.errNoSpace, l10n.errNoSpace),
    (pl.errWrite, l10n.errWrite),
    (pl.errBadResponse, l10n.errBadResponse),
    (pl.errGeneric, l10n.errGeneric),
    (pl.errIncomplete, l10n.errIncomplete),
    (pl.errChecksum, l10n.errChecksum),
    (pl.errToken, l10n.errToken),
  ]) {
    if (text == before) return now;
  }
  return text;
}

/// Rebuilds everything below when the language changes. The words are read through [l10n],
/// so widgets (const ones too) would not notice by themselves; rebuilding keeps their state.
class LanguageScope extends StatefulWidget {
  const LanguageScope({super.key, required this.child});

  final Widget child;

  @override
  State<LanguageScope> createState() => _LanguageScopeState();
}

class _LanguageScopeState extends State<LanguageScope> {
  @override
  void initState() {
    super.initState();
    appLanguage.addListener(_rebuildAll);
  }

  @override
  void dispose() {
    appLanguage.removeListener(_rebuildAll);
    super.dispose();
  }

  void _rebuildAll() {
    void mark(Element element) {
      element.markNeedsBuild();
      element.visitChildren(mark);
    }

    (context as Element).visitChildren(mark);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
