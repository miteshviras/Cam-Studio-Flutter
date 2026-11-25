import 'package:flutter/widgets.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:forui/forui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../core/models/stream_profile.dart';
import '../services/camera_signaling_client.dart';
import '../services/camera_webrtc_sender.dart';

class CameraViewfinderScreen extends StatefulWidget {
  final CameraSignalingClient signalingClient;

  const CameraViewfinderScreen({
    super.key,
    required this.signalingClient,
  });

  @override
  State<CameraViewfinderScreen> createState() => _CameraViewfinderScreenState();
}

class _CameraViewfinderScreenState extends State<CameraViewfinderScreen> {
  late final CameraWebRTCSender _sender;
  bool _isReady = false;

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
    widget.signalingClient.onDisconnected = () {
      if (mounted) {
        showFToast(
          context: context,
          title: const Text('Disconnected'),
          description: const Text('Disconnected from Studio Host.'),
        );
        Navigator.of(context).pop();
      }
    };
    _sender = CameraWebRTCSender(signalingClient: widget.signalingClient);
    _initStream();
  }

  Future<void> _initStream() async {
    await _sender.initialize();
    await _sender.startStreaming();
    if (mounted) {
      setState(() => _isReady = true);
    }
  }

  @override
  void dispose() {
    widget.signalingClient.onDisconnected = null;
    WakelockPlus.disable();
    _sender.dispose();
    widget.signalingClient.disconnect();
    super.dispose();
  }

  Future<void> _showRenameDialog() async {
    final controller = TextEditingController(text: widget.signalingClient.deviceName);
    final newName = await showFDialog<String>(
      context: context,
      builder: (dialogContext, style, anim) => FDialog(
        builder: (context, style) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Rename This Camera',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(
                'Synchronize a new name with the director host immediately.',
                style: TextStyle(
                  fontSize: 13,
                  color: context.theme.colors.mutedForeground,
                ),
              ),
              const SizedBox(height: 16),
              FTextField(
                control: FTextFieldControl.managed(controller: controller),
                hint: 'e.g., Balcony Wide',
                autofocus: true,
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  FButton(
                    variant: FButtonVariant.ghost,
                    onPress: () => Navigator.of(dialogContext).pop(),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  FButton(
                    onPress: () => Navigator.of(dialogContext).pop(controller.text),
                    child: const Text('Save'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (newName != null && newName.trim().isNotEmpty) {
      widget.signalingClient.sendRename(newName.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.signalingClient,
      builder: (context, _) {
        final isLive = widget.signalingClient.isLive;
        final slot = widget.signalingClient.slot ?? 1;
        final name = widget.signalingClient.deviceName;
        final profile = widget.signalingClient.currentProfile;

        // Dynamic Tally Border Color & Width
        final Color tallyColor = isLive
            ? const Color(0xFFEF4444) // Bright Red for LIVE / ON AIR
            : const Color(0xFF10B981); // Emerald for STANDBY (matches web)
        final double borderWidth = isLive ? 6.0 : 2.5;

        return FScaffold(
          childPad: false,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // 1. Camera Video Feed
              if (_isReady)
                ListenableBuilder(
                  listenable: _sender,
                  builder: (context, _) => RTCVideoView(
                    _sender.localRenderer,
                    mirror: _sender.isFrontCamera,
                    objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                  ),
                )
              else
                Container(
                  color: const Color(0xFF161922),
                  alignment: Alignment.center,
                  child: const Text('Starting camera feed...'),
                ),

              // 2. Real-time Tally Border Frame
              IgnorePointer(
                child: Container(
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: tallyColor,
                      width: borderWidth,
                    ),
                  ),
                ),
              ),

              // 3. Top Info Overlay (Tally Banner & Slot Info)
              Positioned(
                top: 24,
                left: 16,
                right: 16,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Tally status badge
                    FBadge(
                      variant: isLive
                          ? FBadgeVariant.destructive
                          : FBadgeVariant.secondary,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            margin: const EdgeInsets.only(right: 6),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isLive ? const Color(0xFFFCA5A5) : const Color(0xFF6EE7B7),
                            ),
                          ),
                          Text(
                            isLive ? 'LIVE • ON AIR' : 'STANDBY',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),

                    // Slot and Profile Badge
                    Row(
                      children: [
                        FBadge(
                          variant: FBadgeVariant.primary,
                          child: Text('CAM $slot'),
                        ),
                        const SizedBox(width: 8),
                        FBadge(
                          variant: FBadgeVariant.outline,
                          child: Text(profile == StreamProfileMode.program ? '720p 3.5M' : '360p 600k'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // 4. Center Name Tag
              Positioned(
                top: 72,
                left: 16,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xCC0B0D13),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    name.isEmpty ? 'Camera $slot' : name,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFE2E4EA),
                    ),
                  ),
                ),
              ),

              // 5. Bottom Studio Control Bar
              Positioned(
                bottom: 24,
                left: 16,
                right: 16,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xDD161922),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF262B3A)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      // Flip Camera
                      FButton(
                        variant: FButtonVariant.outline,
                        size: FButtonSizeVariant.sm,
                        onPress: () => _sender.switchCamera(),
                        prefix: const Icon(FLucideIcons.camera, size: 16),
                        child: const Text('Flip'),
                      ),

                      // Rename Camera
                      FButton(
                        variant: FButtonVariant.outline,
                        size: FButtonSizeVariant.sm,
                        onPress: _showRenameDialog,
                        prefix: const Icon(FLucideIcons.pencil, size: 16),
                        child: const Text('Rename'),
                      ),

                      // Disconnect
                      FButton(
                        variant: FButtonVariant.destructive,
                        size: FButtonSizeVariant.sm,
                        onPress: () {
                          Navigator.of(context).pop();
                        },
                        prefix: const Icon(FLucideIcons.power, size: 16),
                        child: const Text('Leave'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
