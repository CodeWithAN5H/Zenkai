# Zenkai Brand Guidelines

**Brand Name:** ZENKAI (全開)  
**Tagline:** *Anime, without the clutter.*  
**Concept:** Derived from the Japanese term *Zenkai* (全開 — "full opening" / "unobstructed aperture"), anchored by a bold geometric **"Z"** monogram that immediately identifies **Zenkai** across Windows titlebars, Android adaptive launchers, and splash screens.

---

## 1. Logo Mark Architecture — The "Blade-Z" Monogram

Rather than using anime characters or mascots, Zenkai's mark is a crisp, unmistakable **Z** letterform constructed on a `64 × 64` mathematical grid:

1. **Top & Bottom Horizontal Bars:** Precision-chamfered `10px` strokes in **Crisp Alabaster (`#F4F5F7`)** (or Deep Obsidian `#111318` on light backgrounds), each cut at a clean 45° angle parallel to the center diagonal.
2. **Kinetic Diagonal Spine:** A bold `12.7px` diagonal blade in **Torii Vermilion (`#E64840`)** spanning from top-right `(54, 10)` to bottom-left `(10, 54)` with a `2.5px` optical aperture gap separating it from the horizontal bars.
3. **Optical Legibility:** Because the silhouette has no outer box strokes competing with the letterform, it reads unmistakably as **"Z"** down to `16 × 16 px` in a Windows taskbar/titlebar and scales cleanly to `1024 × 1024 px` for store listings.

---

## 2. Asset Inventory

All brand assets live in `gui_planner/branding/` and `gui_planner/assets/icons/`:

### Logo Lockups (`gui_planner/branding/logo/`)
- `zenkai-logo-horizontal-dark.svg` & `.png` — Primary horizontal lockup (Z-Mark + `ZENKAI` wordmark) for dark backgrounds.
- `zenkai-logo-horizontal-light.svg` & `.png` — Horizontal lockup for light surfaces/documentation.
- `zenkai-logo-stacked-dark.svg` & `.png` — Vertical lockup for splash screens, About Zenkai, and AniList login card.
- `zenkai-logo-mono-light.svg` & `zenkai-logo-mono-dark.svg` (& `.png`) — Single-color lockups.

### Standalone Icons (`gui_planner/branding/icon/`)
- `zenkai-mark-color.svg` — Standalone Z symbol on transparent background.
- `zenkai-app-icon-dark.svg` — Complete dark obsidian squircle app icon (`#0B0C0F` base + `#171A22` subtle bevel + color Z mark).
- `zenkai-app-icon-light.svg` — Light surface squircle icon.
- `zenkai-mark-mono-light.svg` & `zenkai-mark-mono-dark.svg` — Monochrome Z symbols.
- **Android Adaptive Icon Layers (`branding/icon/android/`):**
  - `ic_launcher_background.svg` (`#0B0C0F` subtle radial obsidian)
  - `ic_launcher_foreground.svg` (`108dp` safe-zone centered Z mark)
  - `ic_launcher_monochrome.svg` (Android 13+ Material You themed icon layer)
- **PNG Exports (`branding/icon/exports/`):**
  - Windows & Desktop sizes: `16.png`, `24.png`, `32.png`, `48.png`, `64.png`, `128.png`, `256.png`, `512.png`, `1024.png`
  - Android mipmap densities (`android/mipmap-mdpi-48.png`, `hdpi-72.png`, `xhdpi-96.png`, `xxhdpi-144.png`, `xxxhdpi-192.png`, `playstore-512.png`).

---

## 3. Clear Space & Misuse Rules

- **Minimum Clear Space:** Maintain `0.25 × Mark Height` clear space around the standalone Z mark on all sides.
- **Minimum Sizes:**
  - Standalone mark: `16 × 16 px` minimum (Windows titlebar).
  - Horizontal lockup: `96 px` width minimum.
- **Do Not:**
  - Add neon outer glows, drop shadows, or rainbow gradients to the mark.
  - Skew, rotate, or recolor the Vermilion diagonal spine to purple or cyan.
  - Place the dark-text wordmark over busy anime posters without a dark scrim (`rgba(11,12,15,0.85)`).
