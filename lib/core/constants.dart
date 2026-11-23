class AppConstants {
  static const int defaultPort = 8080;
  static const String bonsoirServiceType = '_camstudio._tcp';
  static const String bonsoirServiceName = 'CamStudio-Host';
  static const int maxCameras = 8;

  // Dual-Profile Video Constraints
  // Standby (PREVIEW) Profile
  static const int previewWidth = 640;
  static const int previewHeight = 360;
  static const int previewFps = 20;
  static const int previewBitrateKbps = 600;

  // Active (PROGRAM) Profile
  static const int programWidth = 1280;
  static const int programHeight = 720;
  static const int programFps = 30;
  static const int programBitrateKbps = 3500;
}
