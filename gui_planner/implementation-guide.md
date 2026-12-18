# Zenkai — Flutter Implementation Guide

**Audience:** Flutter Coding Agent implementing the Zenkai Windows & Android client.  
**Backend Boundary:** Connects to **AniBridge** (streaming/sources/episodes) and **AniList GraphQL/OAuth** (metadata & user lists). **Do NOT modify AniBridge backend code.**

---

## 1. Recommended Flutter Architecture & Packages

| Concern | Recommended Package / Approach | Notes |
| :--- | :--- | :--- |
| **Routing** | `go_router` | ShellRoute for persistent Desktop Sidebar / Mobile Bottom Nav; full-screen non-shell routes for `/anime/:id` and `/watch/:id/:ep`. |
| **Video Playback** | `media_kit` + `media_kit_video` | Native hardware-accelerated playback on both Windows (`libmpv`) and Android (`libmpv` / ExoPlayer), supporting custom subtitle tracks & multi-source switching. |
| **Vector Assets** | `flutter_svg` | Render `assets/icons/*.svg` (`zenkai-mark-color.svg`, etc.) crisply at any DPI. |
| **Windows Titlebar** | `window_manager` + `bitsdojo_window` (or custom `DragToMoveArea`) | Integrated `38dp` dark titlebar matching `#0B0C0F` canvas with minimum window size `960 × 640`. |
| **Image Caching** | `cached_network_image` | Configure `memCacheWidth` / `memCacheHeight` matching poster (`2:3`) and landscape (`16:9`) card dimensions to prevent memory bloat. |
| **State Management** | `flutter_riverpod` (or existing project standard) | Isolate video scrubber position (`ValueNotifier<Duration>`) from screen-level providers so 60fps progress ticks don't rebuild episode lists. |

---

## 2. Theme & Design Tokens (`lib/theme/zenkai_theme.dart`)

Implement a custom `ThemeExtension<ZenkaiColors>` alongside `ThemeData.dark(useMaterial3: true)`:

```dart
class ZenkaiColors extends ThemeExtension<ZenkaiColors> {
  final Color bgCanvas;        // 0xFF0B0C0F
  final Color bgObsidian;      // 0xFF07080A
  final Color surfaceSidebar;  // 0xFF0F1116
  final Color surfaceCard;     // 0xFF14171E
  final Color surfaceElevated; // 0xFF1B1F28
  final Color surfaceModal;    // 0xFF212631
  final Color textPrimary;     // 0xFFF4F5F7
  final Color textSecondary;   // 0xFF9CA3B4
  final Color textTertiary;    // 0xFF636B7E
  final Color accentPrimary;   // 0xFFE64840
  final Color accentHover;     // 0xFFF05B54
  final Color accentText;      // 0xFFFF736B
  final Color borderSubtle;    // 0x0FFFFFFF
  final Color borderDefault;   // 0x1CFFFFFF
  final Color borderStrong;    // 0x38FFFFFF
  final Color statusSuccess;   // 0xFF34C77B
  final Color statusWarning;   // 0xFFE5A93C
  final Color statusError;     // 0xFFE55353
  final Color statusInfo;      // 0xFF4D9EFF
  // ... constructor, copyWith, lerp
}
```

- **Typography:** Set `fontFamily: 'Inter'` on `TextTheme`, override `displayLarge`, `headlineMedium`, `titleLarge` with `'PlusJakartaSans'`, and provide a helper `ZenkaiTextStyles.mono` (`'JetBrainsMono'`, `fontFeatures: [FontFeature.tabularFigures()]`).
- **OLED Theme Variant:** Swap `bgCanvas` -> `0xFF000000`, `surfaceSidebar` -> `0xFF050608`, `surfaceCard` -> `0xFF0D0F14`.

---

## 3. Responsive Adaptive Shell (`ZenkaiShell`)

Use `LayoutBuilder` on the root shell rather than `Platform.isAndroid` alone so narrow Windows resizing also behaves gracefully:

- **`width < 600` (Compact / Android Portrait):**
  - Top `56dp` AppBar + `64dp` Bottom `NavigationBar` (4 destinations: `Home`, `Discover`, `My Anime`, `Settings`).
  - Wrap `ScrollNotification` listener to slide bottom bar downward (`AnimatedSlide`) on scroll down and restore on scroll up.
- **`600 <= width < 1024` (Medium / Android Landscape / Narrow Windows):**
  - `72dp` `NavigationRail` on left + `4-column` poster grids (`16dp` gap).
- **`width >= 1024` (Expanded / Windows Desktop):**
  - Custom `38dp` desktop titlebar + persistent collapsible sidebar (`220dp` expanded when `width >= 1120`, `72dp` collapsed below or when user toggles).
  - 5 destinations: `Home`, `Discover`, `My Anime`, `Continue Watching`, `Settings` + bottom AniList Profile card.
  - Main content capped at `maxWidth: 1520` centered with `32dp` horizontal padding.
- **Full-Chrome-Hidden Routes:** `/watch/:id/:ep` hides sidebar/bottom-nav on both platforms; `/anime/:id` hides the mobile top/bottom bars to maximize banner immersion.

