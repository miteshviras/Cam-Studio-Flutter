import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../core/constants.dart';
import '../../core/models/camera_peer.dart';
import '../services/host_discovery_service.dart';
import '../services/host_signaling_server.dart';
import '../services/host_webrtc_manager.dart';
import 'host_studio_screen.dart';

class HostLobbyScreen extends StatefulWidget {
  const HostLobbyScreen({super.key});

  @override
  State<HostLobbyScreen> createState() => _HostLobbyScreenState();
}

class _HostLobbyScreenState extends State<HostLobbyScreen> {
  final HostDiscoveryService _discoveryService = HostDiscoveryService();
  final HostSignalingServer _signalingServer = HostSignalingServer();
  late final HostWebRTCManager _webrtcManager;
  bool _isInitializing = true;

  @override
  void initState() {
    super.initState();
    _webrtcManager = HostWebRTCManager(signalingServer: _signalingServer);
    _initHost();
  }

  Future<void> _initHost() async {
    try {
      await WakelockPlus.enable();
      await _signalingServer.start();
      await _discoveryService.startBroadcast(port: _signalingServer.port);
    } catch (_) {}
    if (mounted) {
      setState(() => _isInitializing = false);
    }
  }

  @override
  void dispose() {
    WakelockPlus.disable();
    _discoveryService.stopBroadcast();
    _signalingServer.stop();
    _webrtcManager.dispose();
    super.dispose();
  }

