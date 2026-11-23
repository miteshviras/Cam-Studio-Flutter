import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _kHideSetupGuideKey = 'hide_setup_guide';

Future<void> showSetupGuideDialog(
  BuildContext context, {
  bool autoTriggered = false,
}) async {
  final prefs = await SharedPreferences.getInstance();
  final alreadyHidden = prefs.getBool(_kHideSetupGuideKey) ?? false;

  // If triggered automatically on app launch and user opted out, don't show
  if (autoTriggered && alreadyHidden) {
    return;
  }

  if (!context.mounted) return;

  await showFDialog(
    context: context,
    builder: (dialogContext, style, anim) => FDialog(
      constraints: const BoxConstraints(minWidth: 280, maxWidth: 500, maxHeight: 460),
      builder: (context, style) => SetupGuideContent(
        initialHideNextTime: alreadyHidden,
        onSavePreference: (hide) async {
          await prefs.setBool(_kHideSetupGuideKey, hide);
        },
      ),
    ),
  );
}

class SetupGuideContent extends StatefulWidget {
  final bool initialHideNextTime;
  final ValueChanged<bool> onSavePreference;

  const SetupGuideContent({
    super.key,
    required this.initialHideNextTime,
    required this.onSavePreference,
  });

  @override
  State<SetupGuideContent> createState() => _SetupGuideContentState();
}

class _SetupGuideContentState extends State<SetupGuideContent> {
  late bool _hideNextTime;

  @override
  void initState() {
    super.initState();
    _hideNextTime = widget.initialHideNextTime;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: context.theme.colors.primary.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  FLucideIcons.video,
                  size: 18,
                  color: context.theme.colors.primary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Cam Studio Setup Guide',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'Zero-internet local multi-cam production',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: context.theme.colors.mutedForeground,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          // 2. Network Requirement Notice
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: context.theme.colors.secondary,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: context.theme.colors.border),
            ),
            child: Row(
              children: [
                Icon(
                  FLucideIcons.wifi,
                  size: 15,
                  color: context.theme.colors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'All phones must connect to the same Wi-Fi router or the Host phone’s Hotspot.',
                    style: TextStyle(
                      fontSize: 11,
                      color: context.theme.colors.foreground,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 8),

          // 3. Scrollable Tabs Section
          Flexible(
            child: SingleChildScrollView(
              child: FTabs(
                children: [
                  FTabEntry(
                    label: const Text('Director (Host)'),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildStep(
                            context,
                            number: '1',
                            title: 'Start Host Studio',
                            desc: 'Tap "Start Host Studio" to launch the local signaling server & mDNS broadcaster.',
                          ),
                          _buildStep(
                            context,
                            number: '2',
                            title: 'Share the 6-Digit OTP',
                            desc: 'Show the 6-digit session code (and local IP address) to your camera operators.',
                          ),
                          _buildStep(
                            context,
                            number: '3',
                            title: 'Monitor Lobby & Rename',
                            desc: 'Watch cameras join slots 1–8. Tap "Rename" to set labels like "Stage Left" or "Podium".',
                          ),
                          _buildStep(
                            context,
                            number: '4',
                            title: 'Open Studio & Switch Live',
                            desc: 'In the multiview grid, tap any slot to cut it to the Program monitor. Live audio un-mutes automatically!',
                          ),
                        ],
                      ),
                    ),
                  ),
                  FTabEntry(
                    label: const Text('Camera Unit'),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildStep(
                            context,
                            number: '1',
                            title: 'Join Same Network',
                            desc: 'Connect your phone to the same Wi-Fi or Host Hotspot, then tap "Join as Camera".',
                          ),
                          _buildStep(
                            context,
                            number: '2',
                            title: 'Select Host & Name',
                            desc: 'Select the auto-discovered Host from the list (or enter the IP) and set your camera name.',
                          ),
                          _buildStep(
                            context,
                            number: '3',
                            title: 'Enter 6-Digit OTP',
                            desc: 'Type the 6-digit code shown on the Director’s screen to pair securely.',
                          ),
                          _buildStep(
                            context,
                            number: '4',
                            title: 'Watch the Tally Border',
                            desc: 'Green border = Standby (Preview stream). Red border = LIVE ON AIR! Use "Flip" to toggle front/back lens.',
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 8),

          // 4. Footer: Don't show again toggle + Got it button
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: FSwitch(
                  value: _hideNextTime,
                  label: Text(
                    'Hide next time',
                    style: TextStyle(
                      fontSize: 12,
                      color: context.theme.colors.mutedForeground,
                    ),
                  ),
                  onChange: (val) {
                    setState(() => _hideNextTime = val);
                    widget.onSavePreference(val);
                  },
                ),
              ),
              const SizedBox(width: 8),
              FButton(
                size: FButtonSizeVariant.sm,
                onPress: () => Navigator.of(context).pop(),
                child: const Text('Got it!'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStep(
    BuildContext context, {
    required String number,
    required String title,
    required String desc,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 18,
            height: 18,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: context.theme.colors.primary,
              shape: BoxShape.circle,
            ),
            child: Text(
              number,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.bold,
                color: context.theme.colors.primaryForeground,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  desc,
                  style: TextStyle(
                    fontSize: 11,
                    color: context.theme.colors.mutedForeground,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
