// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';
import 'package:cam_studio/main.dart';

void main() {
  testWidgets('App smoke test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const Application());

    // Verify that the title and initial counter exist.
    expect(find.text('Welcome to Cam Studio'), findsOneWidget);
    expect(find.text('Counter: 0'), findsOneWidget);

    // Tap the increment button and trigger a frame.
    await tester.tap(find.text('Increment'));
    await tester.pumpAndSettle();

    // Verify that counter incremented.
    expect(find.text('Counter: 1'), findsOneWidget);
  });
}
