import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart' as mui;
import 'package:web_socket_channel/web_socket_channel.dart';

import 'package:cam_studio/core/models/signal_message.dart';
import 'package:cam_studio/host/services/host_discovery_service.dart';
import 'package:cam_studio/host/services/host_signaling_server.dart';
import 'package:cam_studio/host/services/host_webrtc_manager.dart';
import 'package:cam_studio/host/ui/host_lobby_screen.dart';
import 'package:cam_studio/host/ui/host_studio_screen.dart';
import 'package:cam_studio/theme/theme.dart';

Widget _wrapWithApp(Widget child) {
  return mui.MaterialApp(
    supportedLocales: FLocalizations.supportedLocales,
    localizationsDelegates: const [...FLocalizations.localizationsDelegates],
    theme: darkTheme.toApproximateMaterialTheme(),
    builder: (context, inner) => FTheme(
      data: darkTheme,
      child: FToaster(
        child: FTooltipGroup(
          child: inner!,
        ),
      ),
    ),
    home: child,
  );
}

Future<WebSocketChannel> _joinCamera(
  HostSignalingServer server, {
  required String id,
  required String name,
}) async {
  final channel = WebSocketChannel.connect(Uri.parse('ws://127.0.0.1:${server.port}'));
  await channel.ready;

  final joined = Completer<void>();
  channel.stream.listen((raw) {
    final msg = SignalMessage.fromRawJson(raw as String);
    if (msg.type == SignalType.joinResponse && !joined.isCompleted) {
      joined.complete();
    }
  });

  channel.sink.add(
    SignalMessage.joinRequest(
      otp: server.otp,
      deviceId: id,
      deviceName: name,
    ).toRawJson(),
  );

  await joined.future.timeout(const Duration(seconds: 3));
  return channel;
}

void main() {
  testWidgets('HostStudioScreen lists connected cams and switches live & preview', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    late HostSignalingServer server;
    late HostDiscoveryService discovery;
    late HostWebRTCManager webrtc;
    late WebSocketChannel cam1;
    late WebSocketChannel cam2;

    await tester.runAsync(() async {
      server = HostSignalingServer();
      await server.start(port: 0);
      discovery = HostDiscoveryService();
      webrtc = HostWebRTCManager(signalingServer: server);

      cam1 = await _joinCamera(server, id: 'c1', name: 'Pixel Main');
      cam2 = await _joinCamera(server, id: 'c2', name: 'iPhone Side');
    });

    try {
      await tester.pumpWidget(
        _wrapWithApp(
          HostStudioScreen(
            signalingServer: server,
            discoveryService: discovery,
            webrtcManager: webrtc,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Connected cams list should be visible by default with both cameras.
      expect(find.text('Camera Sources (2 Ready)'), findsOneWidget);
      expect(find.text('Connected (2)'), findsOneWidget);
      expect(find.text('Pixel Main'), findsOneWidget);
      expect(find.text('iPhone Side'), findsOneWidget);
      expect(find.text('PROGRAM ON STANDBY'), findsOneWidget);

      // Switch first connected camera live via TAKE LIVE button.
      await tester.ensureVisible(find.text('TAKE LIVE').first);
      await tester.tap(find.text('TAKE LIVE').first);
      await tester.pumpAndSettle();

      expect(server.liveCameraId, 'c1');
      expect(find.text('LIVE: CAM 1'), findsOneWidget);
      expect(find.text('ON AIR • STOP'), findsOneWidget);

      // Arm second camera in Preview (PVW) then press SWITCH to cut it Live.
      await tester.ensureVisible(find.text('PVW').first);
      await tester.tap(find.text('PVW').first);
      await tester.pumpAndSettle();
      expect(server.previewCameraId, 'c2');
      expect(find.text('ARMED'), findsOneWidget);

      await tester.ensureVisible(find.text('SWITCH'));
      await tester.tap(find.text('SWITCH'));
      await tester.pumpAndSettle();
      expect(server.liveCameraId, 'c2');
      expect(server.previewCameraId, 'c1');

      // Cut back to Standby.
      await tester.ensureVisible(find.text('Standby'));
      await tester.tap(find.text('Standby'));
      await tester.pumpAndSettle();
      expect(server.liveCameraId, isNull);
      expect(find.text('PROGRAM ON STANDBY'), findsOneWidget);

      // Switch to All (8) multiview grid and verify empty slots appear cleanly.
      await tester.ensureVisible(find.text('All (8)'));
      await tester.tap(find.text('All (8)'));
      await tester.pumpAndSettle();
      expect(find.text('CAM 3 : OFFLINE'), findsOneWidget);

      // Verify zero layout exceptions across narrow phone screen.
      expect(tester.takeException(), isNull);
    } finally {
      await tester.runAsync(() async {
        await cam1.sink.close();
        await cam2.sink.close();
        await webrtc.dispose();
        await server.stop();
      });
    }
  });

  testWidgets('HostLobbyScreen shows connected cams list and allows live switching', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    late HostSignalingServer server;
    late HostDiscoveryService discovery;
    late HostWebRTCManager webrtc;
    late WebSocketChannel cam1;

    await tester.runAsync(() async {
      server = HostSignalingServer();
      await server.start(port: 0);
      discovery = HostDiscoveryService();
      webrtc = HostWebRTCManager(signalingServer: server);

      cam1 = await _joinCamera(server, id: 'c1', name: 'Stage Cam');
    });

    try {
      await tester.pumpWidget(
        _wrapWithApp(
          HostLobbyScreen(
            signalingServer: server,
            discoveryService: discovery,
            webrtcManager: webrtc,
            autoStartServices: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Connected Cams'), findsOneWidget);
      expect(find.text('1 / 8'), findsOneWidget);
      expect(find.text('Stage Cam'), findsOneWidget);
      expect(find.text('TAKE LIVE'), findsOneWidget);

      await tester.ensureVisible(find.text('TAKE LIVE'));
      await tester.tap(find.text('TAKE LIVE'));
      await tester.pumpAndSettle();

      expect(server.liveCameraId, 'c1');
      expect(find.text('ON AIR • STOP'), findsOneWidget);
      expect(find.text('ON AIR: CAM 1 • Stage Cam'), findsOneWidget);
      expect(tester.takeException(), isNull);
    } finally {
      await tester.runAsync(() async {
        await cam1.sink.close();
        await webrtc.dispose();
        await server.stop();
      });
    }
  });
}
