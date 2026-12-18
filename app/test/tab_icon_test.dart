import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:looplane/ui/tab_icon.dart';

void main() {
  Widget icons() => MaterialApp(
        home: Row(
          children: [for (var i = 0; i < 5; i++) TabIcon(tab: i, child: const Icon(Icons.star))],
        ),
      );

  testWidgets('each tab’s animation plays once and ends with the icon at rest', (tester) async {
    await tester.pumpWidget(icons());
    // Half way: something is moving.
    await tester.pump(const Duration(milliseconds: 150));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
    expect(tester.hasRunningAnimations, isFalse);
    for (var i = 0; i < 5; i++) {
      // Back where it belongs: same place as a plain icon would be.
      expect(tester.getTopLeft(find.byType(Icon).at(i)).dy, tester.getTopLeft(find.byType(TabIcon).at(i)).dy);
    }
    // Every one has finished within half a second.
    for (var i = 0; i < 5; i++) {
      expect(TabIcon.durationOf(i), lessThanOrEqualTo(const Duration(milliseconds: 520)));
    }
  });

  testWidgets('with reduced motion the icons just show', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(icons());
    expect(tester.hasRunningAnimations, isFalse);
  });
}
