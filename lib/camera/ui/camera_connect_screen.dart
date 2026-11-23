import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';
import 'package:uuid/uuid.dart';

import '../../core/constants.dart';
import '../../core/permissions/permission_service.dart';
import '../services/camera_discovery_service.dart';
import '../services/camera_signaling_client.dart';
import 'camera_viewfinder_screen.dart';

class CameraConnectScreen extends StatefulWidget {
  const CameraConnectScreen({super.key});

  @override
  State<CameraConnectScreen> createState() => _CameraConnectScreenState();
}

class _CameraConnectScreenState extends State<CameraConnectScreen> {
  final CameraDiscoveryService _discoveryService = CameraDiscoveryService();
  final CameraSignalingClient _signalingClient = CameraSignalingClient();

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _ipController = TextEditingController();
  String _otp = '';
  final String _deviceId = const Uuid().v4();
  bool _isConnecting = false;

  @override
  void initState() {
    super.initState();
    _initDeviceName();
    _discoveryService.startDiscovery();
  }

  Future<void> _initDeviceName() async {
    try {
      final deviceInfo = DeviceInfoPlugin();
      String name = 'Camera';
      if (Platform.isAndroid) {
        final info = await deviceInfo.androidInfo;
        name = '${info.brand} ${info.model}'.trim();
      } else if (Platform.isIOS) {
        final info = await deviceInfo.iosInfo;
        name = info.name;
      }
      _nameController.text = name;
    } catch (_) {
      _nameController.text = 'Camera';
    }
  }

  @override
  void dispose() {
    _discoveryService.stopDiscovery();
    _nameController.dispose();
    _ipController.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    if (_isConnecting) return;

    final targetAddress = _ipController.text.trim();
    if (targetAddress.isEmpty) {
      showFToast(
        context: context,
        title: const Text('Missing Host IP'),
        description: const Text('Please select a discovered host or enter Host IP manually.'),
      );
      return;
    }

    if (_otp.length < 6) {
      showFToast(
        context: context,
        title: const Text('Incomplete OTP'),
        description: const Text('Please enter all 6 digits of the Host pairing code.'),
      );
      return;
    }

    setState(() => _isConnecting = true);

    // 1. Permissions check
    final hasPerms = await PermissionService.requestCameraAndMic();
    if (!hasPerms) {
      if (mounted) {
        setState(() => _isConnecting = false);
        showFToast(
          context: context,
          title: const Text('Permissions Required'),
          description: const Text('Camera and microphone permissions are required to stream.'),
        );
      }
      return;
    }

    // 2. Parse Host & Port
    String host = targetAddress;
    int port = AppConstants.defaultPort;
    if (targetAddress.contains(':')) {
      final parts = targetAddress.split(':');
      host = parts[0];
      port = int.tryParse(parts[1]) ?? AppConstants.defaultPort;
    }

    // 3. Connect & Join
    final success = await _signalingClient.connectAndJoin(
      host: host,
      port: port,
      otp: _otp,
      deviceId: _deviceId,
      deviceName: _nameController.text.trim().isEmpty ? 'Camera' : _nameController.text.trim(),
    );

    if (!mounted) return;
    setState(() => _isConnecting = false);

    if (success) {
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          pageBuilder: (context, anim, secondaryAnim) => CameraViewfinderScreen(
            signalingClient: _signalingClient,
          ),
          transitionsBuilder: (context, anim, secondaryAnim, child) =>
              FadeTransition(opacity: anim, child: child),
        ),
      );
    } else {
      showFToast(
        context: context,
        title: const Text('Connection Failed'),
        description: const Text('Verify that the OTP matches the Host and both devices are on the same Wi-Fi/Hotspot.'),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return FScaffold(
      header: FHeader.nested(
        title: const Text('Camera Unit Setup'),
        prefixes: [
          FHeaderAction.back(
            onPress: () => Navigator.of(context).pop(),
          ),
        ],
      ),
      child: SingleChildScrollView(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Device Name Field
                FCard(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Camera Name',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: context.theme.colors.foreground,
                          ),
                        ),
                        const SizedBox(height: 8),
                        FTextField(
                          control: FTextFieldControl.managed(controller: _nameController),
                          hint: 'e.g., iPhone 15 Wide',
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Host Discovery Section
                ListenableBuilder(
                  listenable: _discoveryService,
                  builder: (context, _) {
                    final hosts = _discoveryService.hosts;
                    return FCard(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      FLucideIcons.radar,
                                      size: 18,
                                      color: context.theme.colors.primary,
                                    ),
                                    const SizedBox(width: 8),
                                    const Text(
                                      'Discovered Studios',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                                FBadge(
                                  variant: hosts.isNotEmpty
                                      ? FBadgeVariant.primary
                                      : FBadgeVariant.secondary,
                                  child: Text('${hosts.length} found'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            if (hosts.isEmpty)
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                child: Text(
                                  'Scanning local network for Host mDNS... Or enter Host IP below.',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: context.theme.colors.mutedForeground,
                                  ),
                                ),
                              )
                            else
                              ...hosts.map((h) {
                                final isSelected = _ipController.text == h.address;
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${h.name} (${h.address})',
                                          style: const TextStyle(fontSize: 13),
                                        ),
                                      ),
                                      FButton(
                                        variant: FButtonVariant.outline,
                                        size: FButtonSizeVariant.xs,
                                        onPress: () {
                                          setState(() => _ipController.text = h.address);
                                        },
                                        child: Text(isSelected ? 'Selected' : 'Use Host'),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                            const SizedBox(height: 12),
                            Text(
                              'Manual Host IP (Fallback)',
                              style: TextStyle(
                                fontSize: 12,
                                color: context.theme.colors.mutedForeground,
                              ),
                            ),
                            const SizedBox(height: 6),
                            FTextField(
                              control: FTextFieldControl.managed(controller: _ipController),
                              hint: '192.168.43.1:8080',
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),

                const SizedBox(height: 16),

                // 6-digit OTP Entry
                FCard(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                    child: Column(
                      children: [
                        Text(
                          'ENTER 6-DIGIT OTP',
                          style: TextStyle(
                            fontSize: 12,
                            letterSpacing: 1.2,
                            fontWeight: FontWeight.w700,
                            color: context.theme.colors.mutedForeground,
                          ),
                        ),
                        const SizedBox(height: 12),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: FOtpField(
                            control: FOtpFieldControl.managed(
                              onChange: (val) {
                                _otp = val.text;
                                if (val.text.length == 6) {
                                  _connect();
                                }
                              },
                            ),
                            autofocus: true,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                // Connect Action
                SizedBox(
                  width: double.infinity,
                  child: FButton(
                    onPress: _isConnecting ? null : _connect,
                    prefix: const Icon(FLucideIcons.plug),
                    child: Text(_isConnecting ? 'Connecting...' : 'Join Studio Session'),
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
