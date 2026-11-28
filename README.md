<div align="center">
  <img src="assets/logo/cam_studio_icon.svg" alt="Cam Studio Logo" width="96" height="96" />
  <h1>Cam Studio (Flutter)</h1>
  <p>
    <strong>Cross-platform offline wireless multi-camera video production studio for Android &amp; iOS.</strong>
  </p>
  <p>
    Works standalone (<strong>Master Phone as Host</strong>) or as wireless camera units paired with
    <a href="https://github.com/miteshviras/cam-studio-web"><strong>CamStudio Web</strong></a>.
  </p>
</div>

---

## Download Android App (APK)

Anyone can download the latest Android debug APK directly from GitHub Releases (no build setup required):

- **Latest Debug APK (Direct Download):** [cam-studio-debug.apk (`latest-debug`)](https://github.com/miteshviras/Cam-Studio-Flutter/releases/download/latest-debug/cam-studio-debug.apk)
- **All Versioned Releases & Release Notes:** [GitHub Releases](https://github.com/miteshviras/Cam-Studio-Flutter/releases)
- **Version History:** [CHANGELOG.md](CHANGELOG.md)

> On Android, open the downloaded `.apk` file and allow **Install unknown apps** if prompted.

---

## Companion Web Switcher

Looking for the desktop/browser director console with OBS Browser Source output, multi-cam layouts (`SOLO` / `PIP` / `SPLIT` / `QUAD`), visual FX, AI auto-director, and local live subtitles?

- **CamStudio Web Repository:** [github.com/miteshviras/cam-studio-web](https://github.com/miteshviras/cam-studio-web)

The Flutter app and [CamStudio Web](https://github.com/miteshviras/cam-studio-web) share the same LAN WebSocket + WebRTC signaling protocol (`_camstudio._tcp`, port `8080` / `3000`).

---

## Key Features

- **Dual Studio Modes (`ModeSelectionScreen`):**
  - **Director / Host (Master Phone):** Hosts the local WebSocket signaling server, broadcasts mDNS discovery, shows a **Connected Cams** list & **All (8)** slot matrix, and switches cameras **Live (`ON AIR`)**, **Preview (`PVW` / `NEXT UP`)**, and **Standby** right from the master phone.
  - **Camera Unit (Sender):** Streams hardware-accelerated camera video + microphone audio over local Wi-Fi or mobile hotspot with zero internet required.
- **1-Tap QR Code Pairing + mDNS Auto-Discovery:**
  - Built-in QR scanner (`mobile_scanner`) scans the pairing QR code from [CamStudio Web](https://github.com/miteshviras/cam-studio-web) to auto-fill host IP, port, and 6-digit OTP.
  - Bonsoir mDNS discovery (`_camstudio._tcp`) plus manual `host:port` IP fallback.
  - 6-digit OTP authentication with copy and regenerate support on the host.
- **8-Camera Capacity & Live Switching:**
  - Supports up to **8 simultaneous camera slots** (`CAM 1`–`CAM 8`).
  - Switch directly via **`TAKE LIVE`** / **`ON AIR • STOP`**, cue cameras with **`PVW` (`ARMED`)** and cut with **`SWITCH`**, or return to **`Standby`** at any time.
  - Only the active `LIVE` camera's audio is unmuted on the host; all standby cameras stay muted.
- **Dual-Profile Dynamic WebRTC Bitrate:**
  - **Standby (`PREVIEW`):** `640x360` @ `20 fps`, max `600 kbps`
  - **Live (`PROGRAM`):** `1280x720` @ `30 fps`, max `3.5 Mbps`
- **Live Tally & Camera Controls:**
  - Full-perimeter camera viewfinder tally border (**Red** `LIVE • ON AIR` vs **Emerald** `STANDBY`), front/back camera flip, bidirectional live camera renaming, and host-side camera disconnect/kick.
- **Forui Dark Studio UI:**
  - Built with `forui` (`^0.27.7`) matching the dark broadcast palette (`#0B0D13` / `#161922` / `#10B981` / `#EF4444`) and an in-app Setup Guide dialog.

---

## Getting Started

### Prerequisites

- Flutter SDK (`Dart ^3.13.3`)
- Android / iOS device (physical devices recommended for real camera capture and LAN testing)

### Install & Run

```bash
# Install dependencies
flutter pub get

# Static analysis
flutter analyze

# Run unit and widget tests
flutter test

# Run on a connected device
flutter run
```

---

## Workflows

### 1. Master Phone as Host (Phone-to-Phone, Zero Computer Needed)

1. Connect the **Host phone** and **Camera phones** to the same Wi-Fi network or the Host phone's mobile hotspot.
2. On the Master Phone, open **Cam Studio** and tap **Start Host Studio** to launch the **Director Lobby** (displays the 6-digit OTP, local `ip:port`, and live **Connected Cams** list).
3. On each Camera Phone, tap **Join as Camera**, select the discovered `CamStudio-Host` (or enter `ip:8080`), and enter the 6-digit OTP.
4. Switch cameras directly from the **Connected Cams** list in the lobby or tap **Open Studio** for the **Program (`PGM`)** monitor, **Preview (`PVW`) / `SWITCH`** bar, **`Connected` / `All (8)`** view tabs, renaming, and disconnect controls.

### 2. Pairing with CamStudio Web (PC / Browser Switcher)

1. Start [CamStudio Web](https://github.com/miteshviras/cam-studio-web) on your computer on the same Wi-Fi network.
2. Open **Cam Studio** on your phone and tap **Join as Camera**.
3. Scan the QR code shown in the CamStudio Web **Connect Mobile** modal (or enter the host IP/port and 6-digit PIN manually).
4. Your phone streams straight into the web switcher's 8-channel multiview with live red/emerald tally feedback.

---

## Releases & Changelog Management

Builds, versioning, and changelogs are automated via GitHub Actions:

- **Automatic Debug APK Builds ([`build-debug-apk.yml`](.github/workflows/build-debug-apk.yml)):** Runs `flutter analyze`, `flutter test`, and `flutter build apk --debug` on pushes to `main`, PRs, and `v*` tags, uploading APK workflow artifacts and updating the `latest-debug` GitHub Release.
- **Versioned Releases & Changelog ([`release.yml`](.github/workflows/release.yml)):** Run **Actions → Release & Changelog → Run workflow** (`patch` / `minor` / `major` or custom version) to bump `pubspec.yaml`, prepend categorized changes into [CHANGELOG.md](CHANGELOG.md), create the `vX.Y.Z` tag, and publish a GitHub Release with the downloadable APK.

---

## Project Structure

```text
lib/
├── main.dart                                # App entry point & Forui dark theme
├── core/
│   ├── constants.dart                       # Port 8080, _camstudio._tcp, 8 slots, stream profiles
│   ├── models/                              # CameraPeer, ScannedHostInfo, SignalMessage, StreamProfileMode
│   ├── network/network_utils.dart           # Local Wi-Fi / Hotspot IPv4 resolver
│   └── permissions/permission_service.dart  # Camera & mic runtime permissions
├── host/
│   ├── services/                            # HostDiscoveryService, HostSignalingServer, HostWebRTCManager
│   └── ui/
│       ├── host_lobby_screen.dart           # OTP pairing, host IP, connected cams list & switcher
│       ├── host_studio_screen.dart          # Program monitor, preview/switch bar, Connected & All (8) views
│       └── widgets/                         # ConnectedCameraCard, rename/disconnect/pairing dialogs
├── camera/
│   ├── services/                            # CameraDiscoveryService, CameraSignalingClient, CameraWebRTCSender
│   └── ui/                                  # CameraConnectScreen, QrScannerScreen, CameraViewfinderScreen
├── screens/                                 # ModeSelectionScreen & SetupGuideDialog
└── theme/                                   # Forui theme tokens
```
