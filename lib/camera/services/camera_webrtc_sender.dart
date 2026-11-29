import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../../core/constants.dart';
import '../../core/models/stream_profile.dart';
import '../../core/permissions/permission_service.dart';
import 'camera_signaling_client.dart';
import 'screen_share_service.dart';

class CameraWebRTCSender extends ChangeNotifier {
  final CameraSignalingClient signalingClient;

  RTCVideoRenderer localRenderer = RTCVideoRenderer();
  RTCPeerConnection? _peerConnection;
  MediaStream? _videoStream;
  MediaStream? _audioStream;
  MediaStreamTrack? _localVideoTrack;
  bool _isInitialized = false;
  bool _isFrontCamera = false;
  bool _isScreenSharing = false;
  bool _isAudioMuted = false;
  bool _isSwitchingSource = false;
  bool _isDisposed = false;
  String? _statusMessage;
  bool _isRemoteDescriptionSet = false;
  final List<RTCIceCandidate> _pendingRemoteCandidates = [];

  VoidCallback? onScreenShareEnded;

  bool get isInitialized => _isInitialized;
  bool get isFrontCamera => _isFrontCamera;
  bool get isScreenSharing => _isScreenSharing;
  bool get isAudioMuted => _isAudioMuted;
  bool get isSwitchingSource => _isSwitchingSource;
  bool get hasVideoFeed => _localVideoTrack != null;
  String? get statusMessage => _statusMessage;

  CameraWebRTCSender({required this.signalingClient}) {
    signalingClient.onAnswerReceived = _handleRemoteAnswer;
    signalingClient.onCandidateReceived = _handleRemoteCandidate;
    signalingClient.onProfileChanged = _handleProfileChanged;
    signalingClient.onRequestOfferReceived = () {
      debugPrint('Camera received requestOffer from host. Re-negotiating stream...');
      if (hasVideoFeed) {
        startStreaming(forceRestart: true);
      }
    };
  }

  Future<bool> initialize({bool startWithScreen = false}) async {
    if (_isInitialized) return hasVideoFeed;

    await localRenderer.initialize();
    await _ensureAudioStream();

    bool acquired = false;
    if (startWithScreen) {
      acquired = await _acquireScreenVideoStream();
    } else {
      acquired = await _acquireCameraVideoStream();
    }

    if (acquired && !_isDisposed) {
      await _createPeerConnection();
    }

    _isInitialized = true;
    notifyListeners();
    return acquired;
  }

  Future<void> _ensureAudioStream() async {
    if (_audioStream != null && _audioStream!.getAudioTracks().isNotEmpty) {
      return;
    }
    try {
      final stream = await navigator.mediaDevices.getUserMedia(<String, dynamic>{
        'audio': true,
        'video': false,
      });
      _audioStream = stream;
      for (final track in stream.getAudioTracks()) {
        track.enabled = !_isAudioMuted;
      }
    } catch (e) {
      debugPrint('Microphone capture unavailable (continuing video-only): $e');
    }
  }

  Future<void> _stopVideoStream() async {
    final prev = _videoStream;
    _videoStream = null;
    _localVideoTrack = null;
    if (prev != null) {
      for (final track in prev.getTracks()) {
        track.onEnded = null;
        await track.stop();
      }
      await prev.dispose();
    }
  }

  Future<bool> _acquireCameraVideoStream() async {
    // Release any active camera/screen capture first so Camera2 opens cleanly.
    await _stopVideoStream();
    await ScreenShareService.stopForegroundNotification();

    MediaStream? stream;
    try {
      stream = await navigator.mediaDevices.getUserMedia(<String, dynamic>{
        'audio': false,
        'video': <String, dynamic>{
          'mandatory': <String, dynamic>{
            'minWidth': '1280',
            'minHeight': '720',
            'minFrameRate': '30',
          },
          'facingMode': _isFrontCamera ? 'user' : 'environment',
          'optional': <dynamic>[],
        },
      });
    } catch (e) {
      debugPrint('Error starting camera capture: $e. Trying fallback...');
      try {
        stream = await navigator.mediaDevices.getUserMedia(<String, dynamic>{
          'audio': false,
          'video': <String, dynamic>{
            'mandatory': <String, dynamic>{
              'minWidth': '640',
              'minHeight': '480',
              'minFrameRate': '30',
            },
            'optional': <dynamic>[],
          },
        });
      } catch (e2) {
        debugPrint('Fatal error starting camera capture: $e2');
        _statusMessage = 'Could not access device camera.';
        return false;
      }
    }

    _videoStream = stream;
    _localVideoTrack = stream.getVideoTracks().firstOrNull;
    _isScreenSharing = false;
    _statusMessage = null;
    localRenderer.srcObject = _videoStream;
    return _localVideoTrack != null;
  }

