# Zenkai Design System — Motion, Transitions & Dynamic UI

**Version:** 1.0  
**Frame Budget:** `16.6ms` (60 FPS baseline) / `8.3ms` (120 Hz ProMotion/Adaptive Android & Windows)  
**Motion Philosophy:** Purposeful, tactile, zero-noise motion. Every transition clarifies spatial hierarchy, confirms user input, or keeps playback seamless—never decorative or continuous.

---

## 1. Motion Curves & Duration Tokens

| Token | Web CSS Cubic-Bezier | Flutter `Curve` | Duration | Intent |
| :--- | :--- | :--- | :--- | :--- |
| `motion.instant` | `cubic-bezier(0.2, 0, 0, 1)` | `Curves.easeOut` | `90ms` | Press scale feedback, hover tint, chip border shift |
| `motion.fast` | `cubic-bezier(0.2, 0.8, 0.2, 1)` | `Curves.easeOutCubic` | `160ms` | Nav active pill, tooltip/popover reveal, progress bar fill |
| `motion.standard` | `cubic-bezier(0.22, 1, 0.36, 1)` | `Curves.easeOutQuart` | `220ms` | Page fade+slide, card hover zoom, drawer slide, toast entry |
| `motion.modal` | `cubic-bezier(0.16, 1, 0.3, 1)` | `Curves.easeOutExpo` | `260ms` | Dialog scale+fade, mobile bottom sheet slide-up |
| `motion.theater` | `cubic-bezier(0.4, 0, 0.2, 1)` | `Curves.easeInOut` | `240ms` | Watch HUD fade, fullscreen transition, episode crossfade |

### Reduced Motion Contract (`prefers-reduced-motion` / Android & Windows Accessibility)
- In Flutter, check `MediaQuery.disableAnimationsOf(context)` **plus** Zenkai's in-app `Settings -> Appearance -> Reduced Motion` toggle.
- When enabled:
  - Replace slide/scale transforms with instant cuts or `100ms` opacity crossfades.
  - Disable loading skeleton shimmer sweeps (render static `#171B24` surface).
  - Disable poster `1.03×` hover zoom (keep `border.strong` highlight for clear focus/hover affordance).

---

## 2. Performance Engineering Rules (Flutter)

1. **Animate Composited Properties Only:** Stick to `Opacity`, `Transform` (`scale`, `translate`), `ClipRect`, and `AnimatedContainer` size/color changes. Never animate layout-rebuilding properties inside large `ListView` / `GridView` scrollables.
2. **Avoid Expensive Continuous Blurs:** Never animate `BackdropFilter` sigma values or stack multiple live blurs over video playback or long scrolling lists. Use static tonal scrims (`#0B0C0F` alphas) on hero banners and cards.
3. **Isolate Repaints:** Wrap video surfaces, animated skeleton grids, and scrolling shelves in `RepaintBoundary` so progress-bar ticks or HUD fades do not repaint underlying artwork.
4. **Prevent Unnecessary Rebuilds:** Keep player scrubber position updates scoped to a dedicated `ValueListenableBuilder<Duration>` instead of rebuilding the entire Watch screen `build()` tree 60 times a second.
5. **Image Pre-caching:** Pre-cache next hero slide and visible episode thumbnails with `precacheImage()` so transitions never flash blank frames.

---

## 3. Complete Animation Design Handoff Specification

### A. Page Transitions

