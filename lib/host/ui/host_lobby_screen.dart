import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../core/constants.dart';
import '../services/host_discovery_service.dart';
import '../services/host_signaling_server.dart';
import '../services/host_webrtc_manager.dart';
import 'host_studio_screen.dart';
import 'widgets/connected_camera_card.dart';
import 'widgets/host_dialogs.dart';

class HostLobbyScreen extends StatefulWidget {
  final HostSignalingServer? signalingServer;
  final HostDiscoveryService? discoveryService;
  final HostWebRTCManager? webrtcManager;
  final bool autoStartServices;

  const HostLobbyScreen({
    super.key,
    this.signalingServer,
    this.discoveryService,
    this.webrtcManager,
    this.autoStartServices = true,
  });

  @override
  State<HostLobbyScreen> createState() => _HostLobbyScreenState();
}

class _HostLobbyScreenState extends State<HostLobbyScreen> {
  late final HostDiscoveryService _discoveryService;
  late final HostSignalingServer _signalingServer;
  late final HostWebRTCManager _webrtcManager;
  late final bool _ownsSignaling;
  late final bool _ownsDiscovery;
  late final bool _ownsWebrtc;
  bool _isInitializing = true;

  @override
  void initState() {
    super.initState();
    _ownsDiscovery = widget.discoveryService == null;
    _ownsSignaling = widget.signalingServer == null;
    _ownsWebrtc = widget.webrtcManager == null;

    _discoveryService = widget.discoveryService ?? HostDiscoveryService();
    _signalingServer = widget.signalingServer ?? HostSignalingServer();
    _webrtcManager = widget.webrtcManager ?? HostWebRTCManager(signalingServer: _signalingServer);

    if (widget.autoStartServices) {
      _initHost();
    } else {
      _isInitializing = false;
    }
  }

  Future<void> _initHost() async {
    try {
      await WakelockPlus.enable();
      await _signalingServer.start();
      await _discoveryService.startBroadcast(
        port: _signalingServer.port,
        hostIp: _signalingServer.hostIp,
      );
    } catch (_) {}
    if (mounted) {
      setState(() => _isInitializing = false);
    }
  }

  @override
  void dispose() {
    if (widget.autoStartServices) {
      try {
        WakelockPlus.disable();
      } catch (_) {}
    }
    if (_ownsDiscovery) {
      _discoveryService.stopBroadcast();
    }
    if (_ownsSignaling) {
      _signalingServer.stop();
    }
    if (_ownsWebrtc) {
      _webrtcManager.dispose();
    }
    super.dispose();
  }

  void _toggleLive(String cameraId) {
    _signalingServer.toggleLiveCamera(cameraId);
    if (_signalingServer.liveCameraId == cameraId &&
        _webrtcManager.getRenderer(cameraId)?.srcObject == null) {
      _webrtcManager.requestOffer(cameraId);
    }
  }

