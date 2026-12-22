// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';

import 'package:waket/main.dart';

void main() {
  testWidgets('shows the Waket splash screen', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const WaketApp());

    // Verify that our counter starts at 0.
    expect(find.text('WAKET'), findsOneWidget);
    expect(find.text('Smart Hospitality WMS'), findsOneWidget);
  });
}