| Interaction | Trigger | Starting State | Ending State | Duration | Easing / Curve | Desktop vs Mobile Behaviour |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Top-Level Tab Switch** (Home ↔ Discover ↔ My Anime ↔ Continue Watching ↔ Settings) | Click sidebar item (Desktop) or tap bottom bar tab (Mobile) | Outgoing view at `opacity: 1`; incoming view at `opacity: 0, translateY(6dp)` | Outgoing view unmounted/preserved in `IndexedStack`; incoming at `opacity: 1, translateY(0)` | `180ms` | `Curves.easeOutCubic` (`motion.fast`) | **Desktop:** Subtle vertical settle (`6dp`) inside main content pane while sidebar stays rock-solid. **Mobile:** Pure `150ms` crossfade (`FadeThrough`) so bottom-nav switches feel instant. |
| **Open Anime Details** | Click/tap any Anime Poster or Landscape card | List/Home view; incoming Details at `opacity: 0, scale: 0.985` (Desktop) or `translateX(24dp)` (Mobile) | Details banner & poster settled at `opacity: 1, scale: 1, translateX(0)` | `240ms` | `Curves.easeOutQuart` (`motion.standard`) | **Desktop:** Clean fade + subtle `0.985 -> 1.0` zoom. **Mobile:** Native Cupertino/Material right-to-left push (`24dp` slide + fade) supporting predictive back swipe. |
| **Browse -> Watch Transition** | Click `Resume Ep XX`, `Watch`, or Episode row | Details/Home visible with persistent nav | Nav bar/rail exits (`opacity 0`), canvas deepens `#0B0C0F -> #07080A`, player frame fades in `0 -> 1` | `240ms` | `Curves.easeInOut` (`motion.theater`) | **Desktop:** Sidebar hides smoothly, window shifts into theater obsidian. **Mobile:** Bottom bar hides, portrait player docks cleanly at top `16:9` slot. |

### B. Dynamic Components

| Interaction | Trigger | Starting State | Ending State | Duration | Easing / Curve | Desktop vs Mobile Behaviour |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Navigation Active Pill** | Active route changes | Pill indicator at previous nav item (`y1` or `x1`) | Pill smoothly slides/morphs to new nav item (`y2` or `x2`) with `#E64840` bar | `180ms` | `Curves.easeOutCubic` | **Desktop:** Vertical `3×18dp` left accent bar slides or crossfades between sidebar items. **Mobile:** `56×28dp` subtle vermilion pill expands horizontally inside newly active icon. |
| **Sidebar Rail Collapse** | Click Collapse toggle (`<`) or window width crosses `1120dp` | `220dp` width, labels `opacity: 1` | `72dp` width, labels fade out first (`90ms`), icons center smoothly | `180ms` | `Curves.easeOutCubic` | **Desktop only.** Mobile switches between Portrait Bottom Bar and Landscape Rail (`72dp`) on rotation. |
| **Anime Poster Card Hover & Press** | Pointer enter / press down | Poster `scale: 1.0`, border `border.subtle`, play FAB `opacity: 0, translateY(4dp)` | Hover: image `scale: 1.03`, border `border.strong`, FAB `opacity: 1, translateY(0)`. Press: card `scale: 0.98` | `200ms` hover / `80ms` press | `Curves.easeOutCubic` | **Desktop:** Full hover zoom + Play FAB fade-in. **Mobile:** No hover state; tap triggers `90ms` `0.98` scale press + subtle `#FFFFFF14` ink ripple. |
| **Expandable Synopsis / Metadata Accordion** | Click `Read more` or Mobile `Details` accordion | Clamped height (`3–4` lines) / `0dp` collapsed | Intrinsic full height with smooth fade-in of newly revealed lines | `200ms` | `Curves.easeOutQuart` | Identical `AnimatedSize` + `AnimatedOpacity` pattern on both platforms (`clipBehavior: Clip.hardEdge`). |
| **Loading Skeleton -> Content** | API response completes | Shimmering `#14171E -> #1D222D` skeleton grid (`1600ms` cycle) | Populated cards fade in (`opacity 0 -> 1`) replacing skeletons cleanly | `180ms` | `Curves.easeOut` | Identical `AnimatedSwitcher` on Desktop & Mobile; zero layout jump because skeletons match `2:3` / `16:9` aspect ratios. |
| **Progress Bar & `+1` Stepper Update** | Click `+1` on My Anime or mark episode watched | Progress fill at `prevPct%`, counter `4 / 24` | Progress fill slides smoothly to `nextPct%`, counter ticks via vertical `AnimatedSwitcher` | `220ms` | `Curves.easeOutQuart` | Optimistic UI update immediately on click/tap on both platforms, paired with Toast confirmation (`Undo`). |
| **Search & Filter Chip Updates** | Type query or toggle genre chip in Discover | Chip unselected (`#1B1F28`), previous results grid | Chip border/fill transitions to `accent.subtle`, grid items filter smoothly (`AnimatedSwitcher` / `SliverAnimatedGrid`) | `160ms` | `Curves.easeOutCubic` | **Desktop:** Instant inline grid re-layout. **Mobile:** Chips auto-scroll horizontally to keep active chip visible; bottom-sheet apply crossfades grid. |

