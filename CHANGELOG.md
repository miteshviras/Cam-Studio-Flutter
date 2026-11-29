# Changelog

All notable changes to **Cam Studio (Flutter)** are documented in this file.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.1.0] - 2026-11-29 (build +2)

### Added
- **Android Screen Sharing (`CameraConnectScreen`, `CameraViewfinderScreen`, `CameraWebRTCSender`, `ScreenShareService`)**: Added **Camera / Screen Share** source selection before joining and live mid-session switching via `replaceTrack()` (including mic audio toggle, self-mirror-free broadcast screen card, `SOURCE_TYPE_UPDATE` signaling, and `SCREEN` badge / `contain` framing in `ConnectedCameraCard`).
- **Android MediaProjection Foreground Service (`ScreenShareForegroundService.kt`, `MainActivity.kt`, `AndroidManifest.xml`)**: Added a dedicated `foregroundServiceType="mediaProjection"` service synchronized via `MethodChannel` after user consent so Android 10–15+ screen sharing remains active when switching to other apps in the background.
- **Host Network Discovery & Diagnostics**: Broadcast preferred `hostIp` in Bonsoir TXT attributes and display alternate local LAN addresses in Host Lobby and Pairing Info dialogs.

### Fixed
- **Wi-Fi / Hotspot IP Prioritization (`NetworkUtils`)**: Prioritize Wi-Fi and hotspot interfaces (`wlan*`, `ap*`, `swlan*`, `en*`, `eth*`) over cellular (`rmnet*`/`ccmni*`), VPN (`tun*`), and virtual/WSL adapters (`vEthernet`).
- **Same-Subnet mDNS Resolution (`CameraDiscoveryService`)**: Select the host IPv4 address on the phone's Wi-Fi subnet instead of taking the first address (e.g., IPv6 or WSL virtual adapters) and handle `BonsoirDiscoveryServiceUpdatedEvent`.
- **Android App Name**: Updated Android launcher label to **Cam Studio** (`android:label="Cam Studio"`).

## [1.0.0] - 2026-11-29 (build +1)

### Features
- Dual-mode studio architecture (**Director / Host** and **Camera Unit**) styled with the Forui dark studio palette (`32c0250`, `205cfe4`, `f898c22`).
- Connected cameras list (`ConnectedCameraCard`) and master-phone switching controls (`TAKE LIVE`, `PVW` / `ARMED`, `SWITCH`, `Standby`), live rename, camera disconnect, and `Connected` / `All (8)` source views (`32c0250`).
- QR code host pairing scanner with manual fallback and adaptive app launcher icons (`e54b645`, `1f0f3aa`).
- LAN WebRTC multi-camera streaming (`host_webrtc_manager`, `camera_webrtc_sender`) with dual-profile bitrate adaptation, ICE candidate queuing, and `REQUEST_OFFER` signaling (`0430944`).
- Bonsoir mDNS local host auto-discovery (`_camstudio._tcp`), 6-digit OTP pairing, and an in-app Setup Guide dialog (`9eb64c6`, `05ab043`).
