import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:looplane/ui/escape_back.dart';

void main() {
  final key = GlobalKey<NavigatorState>();

  Future<void> pumpApp(WidgetTester tester) => tester.pumpWidget(MaterialApp(
        navigatorKey: key,
        builder: (context, child) => EscapeGoesBack(navigator: key, child: child!),
        home: const Scaffold(body: Text('home')),
      ));

  testWidgets('Esc goes back from an opened page', (tester) async {
    await pumpApp(tester);
    key.currentState!.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('page'))));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('page'), findsNothing);
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('Esc closes an open window first, not the page under it', (tester) async {
    await pumpApp(tester);
    key.currentState!.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('page'))));
    await tester.pumpAndSettle();
    showDialog<void>(context: key.currentContext!, builder: (_) => const AlertDialog(content: Text('window')));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('window'), findsNothing);
    expect(find.text('page'), findsOneWidget);
  });

  testWidgets('Esc on the first page does nothing', (tester) async {
    await pumpApp(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
  });
}
