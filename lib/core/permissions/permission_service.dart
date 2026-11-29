import 'package:permission_handler/permission_handler.dart';

class PermissionService {
  static Future<bool> requestCameraAndMic() async {
    final statuses = await [
      Permission.camera,
      Permission.microphone,
    ].request();

    final cameraGranted = statuses[Permission.camera]?.isGranted ?? false;
    final micGranted = statuses[Permission.microphone]?.isGranted ?? false;

    return cameraGranted && micGranted;
  }

  static Future<bool> requestScreenSharePermissions() async {
    final statuses = await [
      Permission.microphone,
      Permission.notification,
    ].request();

    // Notifications help keep Android's MediaProjection bar visible; screen share video works even if mic is declined.
    return statuses[Permission.microphone]?.isGranted ?? true;
  }

  static Future<bool> hasCameraAndMic() async {
    final cameraGranted = await Permission.camera.isGranted;
    final micGranted = await Permission.microphone.isGranted;
    return cameraGranted && micGranted;
  }

  static Future<void> openAppSettingsIfNeeded() async {
    await openAppSettings();
  }
}