  Future<bool> _acquireScreenVideoStream() async {
    MediaStream? screenStream;
    try {
      screenStream = await ScreenShareService.captureScreen();
    } catch (e) {
      debugPrint('Error starting screen capture: $e');
      _statusMessage = 'Failed to start screen sharing.';
      return false;
    }

    if (screenStream == null) {
      _statusMessage = 'Screen share permission cancelled.';
      return false;
    }

    final newTrack = screenStream.getVideoTracks().firstOrNull;
    if (newTrack == null) {
      await screenStream.dispose();
      await ScreenShareService.stopForegroundNotification();
      _statusMessage = 'No screen video track available.';
      return false;
    }

    newTrack.onEnded = () {
      if (_isDisposed || _videoStream != screenStream) return;
      _handleUnexpectedScreenEnd();
    };

    // Keep previous camera stream alive until after screen capture succeeds so cancelling preserves camera.
    await _replaceVideoTrackInPeer(newTrack);
    await _stopVideoStream();

    _videoStream = screenStream;
    _localVideoTrack = newTrack;
    _isScreenSharing = true;
    _statusMessage = null;
    localRenderer.srcObject = _videoStream;
    return true;
  }

  Future<void> _handleUnexpectedScreenEnd() async {
    await ScreenShareService.stopForegroundNotification();
    await _stopVideoStream();
    _isScreenSharing = false;
    _statusMessage = 'Screen sharing stopped.';
    localRenderer.srcObject = null;
    notifyListeners();
    onScreenShareEnded?.call();
  }

  Future<bool> _replaceVideoTrackInPeer(MediaStreamTrack newTrack) async {
    if (_peerConnection == null) return false;
    try {
      final senders = await _peerConnection!.getSenders();
      for (final sender in senders) {
        if (sender.track?.kind == 'video') {
          await sender.replaceTrack(newTrack);
          return true;
        }
      }
    } catch (e) {
      debugPrint('replaceTrack failed (will renegotiate): $e');
    }
    return false;
  }

  Future<bool> switchToScreenShare() async {
    if (_isSwitchingSource || _isDisposed) return false;
    _isSwitchingSource = true;
    notifyListeners();

    try {
      final ok = await _acquireScreenVideoStream();
      if (!ok || _localVideoTrack == null) {
        return false;
      }

      signalingClient.sendSourceType('screen');

      final hadSender = _peerConnection != null &&
          (await _peerConnection!.getSenders()).any((s) => s.track?.kind == 'video');
      if (!hadSender) {
        await startStreaming(forceRestart: true);
      } else {
        await applyProfile(signalingClient.currentProfile);
      }
      return true;
    } finally {
      _isSwitchingSource = false;
      if (!_isDisposed) notifyListeners();
    }
  }

  Future<bool> switchToCamera() async {
    if (_isSwitchingSource || _isDisposed) return false;
    _isSwitchingSource = true;
    notifyListeners();

    try {
      final hasPerms = await PermissionService.requestCameraAndMic();
      if (!hasPerms) {
        _statusMessage = 'Camera and microphone permissions are required.';
        return false;
      }

      await _ensureAudioStream();
      final ok = await _acquireCameraVideoStream();
      if (!ok || _localVideoTrack == null) {
        return false;
      }

      signalingClient.sendSourceType('camera');

      final replaced = await _replaceVideoTrackInPeer(_localVideoTrack!);
      if (!replaced) {
        await startStreaming(forceRestart: true);
      } else {
        await applyProfile(signalingClient.currentProfile);
      }
      return true;
    } finally {
      _isSwitchingSource = false;
      if (!_isDisposed) notifyListeners();
    }
  }

  Future<void> toggleMute() async {
    _isAudioMuted = !_isAudioMuted;
    final audioTracks = _audioStream?.getAudioTracks() ?? const <MediaStreamTrack>[];
    for (final track in audioTracks) {
      track.enabled = !_isAudioMuted;
    }
    notifyListeners();
  }

