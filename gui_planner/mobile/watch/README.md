# Mobile (Android) — Watch Screen Specifications

**Target Viewport:** `412 × 915 dp` (Portrait) & `915 × 412 dp` (Landscape Fullscreen)  
**Visual Reference:** `gui_planner/mobile/watch/watch-mobile.png`  
**Interactive Prototype:** `gui_planner/prototypes/mobile.html#watch`

---

## 1. Portrait Watch Layout (Default Entry)

Bottom Navigation Bar is **hidden** on the Watch screen.

1. **Sticky `16:9` Video Player (`412 × 232dp`, `#07080A`):**
   - Safe-area top bar above/inside video frame.
   - Tap-to-toggle overlay HUD (`Play/Pause` center `56dp` target, `-10s` / `+10s` double-tap left/right zones, scrubber with `16dp` touch handle, `09:14 / 23:40`, `Subtitles`, `Quality`, `Fullscreen`).
2. **Episode & Action Strip (Below Video, `16dp` padding):**
   - `Kagero: Echoes of Rain` (`13px` `#9CA3B4`) + `EP 04 • Rain Over Shiodome` (`18px` SemiBold `#F4F5F7`).
   - Quick Horizontal Action Pills (`40dp` height):
     - `Prev` / `Next` episode buttons.
     - `Source: Server A (1080p) v` -> opens **Source & Audio Bottom Sheet**.
     - `Sub: English v` -> opens **Subtitle Bottom Sheet** (hidden/locked cleanly if provider only supplies hardsubs).
     - `Mark Watched` / AniList sync indicator.
3. **Scrollable Up-Next Episode List (Fills remaining lower viewport):**
   - Directly below the action strip so users can jump episodes effortlessly in portrait mode without leaving the player.

---

## 2. Landscape Distraction-Free Fullscreen Mode

- Rotating the device or tapping `Fullscreen` enters immersive landscape (`SystemUiMode.immersiveSticky`).
- Gestures supported:
  - **Double-tap Left / Right:** `-10s` / `+10s` with subtle translucent ripple arc.
  - **Single Tap:** Toggles HUD visibility (auto-hides after `3s`).
  - **Swipe Vertical Left / Right:** Brightness / Volume indicator pill *(Flutter video player gesture standard)*.
  - **Quick Top-Right Pills:** `Lock Screen`, `Source`, `Subtitles`, `Episodes Drawer` (slides in from right edge `300dp` wide without leaving fullscreen).
