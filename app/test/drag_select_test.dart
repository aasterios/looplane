import 'package:material_ui/material_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:looplane/ui/drag_select.dart';
import 'package:looplane/ui/track_actions.dart';

void main() {
  late Selection selection;

  setUp(() => selection = Selection());

  Future<void> pumpList(WidgetTester tester) => tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: DragSelect(
            selection: selection,
            child: ListView.builder(
              itemCount: 40,
              itemExtent: 50,
              itemBuilder: (context, i) => DragSelectRow(
                index: i,
                child: ListTile(title: Text('row $i'), onTap: () {}),
              ),
            ),
          ),
        ),
      ));

  /// Hold [from], then slide to each point in turn.
  Future<void> holdAndSlide(WidgetTester tester, Offset from, List<Offset> to) async {
    final gesture = await tester.startGesture(from);
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    for (final point in to) {
      await gesture.moveTo(point);
      await tester.pump(const Duration(milliseconds: 20));
    }
    await gesture.up();
    await tester.pump();
  }

  Offset row(WidgetTester tester, int i) => tester.getCenter(find.text('row $i'));

  testWidgets('holding a row and sliding down selects every row passed', (tester) async {
    await pumpList(tester);
    await holdAndSlide(tester, row(tester, 1), [row(tester, 2), row(tester, 4)]);
    expect(selection.rows, {1, 2, 3, 4});
    expect(selection.active, isTrue);
  });

  testWidgets('sliding back up drops the rows left behind, and upwards works too', (tester) async {
    await pumpList(tester);
    await holdAndSlide(tester, row(tester, 5), [row(tester, 8), row(tester, 6), row(tester, 3)]);
    expect(selection.rows, {3, 4, 5});
  });

  testWidgets('holding without sliding selects just that row, as before', (tester) async {
    await pumpList(tester);
    await holdAndSlide(tester, row(tester, 2), []);
    expect(selection.rows, {2});
  });

  testWidgets('starting on a selected row unselects the rows passed', (tester) async {
    await pumpList(tester);
    selection.selectAll(6);
    await tester.pump();
    await holdAndSlide(tester, row(tester, 1), [row(tester, 3)]);
    expect(selection.rows, {0, 4, 5});
  });

  testWidgets('holding near the bottom edge scrolls on and keeps selecting', (tester) async {
    await pumpList(tester);
    final bottom = tester.getBottomLeft(find.byType(ListView)) + const Offset(100, -5);
    final gesture = await tester.startGesture(row(tester, 2));
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    await gesture.moveTo(bottom);
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await tester.pump();
    final visibleRows = 600 ~/ 50;
    expect(selection.rows.length, greaterThan(visibleRows));
    expect(selection.rows.reduce((a, b) => a < b ? a : b), 2);
  });
}
