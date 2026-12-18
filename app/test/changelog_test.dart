import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:looplane/logic/changelog.dart';
import 'package:looplane/ui/changelog_screen.dart';

void main() {
  test('versions run newest first and each says what changed', () {
    expect(changelog, isNotEmpty);
    final released = [for (final r in changelog) if (r.version != null) r.version!];
    expect(released.first, '1.5.1');
    expect(released.last, '1.0.0');
    expect(released, hasLength(37));
    for (final release in changelog) {
      expect(release.changes, isNotEmpty);
      expect([release.es.length, release.pl.length], [release.en.length, release.en.length]);
    }
  });

  testWidgets('the screen lists the versions with their changes', (tester) async {
    // Tall enough for the newest version and the one under it.
    tester.view.physicalSize = const Size(800, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: ChangelogScreen()));
    expect(find.text('What\'s new'), findsOneWidget);
    expect(find.text('Version 1.5.1'), findsOneWidget);
    expect(find.text('Version 1.5.0'), findsOneWidget);
    expect(find.textContaining('setting up the server'), findsOneWidget);
  });
}
