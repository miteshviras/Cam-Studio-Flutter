import 'package:flutter/widgets.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:forui/forui.dart';

import '../../core/constants.dart';
import '../../core/models/camera_peer.dart';
import '../services/host_discovery_service.dart';
import '../services/host_signaling_server.dart';
import '../services/host_webrtc_manager.dart';

class HostStudioScreen extends StatefulWidget {
  final HostSignalingServer signalingServer;
  final HostDiscoveryService discoveryService;
  final HostWebRTCManager webrtcManager;

  const HostStudioScreen({
    super.key,
    required this.signalingServer,
    required this.discoveryService,
    required this.webrtcManager,
  });

  @override
  State<HostStudioScreen> createState() => _HostStudioScreenState();
}

class _HostStudioScreenState extends State<HostStudioScreen> {
  @override
  void initState() {
    super.initState();
    // For any camera that is already connected but doesn't have an active stream yet, request offer
    for (final cam in widget.signalingServer.cameras) {
      if (widget.webrtcManager.getRenderer(cam.id)?.srcObject == null) {
        widget.webrtcManager.requestOffer(cam.id);
      }
    }
  }

  void _switchLive(String cameraId) {
    widget.signalingServer.setLiveCamera(cameraId);
    widget.webrtcManager.updateAudioRouting(cameraId);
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
                'Rename CAM ${peer.slot}',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(
                'Update camera name across all multiview monitors.',
                style: TextStyle(
                  fontSize: 13,
                  color: context.theme.colors.mutedForeground,
                ),
              ),
              const SizedBox(height: 16),
              FTextField(
                control: FTextFieldControl.managed(controller: controller),
                hint: 'e.g., Close-Up Podium',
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
      widget.signalingServer.renameCamera(peer.id, newName.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([widget.signalingServer, widget.webrtcManager]),
      builder: (context, _) {
        final liveId = widget.signalingServer.liveCameraId;
        final livePeer = liveId != null ? widget.signalingServer.getCamera(liveId) : null;
        final liveRenderer = liveId != null ? widget.webrtcManager.getRenderer(liveId) : null;
        final totalCameras = widget.signalingServer.cameras.length;

        return FScaffold(
          header: FHeader.nested(
            title: const Text('Studio'),
            prefixes: [
              FHeaderAction.back(
                onPress: () => Navigator.of(context).pop(),
              ),
            ],
            suffixes: [
              FBadge(
                variant: livePeer != null
                    ? FBadgeVariant.destructive
                    : FBadgeVariant.secondary,
                child: Text(livePeer != null ? 'LIVE: CAM ${livePeer.slot}' : 'STANDBY'),
              ),
              const SizedBox(width: 8),
              FBadge(
                variant: FBadgeVariant.outline,
                child: Text('$totalCameras/${AppConstants.maxCameras} Cams'),
              ),
            ],
          ),
          childPad: false,
          child: Column(
            children: [
              // 1. PROGRAM MONITOR (Top Section)
              Expanded(
                flex: 4,
                child: Container(
                  margin: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0B0D13),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: livePeer != null
                          ? const Color(0xFFEF4444)
                          : const Color(0xFF262B3A),
                      width: livePeer != null ? 3.0 : 1.5,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (liveRenderer != null && liveRenderer.srcObject != null)
                          RTCVideoView(
                            liveRenderer,
                            objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                          )
                        else
                          Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  FLucideIcons.clapperboard,
                                  size: 44,
                                  color: context.theme.colors.mutedForeground,
                                ),
                                const SizedBox(height: 10),
                                const Text(
                                  'PROGRAM OUTPUT',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 1.2,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Tap any camera slot below to switch to Live.',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: context.theme.colors.mutedForeground,
                                  ),
                                ),
                              ],
                            ),
                          ),

                        // Program Monitor Badges Overlay
                        Positioned(
                          top: 10,
                          left: 10,
                          child: FBadge(
                            variant: livePeer != null
                                ? FBadgeVariant.destructive
                                : FBadgeVariant.secondary,
                            child: const Text('PROGRAM (PGM)'),
                          ),
                        ),

                        if (livePeer != null)
                          Positioned(
                            bottom: 10,
                            left: 10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: const Color(0xCC000000),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                'CAM ${livePeer.slot}: ${livePeer.name}',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFFFFFFFF),
                                ),
                              ),
                            ),
                          ),

                        if (livePeer != null)
                          Positioned(
                            top: 10,
                            right: 10,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: const Color(0xCC000000),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    FLucideIcons.volume2,
                                    size: 14,
                                    color: const Color(0xFF10B981),
                                  ),
                                  const SizedBox(width: 4),
                                  const Text(
                                    'AUDIO LIVE',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF10B981),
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

              // 2. MULTIVIEW 8-SLOT SWITCHER (Bottom Section)
              Expanded(
                flex: 5,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: GridView.builder(
                    itemCount: AppConstants.maxCameras,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 4,
                      crossAxisSpacing: 6,
                      mainAxisSpacing: 6,
                      childAspectRatio: 1.35,
                    ),
                    itemBuilder: (context, index) {
                      final slotNumber = index + 1;
                      CameraPeer? peer;
                      for (final p in widget.signalingServer.cameras) {
                        if (p.slot == slotNumber) {
                          peer = p;
                          break;
                        }
                      }

                      if (peer != null) {
                        final isLive = peer.id == liveId;
                        final renderer = widget.webrtcManager.getRenderer(peer.id);

                        return GestureDetector(
                          onTap: () {
                            _switchLive(peer!.id);
                            if (renderer?.srcObject == null) {
                              widget.webrtcManager.requestOffer(peer.id);
                            }
                          },
                          child: Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFF161922),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: isLive
                                    ? const Color(0xFFEF4444)
                                    : const Color(0xFF3B4358),
                                width: isLive ? 3.0 : 1.0,
                              ),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(5),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  // Video View
                                  if (renderer != null && renderer.srcObject != null)
                                    RTCVideoView(
                                      renderer,
                                      objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                                    )
                                  else
                                    Center(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            FLucideIcons.video,
                                            size: 20,
                                            color: context.theme.colors.mutedForeground,
                                          ),
                                          const SizedBox(height: 2),
                                          const Text(
                                            'Connecting',
                                            style: TextStyle(fontSize: 10),
                                          ),
                                        ],
                                      ),
                                    ),

                                  // Slot Badge
                                  Positioned(
                                    top: 4,
                                    left: 4,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: isLive ? const Color(0xFFEF4444) : const Color(0xCC000000),
                                        borderRadius: BorderRadius.circular(3),
                                      ),
                                      child: Text(
                                        'CAM $slotNumber',
                                        style: const TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFFFFFFFF),
                                        ),
                                      ),
                                    ),
                                  ),

                                  // Rename Quick Action
                                  Positioned(
                                    top: 2,
                                    right: 2,
                                    child: GestureDetector(
                                      onTap: () => _showRenameDialog(peer!),
                                      child: Container(
                                        padding: const EdgeInsets.all(3),
                                        decoration: const BoxDecoration(
                                          color: Color(0xAA000000),
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          FLucideIcons.pencil,
                                          size: 11,
                                          color: Color(0xFFE2E4EA),
                                        ),
                                      ),
                                    ),
                                  ),

                                  // Camera Name Bottom
                                  Positioned(
                                    bottom: 3,
                                    left: 4,
                                    right: 4,
                                    child: Text(
                                      peer.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                        color: isLive ? const Color(0xFFEF4444) : const Color(0xFFE2E4EA),
                                        shadows: const [
                                          Shadow(color: Color(0xFF000000), blurRadius: 4),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      } else {
                        // Empty Slot
                        return Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFF0B0D13),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: const Color(0xFF262B3A),
                              width: 1.0,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'CAM $slotNumber',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: context.theme.colors.mutedForeground,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Empty',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  color: context.theme.colors.mutedForeground,
                                ),
                              ),
                            ],
                          ),
                        );
                      }
                    },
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
