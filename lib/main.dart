import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import 'screens/mode_selection_screen.dart';
import 'theme/theme.dart';

void main() {
  runApp(const CamStudioApplication());
}

class CamStudioApplication extends StatelessWidget {
  const CamStudioApplication({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Cam Studio',
    debugShowCheckedModeBanner: false,
    supportedLocales: FLocalizations.supportedLocales,
    localizationsDelegates: const [...FLocalizations.localizationsDelegates],
    theme: lightTheme.toApproximateMaterialTheme(),
    darkTheme: darkTheme.toApproximateMaterialTheme(),
    themeMode: ThemeMode.dark, // Default studio aesthetic
    builder: (context, child) => FTheme(
      data: darkTheme, // Always dark studio aesthetic
      child: FToaster(
        child: FTooltipGroup(
          child: child!,
        ),
      ),
    ),
    home: const ModeSelectionScreen(),
  );
}
