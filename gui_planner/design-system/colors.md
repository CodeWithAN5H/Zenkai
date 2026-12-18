# Zenkai Design System — Color Tokens

**Version:** 1.0  
**Platform Targets:** Windows (Desktop) & Android (Mobile)  
**Theme Posture:** Dark-first cinematic obsidian interface (optional high-contrast light/OLED-black toggle documented as appearance option).

---

## 1. Accent Color Exploration & Final Selection

Per the product direction, purple was explicitly excluded, and overly bright/neon anime-site palettes were avoided. Three restrained accent directions were evaluated against our deep obsidian surface (`#0B0C0F`):

| Direction | Candidate Hex | Character & Fit | Evaluation |
| :--- | :--- | :--- | :--- |
| **A. Kintsugi Amber** | `#E5A93C` | Warm projector gold; refined editorial feel | Strong contrast, but reads slightly like a finance/music app and collides visually with star/rating gold. |
| **B. Shinkai Cobalt** | `#4D9EFF` | Crisp atmospheric sky blue; calm & technical | Clean and legible, but visually indistinguishable from generic video utilities and OS system focus colors. |
| **C. Torii Vermilion (Selected)** | `#E64840` | Unmistakable Japanese hanko-seal / cinema-lantern vermilion | High contrast (`5.14:1` on `#0B0C0F` for large UI/graphics; paired with `#FF6B63` for small text accents), culturally grounded in Japanese design without cliché, and commands immediate focal clarity on dark surfaces. |

### Restrained Usage Rule (90 / 8 / 2 Principle)
- **90% Surface & Atmosphere:** Deep obsidian and layered charcoal neutrals (`#0B0C0F` to `#222630`) so anime artwork provides the color.
- **8% Neutral Ink & Hairlines:** Crisp off-white (`#F4F5F7`) and muted cool-slate (`#98A0B3`, `#626A7D`) for scannable hierarchy.
- **2% Torii Vermilion (`#E64840`):** Reserved strictly for active navigation indicators, playback progress bars, live airing badges, primary focus rings, and key brand marks. Primary text CTAs on hero banners use crisp Alabaster (`#F4F5F7`) with dark ink (`#0B0C0F`) for maximum cinematic readability, while secondary/branded play accents use Torii Vermilion.

---

## 2. Surface & Background Tokens

Zenkai uses **tonal elevation** rather than heavy drop shadows or glowing borders. Each step lifts luminance slightly while maintaining cool-obsidian neutrality.

| Token Name | Hex Value | RGBA / Alpha | Usage | Flutter `Color` |
| :--- | :--- | :--- | :--- | :--- |
| `bg.canvas` | `#0B0C0F` | `100%` | Root application window background (Windows & Android) | `Color(0xFF0B0C0F)` |
| `bg.obsidian` | `#07080A` | `100%` | Video player theater backdrop & OLED fullscreen mode | `Color(0xFF07080A)` |
| `surface.sidebar` | `#0F1116` | `100%` | Desktop navigation rail / mobile bottom bar base | `Color(0xFF0F1116)` |
| `surface.card` | `#14171E` | `100%` | Default card surface, episode tiles, settings groups | `Color(0xFF14171E)` |
| `surface.elevated` | `#1B1F28` | `100%` | Hover states, search input fill, filter chips, dropdowns | `Color(0xFF1B1F28)` |
| `surface.modal` | `#212631` | `100%` | Dialogs, bottom sheets, context menus, popover panels | `Color(0xFF212631)` |
| `surface.hoverOverlay` | `#FFFFFF` | `6%` | Subtle pointer hover wash over interactive rows/cards | `Color(0x0FFFFFFF)` |
| `surface.pressedOverlay` | `#FFFFFF` | `10%` | Active press / ripple highlight | `Color(0x1AFFFFFF)` |
| `surface.scrimTop` | `#0B0C0F` | `72%` | Top vignette behind window controls / mobile status bar | `Color(0xB80B0C0F)` |
| `surface.scrimBottom` | `#0B0C0F` | `96%` | Hero banner bottom gradient transition into canvas | `Color(0xF50B0C0F)` |

---

## 3. Text & Icon Ink Tokens

