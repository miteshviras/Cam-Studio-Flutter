import 'package:flutter_test/flutter_test.dart';
import 'package:cam_studio/main.dart';

void main() {
  testWidgets('Cam Studio mode selection smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const CamStudioApplication());
    await tester.pumpAndSettle();

    // Verify main screen and mode options exist
    expect(find.text('Cam Studio'), findsOneWidget);
    expect(find.text('Select Studio Mode'), findsOneWidget);
    expect(find.text('Director / Host'), findsOneWidget);
    expect(find.text('Camera Unit'), findsOneWidget);
    expect(find.text('Start Host Studio'), findsOneWidget);
    expect(find.text('Join as Camera'), findsOneWidget);
  });
}
