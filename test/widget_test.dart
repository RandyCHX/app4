// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:app4/main.dart';

void main() {
  testWidgets('Can shoot an arrow and increase score', (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: ArrowAppleGame()));

    // initial score
    expect(find.textContaining('Score:'), findsOneWidget);
    expect(find.text('Score: 0'), findsOneWidget);

    // Tap the screen to shoot and wait for flight animation
    await tester.tap(find.byType(ArrowAppleGame));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));

    // Score should increment to 1
    expect(find.text('Score: 1'), findsOneWidget);
  });
}
