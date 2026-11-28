import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../../core/models/signal_message.dart';
import 'host_signaling_server.dart';

class HostWebRTCManager extends ChangeNotifier {
  final HostSignalingServer signalingServer;
  final Map<String, RTCPeerConnection> _peerConnections = {};
  final Map<String, RTCVideoRenderer> _renderers = {};
  final Map<String, List<RTCIceCandidate>> _pendingCandidates = {};
  final Set<String> _remoteDescriptionsSet = {};
  String? _lastRoutedLiveId;
  bool _disposed = false;

  HostWebRTCManager({required this.signalingServer}) {
    signalingServer.onOfferReceived = handleOffer;
    signalingServer.onCandidateReceived = handleCandidate;
    signalingServer.onPeerDisconnected = handlePeerDisconnect;
    signalingServer.onPeerJoined = handlePeerJoined;
    signalingServer.addListener(_syncAudioRoutingWithSignaling);
  }

  void _syncAudioRoutingWithSignaling() {
    if (_disposed) return;
    final currentLiveId = signalingServer.liveCameraId;
    if (currentLiveId != _lastRoutedLiveId) {
      updateAudioRouting(currentLiveId);
    }
  }

  void handlePeerJoined(String cameraId) {
    debugPrint('Host detected peer joined: $cameraId. Requesting offer if needed...');
    requestOffer(cameraId);
  }

  RTCVideoRenderer? getRenderer(String cameraId) => _renderers[cameraId];

  void requestOffer(String cameraId) {
    signalingServer.sendToCamera(
      cameraId,
      const SignalMessage(
        type: SignalType.requestOffer,
        payload: {},
      ),
    );
  }

  Future<void> handleOffer(String cameraId, String sdp, String sdpType) async {
    try {
      debugPrint('Host received WebRTC offer from $cameraId');

      // 1. Prepare or retrieve renderer for this camera
      RTCVideoRenderer renderer;
      if (_renderers.containsKey(cameraId)) {
        renderer = _renderers[cameraId]!;
      } else {
        renderer = RTCVideoRenderer();
        await renderer.initialize();
        _renderers[cameraId] = renderer;
      }

      final peer = signalingServer.getCamera(cameraId);
      if (peer != null) {
        peer.renderer = renderer;
      }

      // Close previous connection if exists for this camera
      if (_peerConnections.containsKey(cameraId)) {
        renderer.srcObject = null;
        await _peerConnections[cameraId]?.close();
        _peerConnections.remove(cameraId);
        _remoteDescriptionsSet.remove(cameraId);
      }

      // 2. Setup RTCPeerConnection (Pure local network, no public STUN/TURN needed)
      final Map<String, dynamic> configuration = {
        'iceServers': [],
        'sdpSemantics': 'unified-plan',
      };

      final RTCPeerConnection pc = await createPeerConnection(configuration);
      _peerConnections[cameraId] = pc;
      if (peer != null) {
        peer.peerConnection = pc;
      }

      // Handle ICE Candidates generated locally by Host
      pc.onIceCandidate = (candidate) {
        if (candidate.candidate != null) {
          signalingServer.sendToCamera(
            cameraId,
            SignalMessage.iceCandidate(
              fromId: 'host',
              candidate: candidate.candidate!,
              sdpMid: candidate.sdpMid,
              sdpMLineIndex: candidate.sdpMLineIndex,
            ),
          );
        }
      };

      // Handle Remote Stream via both onTrack and onAddStream for maximum cross-platform compatibility
      pc.onTrack = (RTCTrackEvent event) {
        debugPrint('Host onTrack received for $cameraId: streams=${event.streams.length}');
        if (event.streams.isNotEmpty) {
          renderer.srcObject = event.streams[0];
          _applyAudioRouting(event.streams[0], cameraId);
          notifyListeners();
        }
      };

      pc.onAddStream = (MediaStream stream) {
        debugPrint('Host onAddStream received for $cameraId');
        renderer.srcObject = stream;
        _applyAudioRouting(stream, cameraId);
        notifyListeners();
      };

      pc.onConnectionState = (state) {
        debugPrint('Host PC Connection State for $cameraId: $state');
      };

      pc.onIceConnectionState = (state) {
        debugPrint('Host PC ICE State for $cameraId: $state');
      };

      // 3. Set Remote Offer
      await pc.setRemoteDescription(RTCSessionDescription(sdp, sdpType));
      _remoteDescriptionsSet.add(cameraId);

      // Drain any queued ICE candidates that arrived before remote description was set
      if (_pendingCandidates.containsKey(cameraId)) {
        final queued = _pendingCandidates.remove(cameraId)!;
        for (final candidate in queued) {
          try {
            await pc.addCandidate(candidate);
          } catch (e) {
            debugPrint('Error adding queued candidate: $e');
          }
        }
      }

      // 4. Create Answer & Set Local Description
      final RTCSessionDescription answer = await pc.createAnswer({
        'offerToReceiveVideo': 1,
        'offerToReceiveAudio': 1,
      });
      await pc.setLocalDescription(answer);

      // 5. Send Answer to Camera
      signalingServer.sendToCamera(
        cameraId,
        SignalMessage.webrtcAnswer(
          fromId: 'host',
          sdp: answer.sdp!,
          sdpType: answer.type!,
        ),
      );

      notifyListeners();
    } catch (e) {
      debugPrint('Error handling offer for $cameraId: $e');
    }
  }

  Future<void> handleCandidate(
    String cameraId,
    String candidate,
    String? sdpMid,
    int? sdpMLineIndex,
  ) async {
    final pc = _peerConnections[cameraId];
    final iceCandidate = RTCIceCandidate(candidate, sdpMid, sdpMLineIndex);

    if (pc != null && _remoteDescriptionsSet.contains(cameraId)) {
      try {
        await pc.addCandidate(iceCandidate);
      } catch (e) {
        debugPrint('Error adding candidate for $cameraId: $e');
      }
    } else {
      // Queue candidate until setRemoteDescription completes
      _pendingCandidates.putIfAbsent(cameraId, () => []).add(iceCandidate);
    }
  }

  void _applyAudioRouting(MediaStream stream, String cameraId) {
    final isLive = (signalingServer.liveCameraId == cameraId);
    for (final track in stream.getAudioTracks()) {
      track.enabled = isLive;
    }
  }

  void updateAudioRouting(String? liveCameraId) {
    _lastRoutedLiveId = liveCameraId;
    for (final entry in _renderers.entries) {
      final cameraId = entry.key;
      final renderer = entry.value;
      final isLive = (liveCameraId != null && liveCameraId == cameraId);

      if (renderer.srcObject != null) {
        for (final track in renderer.srcObject!.getAudioTracks()) {
          track.enabled = isLive;
        }
      }
    }
    notifyListeners();
  }

  Future<void> handlePeerDisconnect(String cameraId) async {
    _remoteDescriptionsSet.remove(cameraId);
    _pendingCandidates.remove(cameraId);

    final pc = _peerConnections.remove(cameraId);
    await pc?.close();

    final renderer = _renderers.remove(cameraId);
    await renderer?.dispose();

    notifyListeners();
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    signalingServer.removeListener(_syncAudioRoutingWithSignaling);
    _remoteDescriptionsSet.clear();
    _pendingCandidates.clear();

    for (final pc in _peerConnections.values) {
      await pc.close();
    }
    _peerConnections.clear();

    for (final renderer in _renderers.values) {
      await renderer.dispose();
    }
    _renderers.clear();

    super.dispose();
  }
}
