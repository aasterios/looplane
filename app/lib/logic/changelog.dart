import '../l10n/l10n.dart';
import 'stats.dart';

/// What changed in each version of Looplane, newest first (shown in Settings →
/// What's new), in every language of the app. Add the changes of the next version at the top;
/// give it its number and date when it is released.
class Release {
  const Release(this.version, this.date, {required this.en, required this.es, required this.pl});

  /// Null for changes not released yet.
  final String? version;

  /// Year, month, day.
  final (int, int, int)? date;
  final List<String> en, es, pl;

  List<String> get changes => switch (appLanguage.value) {
    AppLanguage.en => en,
    AppLanguage.es => es,
    AppLanguage.pl => pl,
  };

  /// The release date as the chosen language writes it.
  String? get dateText {
    final date = this.date;
    return date == null ? null : formatDate(DateTime(date.$1, date.$2, date.$3));
  }
}

const changelog = [
  Release(
    '1.5.1',
    null,
    en: ['First version.'],
    es: ['Primera versión.'],
    pl: ['Pierwsza wersja.'],
  ),
];
