# Zenkai Design System — Spacing, Layout Grid & Radii

**Version:** 1.0  
**Base Spatial Unit:** `4px` (`4dp` in Flutter)

---

## 1. Spacing Scale

| Token | Value | Primary Usage |
| :--- | :--- | :--- |
| `space.2` | `2px` | Micro badge icon gap, inline hairline spacing |
| `space.4` | `4px` | Tight label-to-meta spacing, chip gap inner |
| `space.8` | `8px` | Element gap inside compact controls, poster-to-title gap |
| `space.12` | `12px` | Horizontal card strip gap (mobile), form control spacing |
| `space.16` | `16px` | Standard card padding, mobile page horizontal margin, grid gap |
| `space.20` | `20px` | Desktop card grid gap, dialog inner padding |
| `space.24` | `24px` | Section header to content gap, desktop panel padding |
| `space.32` | `32px` | Desktop page horizontal margin, vertical section rhythm |
| `space.40` | `40px` | Major vertical section separation on Desktop |
| `space.48` | `48px` | Details page content blocks separation |

---

## 2. Border Radius Scale (Restrained Geometry)

Zenkai avoids bubbly, overly rounded cards (`24px+` on cards looks generic). Geometry is crisp and architectural:

| Token | Value | Usage |
| :--- | :--- | :--- |
| `radius.xs` | `4px` | Micro tags (`1080p`, `SUB`), progress bars, checkboxes |
| `radius.sm` | `6px` | Filter chips, compact buttons, search suggestions, nav items |
| `radius.md` | `8px` | Poster cards, landscape episode thumbnails, standard buttons, inputs |
| `radius.lg` | `12px` | Hero banner container, dialogs, settings card groups, video player frame |
| `radius.xl` | `16px` | Mobile modal bottom sheets (top corners only) |
| `radius.full` | `9999px` | Circular avatars, floating play button, status dots, player scrub thumb |

---

## 3. Responsive Breakpoints & Window Sizing (Flutter)

| Breakpoint Class | Width Range | Platform Target | Navigation Shell | Content Grid Columns |
| :--- | :--- | :--- | :--- | :--- |
| **Compact** | `< 600dp` | Android Portrait | Bottom Navigation Bar (`64dp` + safe area) | 2-col or 3-col poster grid (`12dp` gap) |
| **Medium** | `600dp – 1023dp` | Android Landscape / Foldable / Narrow Window | Collapsible Rail (`72dp`) | 4-col poster grid (`16dp` gap) |
| **Expanded** | `1024dp – 1439dp` | Windows Default (`1280×800` min recommended `1024×680`) | Collapsible/Compact Sidebar (`72dp` collapsed / `220dp` expanded) | 5-col poster grid (`20dp` gap) |
| **Wide** | `>= 1440dp` | Windows Widescreen (`1440×900`–`2560×1440`) | Persistent Sidebar (`224dp`) | 6-col poster grid (`20dp` gap), max content width `1600dp` centered |

### Windows Desktop Shell Dimensions
- **Minimum Window Size:** `960 × 640 dp`
- **Recommended Default Window Size:** `1360 × 840 dp`
- **Custom Title Bar Height:** `38px` (seamlessly integrated with canvas `#0B0C0F`, housing subtle Zenkai mark on left and native Min/Max/Close caption controls on right)
- **Persistent Sidebar Width:**
  - **Expanded (default >= 1120px):** `220px` (compact, uncluttered, 5 primary items + subtle AniList user pill at bottom)
  - **Collapsed (`< 1120px` or user-toggled):** `72px` icon rail with tooltips

### Android Mobile Shell Dimensions
- **Reference Viewport:** `412 × 915 dp` (Pixel / standard modern Android)
- **Top App Bar:** `56dp` compact header (Zenkai mark + Screen title + Search/Quick Action icon)
- **Bottom Navigation Bar:** `64dp` height + `MediaQuery.padding.bottom` gesture inset (4 top-level tabs: Home, Discover, My Anime, Settings; Continue Watching accessible directly on Home and via dedicated sheet/screen)
- **Minimum Touch Target:** `48 × 48 dp` for all interactive controls

---

## 4. Z-Index / Layering Hierarchy

1. **Layer 0 (`0`):** Root Canvas (`#0B0C0F`)
2. **Layer 1 (`10`):** Scrollable Content, Cards, Hero Banners
3. **Layer 2 (`20`):** Persistent Navigation Rail / Bottom Bar & Sticky Search/Filter Header
4. **Layer 3 (`30`):** Popover Menus, Source Selectors, Hover Tooltips
5. **Layer 4 (`40`):** Modal Dialogs, Bottom Sheets, Fullscreen Watch Overlay
6. **Layer 5 (`50`):** Non-blocking Toast Notifications (bottom-right on Desktop, above bottom nav on Mobile)
