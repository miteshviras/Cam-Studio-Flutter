import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'package:cam_studio/core/models/signal_message.dart';
import 'package:cam_studio/core/models/stream_profile.dart';
import 'package:cam_studio/host/services/host_signaling_server.dart';

Future<({WebSocketChannel channel, List<SignalMessage> messages})> _connectCamera(
  HostSignalingServer server, {
  required String deviceId,
  required String deviceName,
}) async {
  final channel = WebSocketChannel.connect(Uri.parse('ws://127.0.0.1:${server.port}'));
  await channel.ready;

  final messages = <SignalMessage>[];
  final joined = Completer<void>();

  channel.stream.listen((raw) {
    final msg = SignalMessage.fromRawJson(raw as String);
    messages.add(msg);
    if (msg.type == SignalType.joinResponse &&
        (msg.payload['success'] as bool? ?? false) &&
        !joined.isCompleted) {
      joined.complete();
    }
  });

  channel.sink.add(
    SignalMessage.joinRequest(
      otp: server.otp,
      deviceId: deviceId,
      deviceName: deviceName,
    ).toRawJson(),
  );

  await joined.future.timeout(const Duration(seconds: 3));
  // Allow subsequent tallyState / cameraListUpdate frames to arrive.
  await Future<void>.delayed(const Duration(milliseconds: 50));
  return (channel: channel, messages: messages);
}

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
        sourceType: 'screen',
      );
      expect(join.type, SignalType.joinRequest);
      expect(join.payload['otp'], '123456');
      expect(join.payload['sourceType'], 'screen');

      final srcUpdate = SignalMessage.sourceTypeUpdate(
        cameraId: 'device-1',
        sourceType: 'screen',
      );
      expect(srcUpdate.type, SignalType.sourceTypeUpdate);
      expect(srcUpdate.type.toWireString(), 'SOURCE_TYPE_UPDATE');
      expect(SignalMessage.fromRawJson(srcUpdate.toRawJson()).payload['sourceType'], 'screen');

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

  group('HostSignalingServer Host Switching & Camera Management', () {
    late HostSignalingServer server;

    setUp(() async {
      server = HostSignalingServer();
      await server.start(port: 0);
    });

    tearDown(() async {
      await server.stop();
    });

    test('connects multiple cameras, switches live/preview, and cuts to standby', () async {
      final cam1 = await _connectCamera(server, deviceId: 'cam-1', deviceName: 'Stage Wide');
      final cam2 = await _connectCamera(server, deviceId: 'cam-2', deviceName: 'Close Up');

      addTearDown(() async {
        await cam1.channel.sink.close();
        await cam2.channel.sink.close();
      });

      expect(server.cameras.length, 2);
      expect(server.cameras[0].slot, 1);
      expect(server.cameras[1].slot, 2);

      // Arm cam-2 in Preview and cut it Live
      server.setPreviewCamera('cam-2');
      expect(server.previewCameraId, 'cam-2');

      server.cutPreviewToLive();
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(server.liveCameraId, 'cam-2');
      expect(server.getCamera('cam-2')!.isLive, isTrue);
      expect(server.getCamera('cam-2')!.currentProfile, StreamProfileMode.program);
      expect(server.getCamera('cam-1')!.isLive, isFalse);

      // Arm cam-1 in Preview and flip-flop back via cutPreviewToLive
      server.setPreviewCamera('cam-1');
      server.cutPreviewToLive();
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(server.liveCameraId, 'cam-1');
      expect(server.previewCameraId, 'cam-2');
      expect(server.getCamera('cam-1')!.isLive, isTrue);
      expect(server.getCamera('cam-2')!.isLive, isFalse);

      // Toggle live camera off to Standby
      server.toggleLiveCamera('cam-1');
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(server.liveCameraId, isNull);
      expect(server.getCamera('cam-1')!.isLive, isFalse);
      expect(server.getCamera('cam-1')!.currentProfile, StreamProfileMode.preview);

      // Verify cam-2 received both PROGRAM and PREVIEW stream profile updates
      final cam2Profiles = cam2.messages
          .where((m) => m.type == SignalType.setStreamProfile)
          .map((m) => m.payload['profile'])
          .toList();
      expect(cam2Profiles, containsAllInOrder(['PROGRAM', 'PREVIEW']));
    });

    test('kickCamera disconnects peer and clears active tally/preview state', () async {
      final cam1 = await _connectCamera(server, deviceId: 'cam-1', deviceName: 'Main');
      final cam2 = await _connectCamera(server, deviceId: 'cam-2', deviceName: 'Angle B');

      addTearDown(() async {
        await cam1.channel.sink.close();
        await cam2.channel.sink.close();
      });

      server.setLiveCamera('cam-1');
      server.setPreviewCamera('cam-2');
      expect(server.liveCameraId, 'cam-1');
      expect(server.previewCameraId, 'cam-2');

      await server.kickCamera('cam-1');
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(server.cameras.length, 1);
      expect(server.getCamera('cam-1'), isNull);
      expect(server.liveCameraId, isNull);
      expect(
        cam1.messages.any((m) => m.type == SignalType.disconnect),
        isTrue,
      );

      await server.kickCamera('cam-2');
      expect(server.cameras, isEmpty);
      expect(server.previewCameraId, isNull);
    });

    test('regenerateOtp updates 6-digit pairing code', () {
      final firstOtp = server.otp;
      expect(firstOtp.length, 6);
      // Regenerate up to a few times in case random picks the same value.
      var changed = false;
      for (var i = 0; i < 5; i++) {
        server.regenerateOtp();
        if (server.otp != firstOtp) {
          changed = true;
          break;
        }
      }
      expect(server.otp.length, 6);
      expect(changed, isTrue);
    });

    test('tracks sourceType updates from camera to screen', () async {
      final cam = await _connectCamera(server, deviceId: 'cam-screen', deviceName: 'Phone');
      addTearDown(() async => await cam.channel.sink.close());

      expect(server.getCamera('cam-screen')!.sourceType, 'camera');

      cam.channel.sink.add(
        SignalMessage.sourceTypeUpdate(
          cameraId: 'cam-screen',
          sourceType: 'screen',
        ).toRawJson(),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(server.getCamera('cam-screen')!.sourceType, 'screen');
    });
  });
}
