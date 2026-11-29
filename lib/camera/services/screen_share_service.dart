import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

/// Manages Android MediaProjection foreground service lifecycle and screen capture.
class ScreenShareService {
  static const MethodChannel _channel = MethodChannel('com.example.cam_studio/screen_share');

  static bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<void> startForegroundNotification({
    String title = 'CamStudio Screen Share',
    String text = 'Streaming device screen live to CamStudio host',
  }) async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('start', {
        'title': title,
        'text': text,
      });
    } catch (e) {
      debugPrint('Failed to start screen share foreground service: $e');
    }
  }

  static Future<void> stopForegroundNotification() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('stop');
    } catch (e) {
      debugPrint('Failed to stop screen share foreground service: $e');
    }
  }

  /// Requests OS screen capture consent, starts the required Android foreground service,
  /// and opens the display MediaStream. Returns null if the user cancels the prompt.
  static Future<MediaStream?> captureScreen() async {
    if (_isAndroid || (!kIsWeb && defaultTargetPlatform == TargetPlatform.macOS)) {
      final granted = await Helper.requestCapturePermission();
      if (!granted) return null;
    }

    await startForegroundNotification();

    try {
      final stream = await navigator.mediaDevices.getDisplayMedia(<String, dynamic>{
        'video': <String, dynamic>{
          'frameRate': 30,
        },
        'audio': false,
      });
      if (stream.getVideoTracks().isEmpty) {
        await stream.dispose();
        await stopForegroundNotification();
        return null;
      }
      return stream;
    } catch (e) {
      await stopForegroundNotification();
      rethrow;
    }
  }
}
