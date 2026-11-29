import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/widgets.dart';
import 'package:forui/forui.dart';
import 'package:uuid/uuid.dart';

import '../../core/constants.dart';
import '../../core/models/scanned_host_info.dart';
import '../../core/permissions/permission_service.dart';
import '../services/camera_discovery_service.dart';
import '../services/camera_signaling_client.dart';
import 'camera_viewfinder_screen.dart';
import 'qr_scanner_screen.dart';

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
  final FOtpController _otpController = FOtpController();
  String _otp = '';
  final String _deviceId = const Uuid().v4();
  bool _isConnecting = false;
  bool _isScreenMode = false;
  String _defaultDeviceName = 'Camera';

  @override
  void initState() {
    super.initState();
    _initDeviceName();
    _discoveryService.startDiscovery();
    // Scanner first; backing out of it lands on the manual form below.
    WidgetsBinding.instance.addPostFrameCallback((_) => _openQrScanner());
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
      _defaultDeviceName = name;
      _nameController.text = _isScreenMode ? '$name Screen' : name;
    } catch (_) {
      _defaultDeviceName = 'Camera';
      _nameController.text = _isScreenMode ? 'Camera Screen' : 'Camera';
    }
  }

  void _selectSourceMode(bool useScreen) {
    if (_isScreenMode == useScreen) return;
    final current = _nameController.text.trim();
    final wasDefault = current.isEmpty ||
        current == _defaultDeviceName ||
        current == '$_defaultDeviceName Screen';
    setState(() {
      _isScreenMode = useScreen;
      if (wasDefault) {
        _nameController.text = useScreen ? '$_defaultDeviceName Screen' : _defaultDeviceName;
      }
    });
  }

  @override
  void dispose() {
    _discoveryService.stopDiscovery();
    _nameController.dispose();
    _ipController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  Future<void> _openQrScanner() async {
    final hasPerms = await PermissionService.requestCameraAndMic();
    if (!hasPerms) {
      if (mounted) {
        showFToast(
          context: context,
          title: const Text('Camera Permission Required'),
          description: const Text('Camera permission is required to scan QR codes.'),
        );
      }
      return;
    }

    if (!mounted) return;
    final result = await Navigator.of(context).push<ScannedHostInfo>(
      PageRouteBuilder(
        pageBuilder: (context, anim, secondaryAnim) => const QrScannerScreen(),
        transitionsBuilder: (context, anim, secondaryAnim, child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );

    if (result != null && mounted) {
      setState(() {
        _ipController.text = result.fullAddress;
        if (result.hasOtp) {
          _otp = result.otp;
          _otpController.text = result.otp;
        }
      });

      showFToast(
        context: context,
        title: const Text('Host QR Code Scanned'),
        description: Text('Connecting to ${result.fullAddress}...'),
      );

      if (result.hasOtp) {
        _connect();
      }
    }
  }

  Future<void> _connect() async {
    if (_isConnecting) return;

    final targetAddress = _ipController.text.trim();
    if (targetAddress.isEmpty) {
      showFToast(
        context: context,
        title: const Text('Missing Host IP'),
        description: const Text('Please select a discovered host, scan QR code, or enter Host IP manually.'),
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
    if (_isScreenMode) {
      await PermissionService.requestScreenSharePermissions();
    } else {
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
      deviceName: _nameController.text.trim().isEmpty
          ? (_isScreenMode ? 'Screen Share' : 'Camera')
          : _nameController.text.trim(),
      sourceType: _isScreenMode ? 'screen' : 'camera',
    );

    if (!mounted) return;
    setState(() => _isConnecting = false);

    if (success) {
      Navigator.of(context).push(
        PageRouteBuilder(
          pageBuilder: (context, anim, secondaryAnim) => CameraViewfinderScreen(
            signalingClient: _signalingClient,
            startWithScreen: _isScreenMode,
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
        suffixes: [
          FHeaderAction(
            icon: const Icon(FLucideIcons.qrCode),
            onPress: _openQrScanner,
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
                // Quick Scan QR Code Card
                FCard(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: const Color(0xFF10B981).withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: const Color(0xFF10B981).withValues(alpha: 0.4),
                                ),
                              ),
                              child: const Icon(
                                FLucideIcons.qrCode,
                                color: Color(0xFF10B981),
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Text(
                                        'Scan Host QR Code',
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      FBadge(
                                        variant: FBadgeVariant.primary,
                                        child: const Text('1-TAP CONNECT'),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    'Scan the Director screen QR code to connect and stream instantly',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: context.theme.colors.mutedForeground,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          child: FButton(
                            variant: FButtonVariant.primary,
                            onPress: _openQrScanner,
                            prefix: const Icon(FLucideIcons.scanLine),
                            child: const Text('Scan QR Code to Connect'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Source Type Card (Camera vs Screen Share)
                FCard(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Source Input',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: context.theme.colors.foreground,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: FButton(
                                variant: !_isScreenMode
                                    ? FButtonVariant.primary
                                    : FButtonVariant.outline,
                                onPress: () => _selectSourceMode(false),
                                prefix: const Icon(FLucideIcons.camera, size: 16),
                                child: const Text('Camera'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: FButton(
                                variant: _isScreenMode
                                    ? FButtonVariant.primary
                                    : FButtonVariant.outline,
                                onPress: () => _selectSourceMode(true),
                                prefix: const Icon(FLucideIcons.screenShare, size: 16),
                                child: const Text('Screen Share'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _isScreenMode
                              ? 'Streams your Android display, apps, or slides live. You can toggle back to Camera anytime.'
                              : 'Streams live rear or front phone camera with audio.',
                          style: TextStyle(
                            fontSize: 12,
                            color: context.theme.colors.mutedForeground,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Device Name Field
                FCard(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isScreenMode ? 'Screen Share Name' : 'Camera Name',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: context.theme.colors.foreground,
                          ),
                        ),
                        const SizedBox(height: 8),
                        FTextField(
                          control: FTextFieldControl.managed(controller: _nameController),
                          hint: _isScreenMode ? 'e.g., Pixel 8 Screen' : 'e.g., iPhone 15 Wide',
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
                                  'Scanning local network for Host mDNS... Or scan QR code above.',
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
                              hint: '192.168.29.8:3000',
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
                              controller: _otpController,
                              onChange: (val) {
                                _otp = val.text;
                                if (val.text.length == 6) {
                                  _connect();
                                }
                              },
                            ),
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
