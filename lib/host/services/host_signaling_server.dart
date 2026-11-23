import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_web_socket/shelf_web_socket.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../core/constants.dart';
import '../../core/models/camera_peer.dart';
import '../../core/models/signal_message.dart';
import '../../core/models/stream_profile.dart';
import '../../core/network/network_utils.dart';

typedef OnOfferCallback = Future<void> Function(String cameraId, String sdp, String sdpType);
typedef OnCandidateCallback = Future<void> Function(
  String cameraId,
  String candidate,
  String? sdpMid,
  int? sdpMLineIndex,
);
typedef OnPeerDisconnectCallback = void Function(String cameraId);
typedef OnPeerJoinedCallback = void Function(String cameraId);

class HostSignalingServer extends ChangeNotifier {
  HttpServer? _server;
  String _otp = '';
  String? _hostIp;
  int _port = AppConstants.defaultPort;

  final Map<String, WebSocketChannel> _clientSockets = {};
  final Map<String, CameraPeer> _cameras = {};
  String? _liveCameraId;

  OnOfferCallback? onOfferReceived;
  OnCandidateCallback? onCandidateReceived;
  OnPeerDisconnectCallback? onPeerDisconnected;
  OnPeerJoinedCallback? onPeerJoined;

  String get otp => _otp;
  String? get hostIp => _hostIp;
  int get port => _port;
  bool get isRunning => _server != null;
  String? get liveCameraId => _liveCameraId;
  List<CameraPeer> get cameras => _cameras.values.toList()
    ..sort((a, b) => a.slot.compareTo(b.slot));

  CameraPeer? getCamera(String id) => _cameras[id];

  Future<void> start({int port = AppConstants.defaultPort}) async {
    if (_server != null) return;

    _port = port;
    _generateOtp();
    _hostIp = await NetworkUtils.getLocalIpAddress();

    final handler = webSocketHandler(
      (WebSocketChannel webSocket, _) => _handleClientConnection(webSocket),
      pingInterval: const Duration(seconds: 5),
    );

    try {
      _server = await shelf_io.serve(handler, InternetAddress.anyIPv4, _port);
    } catch (_) {
      // Fallback port if 8080 is taken
      _port = _port + 1;
      _server = await shelf_io.serve(handler, InternetAddress.anyIPv4, _port);
    }

    notifyListeners();
  }

  void _generateOtp() {
    final random = Random();
    final code = 100000 + random.nextInt(900000);
    _otp = code.toString();
  }

  void _handleClientConnection(WebSocketChannel socket) {
    String? currentCameraId;

    socket.stream.listen(
      (message) {
        try {
          final signal = SignalMessage.fromRawJson(message as String);
          switch (signal.type) {
            case SignalType.joinRequest:
              currentCameraId = _processJoinRequest(socket, signal.payload);
              break;

            case SignalType.renameDevice:
              _processRenameDevice(signal.payload);
              break;

            case SignalType.webrtcOffer:
              final fromId = signal.payload['fromId'] as String;
              final sdp = signal.payload['sdp'] as String;
              final sdpType = signal.payload['sdpType'] as String;
              onOfferReceived?.call(fromId, sdp, sdpType);
              break;

            case SignalType.iceCandidate:
              final fromId = signal.payload['fromId'] as String;
              final candidate = signal.payload['candidate'] as String;
              final sdpMid = signal.payload['sdpMid'] as String?;
              final sdpMLineIndex = signal.payload['sdpMLineIndex'] as int?;
              onCandidateReceived?.call(fromId, candidate, sdpMid, sdpMLineIndex);
              break;

            case SignalType.disconnect:
              if (currentCameraId != null) {
                _removeCamera(currentCameraId!);
              }
              break;

            default:
              break;
          }
        } catch (e) {
          debugPrint('Error handling signaling message: $e');
        }
      },
      onDone: () {
        if (currentCameraId != null) {
          _removeCamera(currentCameraId!);
        }
      },
      onError: (_) {
        if (currentCameraId != null) {
          _removeCamera(currentCameraId!);
        }
      },
      cancelOnError: true,
    );
  }

