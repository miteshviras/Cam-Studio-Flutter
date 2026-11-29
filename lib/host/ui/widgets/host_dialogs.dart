import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';

import '../../../core/models/camera_peer.dart';
import '../../services/host_signaling_server.dart';

/// Shows a dialog allowing the director to rename a connected camera slot.
Future<void> showRenameCameraDialog(
  BuildContext context, {
  required CameraPeer peer,
  required HostSignalingServer signalingServer,
}) async {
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
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Update the display name for this camera across the studio.',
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
  controller.dispose();

  if (newName != null && newName.trim().isNotEmpty) {
    signalingServer.renameCamera(peer.id, newName.trim());
  }
}

/// Confirms before disconnecting a camera unit from the studio host.
Future<void> showDisconnectCameraDialog(
  BuildContext context, {
  required CameraPeer peer,
  required HostSignalingServer signalingServer,
}) async {
  final confirmed = await showFDialog<bool>(
    context: context,
    builder: (dialogContext, style, anim) => FDialog(
      builder: (context, style) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Disconnect CAM ${peer.slot}?',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Remove "${peer.name}" from the studio session and free slot ${peer.slot}.',
              style: TextStyle(
                fontSize: 13,
                color: context.theme.colors.mutedForeground,
              ),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                FButton(
                  variant: FButtonVariant.ghost,
                  onPress: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 8),
                FButton(
                  variant: FButtonVariant.destructive,
                  onPress: () => Navigator.of(dialogContext).pop(true),
                  child: const Text('Disconnect'),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );

  if (confirmed == true) {
    await signalingServer.kickCamera(peer.id);
    if (context.mounted) {
      showFToast(
        context: context,
        title: Text('CAM ${peer.slot} Disconnected'),
        description: Text('${peer.name} was removed from the studio.'),
      );
    }
  }
}

/// Shows the host pairing OTP and local network address inside a modal dialog.
Future<void> showPairingInfoDialog(
  BuildContext context, {
  required HostSignalingServer signalingServer,
}) async {
  await showFDialog<void>(
    context: context,
    builder: (dialogContext, style, anim) => FDialog(
      constraints: const BoxConstraints(minWidth: 280, maxWidth: 460),
      builder: (context, style) => ListenableBuilder(
        listenable: signalingServer,
        builder: (context, _) {
          final otp = signalingServer.otp;
          final hostIp = signalingServer.hostIp ?? 'Detecting IP...';
          final altIps = signalingServer.localIps.skip(1).toList();
          final address = '$hostIp:${signalingServer.port}';

          return Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Connect Camera Unit',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    FBadge(
                      variant: FBadgeVariant.outline,
                      child: Text('${signalingServer.cameras.length} / 8'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Enter this address and 6-digit pairing code on Camera Unit phones on the same Wi-Fi or Hotspot.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: context.theme.colors.mutedForeground,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                  decoration: BoxDecoration(
                    color: context.theme.colors.secondary,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: context.theme.colors.border),
                  ),
                  child: Column(
                    children: [
                      Text(
                        'SESSION PAIRING OTP',
                        style: TextStyle(
                          fontSize: 11,
                          letterSpacing: 1.4,
                          fontWeight: FontWeight.w700,
                          color: context.theme.colors.mutedForeground,
                        ),
                      ),
                      const SizedBox(height: 10),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(6, (index) {
                            final digit = index < otp.length ? otp[index] : '-';
                            return Container(
                              width: 38,
                              height: 46,
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              decoration: BoxDecoration(
                                color: context.theme.colors.background,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: context.theme.colors.border),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                digit,
                                style: const TextStyle(
                                  fontSize: 22,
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
                              signalingServer.regenerateOtp();
                              showFToast(
                                context: context,
                                title: const Text('New OTP Generated'),
                                description: Text('New code: ${signalingServer.otp}'),
                              );
                            },
                            prefix: const Icon(FLucideIcons.refreshCw, size: 13),
                            child: const Text('New OTP'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: context.theme.colors.secondary,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: context.theme.colors.border),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        FLucideIcons.wifi,
                        size: 18,
                        color: context.theme.colors.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Host Address',
                              style: TextStyle(
                                fontSize: 11,
                                color: context.theme.colors.mutedForeground,
                              ),
                            ),
                            Text(
                              address,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                fontFamily: 'monospace',
                              ),
                            ),
                            if (altIps.isNotEmpty)
                              Text(
                                'Alt: ${altIps.map((ip) => '$ip:${signalingServer.port}').join(', ')}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontFamily: 'monospace',
                                  color: context.theme.colors.mutedForeground,
                                ),
                              ),
                          ],
                        ),
                      ),
                      FButton(
                        variant: FButtonVariant.outline,
                        size: FButtonSizeVariant.xs,
                        mainAxisSize: MainAxisSize.min,
                        onPress: () {
                          Clipboard.setData(ClipboardData(text: address));
                          showFToast(
                            context: context,
                            title: const Text('Address Copied'),
                            description: Text('$address copied to clipboard.'),
                          );
                        },
                        prefix: const Icon(FLucideIcons.copy, size: 13),
                        child: const Text('Copy'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Align(
                  alignment: Alignment.centerRight,
                  child: FButton(
                    size: FButtonSizeVariant.sm,
                    mainAxisSize: MainAxisSize.min,
                    onPress: () => Navigator.of(dialogContext).pop(),
                    child: const Text('Close'),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
}
