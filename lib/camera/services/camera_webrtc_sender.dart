import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../../core/constants.dart';
import '../../core/models/stream_profile.dart';
import 'camera_signaling_client.dart';

class CameraWebRTCSender extends ChangeNotifier {
  final CameraSignalingClient signalingClient;

  RTCVideoRenderer localRenderer = RTCVideoRenderer();
  RTCPeerConnection? _peerConnection;
  MediaStream? _localStream;
  MediaStreamTrack? _localVideoTrack;
  bool _isInitialized = false;
  bool _isFrontCamera = false;
  bool _isRemoteDescriptionSet = false;
  final List<RTCIceCandidate> _pendingRemoteCandidates = [];

  bool get isInitialized => _isInitialized;
  bool get isFrontCamera => _isFrontCamera;

  CameraWebRTCSender({required this.signalingClient}) {
    signalingClient.onAnswerReceived = _handleRemoteAnswer;
    signalingClient.onCandidateReceived = _handleRemoteCandidate;
    signalingClient.onProfileChanged = _handleProfileChanged;
    signalingClient.onRequestOfferReceived = () {
      debugPrint('Camera received requestOffer from host. Re-negotiating stream...');
      startStreaming(forceRestart: true);
    };
  }

  Future<void> initialize() async {
    if (_isInitialized) return;

    await localRenderer.initialize();

    final Map<String, dynamic> mediaConstraints = {
      'audio': true,
      'video': {
        'mandatory': {
          'minWidth': '1280',
          'minHeight': '720',
          'minFrameRate': '30',
        },
        'facingMode': 'environment',
        'optional': [],
      },
    };

    try {
      _localStream = await navigator.mediaDevices.getUserMedia(mediaConstraints);
    } catch (e) {
      debugPrint('Error starting media capture with environment: $e. Trying default...');
      try {
        _localStream = await navigator.mediaDevices.getUserMedia({
          'audio': true,
          'video': {
            'mandatory': {
              'minWidth': '640',
              'minHeight': '480',
              'minFrameRate': '30',
            },
            'optional': [],
          },
        });
      } catch (e2) {
        debugPrint('Fatal error starting media capture: $e2');
      }
    }

    if (_localStream != null) {
      localRenderer.srcObject = _localStream;
      _localVideoTrack = _localStream!.getVideoTracks().firstOrNull;

      await _createPeerConnection();
      _isInitialized = true;
      notifyListeners();
    }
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

    if (_localStream != null) {
      for (final track in _localStream!.getTracks()) {
        await _peerConnection!.addTrack(track, _localStream!);
      }
    }
  }

  Future<void> startStreaming({bool forceRestart = false}) async {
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
    if (_localVideoTrack != null) {
      try {
        await Helper.switchCamera(_localVideoTrack!);
        _isFrontCamera = !_isFrontCamera;
        notifyListeners();
      } catch (e) {
        debugPrint('Error switching camera: $e');
      }
    }
  }

  @override
  Future<void> dispose() async {
    _localStream?.getTracks().forEach((track) {
      track.stop();
    });
    await _localStream?.dispose();
    _localStream = null;

    await _peerConnection?.close();
    _peerConnection = null;

    await localRenderer.dispose();
    super.dispose();
  }
}
