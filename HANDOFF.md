# HANDOFF.md — Cam Studio Project Status & Knowledge Transfer

## 1. Project Summary & Current State
**Cam Studio** is fully implemented and passes all static analysis and unit/widget test suites. It provides a local wireless multi-camera switcher that runs natively on Android and iOS devices connected over the same Wi-Fi router or mobile hotspot.

- **Status:** Complete, Functional, Zero Errors (`flutter analyze` clean, `flutter test` clean).
- **Core Milestone:** Supports up to 8 simultaneous camera units feeding into 1 director host switcher with OTP pairing, dynamic dual-profile streaming, live renaming, and tally feedback.

---

## 2. Feature Implementation Matrix

| Feature | State | Implementation Details |
| :--- | :--- | :--- |
| **Dual Mode Routing** | Complete | Single app with home selector for **Director / Host** vs **Camera Unit**. |
| **mDNS Auto-Discovery** | Complete | Bonsoir broadcasts `_camstudio._tcp` on port 8080. Camera mode scans and displays discovered hosts. |
| **Manual IP Fallback** | Complete | Fallback IP entry field in Camera setup if router multicast/mDNS is filtered. |
| **6-Digit OTP Pairing** | Complete | Host generates 6-digit OTP; camera enters OTP via Forui `FOtpField` with automatic submission. |
| **8-Camera Capacity Control** | Complete | Host tracks slots 1–8. Rejects 9th camera with `ROOM_FULL` error. |
| **WebRTC Local Media Mesh** | Complete | `flutter_webrtc` configured with `iceServers: []` for direct LAN media transfer. |
| **Dual-Profile Bitrate Strategy** | Complete | Standby cameras stream at **640x360 @ 20fps (600 kbps)**; Active Live camera elevates to **1280x720 @ 30fps (3.5 Mbps)**. |
| **Live Program Audio Routing** | Complete | Host unmutes only the active Live Program camera audio track, muting all 7 standby cameras to prevent feedback loops. |
| **Bidirectional Live Renaming** | Complete | Host and Camera can rename any camera slot live via `showFDialog`. Name broadcasts to all peers immediately. |
| **Real-time Tally Feedback** | Complete | Viewfinder displays thick Red border (`#EF4444`) when Live (`ON AIR`) vs Green border (`#22C55E`) when Standby. |
| **Hardware Camera Controls** | Complete | Front/back camera toggle (`Helper.switchCamera`) directly from the live viewfinder. |
| **Screen Wake Lock** | Complete | `WakelockPlus.enable()` prevents device screens from sleeping during live shoots. |
| **In-App Setup Guide** | Complete | Tabbed instructions for Host and Camera Unit with persistent 'Hide next time' via `shared_preferences` and Help icon in header. |

---

## 3. Platform Configuration & Permissions

### Android (`android/app/src/main/AndroidManifest.xml`)
- `CAMERA`, `RECORD_AUDIO`: Required for WebRTC video and audio transmission.
- `INTERNET`, `ACCESS_NETWORK_STATE`, `ACCESS_WIFI_STATE`: Local socket communication.
- `CHANGE_WIFI_MULTICAST_STATE`: **Critical for Android mDNS packet reception**.
- `WAKE_LOCK`: Keeps screen awake during long studio sessions.

### iOS (`ios/Runner/Info.plist`)
- `NSCameraUsageDescription`, `NSMicrophoneUsageDescription`: Permission prompts.
- `NSLocalNetworkUsageDescription`: Access to local network sockets.
- `NSBonjourServices`: Advertises and discovers `_camstudio._tcp` and `_bonsoir._tcp`.

---

## 4. Verification & Health Check

```bash
# Verify static code health
flutter analyze
# Result: Analyzing Cam-Studio-Flutter... No issues found! (ran in ~3.6s)

# Verify automated tests (Widget tests & Signal protocol unit tests)
flutter test
# Result: All tests passed! (5 tests passing)

# Build debug APK
flutter build apk --debug
# Output: build/app/outputs/flutter-apk/app-debug.apk (installed and tested on emulator-5554)
```

---

## 5. WebRTC Stream & UI Overflow Resolution Notes

1. **Host-Camera WebRTC Connection Lifecycle:**
   - Previously, `HostWebRTCManager` was initialized only upon navigating to `HostStudioScreen`. Cameras joining from the Lobby had their `WEBRTC_OFFER` dropped, causing the multiview slot to be stuck on "Connecting".
   - `HostWebRTCManager` is now initialized immediately in `HostLobbyScreen` and passed directly into `HostStudioScreen`. Video streams are negotiated and live right from the lobby.
   - Added `SignalType.requestOffer` (`REQUEST_OFFER`) signaling demand: if a camera slot is opened in Studio without an active stream, the host automatically requests a fresh offer from the camera.
   - Added ICE candidate queueing in both `CameraWebRTCSender` and `HostWebRTCManager` to prevent race conditions before `setRemoteDescription` completes.
   - Implemented dual stream handling (`pc.onTrack` and `pc.onAddStream`) for reliable hardware cross-compatibility.

2. **RenderFlex Header Overflow Fix:**
   - In `HostLobbyScreen`, shortened status badge text from `'BROADCASTING'` to `'ONLINE'` and streamlined `Studio Switcher` header title to `'Studio'` to prevent horizontal overflow on narrow mobile devices.
   - OTP boxes scaled with `FittedBox(fit: BoxFit.scaleDown)` with responsive 42x52 container dimensions to guarantee zero overflow across all screen sizes.

---

## 5. Physical Device Testing Guide

### Scenario: 1 Host Phone + 1 Camera Phone
1. **Prepare Network:**
   - Turn on Mobile Hotspot on Phone A (no cellular data needed).
   - Connect Phone B to Phone A's Wi-Fi Hotspot.
2. **Launch Host (Phone A):**
   - Tap **Start Host Studio**.
   - Note the 6-digit OTP displayed on the screen (e.g. `482910`) and local IP (e.g. `192.168.43.1:8080`).
3. **Launch Camera (Phone B):**
   - Tap **Join as Camera**.
   - Select the discovered studio from the list (or enter `192.168.43.1:8080`).
   - Enter the 6-digit OTP in the Forui OTP field.
   - Tap **Join Studio Session**.
4. **Verify Live Switching & Tally:**
   - On Phone A: Tap **Open Studio** -> Tap `CAM 1` slot in the multiview grid.
   - On Phone B: Viewfinder border immediately turns **RED** with `LIVE • ON AIR` badge.
   - On Phone A: Tap `CAM 1` again or leave it -> Program monitor displays Phone B's camera stream with unmuted audio.
5. **Verify Live Renaming:**
   - On Phone A: Tap pencil icon on `CAM 1` -> type `Main Stage` -> Save.
   - On Phone B: Viewfinder banner updates to `Main Stage` immediately.

---

## 6. Future Expansion Roadmap

1. **Local Recording:**
   - Capture Program output stream directly on the Host phone using `MediaRecorder` or saving raw frames to an MP4 container.
2. **Audio VU Meters:**
   - Add real-time audio decibel level bars on each multiview slot and the Program monitor.
3. **Remote Camera Control:**
   - Add zoom level commands, flashlight/torch toggle, and exposure adjustments sent via WebSocket from the Host to individual cameras.
4. **NDI / RTMP Output:**
   - Stream the Host's Program feed to OBS Studio or YouTube via local RTMP/NDI.
