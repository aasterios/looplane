import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:looplane/ui/smooth_scroll.dart';

Widget _list({bool reduceMotion = false}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduceMotion, size: const Size(400, 600)),
    child: SmoothScroll(
      child: ListView.builder(
        itemCount: 200,
        itemBuilder: (_, i) => SizedBox(height: 50, child: Text('row $i')),
      ),
    ),
  ),
);

double _offset(WidgetTester tester) => tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels;

Future<void> _wheel(WidgetTester tester, double dy) async {
  final pointer = TestPointer(1, PointerDeviceKind.mouse);
  await tester.sendEventToBinding(pointer.hover(const Offset(200, 300)));
  await tester.sendEventToBinding(pointer.scroll(Offset(0, dy)));
}

void main() {
  testWidgets('a wheel notch glides to its target instead of jumping', (tester) async {
    await tester.pumpWidget(_list());
    await _wheel(tester, 120);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final midway = _offset(tester);
    expect(midway, greaterThan(0));
    expect(midway, lessThan(120));
    await tester.pumpAndSettle();
    expect(_offset(tester), 120);
  });

  testWidgets('notches during a glide add up', (tester) async {
    await tester.pumpWidget(_list());
    await _wheel(tester, 120);
    await tester.pump(const Duration(milliseconds: 50));
    await _wheel(tester, 120);
    await tester.pumpAndSettle();
    expect(_offset(tester), 240);
    await _wheel(tester, -240);
    await tester.pumpAndSettle();
    expect(_offset(tester), 0);
  });

  testWidgets('with reduced motion the wheel jumps at once', (tester) async {
    await tester.pumpWidget(_list(reduceMotion: true));
    await _wheel(tester, 120);
    await tester.pump();
    expect(_offset(tester), 120);
  });
}