  Future<void> _showRenameDialog(CameraPeer peer) async {
    final controller = TextEditingController(text: peer.name);
    final newName = await showFDialog<String>(
      context: context,
      builder: (dialogContext, style, anim) => FDialog(
        builder: (context, style) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Rename Slot ${peer.slot}',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Update the display name for this camera feed across the studio.',
                style: TextStyle(
                  fontSize: 13,
                  color: context.theme.colors.mutedForeground,
                ),
              ),
              const SizedBox(height: 16),
              FTextField(
                control: FTextFieldControl.managed(controller: controller),
                hint: 'e.g., Close-Up Left',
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
                    child: const Text('Save Name'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (newName != null && newName.trim().isNotEmpty) {
      _signalingServer.renameCamera(peer.id, newName.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _signalingServer,
      builder: (context, _) {
        final cameras = _signalingServer.cameras;
        final hostIp = _signalingServer.hostIp ?? 'Detecting IP...';
        final port = _signalingServer.port;
        final otp = _signalingServer.otp;

        return FScaffold(
          header: FHeader.nested(
            title: const Text('Director Lobby'),
            prefixes: [
              FHeaderAction.back(
                onPress: () => Navigator.of(context).pop(),
              ),
            ],
            suffixes: [
              FBadge(
                variant: _discoveryService.isBroadcasting
                    ? FBadgeVariant.primary
                    : FBadgeVariant.secondary,
                child: Text(_discoveryService.isBroadcasting ? 'ONLINE' : 'OFFLINE'),
              ),
            ],
          ),
          child: _isInitializing
              ? const Center(child: Text('Starting Studio Server...'))
              : SingleChildScrollView(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 580),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // OTP Display Card
                          FCard(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 24,
                                horizontal: 20,
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    'SESSION PAIRING CODE',
                                    style: TextStyle(
                                      fontSize: 12,
                                      letterSpacing: 1.5,
                                      fontWeight: FontWeight.w700,
                                      color: context.theme.colors.mutedForeground,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  // 6-digit styled OTP boxes (wrapped in FittedBox to prevent any RenderFlex overflow on small screens)
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: List.generate(6, (index) {
                                        final digit = index < otp.length ? otp[index] : '-';
                                        return Container(
                                          width: 42,
                                          height: 52,
                                          margin: const EdgeInsets.symmetric(horizontal: 3),
                                          decoration: BoxDecoration(
                                            color: context.theme.colors.secondary,
                                            borderRadius: BorderRadius.circular(8),
                                            border: Border.all(
                                              color: context.theme.colors.border,
                                              width: 1.5,
                                            ),
                                          ),
                                          alignment: Alignment.center,
                                          child: Text(
                                            digit,
                                            style: const TextStyle(
                                              fontSize: 24,
                                              fontWeight: FontWeight.bold,
                                              fontFamily: 'monospace',
                                            ),
                                          ),
                                        );
                                      }),
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    'Enter this OTP on camera phones connected to the same Wi-Fi or Hotspot.',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: context.theme.colors.mutedForeground,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                          ),

                          const SizedBox(height: 16),

                          // Network & Connection Info
                          FCard(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                children: [
                                  Icon(
                                    FLucideIcons.wifi,
                                    size: 22,
                                    color: context.theme.colors.primary,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Host Local Address',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: context.theme.colors.mutedForeground,
                                          ),
                                        ),
                                        Text(
                                          '$hostIp:$port',
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600,
                                            fontFamily: 'monospace',
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  FButton(
                                    variant: FButtonVariant.outline,
                                    size: FButtonSizeVariant.sm,
                                    onPress: () {
                                      Clipboard.setData(
                                        ClipboardData(text: '$hostIp:$port'),
                                      );
                                      showFToast(
                                        context: context,
                                        title: const Text('Address Copied'),
                                        description: const Text('Local address copied to clipboard.'),
                                      );
                                    },
                                    prefix: const Icon(FLucideIcons.copy, size: 14),
                                    child: const Text('Copy'),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          const SizedBox(height: 24),

                          // Connected Cameras Section Header
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Connected Cameras',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: context.theme.colors.foreground,
                                ),
                              ),
                              FBadge(
                                variant: cameras.isEmpty
                                    ? FBadgeVariant.secondary
                                    : FBadgeVariant.primary,
                                child: Text('${cameras.length} / ${AppConstants.maxCameras}'),
                              ),
                            ],
                          ),

                          const SizedBox(height: 12),

                          if (cameras.isEmpty)
                            FCard(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
                                child: Column(
                                  children: [
                                    Icon(
                                      FLucideIcons.camera,
                                      size: 36,
                                      color: context.theme.colors.mutedForeground,
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      'Waiting for camera devices...',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w500,
                                        color: context.theme.colors.foreground,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Open Cam Studio on other phones, select "Camera Unit", and enter the 6-digit OTP.',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: context.theme.colors.mutedForeground,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                  ],
                                ),
                              ),
                            )
                          else
                            ...cameras.map((peer) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: FCard(
                                  child: Padding(
                                    padding: const EdgeInsets.all(14),
                                    child: Row(
                                      children: [
                                        FBadge(
                                          variant: FBadgeVariant.outline,
                                          child: Text('CAM ${peer.slot}'),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                peer.name,
                                                style: const TextStyle(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                              Text(
                                                'ID: ${peer.id.substring(0, peer.id.length > 8 ? 8 : peer.id.length)} • Ready for Live',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: context.theme.colors.mutedForeground,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        FButton(
                                          variant: FButtonVariant.outline,
                                          size: FButtonSizeVariant.sm,
                                          onPress: () => _showRenameDialog(peer),
                                          prefix: const Icon(FLucideIcons.pencil, size: 14),
                                          child: const Text('Rename'),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }),

                          const SizedBox(height: 32),

                          // Open Studio Button
                          SizedBox(
                            width: double.infinity,
                            child: FButton(
                              onPress: () {
                                Navigator.of(context).push(
                                  PageRouteBuilder(
                                    pageBuilder: (context, anim, secondaryAnim) => HostStudioScreen(
                                      signalingServer: _signalingServer,
                                      discoveryService: _discoveryService,
                                      webrtcManager: _webrtcManager,
                                    ),
                                    transitionsBuilder: (context, anim, secondaryAnim, child) =>
                                        FadeTransition(opacity: anim, child: child),
                                  ),
                                );
                              },
                              prefix: const Icon(FLucideIcons.clapperboard),
                              child: Text(
                                cameras.isEmpty
                                    ? 'Open Studio (0 Cameras)'
                                    : 'Open Studio (${cameras.length} Active)',
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),
                        ],
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }
}