### C. Video Player Motion

| Interaction | Trigger | Starting State | Ending State | Duration | Easing / Curve | Desktop vs Mobile Behaviour |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Player HUD Auto-Hide / Reveal** | Mouse move / tap on player / `2.5s` idle | Top & bottom HUD at `opacity: 1, translateY(0)` | HUD fades to `opacity: 0` (top shifts `-6dp`, bottom shifts `+6dp`); cursor hides in fullscreen | `220ms` | `Curves.easeInOut` | **Desktop:** Reveals on mouse move or keypress, hides after `2.5s` idle when playing. **Mobile:** Single tap toggles HUD immediately; double-tap left/right shows `350ms` `-10s`/`+10s` ripple arc. |
| **Episode Switching** | Click Next/Prev Episode or item in Episode Drawer | Outgoing episode frame + active drawer highlight | Brief `#07080A` `160ms` crossfade to buffering/new episode frame; drawer highlight slides to new episode | `180ms` | `Curves.easeInOut` | **Desktop:** Right episode drawer auto-scrolls new playing row into view. **Mobile:** Up-Next list updates active badge; landscape drawer slides over right edge (`240ms`). |
| **Source / Subtitle Menu Popover** | Click `CC` / `Server A` / `Speed` button | Closed | Anchored above control bar at `opacity: 1, scale: 1, translateY(0)` (from `scale: 0.96, translateY(6dp)`) | `160ms` | `Curves.easeOutCubic` | **Desktop:** Compact anchored popover above bottom bar. **Mobile:** Slides up as `#212631` Bottom Sheet (`240ms`). |
| **Fullscreen / Theatre Mode** | Press `F` or tap Fullscreen / Theatre icon | Embedded `16:9` stage + episode drawer/list visible | Episode drawer collapses (`200ms`), video expands to fill `100%` viewport | `240ms` | `Curves.easeOutQuart` | **Desktop:** Expands window/stage smoothly. **Mobile:** Locks `DeviceOrientation.landscapeLeft/Right` and hides system bars (`immersiveSticky`). |

### D. Micro-Interactions, Dialogs, Bottom Sheets & Toasts

| Interaction | Trigger | Starting State | Ending State | Duration | Easing / Curve | Desktop vs Mobile Behaviour |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Button Press Feedback** | Pointer down / tap down | `scale: 1.0`, base fill | `scale: 0.98`, slight luminance shift (`+6%` hover / `+10%` press) | `80ms` down / `120ms` up | `Curves.easeOut` | Identical tactile compression across all primary/secondary buttons. |
| **AniList Status Change** | Select `Watching` / `Completed` / `Paused` | Previous status pill | Status pill swaps label + semantic dot color (`AnimatedSwitcher` `160ms`) + Toast triggers | `160ms` | `Curves.easeOutCubic` | **Desktop:** Anchored dropdown popover. **Mobile:** Modal bottom sheet with radio rows & progress stepper. |
| **Modal Dialog Entry / Exit** | Trigger destructive action (e.g. Disconnect AniList) | Backdrop `opacity: 0`, dialog `opacity: 0, scale: 0.95` | Backdrop `rgba(7,8,10,0.74)`, dialog `opacity: 1, scale: 1.0` | `220ms` in / `160ms` out | `Curves.easeOutExpo` | Centered modal on Desktop & Mobile confirmations. |
| **Mobile Bottom Sheet** | Tap Filters, Source, Subtitles, or Status on Android | Sheet offscreen `translateY(100%)`, scrim `opacity: 0` | Sheet at `translateY(0)`, scrim `opacity: 1`; supports velocity drag-to-dismiss | `260ms` in / `200ms` out | `Curves.easeOutExpo` | Android primary overlay pattern; Desktop uses anchored popovers instead. |
| **Toast Notification** | Progress update, Cache cleared, API error | `opacity: 0, translateY(14dp)` | `opacity: 1, translateY(0)` for `3.6s` (pauses on pointer hover), then fades out `160ms` | `200ms` in / `160ms` out | `Curves.easeOutQuart` | **Desktop:** Bottom-right (`24dp` margin). **Mobile:** Centered above Bottom Navigation Bar (`76dp` from bottom). |
