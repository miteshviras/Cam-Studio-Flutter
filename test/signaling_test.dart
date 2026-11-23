import 'package:flutter_test/flutter_test.dart';
import 'package:cam_studio/core/models/signal_message.dart';
import 'package:cam_studio/core/models/stream_profile.dart';

void main() {
  group('SignalMessage Serialization & Protocol Tests', () {
    test('requestOffer serialize and deserialize correctly', () {
      final msg = SignalMessage.requestOffer();
      expect(msg.type, SignalType.requestOffer);
      expect(msg.type.toWireString(), 'REQUEST_OFFER');

      final raw = msg.toRawJson();
      final parsed = SignalMessage.fromRawJson(raw);
      expect(parsed.type, SignalType.requestOffer);
    });

    test('joinRequest and joinResponse format properly', () {
      final join = SignalMessage.joinRequest(
        otp: '123456',
        deviceId: 'device-1',
        deviceName: 'Pixel 8',
      );
      expect(join.type, SignalType.joinRequest);
      expect(join.payload['otp'], '123456');

      final response = SignalMessage.joinResponse(
        success: true,
        slot: 1,
        cameraId: 'device-1',
      );
      expect(response.type, SignalType.joinResponse);
      expect(response.payload['success'], true);
      expect(response.payload['slot'], 1);
    });

    test('streamProfile and tallyState serialize correctly', () {
      final profile = SignalMessage.setStreamProfile(
        profile: StreamProfileMode.program.key,
      );
      expect(profile.type, SignalType.setStreamProfile);
      expect(profile.payload['profile'], 'PROGRAM');

      final tally = SignalMessage.tallyState(liveCameraId: 'cam-1');
      expect(tally.type, SignalType.tallyState);
      expect(tally.payload['liveCameraId'], 'cam-1');
    });
  });
}
