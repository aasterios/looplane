import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:looplane/ui/list_parts.dart';

void main() {
  List<double> heights(WidgetTester tester) => [
        for (final bar in tester.widgetList<Container>(
            find.descendant(of: find.byType(EqualizerBars), matching: find.byType(Container))))
          bar.constraints!.maxHeight,
      ];

  Future<void> pumpBars(WidgetTester tester, bool moving) => tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: Center(child: EqualizerBars(moving: moving, color: const Color(0xFF00FF00), size: 24)),
      ));

  testWidgets('the bars move while music plays', (tester) async {
    await pumpBars(tester, true);
    final before = heights(tester);
    expect(before, hasLength(3));
    await tester.pump(const Duration(milliseconds: 200));
    expect(heights(tester), isNot(before));
  });

  testWidgets('the bars stand still while paused', (tester) async {
    await pumpBars(tester, false);
    final before = heights(tester);
    await tester.pump(const Duration(milliseconds: 200));
    expect(heights(tester), before);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
