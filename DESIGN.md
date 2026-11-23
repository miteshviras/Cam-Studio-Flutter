# DESIGN.md — Cam Studio Design System & UI Specification

## 1. Design Philosophy & Aesthetic
**Cam Studio** is designed around the visual language of professional broadcast television switchers (e.g. Blackmagic ATEM, Tricaster) reimagined for modern touch devices.

- **Studio Dark Aesthetic:** Built exclusively on a dark theme (`FTheme.neutral.dark.touch`) to reduce eye strain in low-light production environments and conserve mobile OLED battery.
- **Broadcast Tally System:** Instant, unmistakable color signaling for talent and operators:
  - **RED (`#EF4444`):** Live / On-Air / Program output.
  - **GREEN (`#22C55E`):** Standby / Preview / Ready.
  - **ZINC (`#71717A`):** Offline / Empty / Connecting.
- **Zero-Distraction Viewports:** Video monitors and camera viewfinders prioritize maximum video real estate with non-intrusive floating overlays and safe area compliance.

---

## 2. Design System Components (Forui)

All UI elements are implemented strictly using the **Forui** (`forui: ^0.27.7`) component library:

| Forui Component | Usage in Cam Studio | Styling / Configuration |
| :--- | :--- | :--- |
| **`FTheme`** | Root application theme wrapper | `FTheme(data: darkTheme)` with `FToaster` & `FTooltipGroup`. |
| **`FScaffold`** | Screen scaffolding & safe areas | Configured with `childPad: false` on video viewports for edge-to-edge layout. |
| **`FHeader`** | Screen headers & app bar | `FHeader.nested` with `FHeaderAction.back` and status suffix badges. |
| **`FCard`** | Content grouping & panels | Dark zinc containers with subtle borders (`#27272A`) for mode selection & pairing cards. |
| **`FBadge`** | Status & role indicators | `variant: FBadgeVariant.destructive` (Live), `primary` (Host/CAM #), `secondary` (Standby), `outline` (v1.0). |
| **`FOtpField`** | 6-digit pairing code entry | Managed numeric OTP inputs with automatic submit when 6 digits are entered. |
| **`FTextField`** | Text inputs | Controlled inputs for Device Name, Host IP fallback, and Live Camera Renaming. |
| **`FButton`** | All actionable touch targets | Variants: `primary`, `secondary`, `outline`, `destructive`, `ghost`. Sizes: `xs`, `sm`, `md`. |
| **`FTabs`** | Multi-role tabbed navigation | Tabbed guide switching between **Director (Host)** and **Camera Unit**. |
| **`FSwitch`** | Preference toggles | Toggle for "Hide next time" on startup. |
| **`FDialog`** | Modals & overlays | Built with `showFDialog` for Live Renaming and the Setup Guide modal. |
| **`showFToast`** | Operational notifications | Non-blocking toasts for address copy confirmations, disconnects, and permission alerts. |

---

## 3. Color Tokens & Semantic Palette

```
/* Studio Dark Foundations */
--studio-bg:           #09090B (Zinc 950 — Deepest black canvas)
--studio-surface:      #18181B (Zinc 900 — Cards & monitor frames)
--studio-surface-elev: #27272A (Zinc 800 — Hover & slot borders)
--studio-border:       #3F3F46 (Zinc 700 — Active slot dividing lines)

/* Broadcast Tally Colors */
--tally-live:          #EF4444 (Red 500 — Live / On-Air program)
--tally-live-soft:     #FCA5A5 (Red 300 — Live badge text / glow)
--tally-standby:       #22C55E (Green 500 — Standby / Preview)
--tally-standby-soft:  #86EFAC (Green 300 — Standby badge dot)

/* Text & Contrast */
--text-primary:        #F4F4F5 (Zinc 100 — High contrast labels)
--text-muted:          #A1A1AA (Zinc 400 — Subtitles & port details)
```

---

## 4. Screen Layout & Spatial Architecture

### 4.1 Mode Selection Screen (`mode_selection_screen.dart`)
- **Layout:** Centered single-column container (`maxWidth: 480px`) inside a `SingleChildScrollView`.
- **Elements:**
  - Header: Studio title + version badge.
  - Host Card: Large clapperboard icon, explanation, full-width `FButton(variant: primary)`.
  - Camera Card: Camera icon, explanation, full-width `FButton(variant: secondary)`.

### 4.2 Director Lobby (`host_lobby_screen.dart`)
- **Layout:** Centered card flow (`maxWidth: 580px`).
- **Elements:**
  - **OTP Block:** 6 distinct monospace digit boxes (`44x54px`) on dark secondary surface.
  - **Local IP Card:** Displays `host-ip:port` with a one-tap copy button (`showFToast` feedback).
  - **Connected Cameras List:** Vertical list of active slots (`CAM 1`–`CAM 8`) with slot badge, name, device ID preview, and inline rename action.
  - **Launch Action:** Full-width `Open Studio` button with real-time camera count.

### 4.3 Host Studio Switcher (`host_studio_screen.dart`)
- **Layout:** High-density split-screen console:
  - **Top 44% (Program Output Monitor):** Dominant 16:9 monitor showing the active Live feed, `PROGRAM (PGM)` badge, camera slot/name label, and live audio unmuted indicator.
  - **Bottom 56% (8-Slot Multiview Grid):** 4x2 grid of all 8 camera slots. Each slot features:
    - Live WebRTC preview stream.
    - Slot badge (`CAM 1`–`CAM 8`).
    - Red border + `LIVE` tag if active on Program.
    - Quick-rename pencil button.
    - Tapping the slot triggers instant live cut + audio unmuting.

### 4.4 Camera Viewfinder (`camera_viewfinder_screen.dart`)
- **Layout:** Edge-to-edge camera feed (`childPad: false`).
- **Tally Frame:** Full-perimeter screen border:
  - When Live: **6px solid Red border** (`#EF4444`) with `LIVE • ON AIR` badge.
  - When Standby: **2.5px solid Green border** (`#22C55E`) with `STANDBY` badge.
- **Floating Controls (Glassmorphism):**
  - Translucent rounded bottom toolbar with `Flip Camera`, `Rename`, and `Leave` buttons.

### 4.5 Setup Guide Dialog (`setup_guide_dialog.dart`)
- **Layout:** Constrained modal dialog (`maxWidth: 500px`, `maxHeight: 460px`) preventing viewport overflow.
- **Header:** Video icon, title, and local network Wi-Fi/Hotspot banner.
- **Role Tabs:** `FTabs` switching between **Director (Host)** and **Camera Unit**, each rendering numbered circular step badges with concise operational descriptions.
- **Footer Controls:**
  - `FSwitch` toggle: *"Hide next time"* (backed by `shared_preferences`).
  - `FButton(size: sm)`: *"Got it!"* action to dismiss.
- **Persistent Header Access:** A Help icon button (`FLucideIcons.circleHelp`) in `ModeSelectionScreen`'s header allows reopening the guide at any time.

---

## 5. Interaction Patterns & Transitions

1. **Seamless Live Cutting:**
   - Single tap on any multiview slot immediately updates the Program monitor and broadcasts `TALLY_STATE` and `SET_STREAM_PROFILE` over WebSocket with zero transition lag.
2. **Smooth Page Transitions:**
   - Navigations between Mode Selection, Lobby, Viewfinder, and Studio use subtle cross-fade transitions (`FadeTransition`).
3. **Modal Dialogs:**
   - Live renaming uses `showFDialog` with backdrop blur (`ImageFilter.blur`), keeping the underlying video feeds visible.
