# Mobile (Android) — My Anime & Settings Specifications

**Target Viewport:** `412 × 915 dp`  
**Visual References:** `gui_planner/mobile/my-anime/my-anime-mobile.png`, `gui_planner/mobile/settings/settings-mobile.png`  
**Interactive Prototype:** `gui_planner/prototypes/mobile.html#my-anime` & `#settings`

---

## 1. My Anime (Android)

- **Header:** `My Anime` title + `Sync` icon button + `Search list` toggle.
- **Horizontal Scrollable Category Chips (`40dp` height):**
  - `Watching (6)`, `Planning (14)`, `Completed (42)`, `Paused (3)`, `Dropped (2)` — active chip uses `#E64840` underline + `#1B1F28` fill.
- **Mobile List Cards (Default for effortless one-handed tracking):**
  - Compact `96dp` height card (`#14171E`, `10dp` radius):
    - Left: `58 × 84dp` `2:3` poster.
    - Center: Series Title (max 2 lines), `4 / 24 eps` + `3dp` progress bar + `Airing` tag.
    - Right: `40 × 40dp` **`+1`** tactile increment button (`border.default`) + `...` status editor bottom sheet trigger.
- **Grid Toggle:** Users can switch to a `3-col` Poster Grid from the top-right view toggle.
- **Disconnected AniList State:** Centered card with `Connect AniList` primary button.

---

## 2. Settings (Android)

- Single scrollable column grouped by `#14171E` rounded cards (`12dp` radius, `16dp` side margin) with `1px` internal row dividers (`border.subtle`):
  1. **AniList Account Card (Top):** Avatar, `@Akira_K`, Sync Status, and `Manage / Disconnect` (or `Connect AniList`).
  2. **Appearance:** Theme Surface picker bottom sheet, Card Density, Reduced Motion switch.
  3. **Playback:** Default Quality (`Auto / 1080p / 720p`), Auto-Play Next switch, Hardware Decoding switch, Skip Intro `[Proposed Feature]` badge.
  4. **Subtitles:** Preferred Language, Font Size, Background Box.
  5. **Application:** AniBridge Endpoint URL, Default Tab, Clear Cache (`42.8 MB`).
  6. **About Zenkai:** Stacked Logo, Version, Credits, Licenses.
