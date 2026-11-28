import 'package:flutter/widgets.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:forui/forui.dart';

import '../../core/constants.dart';
import '../../core/models/camera_peer.dart';
import '../services/host_discovery_service.dart';
import '../services/host_signaling_server.dart';
import '../services/host_webrtc_manager.dart';
import 'widgets/connected_camera_card.dart';
import 'widgets/host_dialogs.dart';

enum _StudioSourceFilter {
  connected,
  all,
}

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
  _StudioSourceFilter _sourceFilter = _StudioSourceFilter.connected;

  @override
  void initState() {
    super.initState();
    // For any camera that is already connected but doesn't have an active stream yet, request offer.
    for (final cam in widget.signalingServer.cameras) {
      if (widget.webrtcManager.getRenderer(cam.id)?.srcObject == null) {
        widget.webrtcManager.requestOffer(cam.id);
      }
    }
  }

  void _setLive(String? cameraId) {
    widget.signalingServer.setLiveCamera(cameraId);
    if (cameraId != null && widget.webrtcManager.getRenderer(cameraId)?.srcObject == null) {
      widget.webrtcManager.requestOffer(cameraId);
    }
  }

  void _toggleLive(String cameraId) {
    widget.signalingServer.toggleLiveCamera(cameraId);
    if (widget.signalingServer.liveCameraId == cameraId &&
        widget.webrtcManager.getRenderer(cameraId)?.srcObject == null) {
      widget.webrtcManager.requestOffer(cameraId);
    }
  }

  void _cutPreviewToLive() {
    widget.signalingServer.cutPreviewToLive();
    final liveId = widget.signalingServer.liveCameraId;
    if (liveId != null && widget.webrtcManager.getRenderer(liveId)?.srcObject == null) {
      widget.webrtcManager.requestOffer(liveId);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([widget.signalingServer, widget.webrtcManager]),
      builder: (context, _) {
        final cameras = widget.signalingServer.cameras;
        final liveId = widget.signalingServer.liveCameraId;
        final previewId = widget.signalingServer.previewCameraId;
        final livePeer = liveId != null ? widget.signalingServer.getCamera(liveId) : null;
        final previewPeer = previewId != null ? widget.signalingServer.getCamera(previewId) : null;
        final liveRenderer = liveId != null ? widget.webrtcManager.getRenderer(liveId) : null;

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
              const SizedBox(width: 6),
              FHeaderAction(
                icon: const Icon(FLucideIcons.keyRound),
                onPress: () => showPairingInfoDialog(
                  context,
                  signalingServer: widget.signalingServer,
                ),
              ),
              const SizedBox(width: 4),
              FBadge(
                variant: FBadgeVariant.outline,
                child: Text('${cameras.length}/${AppConstants.maxCameras}'),
              ),
            ],
          ),
          childPad: false,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isCompactLandscape =
                  constraints.maxWidth > constraints.maxHeight && constraints.maxHeight < 520;

              if (isCompactLandscape) {
                return Row(
                  children: [
                    Expanded(
                      flex: 5,
                      child: Column(
                        children: [
                          Expanded(
                            child: _buildProgramMonitor(context, livePeer, liveRenderer),
                          ),
                          _buildTransitionBar(context, cameras, livePeer, previewPeer),
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 6,
                      child: _buildSourcesSection(
                        context,
                        cameras: cameras,
                        liveId: liveId,
                        previewId: previewId,
                        availableWidth: constraints.maxWidth * (6 / 11),
                      ),
                    ),
                  ],
                );
              }

              final monitorHeight = (constraints.maxHeight * 0.30).clamp(155.0, 240.0);

              return Column(
                children: [
                  SizedBox(
                    height: monitorHeight,
                    child: _buildProgramMonitor(context, livePeer, liveRenderer),
                  ),
                  _buildTransitionBar(context, cameras, livePeer, previewPeer),
                  Expanded(
                    child: _buildSourcesSection(
                      context,
                      cameras: cameras,
                      liveId: liveId,
                      previewId: previewId,
                      availableWidth: constraints.maxWidth,
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildProgramMonitor(
    BuildContext context,
    CameraPeer? livePeer,
    RTCVideoRenderer? liveRenderer,
  ) {
    return Container(
      margin: const EdgeInsets.fromLTRB(10, 8, 10, 6),
      decoration: BoxDecoration(
        color: const Color(0xFF0B0D13),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: livePeer != null ? const Color(0xFFEF4444) : const Color(0xFF262B3A),
          width: livePeer != null ? 2.5 : 1.5,
        ),
        boxShadow: livePeer != null
            ? [
                BoxShadow(
                  color: const Color(0xFFEF4444).withValues(alpha: 0.28),
                  blurRadius: 16,
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (liveRenderer != null && liveRenderer.srcObject != null)
              RTCVideoView(
                liveRenderer,
                objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
              )
            else if (livePeer != null)
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      FLucideIcons.radio,
                      size: 30,
                      color: Color(0xFFEF4444),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'CONNECTING LIVE • CAM ${livePeer.slot}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'monospace',
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      livePeer.name,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFFFCA5A5),
                      ),
                    ),
                  ],
                ),
              )
            else
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        FLucideIcons.tv,
                        size: 34,
                        color: context.theme.colors.mutedForeground,
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'PROGRAM ON STANDBY',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.1,
                          fontFamily: 'monospace',
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Select a connected camera below to switch it ON AIR.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          color: context.theme.colors.mutedForeground,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            // Top-left Program Badge
            Positioned(
              top: 10,
              left: 10,
              child: FBadge(
                variant: livePeer != null ? FBadgeVariant.destructive : FBadgeVariant.secondary,
                child: Text(
                  livePeer != null ? 'ON AIR • CAM ${livePeer.slot}' : 'PROGRAM (PGM)',
                ),
              ),
            ),

            // Top-right Audio & Profile Indicator
            if (livePeer != null)
              Positioned(
                top: 10,
                right: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xCC000000),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0xFF262B3A)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        FLucideIcons.volume2,
                        size: 13,
                        color: Color(0xFF10B981),
                      ),
                      SizedBox(width: 4),
                      Text(
                        'AUDIO LIVE • 720p',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          fontFamily: 'monospace',
                          color: Color(0xFF10B981),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            // Bottom Program Camera Label
            if (livePeer != null)
              Positioned(
                bottom: 10,
                left: 10,
                right: 10,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xCC000000),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'CAM ${livePeer.slot}: ${livePeer.name}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFFFFFFF),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTransitionBar(
    BuildContext context,
    List<CameraPeer> cameras,
    CameraPeer? livePeer,
    CameraPeer? previewPeer,
  ) {
    final canSwitchNext = previewPeer != null ||
        cameras.any((cam) => cam.id != livePeer?.id);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: context.theme.colors.card,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: previewPeer != null
              ? const Color(0xFF10B981).withValues(alpha: 0.65)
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
              color: previewPeer != null
                  ? const Color(0xFF10B981)
                  : context.theme.colors.mutedForeground,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              previewPeer != null
                  ? 'NEXT UP: CAM ${previewPeer.slot} • ${previewPeer.name}'
                  : cameras.isNotEmpty
                  ? 'PREVIEW: Tap PVW on any cam to cue'
                  : 'OTP: ${widget.signalingServer.otp} • ${widget.signalingServer.hostIp ?? 'Local'}:${widget.signalingServer.port}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: previewPeer != null ? FontWeight.w700 : FontWeight.w500,
                fontFamily: 'monospace',
                color: previewPeer != null
                    ? const Color(0xFF6EE7B7)
                    : context.theme.colors.mutedForeground,
              ),
            ),
          ),
          const SizedBox(width: 8),
          if (livePeer != null) ...[
            FButton(
              variant: FButtonVariant.outline,
              size: FButtonSizeVariant.xs,
              mainAxisSize: MainAxisSize.min,
              onPress: () => _setLive(null),
              child: const Text('Standby'),
            ),
            const SizedBox(width: 6),
          ],
          FButton(
            variant: previewPeer != null ? FButtonVariant.destructive : FButtonVariant.secondary,
            size: FButtonSizeVariant.xs,
            mainAxisSize: MainAxisSize.min,
            onPress: canSwitchNext ? _cutPreviewToLive : null,
            prefix: const Icon(FLucideIcons.arrowLeftRight, size: 13),
            child: const Text('SWITCH'),
          ),
        ],
      ),
    );
  }

  Widget _buildSourcesSection(
    BuildContext context, {
    required List<CameraPeer> cameras,
    required String? liveId,
    required String? previewId,
    required double availableWidth,
  }) {
    final crossAxisCount = availableWidth >= 600 ? 4 : 2;

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Section Header + Filter Tabs (matching cam-studio-web MultiviewGrid)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(FLucideIcons.layoutGrid, size: 15),
                  const SizedBox(width: 6),
                  Text(
                    'Camera Sources (${cameras.length} Ready)',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FButton(
                    variant: _sourceFilter == _StudioSourceFilter.connected
                        ? FButtonVariant.primary
                        : FButtonVariant.outline,
                    size: FButtonSizeVariant.xs,
                    mainAxisSize: MainAxisSize.min,
                    onPress: () => setState(() => _sourceFilter = _StudioSourceFilter.connected),
                    prefix: const Icon(FLucideIcons.list, size: 12),
                    child: Text('Connected (${cameras.length})'),
                  ),
                  const SizedBox(width: 6),
                  FButton(
                    variant: _sourceFilter == _StudioSourceFilter.all
                        ? FButtonVariant.primary
                        : FButtonVariant.outline,
                    size: FButtonSizeVariant.xs,
                    mainAxisSize: MainAxisSize.min,
                    onPress: () => setState(() => _sourceFilter = _StudioSourceFilter.all),
                    prefix: const Icon(FLucideIcons.grid2x2, size: 12),
                    child: const Text('All (${AppConstants.maxCameras})'),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 8),

          // Camera List or 8-Slot Multiview Matrix
          Expanded(
            child: _sourceFilter == _StudioSourceFilter.connected
                ? _buildConnectedList(context, cameras, liveId, previewId)
                : _buildAllSlotsGrid(context, cameras, liveId, previewId, crossAxisCount),
          ),
        ],
      ),
    );
  }

  Widget _buildConnectedList(
    BuildContext context,
    List<CameraPeer> cameras,
    String? liveId,
    String? previewId,
  ) {
    if (cameras.isEmpty) {
      return SingleChildScrollView(
        child: FCard(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  FLucideIcons.camera,
                  size: 32,
                  color: context.theme.colors.mutedForeground,
                ),
                const SizedBox(height: 10),
                const Text(
                  'No Connected Cameras Yet',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  'Pair phones using OTP ${widget.signalingServer.otp} at ${widget.signalingServer.hostIp ?? 'this host'}:${widget.signalingServer.port}.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: context.theme.colors.mutedForeground,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    FButton(
                      variant: FButtonVariant.primary,
                      size: FButtonSizeVariant.sm,
                      mainAxisSize: MainAxisSize.min,
                      onPress: () => showPairingInfoDialog(
                        context,
                        signalingServer: widget.signalingServer,
                      ),
                      prefix: const Icon(FLucideIcons.keyRound, size: 14),
                      child: const Text('Show Pairing Info'),
                    ),
                    FButton(
                      variant: FButtonVariant.outline,
                      size: FButtonSizeVariant.sm,
                      mainAxisSize: MainAxisSize.min,
                      onPress: () => setState(() => _sourceFilter = _StudioSourceFilter.all),
                      prefix: const Icon(FLucideIcons.grid2x2, size: 14),
                      child: const Text('View All 8 Slots'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    return ListView.separated(
      itemCount: cameras.length,
      separatorBuilder: (context, index) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final peer = cameras[index];
        return ConnectedCameraCard(
          peer: peer,
          renderer: widget.webrtcManager.getRenderer(peer.id),
          isLive: peer.id == liveId,
          isPreview: peer.id == previewId,
          onTakeLive: () => _toggleLive(peer.id),
          onTakePreview: () => widget.signalingServer.setPreviewCamera(peer.id),
          onRename: () => showRenameCameraDialog(
            context,
            peer: peer,
            signalingServer: widget.signalingServer,
          ),
          onDisconnect: () => showDisconnectCameraDialog(
            context,
            peer: peer,
            signalingServer: widget.signalingServer,
          ),
        );
      },
    );
  }

  Widget _buildAllSlotsGrid(
    BuildContext context,
    List<CameraPeer> cameras,
    String? liveId,
    String? previewId,
    int crossAxisCount,
  ) {
    return GridView.builder(
      itemCount: AppConstants.maxCameras,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        childAspectRatio: crossAxisCount == 2 ? 1.45 : 1.3,
      ),
      itemBuilder: (context, index) {
        final slotNumber = index + 1;
        CameraPeer? peer;
        for (final p in cameras) {
          if (p.slot == slotNumber) {
            peer = p;
            break;
          }
        }

        if (peer == null) {
          return Container(
            decoration: BoxDecoration(
              color: const Color(0xFF0B0D13),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFF262B3A)),
            ),
            alignment: Alignment.center,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  FLucideIcons.videoOff,
                  size: 18,
                  color: context.theme.colors.mutedForeground,
                ),
                const SizedBox(height: 4),
                Text(
                  'CAM $slotNumber : OFFLINE',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'monospace',
                    color: context.theme.colors.mutedForeground,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Empty',
                  style: TextStyle(
                    fontSize: 10,
                    color: context.theme.colors.mutedForeground,
                  ),
                ),
              ],
            ),
          );
        }

        final activePeer = peer;
        final isLive = activePeer.id == liveId;
        final isPreview = activePeer.id == previewId;
        final renderer = widget.webrtcManager.getRenderer(activePeer.id);

        return GestureDetector(
          onTap: () => _toggleLive(activePeer.id),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF161922),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isLive
                    ? const Color(0xFFEF4444)
                    : isPreview
                    ? const Color(0xFF10B981)
                    : const Color(0xFF3B4358),
                width: isLive ? 2.5 : isPreview ? 2.0 : 1.0,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: Stack(
                fit: StackFit.expand,
                children: [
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
                            style: TextStyle(fontSize: 10.5),
                          ),
                        ],
                      ),
                    ),

                  // Top Bar: Slot Badge & Quick Actions
                  Positioned(
                    top: 6,
                    left: 6,
                    right: 6,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: isLive
                                ? const Color(0xFFEF4444)
                                : isPreview
                                ? const Color(0xFF10B981)
                                : const Color(0xCC000000),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            isLive
                                ? 'CAM $slotNumber • LIVE'
                                : isPreview
                                ? 'CAM $slotNumber • PVW'
                                : 'CAM $slotNumber',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'monospace',
                              color: isPreview && !isLive
                                  ? const Color(0xFF022C22)
                                  : const Color(0xFFFFFFFF),
                            ),
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            GestureDetector(
                              onTap: () => showRenameCameraDialog(
                                context,
                                peer: activePeer,
                                signalingServer: widget.signalingServer,
                              ),
                              child: Container(
                                padding: const EdgeInsets.all(4),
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
                            const SizedBox(width: 4),
                            GestureDetector(
                              onTap: () => showDisconnectCameraDialog(
                                context,
                                peer: activePeer,
                                signalingServer: widget.signalingServer,
                              ),
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: const BoxDecoration(
                                  color: Color(0xAA000000),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  FLucideIcons.trash2,
                                  size: 11,
                                  color: Color(0xFFFCA5A5),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Bottom Bar: Name + Quick PVW trigger
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                      color: const Color(0xB3000000),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              activePeer.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: isLive ? const Color(0xFFFCA5A5) : const Color(0xFFE2E4EA),
                              ),
                            ),
                          ),
                          if (!isLive) ...[
                            const SizedBox(width: 4),
                            GestureDetector(
                              onTap: () => widget.signalingServer.setPreviewCamera(activePeer.id),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                decoration: BoxDecoration(
                                  color: isPreview
                                      ? const Color(0xFF10B981)
                                      : const Color(0xFF1D212D),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  isPreview ? 'ARMED' : 'PVW',
                                  style: TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                    fontFamily: 'monospace',
                                    color: isPreview
                                        ? const Color(0xFF022C22)
                                        : const Color(0xFFE2E4EA),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
