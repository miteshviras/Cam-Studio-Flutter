import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cam_studio/main.dart';

void main() {
  testWidgets('Cam Studio mode selection smoke test', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({'hide_setup_guide': true});

    await tester.pumpWidget(const CamStudioApplication());
    await tester.pumpAndSettle();

    // Verify main screen and mode options exist
    expect(find.text('CamStudio', findRichText: true), findsOneWidget);
    expect(find.text('Select Studio Mode'), findsOneWidget);
    expect(find.text('Director / Host'), findsOneWidget);
    expect(find.text('Camera Unit'), findsOneWidget);
    expect(find.text('Start Host Studio'), findsOneWidget);
    expect(find.text('Join as Camera'), findsOneWidget);
  });

  testWidgets('Cam Studio setup guide dialog opens on help icon tap', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({'hide_setup_guide': true});

    await tester.pumpWidget(const CamStudioApplication());
    await tester.pumpAndSettle();

    // Tap the Help icon in the header
    await tester.tap(find.byIcon(FLucideIcons.circleHelp));
    await tester.pumpAndSettle();

    // Verify Setup Guide appears
    expect(find.text('Cam Studio Setup Guide'), findsOneWidget);
    expect(find.text('Director (Host)'), findsOneWidget);
    expect(find.text('Hide next time'), findsOneWidget);
    expect(find.text('Got it!'), findsOneWidget);

    // Tap "Got it!" to close dialog
    await tester.tap(find.text('Got it!'));
    await tester.pumpAndSettle();

    // Verify dialog closed
    expect(find.text('Cam Studio Setup Guide'), findsNothing);
  });
}
