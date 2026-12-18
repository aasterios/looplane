import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:looplane/data/database.dart';
import 'package:looplane/l10n/l10n.dart';
import 'package:looplane/net/downloads.dart';
import 'package:looplane/sync/sync_engine.dart';
import 'package:looplane/ui/language_tile.dart';

/// A const widget that keeps a count: a language change must reword it without losing it.
class _Probe extends StatefulWidget {
  const _Probe();

  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  int taps = 0;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () => setState(() => taps++),
    child: Text('${l10n.settingsTitle} $taps'),
  );
}

void main() {
  late AppDatabase db;
  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() async {
    appLanguage.value = AppLanguage.en;
    await db.close();
  });

  test('English until another language is chosen', () async {
    await loadLanguage(db);
    expect(appLanguage.value, AppLanguage.en);
    expect(l10n.settingsTitle, 'Settings');
  });

  test('the chosen language is kept across a restart', () async {
    await chooseLanguage(db, AppLanguage.es);
    expect(l10n.settingsTitle, 'Ajustes');
    appLanguage.value = AppLanguage.en; // as a fresh start would have it
    await loadLanguage(db);
    expect(appLanguage.value, AppLanguage.es);
    expect(l10n.settingsTitle, 'Ajustes');
  });

  test('an unknown saved value means English', () async {
    await db.putSetting(kLanguageSetting, 'de');
    await loadLanguage(db);
    expect(appLanguage.value, AppLanguage.en);
  });

  testWidgets('a change rewords const widgets at once and keeps their state', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: LanguageScope(child: Scaffold(body: LayoutBuilder(builder: _probe)))),
    );
    await tester.tap(find.text('Settings 0'));
    await tester.pump();
    appLanguage.value = AppLanguage.pl;
    await tester.pump();
    expect(find.text('Ustawienia 1'), findsOneWidget);
  });

  testWidgets('Settings offers the three languages and applies the choice at once', (tester) async {
    await tester.pumpWidget(MaterialApp(home: LanguageScope(child: Scaffold(body: LanguageTile(db)))));
    expect(find.text('Language / Idioma / Język'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);
    await tester.tap(find.byType(ListTile));
    await tester.pumpAndSettle();
    for (final name in ['English', 'Español', 'Polski']) {
      expect(find.widgetWithText(SimpleDialogOption, name), findsOneWidget);
    }
    await tester.tap(find.widgetWithText(SimpleDialogOption, 'Polski'));
    await tester.pumpAndSettle();
    expect(appLanguage.value, AppLanguage.pl);
    expect(find.text('Polski'), findsOneWidget);
    expect(await tester.runAsync(() => db.getSetting(kLanguageSetting)), 'pl');
  });

  test('the favorites playlist and the sync log are read in the chosen language', () {
    expect(playlistName(kFavoritesId, kFavoritesName), 'Favorites');
    expect(playlistName('other', 'Ulubione'), 'Ulubione');
    const stored = {
      'Usunięto z biblioteki: Żółw': 'Removed from the library: Żółw',
      'Synchronizacja: pobrano 3 plików.': 'Sync: downloaded 3 files.',
      'Synchronizacja: pobrano 3 plików, nieudane: 1.': 'Sync: downloaded 3 files, failed: 1.',
      'Synchronizacja nie powiodła się: Brak połączenia z serwerem.': 'Sync failed: No connection to the server.',
      'Playlista „Lato”: nowsza zmiana z innego urządzenia zastąpiła zmianę z tego urządzenia.':
          'Playlist "Lato": a newer change from another device replaced the change from this device.',
      'Żółw: Na urządzeniu brakuje miejsca.': 'Żółw: The device is out of space.',
    };
    for (final MapEntry(:key, :value) in stored.entries) {
      expect(logText(key), value);
    }
    appLanguage.value = AppLanguage.pl;
    for (final key in stored.keys) {
      expect(logText(key), key);
    }
  });

  _keptLabels();

  test('plurals follow each language', () {
    String tracks(AppLanguage language, int n) {
      appLanguage.value = language;
      return l10n.trackCount(n);
    }

    expect([1, 2].map((n) => tracks(AppLanguage.en, n)), ['1 song', '2 songs']);
    expect([1, 2].map((n) => tracks(AppLanguage.es, n)), ['1 canción', '2 canciones']);
    expect(
      [1, 2, 5, 12, 22].map((n) => tracks(AppLanguage.pl, n)),
      ['1 utwór', '2 utwory', '5 utworów', '12 utworów', '22 utwory'],
    );
  });

  test('every text is in all three languages, with the same values in it', () {
    Map<String, String> read(String code) {
      final json = jsonDecode(File('lib/l10n/app_$code.arb').readAsStringSync()) as Map<String, dynamic>;
      return {
        for (final e in json.entries)
          if (!e.key.startsWith('@')) e.key: e.value as String,
      };
    }

    Set<String> values(String message) => {for (final m in RegExp(r'\{(\w+)[},]').allMatches(message)) m[1]!};

    final english = read('en');
    for (final code in ['es', 'pl']) {
      final other = read(code);
      expect(other.keys.toSet(), english.keys.toSet(), reason: code);
      for (final key in english.keys) {
        expect(values(other[key]!), values(english[key]!), reason: '$code: $key');
      }
    }
  });
}

Widget _probe(BuildContext context, BoxConstraints constraints) => const _Probe();

void _keptLabels() {
  test('a failed download and the sync phase are worded in the current language', () {
    final task = DownloadTask(key: 'a', title: 'Song')
      ..phase = DownloadPhase.failed
      ..errorText = (() => l10n.dlCouldNot);
    expect(task.label, "Couldn't download the song.");
    expect(SyncPhase.files.label, 'Downloading files');
    appLanguage.value = AppLanguage.es;
    expect(task.label, 'No se ha podido descargar la canción.');
    expect(SyncPhase.files.label, 'Descargando archivos');
    appLanguage.value = AppLanguage.en;
  });
}
