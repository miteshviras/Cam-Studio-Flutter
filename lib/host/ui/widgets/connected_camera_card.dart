import 'package:flutter/widgets.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:forui/forui.dart';

import '../../../core/models/camera_peer.dart';
import '../../../core/models/stream_profile.dart';

/// Card displaying a connected camera unit with live preview thumbnail,
/// tally state, stream profile, and director switching controls.
class ConnectedCameraCard extends StatelessWidget {
  final CameraPeer peer;
  final RTCVideoRenderer? renderer;
  final bool isLive;
  final bool isPreview;
  final VoidCallback onTakeLive;
  final VoidCallback? onTakePreview;
  final VoidCallback onRename;
  final VoidCallback onDisconnect;

  const ConnectedCameraCard({
    super.key,
    required this.peer,
    required this.renderer,
    required this.isLive,
    this.isPreview = false,
    required this.onTakeLive,
    this.onTakePreview,
    required this.onRename,
    required this.onDisconnect,
  });

  @override
  Widget build(BuildContext context) {
    final hasStream = renderer != null && renderer!.srcObject != null;
    final isProgramProfile = peer.currentProfile == StreamProfileMode.program || isLive;
    final shortId = peer.id.length > 8 ? peer.id.substring(0, 8) : peer.id;

    final Color borderColor = isLive
        ? const Color(0xFFEF4444)
        : isPreview
        ? const Color(0xFF10B981)
        : context.theme.colors.border;

    final double borderWidth = isLive
        ? 2.0
        : isPreview
        ? 1.5
        : 1.0;

    return GestureDetector(
      onTap: isLive ? null : onTakeLive,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: context.theme.colors.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor, width: borderWidth),
          boxShadow: isLive
              ? [
                  BoxShadow(
                    color: const Color(0xFFEF4444).withValues(alpha: 0.22),
                    blurRadius: 12,
                  ),
                ]
              : isPreview
              ? [
                  BoxShadow(
                    color: const Color(0xFF10B981).withValues(alpha: 0.16),
                    blurRadius: 10,
                  ),
                ]
              : null,
        ),
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 16:9 Live Preview Thumbnail
                SizedBox(
                  width: 112,
                  height: 64,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Container(color: const Color(0xFF0B0D13)),
                        if (hasStream)
                          RTCVideoView(
                            renderer!,
                            objectFit: peer.sourceType == 'screen'
                                ? RTCVideoViewObjectFit.RTCVideoViewObjectFitContain
                                : RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                          )
                        else
                          Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  FLucideIcons.video,
                                  size: 16,
                                  color: context.theme.colors.mutedForeground,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Connecting',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    color: context.theme.colors.mutedForeground,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        Positioned(
                          top: 4,
                          left: 4,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                            decoration: BoxDecoration(
                              color: isLive
                                  ? const Color(0xFFEF4444)
                                  : isPreview
                                  ? const Color(0xFF10B981)
                                  : const Color(0xCC0B0D13),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              'CAM ${peer.slot}',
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
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(width: 12),

                // Camera Identity & Status Metadata
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              peer.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          FBadge(
                            variant: isLive
                                ? FBadgeVariant.destructive
                                : isPreview
                                ? FBadgeVariant.primary
                                : FBadgeVariant.secondary,
                            child: Text(
                              isLive
                                  ? 'LIVE'
                                  : isPreview
                                  ? 'PVW'
                                  : peer.sourceType == 'screen'
                                  ? 'SCREEN'
                                  : 'STANDBY',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isLive
                            ? '720p • 30fps • AUDIO LIVE'
                            : isProgramProfile
                            ? '720p • 30fps • Ready'
                            : '360p • 20fps • Muted',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontFamily: 'monospace',
                          color: isLive
                              ? const Color(0xFFFCA5A5)
                              : isPreview
                              ? const Color(0xFF6EE7B7)
                              : context.theme.colors.mutedForeground,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        hasStream ? 'ID: $shortId • Feed active' : 'ID: $shortId • Negotiating stream',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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

            const SizedBox(height: 10),

            // Switcher & Device Actions
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (!isLive && onTakePreview != null)
                      FButton(
                        variant: isPreview ? FButtonVariant.primary : FButtonVariant.outline,
                        size: FButtonSizeVariant.xs,
                        mainAxisSize: MainAxisSize.min,
                        onPress: onTakePreview,
                        prefix: const Icon(FLucideIcons.eye, size: 13),
                        child: Text(isPreview ? 'ARMED' : 'PVW'),
                      ),
                    FButton(
                      variant: isLive ? FButtonVariant.destructive : FButtonVariant.primary,
                      size: FButtonSizeVariant.xs,
                      mainAxisSize: MainAxisSize.min,
                      onPress: onTakeLive,
                      prefix: const Icon(FLucideIcons.radio, size: 13),
                      child: Text(isLive ? 'ON AIR • STOP' : 'TAKE LIVE'),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    FButton.icon(
                      variant: FButtonVariant.outline,
                      size: FButtonSizeVariant.xs,
                      semanticsLabel: 'Rename CAM ${peer.slot}',
                      onPress: onRename,
                      child: const Icon(FLucideIcons.pencil, size: 14),
                    ),
                    FButton.icon(
                      variant: FButtonVariant.outline,
                      size: FButtonSizeVariant.xs,
                      semanticsLabel: 'Disconnect CAM ${peer.slot}',
                      onPress: onDisconnect,
                      child: const Icon(FLucideIcons.trash2, size: 14),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
