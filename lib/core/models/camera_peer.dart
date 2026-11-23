import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'stream_profile.dart';

class CameraPeer {
  final String id;
  int slot;
  String name;
  bool isLive;
  bool isAudioMuted;
  StreamProfileMode currentProfile;
  DateTime connectedAt;
  RTCVideoRenderer? renderer;
  RTCPeerConnection? peerConnection;

  CameraPeer({
    required this.id,
    required this.slot,
    required this.name,
    this.isLive = false,
    this.isAudioMuted = true,
    this.currentProfile = StreamProfileMode.preview,
    DateTime? connectedAt,
    this.renderer,
    this.peerConnection,
  }) : connectedAt = connectedAt ?? DateTime.now();

  Map<String, dynamic> toSummaryJson() {
    return {
      'id': id,
      'slot': slot,
      'name': name,
      'isLive': isLive,
      'isAudioMuted': isAudioMuted,
      'profile': currentProfile.key,
    };
  }

  factory CameraPeer.fromSummaryJson(Map<String, dynamic> json) {
    return CameraPeer(
      id: json['id'] as String,
      slot: json['slot'] as int? ?? 1,
      name: json['name'] as String? ?? 'Camera',
      isLive: json['isLive'] as bool? ?? false,
      isAudioMuted: json['isAudioMuted'] as bool? ?? true,
      currentProfile: StreamProfileMode.fromKey(json['profile'] as String? ?? 'PREVIEW'),
    );
  }

  CameraPeer copyWith({
    String? name,
    int? slot,
    bool? isLive,
    bool? isAudioMuted,
    StreamProfileMode? currentProfile,
    RTCVideoRenderer? renderer,
    RTCPeerConnection? peerConnection,
  }) {
    return CameraPeer(
      id: id,
      slot: slot ?? this.slot,
      name: name ?? this.name,
      isLive: isLive ?? this.isLive,
      isAudioMuted: isAudioMuted ?? this.isAudioMuted,
      currentProfile: currentProfile ?? this.currentProfile,
      connectedAt: connectedAt,
      renderer: renderer ?? this.renderer,
      peerConnection: peerConnection ?? this.peerConnection,
    );
  }
}