---

## 4. Reusable Widget Mapping

| Design Component (`components.md`) | Flutter Widget Name | Key Implementation Notes |
| :--- | :--- | :--- |
| `ZenkaiPosterCard` | `ZenkaiPosterCard` | `AspectRatio(aspectRatio: 2 / 3)`. Wrap image in `MouseRegion` (Windows) + `AnimatedScale(1.03)` (`200ms`) + `InkWell` (`borderRadius: 8`). Use `errorBuilder` -> `ZenkaiMissingArtwork`. |
| `ZenkaiLandscapeCard` | `ZenkaiLandscapeCard` | `AspectRatio(aspectRatio: 16 / 9)` with `Stack` containing image, bottom `3dp` `LinearProgressIndicator`, bottom-right `timeLeft` pill, and hover Play circle. |
| `ZenkaiHeroBanner` | `ZenkaiHeroBanner` | `PageView.builder` (`440dp` desktop / `330dp` mobile) with two stacked `DecoratedBox` gradient scrims (`90°` + `0°`) and slide bars. |
| `ZenkaiEpisodeCard` | `ZenkaiEpisodeCard` | Adapts between full row (`156×88dp` thumb on Details) and compact drawer row (`98×55dp` thumb on Watch). |
| `ZenkaiProgressStepper` | `ZenkaiProgressStepper` | `-  4 / 24  +` row with `40×40dp` hitboxes and `tabularFigures()`. |
| `ZenkaiStatePanel` | `ZenkaiStatePanel` | Parameterized Empty / Error / Offline / No-AniList widget with `icon`, `title`, `description`, `primaryAction`, `secondaryAction`. |
| `ZenkaiToast` | `ZenkaiToast` | Custom `OverlayEntry` (Desktop bottom-right `24dp`; Mobile centered `76dp` above bottom nav) supporting `Undo` callback. |

---

## 5. Motion Implementation Rules (See `design-system/motion.md`)

1. **Respect Accessibility:** Read `final reduceMotion = MediaQuery.disableAnimationsOf(context) || userPrefReducedMotion;`. Pass `Duration.zero` (or `100ms` fade) when true.
2. **Page Transitions:** Use `CustomTransitionPage` in `go_router`:
   - Tab routes: `180ms` `FadeTransition` + `6dp` vertical `SlideTransition` (`Curves.easeOutCubic`).
   - Details route: `240ms` `FadeTransition` + `0.985 -> 1.0` `ScaleTransition` on Desktop; native `CupertinoPage` / `24dp` horizontal slide on Android.
   - Watch route: `240ms` `FadeTransition` into `#07080A` obsidian backdrop.
3. **Avoid Jank:** Wrap video player surface and horizontal `ListView` shelves in `RepaintBoundary`. Keep skeleton shimmer behind a single shared `AnimationController` instead of one controller per card.

---

## 6. Backend Capabilities vs Proposed Features

To prevent inventing unverified API contracts:

- **Confirmed / Standard Integrations:**
  - **AniList:** Discovery feeds (Trending, Popular, Seasonal), Search + Genre/Year/Format/Status filters, Anime details & relations, OAuth user authentication, My Anime lists (`Watching`, `Planning`, `Completed`, `Paused`, `Dropped`), episode progress increments.
  - **AniBridge:** Episode list retrieval, available streaming source/server list, video stream URLs, available audio/subtitle tracks when provided by the source.
- **Explicitly Marked as `[Proposed Features]` (Verify/Implement in Backend Before Enabling):**
  1. **Skip Intro / Outro Timestamps:** Requires AniSkip or intro-timestamp endpoint support in AniBridge (settings toggle rendered disabled with `PROPOSED FEATURE` tag).
  2. **Cross-Device Continue Watching Cloud Sync:** Local persistence (`Hive` / `SharedPreferences` / `SQLite`) handles per-device resume timestamps; syncing exact seconds across Windows & Android requires a shared sync endpoint or AniList custom notes.
  3. **Light Mode Surface Theme:** Dark obsidian & OLED black are production-ready; full Light UI theme is optional/proposed for future release.

---

## 7. Pre-Release Verification Checklist for Coding Agent

- [ ] Both Windows (`>= 960×640`) and Android (`>= 360dp` portrait & landscape) build without overflow errors.
- [ ] All 9 design states (Loading, Empty, API Error, Missing Artwork, No Results, Offline, Unavailable Source, Disconnected AniList, Unavailable Episode Info) are wired to real error/empty states.
- [ ] Keyboard shortcuts work on Windows (`Ctrl+K` Search, `Space` Play/Pause, `F` Fullscreen, `Left/Right` Seek, `Esc` Exit dialog/fullscreen).
- [ ] Touch targets on Android are `>= 48 × 48 dp` on primary controls and `>= 40 × 40 dp` on inline steppers.
- [ ] App icons & Android adaptive icons (`branding/icon/exports/` and `branding/icon/android/`) are wired into `windows/runner/resources/app_icon.ico` and `android/app/src/main/res/mipmap-*`.
