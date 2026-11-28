# Changelog

All notable changes to **Cam Studio (Flutter)** are documented in this file.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.0] - 2026-11-29 (build +1)

### Features
- Dual-mode studio architecture (**Director / Host** and **Camera Unit**) styled with the Forui dark studio palette (`32c0250`, `205cfe4`, `f898c22`).
- Connected cameras list (`ConnectedCameraCard`) and master-phone switching controls (`TAKE LIVE`, `PVW` / `ARMED`, `SWITCH`, `Standby`), live rename, camera disconnect, and `Connected` / `All (8)` source views (`32c0250`).
- QR code host pairing scanner with manual fallback and adaptive app launcher icons (`e54b645`, `1f0f3aa`).
- LAN WebRTC multi-camera streaming (`host_webrtc_manager`, `camera_webrtc_sender`) with dual-profile bitrate adaptation, ICE candidate queuing, and `REQUEST_OFFER` signaling (`0430944`).
- Bonsoir mDNS local host auto-discovery (`_camstudio._tcp`), 6-digit OTP pairing, and an in-app Setup Guide dialog (`9eb64c6`, `05ab043`).
