import 'package:flutter/widgets.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:forui/forui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../core/models/stream_profile.dart';
import '../services/camera_signaling_client.dart';
import '../services/camera_webrtc_sender.dart';

class CameraViewfinderScreen extends StatefulWidget {
  final CameraSignalingClient signalingClient;
  final bool startWithScreen;

  const CameraViewfinderScreen({
    super.key,
    required this.signalingClient,
    this.startWithScreen = false,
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
    _sender.onScreenShareEnded = () {
      if (mounted) {
        showFToast(
          context: context,
          title: const Text('Screen Share Stopped'),
          description: const Text('Tap Screen to share again or switch to Camera.'),
        );
      }
    };
    _initStream();
  }

  Future<void> _initStream() async {
    final started = await _sender.initialize(startWithScreen: widget.startWithScreen);
    if (started) {
      await _sender.startStreaming();
    }
    if (mounted) {
      setState(() => _isReady = true);
    }
  }

  @override
  void dispose() {
    widget.signalingClient.onDisconnected = null;
    _sender.onScreenShareEnded = null;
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
                'Rename This Source',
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
      listenable: Listenable.merge([widget.signalingClient, _sender]),
      builder: (context, _) {
        final isLive = widget.signalingClient.isLive;
        final slot = widget.signalingClient.slot ?? 1;
        final name = widget.signalingClient.deviceName;
        final profile = widget.signalingClient.currentProfile;
        final isScreen = _sender.isScreenSharing;
        final hasFeed = _sender.hasVideoFeed;

        // Dynamic Tally Border Color & Width
        final Color tallyColor = isLive
            ? const Color(0xFFEF4444) // Bright Red for LIVE / ON AIR
            : isScreen
            ? const Color(0xFF8B5CF6) // Violet accent while broadcasting screen
            : const Color(0xFF10B981); // Emerald for STANDBY
        final double borderWidth = isLive ? 6.0 : 2.5;

        return FScaffold(
          childPad: false,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // 1. Video Viewfinder (Camera) or Non-Mirroring Screen Broadcast Slate
              if (!_isReady)
                Container(
                  color: const Color(0xFF161922),
                  alignment: Alignment.center,
                  child: Text(
                    widget.startWithScreen
                        ? 'Requesting screen share permission...'
                        : 'Starting camera feed...',
                  ),
                )
              else if (isScreen && hasFeed)
                _ScreenBroadcastStage(
                  slot: slot,
                  isLive: isLive,
                  isMuted: _sender.isAudioMuted,
                )
              else if (hasFeed)
                RTCVideoView(
                  _sender.localRenderer,
                  mirror: _sender.isFrontCamera,
                  objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                )
              else
                _MissingSourceStage(
                  message: _sender.statusMessage ?? 'Capture stopped.',
                  isSwitching: _sender.isSwitchingSource,
                  onShareScreen: () => _sender.switchToScreenShare(),
                  onUseCamera: () => _sender.switchToCamera(),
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
                              color: isLive
                                  ? const Color(0xFFFCA5A5)
                                  : isScreen
                                  ? const Color(0xFFC4B5FD)
                                  : const Color(0xFF6EE7B7),
                            ),
                          ),
                          Text(
                            isLive
                                ? (isScreen ? 'LIVE • SCREEN' : 'LIVE • ON AIR')
                                : (isScreen ? 'SCREEN SHARE' : 'STANDBY'),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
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

              // 4. Name Tag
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
                    name.isEmpty ? 'CAM $slot' : name,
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
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xDD161922),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF262B3A)),
                  ),
                  child: Wrap(
                    alignment: WrapAlignment.spaceEvenly,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (!isScreen && hasFeed)
                        FButton(
                          variant: FButtonVariant.outline,
                          size: FButtonSizeVariant.sm,
                          onPress: () => _sender.switchCamera(),
                          prefix: const Icon(FLucideIcons.camera, size: 15),
                          child: const Text('Flip'),
                        ),
                      FButton(
                        variant: isScreen ? FButtonVariant.primary : FButtonVariant.outline,
                        size: FButtonSizeVariant.sm,
                        onPress: _sender.isSwitchingSource
                            ? null
                            : () {
                                if (isScreen) {
                                  _sender.switchToCamera();
                                } else {
                                  _sender.switchToScreenShare();
                                }
                              },
                        prefix: Icon(
                          isScreen ? FLucideIcons.camera : FLucideIcons.screenShare,
                          size: 15,
                        ),
                        child: Text(isScreen ? 'Camera' : 'Screen'),
                      ),
                      FButton(
                        variant: _sender.isAudioMuted
                            ? FButtonVariant.destructive
                            : FButtonVariant.outline,
                        size: FButtonSizeVariant.sm,
                        onPress: () => _sender.toggleMute(),
                        prefix: Icon(
                          _sender.isAudioMuted ? FLucideIcons.micOff : FLucideIcons.mic,
                          size: 15,
                        ),
                        child: Text(_sender.isAudioMuted ? 'Muted' : 'Mic'),
                      ),
                      FButton(
                        variant: FButtonVariant.outline,
                        size: FButtonSizeVariant.sm,
                        onPress: _showRenameDialog,
                        prefix: const Icon(FLucideIcons.pencil, size: 15),
                        child: const Text('Rename'),
                      ),
                      FButton(
                        variant: FButtonVariant.destructive,
                        size: FButtonSizeVariant.sm,
                        onPress: () {
                          Navigator.of(context).pop();
                        },
                        prefix: const Icon(FLucideIcons.power, size: 15),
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

class _ScreenBroadcastStage extends StatelessWidget {
  final int slot;
  final bool isLive;
  final bool isMuted;

  const _ScreenBroadcastStage({
    required this.slot,
    required this.isLive,
    required this.isMuted,
  });

  @override
  Widget build(BuildContext context) {
    final accent = isLive ? const Color(0xFFEF4444) : const Color(0xFF8B5CF6);
    return Container(
      color: const Color(0xFF0B0D13),
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: accent.withValues(alpha: 0.16),
                  border: Border.all(color: accent.withValues(alpha: 0.55), width: 2),
                ),
                child: Icon(FLucideIcons.screenShare, size: 32, color: accent),
              ),
              const SizedBox(height: 18),
              Text(
                isLive ? 'BROADCASTING PHONE SCREEN' : 'SCREEN SHARE ACTIVE (CAM $slot)',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                  color: Color(0xFFE2E4EA),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'You can switch to another app, browser, or presentation — your display continues streaming in the background.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.45,
                  color: context.theme.colors.mutedForeground,
                ),
              ),
              const SizedBox(height: 14),
              FBadge(
                variant: isMuted ? FBadgeVariant.secondary : FBadgeVariant.outline,
                child: Text(isMuted ? 'Mic Muted' : 'Mic Audio Active'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MissingSourceStage extends StatelessWidget {
  final String message;
  final bool isSwitching;
  final VoidCallback onShareScreen;
  final VoidCallback onUseCamera;

  const _MissingSourceStage({
    required this.message,
    required this.isSwitching,
    required this.onShareScreen,
    required this.onUseCamera,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF0B0D13),
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                FLucideIcons.screenShare,
                size: 44,
                color: context.theme.colors.mutedForeground,
              ),
              const SizedBox(height: 12),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFE2E4EA),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  FButton(
                    variant: FButtonVariant.primary,
                    size: FButtonSizeVariant.sm,
                    onPress: isSwitching ? null : onShareScreen,
                    prefix: const Icon(FLucideIcons.screenShare, size: 15),
                    child: const Text('Share Screen'),
                  ),
                  const SizedBox(width: 10),
                  FButton(
                    variant: FButtonVariant.outline,
                    size: FButtonSizeVariant.sm,
                    onPress: isSwitching ? null : onUseCamera,
                    prefix: const Icon(FLucideIcons.camera, size: 15),
                    child: const Text('Use Camera'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
