import 'dart:convert';

enum SignalType {
  joinRequest,
  joinResponse,
  renameDevice,
  sourceTypeUpdate,
  webrtcOffer,
  webrtcAnswer,
  iceCandidate,
  setStreamProfile,
  tallyState,
  cameraListUpdate,
  disconnect,
  requestOffer,
  unknown;

  static SignalType fromString(String type) {
    switch (type.toUpperCase()) {
      case 'JOIN_REQUEST':
        return SignalType.joinRequest;
      case 'JOIN_RESPONSE':
        return SignalType.joinResponse;
      case 'RENAME_DEVICE':
        return SignalType.renameDevice;
      case 'SOURCE_TYPE_UPDATE':
        return SignalType.sourceTypeUpdate;
      case 'WEBRTC_OFFER':
        return SignalType.webrtcOffer;
      case 'WEBRTC_ANSWER':
        return SignalType.webrtcAnswer;
      case 'ICE_CANDIDATE':
        return SignalType.iceCandidate;
      case 'SET_STREAM_PROFILE':
        return SignalType.setStreamProfile;
      case 'TALLY_STATE':
        return SignalType.tallyState;
      case 'CAMERA_LIST_UPDATE':
        return SignalType.cameraListUpdate;
      case 'DISCONNECT':
        return SignalType.disconnect;
      case 'REQUEST_OFFER':
        return SignalType.requestOffer;
      default:
        return SignalType.unknown;
    }
  }

  String toWireString() {
    switch (this) {
      case SignalType.joinRequest:
        return 'JOIN_REQUEST';
      case SignalType.joinResponse:
        return 'JOIN_RESPONSE';
      case SignalType.renameDevice:
        return 'RENAME_DEVICE';
      case SignalType.sourceTypeUpdate:
        return 'SOURCE_TYPE_UPDATE';
      case SignalType.webrtcOffer:
        return 'WEBRTC_OFFER';
      case SignalType.webrtcAnswer:
        return 'WEBRTC_ANSWER';
      case SignalType.iceCandidate:
        return 'ICE_CANDIDATE';
      case SignalType.setStreamProfile:
        return 'SET_STREAM_PROFILE';
      case SignalType.tallyState:
        return 'TALLY_STATE';
      case SignalType.cameraListUpdate:
        return 'CAMERA_LIST_UPDATE';
      case SignalType.disconnect:
        return 'DISCONNECT';
      case SignalType.requestOffer:
        return 'REQUEST_OFFER';
      case SignalType.unknown:
        return 'UNKNOWN';
    }
  }
}

class SignalMessage {
  final SignalType type;
  final Map<String, dynamic> payload;

  const SignalMessage({
    required this.type,
    required this.payload,
  });

  factory SignalMessage.fromJson(Map<String, dynamic> json) {
    final typeString = json['type'] as String? ?? '';
    final payloadMap = Map<String, dynamic>.from(json['payload'] as Map? ?? json);
    return SignalMessage(
      type: SignalType.fromString(typeString),
      payload: payloadMap,
    );
  }

  factory SignalMessage.fromRawJson(String raw) {
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return SignalMessage.fromJson(decoded);
  }

  Map<String, dynamic> toJson() {
    return {
      'type': type.toWireString(),
      'payload': payload,
    };
  }

  String toRawJson() => jsonEncode(toJson());

  // Convenience builders
  static SignalMessage joinRequest({
    required String otp,
    required String deviceId,
    required String deviceName,
    String sourceType = 'camera',
  }) {
    return SignalMessage(
      type: SignalType.joinRequest,
      payload: {
        'otp': otp,
        'deviceId': deviceId,
        'deviceName': deviceName,
        'sourceType': sourceType,
      },
    );
  }

  static SignalMessage sourceTypeUpdate({
    required String cameraId,
    required String sourceType,
  }) {
    return SignalMessage(
      type: SignalType.sourceTypeUpdate,
      payload: {
        'cameraId': cameraId,
        'sourceType': sourceType,
      },
    );
  }

  static SignalMessage joinResponse({
    required bool success,
    int? slot,
    String? cameraId,
    String? error,
  }) {
    return SignalMessage(
      type: SignalType.joinResponse,
      payload: {
        'success': success,
        'slot': ?slot,
        'cameraId': ?cameraId,
        'error': ?error,
      },
    );
  }

  static SignalMessage renameDevice({
    required String cameraId,
    required String newName,
  }) {
    return SignalMessage(
      type: SignalType.renameDevice,
      payload: {
        'cameraId': cameraId,
        'newName': newName,
      },
    );
  }

  static SignalMessage webrtcOffer({
    required String fromId,
    required String sdp,
    required String sdpType,
  }) {
    return SignalMessage(
      type: SignalType.webrtcOffer,
      payload: {
        'fromId': fromId,
        'sdp': sdp,
        'sdpType': sdpType,
      },
    );
  }

  static SignalMessage webrtcAnswer({
    required String fromId,
    required String sdp,
    required String sdpType,
  }) {
    return SignalMessage(
      type: SignalType.webrtcAnswer,
      payload: {
        'fromId': fromId,
        'sdp': sdp,
        'sdpType': sdpType,
      },
    );
  }

  static SignalMessage iceCandidate({
    required String fromId,
    required String candidate,
    required String? sdpMid,
    required int? sdpMLineIndex,
  }) {
    return SignalMessage(
      type: SignalType.iceCandidate,
      payload: {
        'fromId': fromId,
        'candidate': candidate,
        'sdpMid': sdpMid,
        'sdpMLineIndex': sdpMLineIndex,
      },
    );
  }

  static SignalMessage setStreamProfile({
    required String profile,
    String? targetCameraId,
  }) {
    return SignalMessage(
      type: SignalType.setStreamProfile,
      payload: {
        'profile': profile,
        'targetCameraId': ?targetCameraId,
      },
    );
  }

  static SignalMessage tallyState({
    required String? liveCameraId,
  }) {
    return SignalMessage(
      type: SignalType.tallyState,
      payload: {
        'liveCameraId': liveCameraId,
      },
    );
  }

  static SignalMessage cameraListUpdate({
    required List<Map<String, dynamic>> cameras,
  }) {
    return SignalMessage(
      type: SignalType.cameraListUpdate,
      payload: {
        'cameras': cameras,
      },
    );
  }

  static SignalMessage requestOffer() {
    return const SignalMessage(
      type: SignalType.requestOffer,
      payload: {},
    );
  }

  static SignalMessage disconnect({String? cameraId}) {
    return SignalMessage(
      type: SignalType.disconnect,
      payload: {
        'cameraId': ?cameraId,
      },
    );
  }
}
