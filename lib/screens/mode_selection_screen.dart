import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

import '../camera/ui/camera_connect_screen.dart';
import '../host/ui/host_lobby_screen.dart';
import 'widgets/setup_guide_dialog.dart';

class ModeSelectionScreen extends StatefulWidget {
  const ModeSelectionScreen({super.key});

  @override
  State<ModeSelectionScreen> createState() => _ModeSelectionScreenState();
}

class _ModeSelectionScreenState extends State<ModeSelectionScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      showSetupGuideDialog(context, autoTriggered: true);
    });
  }

  @override
  Widget build(BuildContext context) {
    return FScaffold(
      header: FHeader(
        // Brand mark matching cam-studio-web StudioHeader.
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: const Color(0xE6DC2626),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0x80EF4444)),
                boxShadow: const [BoxShadow(color: Color(0x99450A0A), blurRadius: 12, offset: Offset(0, 4))],
              ),
              child: const Icon(FLucideIcons.video, size: 16, color: Color(0xFFFFFFFF)),
            ),
            const SizedBox(width: 10),
            const Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: 'Cam', style: TextStyle(color: Color(0xFFFFFFFF))),
                  TextSpan(text: 'Studio', style: TextStyle(color: Color(0xFFEF4444))),
                ],
              ),
            ),
          ],
        ),
        suffixes: [
          FHeaderAction(
            icon: const Icon(FLucideIcons.circleHelp),
            onPress: () => showSetupGuideDialog(context),
          ),
          const SizedBox(width: 4),
          FBadge(
            variant: FBadgeVariant.outline,
            child: const Text('v1.0'),
          ),
        ],
      ),
      child: Center(
        child: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Select Studio Mode',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: context.theme.colors.foreground,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Connect up to 8 mobile cameras over local Wi-Fi or Hotspot with no internet required.',
                style: TextStyle(
                  fontSize: 14,
                  color: context.theme.colors.mutedForeground,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),

              // Host Mode Card
              FCard(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            FLucideIcons.clapperboard,
                            size: 28,
                            color: context.theme.colors.primary,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Text(
                                      'Director / Host',
                                      style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    FBadge(
                                      variant: FBadgeVariant.primary,
                                      child: const Text('SWITCHER'),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Runs the local studio server, OTP pairing, 8-slot multiview & live switching.',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: context.theme.colors.mutedForeground,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: FButton(
                          onPress: () {
                            Navigator.of(context).push(
                              PageRouteBuilder(
                                pageBuilder: (context, anim, secondaryAnim) => const HostLobbyScreen(),
                                transitionsBuilder: (context, anim, secondaryAnim, child) =>
                                    FadeTransition(opacity: anim, child: child),
                              ),
                            );
                          },
                          prefix: const Icon(FLucideIcons.play),
                          child: const Text('Start Host Studio'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // Camera Mode Card
              FCard(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            FLucideIcons.camera,
                            size: 28,
                            color: context.theme.colors.primary,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Text(
                                      'Camera Unit',
                                      style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    FBadge(
                                      variant: FBadgeVariant.secondary,
                                      child: const Text('SENDER'),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Streams local camera & mic feed with live ON AIR tally feedback.',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: context.theme.colors.mutedForeground,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: FButton(
                          variant: FButtonVariant.secondary,
                          onPress: () {
                            Navigator.of(context).push(
                              PageRouteBuilder(
                                pageBuilder: (context, anim, secondaryAnim) => const CameraConnectScreen(),
                                transitionsBuilder: (context, anim, secondaryAnim, child) =>
                                    FadeTransition(opacity: anim, child: child),
                              ),
                            );
                          },
                          prefix: const Icon(FLucideIcons.radio),
                          child: const Text('Join as Camera'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
}
