# Desktop — Watch Screen Specifications

**Target Viewport:** `1360 × 840 dp`  
**Visual Reference:** `gui_planner/desktop/watch/watch-desktop.png`  
**Interactive Prototype:** `gui_planner/prototypes/index.html#watch`

---

## 1. Theater-First Philosophy

The Watch screen drops the persistent navigation sidebar completely so horizontal space belongs 100% to the video frame and optional episode list. Background deepens to `bg.obsidian` (`#07080A`).

### Two Layout Modes
1. **Default Theater Layout (Video + Collapsible Episode Drawer):**
   - **Left/Center (`flex: 1`):** `16:9` Video Player Frame (`max-height: calc(100vh - 140px)`) + Below-Player **Episode & Source Bar**.
   - **Right Drawer (`340px` fixed, collapsible via `Episodes` button or `E` key):** Searchable episode list (`ZenkaiEpisodeCard` compact variant) with active `#E64840` left border on the playing episode and auto-scroll to current episode.
2. **Distraction-Free / Fullscreen Mode (`F` key or Fullscreen button):**
   - Fills `100vw × 100vh` in `#07080A`.
   - Top & bottom overlay HUD fades to `0%` opacity after `2.5s` of mouse inactivity (cursor also hides), revealing instantly on pointer movement or keypress.

---

## 2. Video Player Controls Architecture

### Top Overlay HUD (Inside Player Frame)
- **Left:** `<- Back to Details` pill + Series Title (`Kagero: Echoes of Rain`) + `EP 04 • Rain Over Shiodome`.
- **Right:** Source Status Pill (`AniBridge • HLS 1080p`) + `Episodes` drawer toggle + `Distraction-Free` icon button.

### Bottom Overlay HUD (Inside Player Frame)
- **Row 1 — Precision Scrubber:**
  - Full-width `4px` track (expands to `6px` on hover) with `#E64840` played fill, `#FFFFFF55` buffered range, and `12px` circular thumb on hover.
  - Hover preview tooltip showing target timestamp (`14:22`).
- **Row 2 — Transport & Playback Controls:**
  - **Left Cluster:** `Play / Pause (Space)`, `Prev Ep`, `Next Ep`, `-10s`, `+10s`, `Volume` mute + expandable horizontal slider, `14:22 / 23:40` tabular timestamp.
  - **Right Cluster (Provider-Adaptive):**
    - `Subtitles (CC)` popover (`English (ASS)`, `Japanese`, `Off` — disabled/hidden cleanly when provider supplies no separate subtitle tracks).
    - `Source / Quality` popover (lists available AniBridge streaming sources & resolutions, e.g., `Server A • 1080p`, `Server B • 720p`, `Audio: Sub / Dub`).
    - `Playback Speed` popover (`0.5x`, `1.0x`, `1.25x`, `1.5x`, `2.0x`).
    - `PiP / Theatre / Fullscreen`.

### Provider-Capability Adaptation Rule
> Per requirements, Zenkai does **not** assume every AniBridge provider supports identical features:
> - **Subtitles:** Only rendered when the stream response includes subtitle tracks; if hardcoded/burned-in, badge reads `Hardsub` (non-clickable) instead of showing broken language toggles.
> - **Skip Intro / Outro:** Marked as `[Proposed Feature]` — only shown when AniSkip/intro timestamp data is available from backend, never mocked as always-on.

---

## 3. Below-Player Utility Strip (Visible in Non-Fullscreen Mode)

- **Left:** Episode Title (`Episode 04 — Rain Over Shiodome`), Episode Release/Duration meta, and quick `Mark Watched` / `AniList Synced (4/24)` indicator.
- **Right:** `<- Previous Episode` | `Next Episode ->` buttons + quick `Switch Source` pill.

---

## 4. Error & Unavailable States

- **Unavailable Streaming Source:** Video canvas displays centered obsidian frame with muted `AlertTriangle` icon, `"Stream source unavailable for Episode 04"`, `"The selected AniBridge provider did not return a playable stream."`, and two immediate actions: `Switch Source` (opens source list) and `Retry`.

---

## 5. Asset References

- `assets/images/still_ep_kagero_04.png`, `still_ep_kagero_05.png`, `still_ep_orbital_09.png`
