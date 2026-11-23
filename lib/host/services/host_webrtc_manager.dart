import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../../core/models/signal_message.dart';
import 'host_signaling_server.dart';

class HostWebRTCManager extends ChangeNotifier {
  final HostSignalingServer signalingServer;
  final Map<String, RTCPeerConnection> _peerConnections = {};
  final Map<String, RTCVideoRenderer> _renderers = {};

  HostWebRTCManager({required this.signalingServer}) {
    signalingServer.onOfferReceived = handleOffer;
    signalingServer.onCandidateReceived = handleCandidate;
    signalingServer.onPeerDisconnected = handlePeerDisconnect;
  }

  RTCVideoRenderer? getRenderer(String cameraId) => _renderers[cameraId];

  Future<void> handleOffer(String cameraId, String sdp, String sdpType) async {
    try {
      // 1. Prepare or retrieve renderer for this camera
      RTCVideoRenderer renderer;
      if (_renderers.containsKey(cameraId)) {
        renderer = _renderers[cameraId]!;
      } else {
        renderer = RTCVideoRenderer();
        await renderer.initialize();
        _renderers[cameraId] = renderer;
      }

      // Attach renderer to peer model in signaling server
      final peer = signalingServer.getCamera(cameraId);
      if (peer != null) {
        peer.renderer = renderer;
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

      // Handle Remote Stream / Tracks
      pc.onTrack = (RTCTrackEvent event) {
        if (event.streams.isNotEmpty) {
          renderer.srcObject = event.streams[0];
          _applyAudioRouting(event.streams[0], cameraId);
          notifyListeners();
        }
      };

      // 3. Set Remote Offer & Create Answer
      await pc.setRemoteDescription(RTCSessionDescription(sdp, sdpType));
      final RTCSessionDescription answer = await pc.createAnswer({
        'offerToReceiveVideo': 1,
        'offerToReceiveAudio': 1,
      });
      await pc.setLocalDescription(answer);

      // 4. Send Answer to Camera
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
    if (pc != null) {
      try {
        await pc.addCandidate(
          RTCIceCandidate(candidate, sdpMid, sdpMLineIndex),
        );
      } catch (e) {
        debugPrint('Error adding candidate for $cameraId: $e');
      }
    }
  }

  void _applyAudioRouting(MediaStream stream, String cameraId) {
    final isLive = (signalingServer.liveCameraId == cameraId);
    for (final track in stream.getAudioTracks()) {
      track.enabled = isLive;
    }
  }

  void updateAudioRouting(String? liveCameraId) {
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
    final pc = _peerConnections.remove(cameraId);
    await pc?.close();

    final renderer = _renderers.remove(cameraId);
    await renderer?.dispose();

    notifyListeners();
  }

  @override
  Future<void> dispose() async {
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
