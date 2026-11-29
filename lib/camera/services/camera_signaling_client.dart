import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../core/models/signal_message.dart';
import '../../core/models/stream_profile.dart';

class CameraSignalingClient extends ChangeNotifier {
  WebSocketChannel? _channel;
  StreamSubscription? _subscription;

  String? _deviceId;
  String _deviceName = '';
  String _sourceType = 'camera';
  int? _slot;
  bool _isConnected = false;
  bool _isLive = false;
  StreamProfileMode _currentProfile = StreamProfileMode.preview;

  Function(String sdp, String sdpType)? onAnswerReceived;
  Function(String candidate, String? sdpMid, int? sdpMLineIndex)? onCandidateReceived;
  Function(bool isLive)? onTallyChanged;
  Function(StreamProfileMode profile)? onProfileChanged;
  Function(String newName)? onRenamed;
  VoidCallback? onRequestOfferReceived;
  VoidCallback? onDisconnected;

  String? get deviceId => _deviceId;
  String get deviceName => _deviceName;
  String get sourceType => _sourceType;
  int? get slot => _slot;
  bool get isConnected => _isConnected;
  bool get isLive => _isLive;
  StreamProfileMode get currentProfile => _currentProfile;

  Future<bool> connectAndJoin({
    required String host,
    required int port,
    required String otp,
    required String deviceId,
    required String deviceName,
    String sourceType = 'camera',
  }) async {
    _deviceId = deviceId;
    _deviceName = deviceName;
    _sourceType = sourceType == 'screen' ? 'screen' : 'camera';

    final completer = Completer<bool>();

    try {
      final uri = Uri.parse('ws://$host:$port');
      _channel = WebSocketChannel.connect(uri);
      await _channel!.ready;

      _subscription = _channel!.stream.listen(
        (message) {
          try {
            final signal = SignalMessage.fromRawJson(message as String);
            _handleMessage(signal, completer);
          } catch (e) {
            debugPrint('Error parsing camera signal: $e');
          }
        },
        onDone: () {
          _handleDisconnect();
        },
        onError: (_) {
          _handleDisconnect();
          if (!completer.isCompleted) {
            completer.complete(false);
          }
        },
        cancelOnError: true,
      );

      // Send Join Request
      _channel!.sink.add(
        SignalMessage.joinRequest(
          otp: otp,
          deviceId: deviceId,
          deviceName: deviceName,
          sourceType: _sourceType,
        ).toRawJson(),
      );

      return await completer.future.timeout(
        const Duration(seconds: 8),
        onTimeout: () => false,
      );
    } catch (e) {
      debugPrint('WebSocket connect error: $e');
      _handleDisconnect();
      return false;
    }
  }

  void _handleMessage(SignalMessage signal, Completer<bool> joinCompleter) {
    switch (signal.type) {
      case SignalType.joinResponse:
        final success = signal.payload['success'] as bool? ?? false;
        if (success) {
          _isConnected = true;
          _slot = signal.payload['slot'] as int?;
          notifyListeners();
          if (!joinCompleter.isCompleted) {
            joinCompleter.complete(true);
          }
        } else {
          _isConnected = false;
          final error = signal.payload['error'] as String? ?? 'JOIN_FAILED';
          debugPrint('Join failed: $error');
          if (!joinCompleter.isCompleted) {
            joinCompleter.complete(false);
          }
        }
        break;

      case SignalType.webrtcAnswer:
        final sdp = signal.payload['sdp'] as String;
        final sdpType = signal.payload['sdpType'] as String;
        onAnswerReceived?.call(sdp, sdpType);
        break;

      case SignalType.iceCandidate:
        final candidate = signal.payload['candidate'] as String;
        final sdpMid = signal.payload['sdpMid'] as String?;
        final sdpMLineIndex = signal.payload['sdpMLineIndex'] as int?;
        onCandidateReceived?.call(candidate, sdpMid, sdpMLineIndex);
        break;

      case SignalType.tallyState:
        final liveCameraId = signal.payload['liveCameraId'] as String?;
        _isLive = (liveCameraId != null && liveCameraId == _deviceId);
        onTallyChanged?.call(_isLive);
        notifyListeners();
        break;

      case SignalType.setStreamProfile:
        final profileKey = signal.payload['profile'] as String? ?? 'PREVIEW';
        _currentProfile = StreamProfileMode.fromKey(profileKey);
        onProfileChanged?.call(_currentProfile);
        notifyListeners();
        break;

      case SignalType.renameDevice:
        final targetId = signal.payload['cameraId'] as String?;
        final newName = signal.payload['newName'] as String?;
        if (targetId == _deviceId && newName != null && newName.isNotEmpty) {
          _deviceName = newName;
          onRenamed?.call(newName);
          notifyListeners();
        }
        break;

      case SignalType.disconnect:
        _handleDisconnect();
        break;

      case SignalType.requestOffer:
        onRequestOfferReceived?.call();
        break;

      default:
        break;
    }
  }

  void sendOffer(String sdp, String sdpType) {
    if (!_isConnected || _channel == null || _deviceId == null) return;
    _channel!.sink.add(
      SignalMessage.webrtcOffer(
        fromId: _deviceId!,
        sdp: sdp,
        sdpType: sdpType,
      ).toRawJson(),
    );
  }

  void sendCandidate(String candidate, String? sdpMid, int? sdpMLineIndex) {
    if (!_isConnected || _channel == null || _deviceId == null) return;
    _channel!.sink.add(
      SignalMessage.iceCandidate(
        fromId: _deviceId!,
        candidate: candidate,
        sdpMid: sdpMid,
        sdpMLineIndex: sdpMLineIndex,
      ).toRawJson(),
    );
  }

  void sendRename(String newName) {
    if (!_isConnected || _channel == null || _deviceId == null) return;
    _deviceName = newName;
    notifyListeners();
    _channel!.sink.add(
      SignalMessage.renameDevice(
        cameraId: _deviceId!,
        newName: newName,
      ).toRawJson(),
    );
  }

  void sendSourceType(String sourceType) {
    final normalized = sourceType == 'screen' ? 'screen' : 'camera';
    _sourceType = normalized;
    notifyListeners();
    if (!_isConnected || _channel == null || _deviceId == null) return;
    _channel!.sink.add(
      SignalMessage.sourceTypeUpdate(
        cameraId: _deviceId!,
        sourceType: normalized,
      ).toRawJson(),
    );
  }

  void _handleDisconnect() {
    _isConnected = false;
    _isLive = false;
    _subscription?.cancel();
    _subscription = null;
    _channel?.sink.close();
    _channel = null;
    notifyListeners();
    onDisconnected?.call();
  }

  Future<void> disconnect() async {
    if (_isConnected && _channel != null) {
      try {
        _channel!.sink.add(
          SignalMessage.disconnect(cameraId: _deviceId).toRawJson(),
        );
      } catch (e) {
        debugPrint('Error sending disconnect signal: $e');
      }
    }
    _handleDisconnect();
  }
}
