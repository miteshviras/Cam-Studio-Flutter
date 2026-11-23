# CLAUDE.md — Cam Studio Developer Guide

## Project Overview
**Cam Studio** is a cross-platform (Android & iOS) local wireless multi-camera video production studio built in Flutter. It operates completely offline over a local Wi-Fi network or mobile hotspot with zero cloud dependencies or external internet required.

The app supports up to **8 simultaneous camera units** feeding into 1 host switcher, with:
- Zero-configuration mDNS discovery (`_camstudio._tcp`) + manual IP fallback.
- 6-digit numeric OTP authentication.
- Dual-profile dynamic WebRTC bandwidth scaling (600 kbps / 360p Preview vs 3.5 Mbps / 720p Program).
- Live bidirectional camera renaming.
- Visual tally border system (Red `ON AIR / LIVE` vs Green `STANDBY`).
- Strictly styled with the **Forui** design system (`forui: ^0.27.7`).

---

## Technical Stack & Tooling
- **Language & Framework:** Dart `3.13.3` / Flutter `3.47.4`
- **UI Library:** `forui: ^0.27.7`, `material_ui: ^1.11.1`
- **Real-Time Streaming:** `flutter_webrtc: ^1.6.3`
- **Local Network Discovery:** `bonsoir: ^7.1.6`
- **Signaling Server & Client:** `shelf: ^1.4.3`, `shelf_web_socket: ^3.0.0`, `web_socket_channel: ^3.0.3`
- **Device Info & Permissions:** `device_info_plus: ^13.3.0`, `permission_handler: ^13.0.2`
- **Screen Awake Control:** `wakelock_plus: ^1.8.2`
- **Preferences & Settings:** `shared_preferences: ^2.5.6`
- **Identifiers:** `uuid: ^4.6.0`

---

## Essential CLI Commands

```bash
# Install dependencies
flutter pub get

# Static analysis (must maintain 0 errors, 0 warnings)
flutter analyze

# Run unit and widget tests
flutter test

# Run app on connected device / emulator
flutter run -d <device-id>

# Check device list and emulators
flutter devices

# Regenerate / inspect Forui theme
dart run forui theme create
```

---

## Codebase Architecture

```
lib/
├── main.dart                                # Entry point, Forui dark theme, root FToaster
├── theme/                                   # Forui theme tokens (colors, typography, style, icons)
├── core/
│   ├── constants.dart                       # Port 8080, _camstudio._tcp, 8 max slots, resolution presets
│   ├── models/
│   │   ├── camera_peer.dart                 # CameraPeer model (id, slot 1-8, name, isLive, renderers)
│   │   ├── signal_message.dart              # Typed WebSocket protocol messages & JSON codecs
│   │   └── stream_profile.dart              # StreamProfileMode (preview vs program)
│   ├── network/
│   │   └── network_utils.dart               # IPv4 Wi-Fi / Hotspot local address resolver
│   └── permissions/
│       └── permission_service.dart          # Camera & microphone permission handler
├── host/
│   ├── services/
│   │   ├── host_discovery_service.dart      # Bonsoir mDNS broadcaster
│   │   ├── host_signaling_server.dart       # Shelf WebSocket server, OTP validator, 8-slot registry
│   │   └── host_webrtc_manager.dart         # Manages 8 RTCPeerConnections & selective audio unmuting
│   └── ui/
│       ├── host_lobby_screen.dart           # 6-digit OTP cards, host IP copy, connected list, launcher
│       └── host_studio_screen.dart          # Top Program monitor (PGM) + bottom 8-slot multiview grid
├── camera/
│   ├── services/
│   │   ├── camera_discovery_service.dart    # Bonsoir mDNS scanner
│   │   ├── camera_signaling_client.dart     # WebSocket client with OTP handshake & reconnect
│   │   └── camera_webrtc_sender.dart        # getUserMedia capture, flip camera, setParameters bitrate
│   └── ui/
│       ├── camera_connect_screen.dart       # Device name, discovered hosts, 6-digit FOtpField
│       └── camera_viewfinder_screen.dart    # Fullscreen viewfinder, red/green tally border, controls
└── screens/
    ├── mode_selection_screen.dart           # Home screen (Director / Host vs Camera Unit)
    └── widgets/
        └── setup_guide_dialog.dart          # Setup Guide modal with persistent 'Hide next time'
```

---

## Coding Standards & Conventions

1. **Forui UI Exclusivity:**
   - Do NOT use raw Material widgets (`ElevatedButton`, `Scaffold`, `AppBar`, `Card`) where Forui equivalents exist.
   - Use `FScaffold`, `FHeader`, `FCard`, `FButton`, `FBadge`, `FOtpField`, `FTextField`, `showFDialog`, `showFToast`.
   - Access colors and tokens via `context.theme.colors` and `context.theme.typography`.
   - Forui buttons use `FButton(variant: FButtonVariant.primary/secondary/outline/destructive/ghost, size: FButtonSizeVariant.sm/md)`.

2. **WebRTC Resource Management:**
   - Every `RTCVideoRenderer` MUST be initialized (`await renderer.initialize()`) before being assigned to an `RTCVideoView`.
   - Every renderer, track, stream, and `RTCPeerConnection` MUST be safely disposed in `dispose()` to prevent memory leaks and camera lockups.
   - Use `{'iceServers': []}` for local peer connections (no STUN/TURN queries across LAN).

3. **Multi-Camera Bandwidth Guidelines:**
   - Default all standby camera feeds to `PREVIEW` profile (640x360 @ 20fps, max 600 kbps).
   - Only elevate the active switched camera to `PROGRAM` profile (1280x720 @ 30fps, max 3.5 Mbps) via `RTCRtpSender.setParameters`.
   - Always mute incoming audio from all standby cameras on the Host to avoid acoustic feedback and CPU decoding load.

4. **Formatting & Lints:**
   - Adhere strictly to `flutter_lints` rules in `analysis_options.yaml`.
   - Use null-aware map elements (`'slot': ?slot`) where supported.
   - Avoid multiple underscores (`__`) in closure arguments; use `(context, anim, secondaryAnim, child)`.