  void _openStudio() {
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
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_signalingServer, _webrtcManager]),
      builder: (context, _) {
        final cameras = _signalingServer.cameras;
        final liveId = _signalingServer.liveCameraId;
        final previewId = _signalingServer.previewCameraId;
        final livePeer = liveId != null ? _signalingServer.getCamera(liveId) : null;
        final previewPeer = previewId != null ? _signalingServer.getCamera(previewId) : null;
        final hostIp = _signalingServer.hostIp ?? 'Detecting IP...';
        final altIps = _signalingServer.localIps.skip(1).toList();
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
              if (livePeer != null) ...[
                FBadge(
                  variant: FBadgeVariant.destructive,
                  child: Text('LIVE: CAM ${livePeer.slot}'),
                ),
                const SizedBox(width: 6),
              ],
              FBadge(
                variant: _discoveryService.isBroadcasting || _signalingServer.isRunning
                    ? FBadgeVariant.primary
                    : FBadgeVariant.secondary,
                child: Text(
                  _discoveryService.isBroadcasting || _signalingServer.isRunning
                      ? 'ONLINE'
                      : 'OFFLINE',
                ),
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
                                vertical: 20,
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
                                  const SizedBox(height: 12),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    alignment: WrapAlignment.center,
                                    children: [
                                      FButton(
                                        variant: FButtonVariant.outline,
                                        size: FButtonSizeVariant.xs,
                                        mainAxisSize: MainAxisSize.min,
                                        onPress: () {
                                          Clipboard.setData(ClipboardData(text: otp));
                                          showFToast(
                                            context: context,
                                            title: const Text('OTP Copied'),
                                            description: Text('Pairing code $otp copied.'),
                                          );
                                        },
                                        prefix: const Icon(FLucideIcons.copy, size: 13),
                                        child: const Text('Copy OTP'),
                                      ),
                                      FButton(
                                        variant: FButtonVariant.outline,
                                        size: FButtonSizeVariant.xs,
                                        mainAxisSize: MainAxisSize.min,
                                        onPress: () {
                                          _signalingServer.regenerateOtp();
                                          showFToast(
                                            context: context,
                                            title: const Text('New OTP Generated'),
                                            description: Text('New code: ${_signalingServer.otp}'),
                                          );
                                        },
                                        prefix: const Icon(FLucideIcons.refreshCw, size: 13),
                                        child: const Text('New Code'),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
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

                          const SizedBox(height: 12),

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
                                        if (altIps.isNotEmpty)
                                          Text(
                                            'Alt: ${altIps.map((ip) => '$ip:$port').join(', ')}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontFamily: 'monospace',
                                              color: context.theme.colors.mutedForeground,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  FButton(
                                    variant: FButtonVariant.outline,
                                    size: FButtonSizeVariant.sm,
                                    mainAxisSize: MainAxisSize.min,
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

                          const SizedBox(height: 20),

                          // Connected Cameras Section Header
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Row(
                                  children: [
                                    Icon(
                                      FLucideIcons.layoutGrid,
                                      size: 16,
                                      color: context.theme.colors.foreground,
                                    ),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: Text(
                                        'Connected Cams',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          color: context.theme.colors.foreground,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              FBadge(
                                variant: cameras.isEmpty
                                    ? FBadgeVariant.secondary
                                    : FBadgeVariant.primary,
                                child: Text('${cameras.length} / ${AppConstants.maxCameras}'),
                              ),
                            ],
                          ),

                          // Quick Live / Preview Tally Bar when cameras are connected
                          if (cameras.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              decoration: BoxDecoration(
                                color: context.theme.colors.card,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: livePeer != null
                                      ? const Color(0xFFEF4444)
                                      : context.theme.colors.border,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: livePeer != null
                                          ? const Color(0xFFEF4444)
                                          : const Color(0xFF10B981),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      livePeer != null
                                          ? 'ON AIR: CAM ${livePeer.slot} • ${livePeer.name}'
                                          : previewPeer != null
                                          ? 'NEXT UP: CAM ${previewPeer.slot} • ${previewPeer.name}'
                                          : 'PROGRAM STANDBY • Tap a cam to switch',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  if (previewPeer != null || livePeer != null) ...[
                                    const SizedBox(width: 8),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: [
                                        if (previewPeer != null)
                                          FButton(
                                            variant: FButtonVariant.destructive,
                                            size: FButtonSizeVariant.xs,
                                            mainAxisSize: MainAxisSize.min,
                                            onPress: _signalingServer.cutPreviewToLive,
                                            prefix: const Icon(FLucideIcons.arrowLeftRight, size: 13),
                                            child: const Text('SWITCH'),
                                          ),
                                        if (livePeer != null)
                                          FButton(
                                            variant: FButtonVariant.outline,
                                            size: FButtonSizeVariant.xs,
                                            mainAxisSize: MainAxisSize.min,
                                            onPress: () => _signalingServer.setLiveCamera(null),
                                            child: const Text('Standby'),
                                          ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],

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
                                padding: const EdgeInsets.only(bottom: 10),
                                child: ConnectedCameraCard(
                                  peer: peer,
                                  renderer: _webrtcManager.getRenderer(peer.id),
                                  isLive: peer.id == liveId,
                                  isPreview: peer.id == previewId,
                                  onTakeLive: () => _toggleLive(peer.id),
                                  onTakePreview: () => _signalingServer.setPreviewCamera(peer.id),
                                  onRename: () => showRenameCameraDialog(
                                    context,
                                    peer: peer,
                                    signalingServer: _signalingServer,
                                  ),
                                  onDisconnect: () => showDisconnectCameraDialog(
                                    context,
                                    peer: peer,
                                    signalingServer: _signalingServer,
                                  ),
                                ),
                              );
                            }),

                          const SizedBox(height: 24),

                          // Open Studio Switcher Button
                          SizedBox(
                            width: double.infinity,
                            child: FButton(
                              onPress: _openStudio,
                              prefix: const Icon(FLucideIcons.clapperboard),
                              child: Flexible(
                                child: Text(
                                  cameras.isEmpty
                                      ? 'Open Studio (0 Cams)'
                                      : 'Open Studio (${cameras.length} Active)',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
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