  Future<void> _createPeerConnection() async {
    _isRemoteDescriptionSet = false;
    _pendingRemoteCandidates.clear();

    if (_peerConnection != null) {
      await _peerConnection!.close();
      _peerConnection = null;
    }

    final Map<String, dynamic> configuration = {
      'iceServers': [
        {'urls': 'stun:stun.l.google.com:19302'},
      ],
      'sdpSemantics': 'unified-plan',
    };

    _peerConnection = await createPeerConnection(configuration);

    _peerConnection!.onIceCandidate = (candidate) {
      if (candidate.candidate != null) {
        signalingClient.sendCandidate(
          candidate.candidate!,
          candidate.sdpMid,
          candidate.sdpMLineIndex,
        );
      }
    };

    if (_videoStream != null) {
      for (final track in _videoStream!.getVideoTracks()) {
        await _peerConnection!.addTrack(track, _videoStream!);
      }
    }
    if (_audioStream != null) {
      for (final track in _audioStream!.getAudioTracks()) {
        // Same stream id as the video: the receiver then gets one A/V stream (lip-synced),
        // not a video-only and an audio-only stream where only one reaches the studio.
        await _peerConnection!.addTrack(track, _videoStream ?? _audioStream!);
      }
    }
  }

  Future<void> startStreaming({bool forceRestart = false}) async {
    if (!hasVideoFeed) return;
    try {
      if (forceRestart || _peerConnection == null) {
        await _createPeerConnection();
      }
      if (_peerConnection == null) return;

      final RTCSessionDescription offer = await _peerConnection!.createOffer({
        'offerToReceiveVideo': 0,
        'offerToReceiveAudio': 0,
      });

      await _peerConnection!.setLocalDescription(offer);

      signalingClient.sendOffer(offer.sdp!, offer.type!);
    } catch (e) {
      debugPrint('Error creating/sending offer: $e');
    }
  }

  Future<void> _handleRemoteAnswer(String sdp, String sdpType) async {
    if (_peerConnection == null) return;
    try {
      final description = RTCSessionDescription(sdp, sdpType);
      await _peerConnection!.setRemoteDescription(description);
      _isRemoteDescriptionSet = true;

      // Drain queued ICE candidates
      for (final candidate in _pendingRemoteCandidates) {
        try {
          await _peerConnection!.addCandidate(candidate);
        } catch (e) {
          debugPrint('Error adding queued remote candidate on camera: $e');
        }
      }
      _pendingRemoteCandidates.clear();

      // Apply initial profile
      await applyProfile(signalingClient.currentProfile);
    } catch (e) {
      debugPrint('Error setting remote answer: $e');
    }
  }

  Future<void> _handleRemoteCandidate(
    String candidate,
    String? sdpMid,
    int? sdpMLineIndex,
  ) async {
    final iceCandidate = RTCIceCandidate(candidate, sdpMid, sdpMLineIndex);
    if (_peerConnection != null && _isRemoteDescriptionSet) {
      try {
        await _peerConnection!.addCandidate(iceCandidate);
      } catch (e) {
        debugPrint('Error adding remote candidate on camera: $e');
      }
    } else {
      _pendingRemoteCandidates.add(iceCandidate);
    }
  }

  Future<void> _handleProfileChanged(StreamProfileMode profile) async {
    await applyProfile(profile);
  }

  Future<void> applyProfile(StreamProfileMode profile) async {
    if (_peerConnection == null) return;

    try {
      final senders = await _peerConnection!.getSenders();
      for (final sender in senders) {
        if (sender.track?.kind == 'video') {
          final params = sender.parameters;
          if (params.encodings != null && params.encodings!.isNotEmpty) {
            final encoding = params.encodings!.first;
            if (profile == StreamProfileMode.program) {
              encoding.maxBitrate = AppConstants.programBitrateKbps * 1000;
              encoding.scaleResolutionDownBy = 1.0;
              encoding.maxFramerate = AppConstants.programFps;
            } else {
              encoding.maxBitrate = AppConstants.previewBitrateKbps * 1000;
              encoding.scaleResolutionDownBy = 1.0;
              encoding.maxFramerate = AppConstants.previewFps;
            }
            await sender.setParameters(params);
          }
        }
      }
    } catch (e) {
      debugPrint('Error setting encoding parameters: $e');
    }
  }

  Future<void> switchCamera() async {
    if (_isScreenSharing || _localVideoTrack == null) return;
    try {
      await Helper.switchCamera(_localVideoTrack!);
      _isFrontCamera = !_isFrontCamera;
      notifyListeners();
    } catch (e) {
      debugPrint('Error switching camera: $e');
    }
  }

  @override
  Future<void> dispose() async {
    _isDisposed = true;
    await _stopVideoStream();

    final audio = _audioStream;
    _audioStream = null;
    if (audio != null) {
      for (final track in audio.getTracks()) {
        await track.stop();
      }
      await audio.dispose();
    }

    await ScreenShareService.stopForegroundNotification();

    await _peerConnection?.close();
    _peerConnection = null;

    await localRenderer.dispose();
    super.dispose();
  }
}