  String? _processJoinRequest(WebSocketChannel socket, Map<String, dynamic> payload) {
    final clientOtp = payload['otp'] as String? ?? '';
    final deviceId = payload['deviceId'] as String? ?? '';
    final deviceName = payload['deviceName'] as String? ?? 'Camera';

    // 1. Validate OTP
    if (clientOtp.trim() != _otp.trim()) {
      socket.sink.add(
        SignalMessage.joinResponse(
          success: false,
          error: 'INVALID_OTP',
        ).toRawJson(),
      );
      socket.sink.close();
      return null;
    }

    // 2. Validate Capacity (Max 8 cameras)
    if (_cameras.length >= AppConstants.maxCameras && !_cameras.containsKey(deviceId)) {
      socket.sink.add(
        SignalMessage.joinResponse(
          success: false,
          error: 'ROOM_FULL',
        ).toRawJson(),
      );
      socket.sink.close();
      return null;
    }

    // 3. Assign Available Slot (1-8)
    final existingSlots = _cameras.values.map((c) => c.slot).toSet();
    int assignedSlot = 1;
    for (int i = 1; i <= AppConstants.maxCameras; i++) {
      if (!existingSlots.contains(i)) {
        assignedSlot = i;
        break;
      }
    }

    // 4. Register Camera
    final peer = CameraPeer(
      id: deviceId,
      slot: assignedSlot,
      name: deviceName.isEmpty ? 'CAM $assignedSlot' : deviceName,
      isLive: false,
      currentProfile: StreamProfileMode.preview,
    );

    _clientSockets[deviceId] = socket;
    _cameras[deviceId] = peer;

    // 5. Send Success Response
    socket.sink.add(
      SignalMessage.joinResponse(
        success: true,
        slot: assignedSlot,
        cameraId: deviceId,
      ).toRawJson(),
    );

    // Send current Tally state to newcomer
    socket.sink.add(
      SignalMessage.tallyState(liveCameraId: _liveCameraId).toRawJson(),
    );

    _broadcastCameraList();
    notifyListeners();

    onPeerJoined?.call(deviceId);

    return deviceId;
  }

  void _processRenameDevice(Map<String, dynamic> payload) {
    final cameraId = payload['cameraId'] as String?;
    final newName = payload['newName'] as String?;
    if (cameraId != null && newName != null && newName.isNotEmpty) {
      renameCamera(cameraId, newName);
    }
  }

  void renameCamera(String cameraId, String newName) {
    final camera = _cameras[cameraId];
    if (camera != null) {
      camera.name = newName.trim();
      _broadcastMessage(
        SignalMessage.renameDevice(cameraId: cameraId, newName: newName.trim()),
      );
      _broadcastCameraList();
      notifyListeners();
    }
  }

  void setLiveCamera(String? cameraId) {
    if (_liveCameraId == cameraId) return;

    final prevLiveId = _liveCameraId;
    _liveCameraId = cameraId;

    // Update isLive flags and stream profiles
    for (final cam in _cameras.values) {
      final isNowLive = cam.id == cameraId;
      cam.isLive = isNowLive;
      cam.isAudioMuted = !isNowLive;
      cam.currentProfile = isNowLive ? StreamProfileMode.program : StreamProfileMode.preview;
    }

    // Tell previous live camera to step down to PREVIEW
    if (prevLiveId != null && _clientSockets.containsKey(prevLiveId)) {
      sendToCamera(
        prevLiveId,
        SignalMessage.setStreamProfile(profile: StreamProfileMode.preview.key),
      );
    }

    // Tell new live camera to elevate to PROGRAM
    if (cameraId != null && _clientSockets.containsKey(cameraId)) {
      sendToCamera(
        cameraId,
        SignalMessage.setStreamProfile(profile: StreamProfileMode.program.key),
      );
    }

    // Broadcast Tally State to all cameras
    _broadcastMessage(SignalMessage.tallyState(liveCameraId: cameraId));
    _broadcastCameraList();
    notifyListeners();
  }

  void sendToCamera(String cameraId, SignalMessage message) {
    final socket = _clientSockets[cameraId];
    if (socket != null) {
      try {
        socket.sink.add(message.toRawJson());
      } catch (e) {
        debugPrint('Failed to send to camera $cameraId: $e');
      }
    }
  }

  void _broadcastMessage(SignalMessage message) {
    final raw = message.toRawJson();
    for (final socket in _clientSockets.values) {
      try {
        socket.sink.add(raw);
      } catch (_) {}
    }
  }

  void _broadcastCameraList() {
    final list = _cameras.values.map((c) => c.toSummaryJson()).toList();
    _broadcastMessage(SignalMessage.cameraListUpdate(cameras: list));
  }

  void _removeCamera(String cameraId) {
    _clientSockets.remove(cameraId);
    final removed = _cameras.remove(cameraId);
    if (removed != null) {
      onPeerDisconnected?.call(cameraId);
      if (_liveCameraId == cameraId) {
        _liveCameraId = null;
        _broadcastMessage(SignalMessage.tallyState(liveCameraId: null));
      }
      _broadcastCameraList();
      notifyListeners();
    }
  }

  Future<void> stop() async {
    _broadcastMessage(const SignalMessage(type: SignalType.disconnect, payload: {}));
    for (final socket in _clientSockets.values) {
      try {
        await socket.sink.close();
      } catch (_) {}
    }
    _clientSockets.clear();
    _cameras.clear();
    _liveCameraId = null;

    await _server?.close(force: true);
    _server = null;
    notifyListeners();
  }
}