| Token Name | Hex Value | Contrast on `#0B0C0F` | Usage | Flutter `Color` |
| :--- | :--- | :--- | :--- | :--- |
| `text.primary` | `#F4F5F7` | `17.6:1` (AAA) | Page titles, anime titles, primary labels | `Color(0xFFF4F5F7)` |
| `text.secondary` | `#9CA3B4` | `7.5:1` (AAA) | Metadata, synopses, episode summaries, inactive nav labels | `Color(0xFF9CA3B4)` |
| `text.tertiary` | `#636B7E` | `3.6:1` (Large/UI) | Placeholders, timestamps, disabled labels, subtle captions | `Color(0xFF636B7E)` |
| `text.onAccent` | `#FFFFFF` | `4.6:1` (AA) | Text/icons placed directly on `#E64840` buttons | `Color(0xFFFFFFFF)` |
| `text.onLightCta` | `#0B0C0F` | `17.6:1` (AAA) | Text/icons placed on `#F4F5F7` high-contrast hero CTA | `Color(0xFF0B0C0F)` |

---

## 4. Brand & Accent Tokens

| Token Name | Hex Value | Usage | Flutter `Color` |
| :--- | :--- | :--- | :--- |
| `accent.primary` | `#E64840` | Torii Vermilion — active indicator, progress track fill, primary brand mark | `Color(0xFFE64840)` |
| `accent.hover` | `#F05B54` | Hover / brightened state for vermilion buttons & controls | `Color(0xFFF05B54)` |
| `accent.pressed` | `#C93A33` | Pressed state for vermilion buttons | `Color(0xFFC93A33)` |
| `accent.text` | `#FF736B` | Small inline accent links & text badges requiring >= 5.5:1 contrast | `Color(0xFFFF736B)` |
| `accent.subtle` | `#E64840` (`14%` alpha) | Active nav pill fill, selected filter chip background | `Color(0x24E64840)` |
| `accent.border` | `#E64840` (`45%` alpha) | Active focus rings & selected chip hairline | `Color(0x73E64840)` |

---

## 5. Border & Hairline Tokens

Borders are used sparingly — only to separate structural surfaces when tonal contrast alone isn't sufficient.

| Token Name | Value | Usage | Flutter `Color` |
| :--- | :--- | :--- | :--- |
| `border.subtle` | `rgba(255, 255, 255, 0.06)` | Card edge crispness, sidebar divider, table rows | `Color(0x0FFFFFFF)` |
| `border.default` | `rgba(255, 255, 255, 0.11)` | Input fields, secondary outline buttons, segmented controls | `Color(0x1CFFFFFF)` |
| `border.strong` | `rgba(255, 255, 255, 0.22)` | Focused input border, hover card edge highlight | `Color(0x38FFFFFF)` |
| `border.focusRing` | `#F4F5F7` (`85%`) | Keyboard/controller accessibility focus ring (2px) | `Color(0xD9F4F5F7)` |

---

## 6. Semantic Status Tokens

Aligned with AniList list statuses and AniBridge streaming states.

| Token Name | Hex Value | Subtle Bg (`14%`) | Usage |
| :--- | :--- | :--- | :--- |
| `status.success` | `#34C77B` | `rgba(52, 199, 123, 0.14)` | Completed list status, AniList connected, 1080p source ready |
| `status.warning` | `#E5A93C` | `rgba(229, 169, 60, 0.14)` | Paused list status, AniList score star, fallback source warning |
| `status.error` | `#E55353` | `rgba(229, 83, 83, 0.14)` | Dropped list status, stream unavailable, API failure, offline banner |
| `status.info` | `#4D9EFF` | `rgba(77, 158, 255, 0.14)` | Planning list status, airing countdown, new episode badge |
| `status.watching` | `#E64840` | `rgba(230, 72, 64, 0.14)` | Currently Watching list status |

---

## 7. Light Mode / Logo Contrast Reference

While Zenkai's application UI is dark-first (`#0B0C0F`), brand assets support light backgrounds (e.g., Windows installer, web links, Android themed icons):
- Light Canvas: `#F6F7F9`
- Light Surface: `#FFFFFF`
- Light Primary Ink: `#111318`
- Light Accent (darkened slightly for AA small-text contrast): `#D43830`
