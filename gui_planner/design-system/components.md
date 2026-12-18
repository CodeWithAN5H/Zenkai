# Zenkai Design System — Reusable Component Library

**Version:** 1.0  
**Scope:** Every reusable UI primitive shared across Windows Desktop and Android Mobile, with exact dimensions, tokens, interactive states, and Flutter widget mapping.

---

## 1. Navigation Items (`ZenkaiNavItem`)

### Desktop Sidebar Item
- **Expanded Container:** Height `42px`, Horizontal padding `12px`, Border radius `6px` (`radius.sm`), Full rail width minus `24px` outer padding (`196px`).
- **Collapsed Rail Item:** `48 × 44px` centered icon button with tooltip (`200ms` delay).
- **Icon:** `20 × 20px`, `1.75px` stroke weight (`Iconsax` / `Lucide` style).
- **Gap:** `12px` between icon and label (`type.bodyStrong`, `14px` Medium).
- **States:**
  - *Default:* Transparent fill, `text.secondary` (`#9CA3B4`).
  - *Hover:* `surface.hoverOverlay` (`rgba(255,255,255,0.06)`), `text.primary` (`#F4F5F7`).
  - *Active (`aria-current="page"`):* `accent.subtle` (`rgba(230,72,64,0.14)`) fill, `3px × 18px` left pill indicator in `accent.primary` (`#E64840`), `text.primary` (`#F4F5F7`) text & `#E64840` icon.
  - *Focus-Visible:* `2px` `border.focusRing` outline with `2px` offset.

### Mobile Bottom Navigation Bar (`ZenkaiBottomBar`)
- **Height:** `64px` + system bottom gesture inset.
- **Background:** `surface.sidebar` (`#0F1116`) with `1px` top hairline `border.subtle`.
- **Destinations (4 max for one-handed comfort):** Home, Discover, My Anime, Settings.
- **Active Treatment:** `56 × 28px` subtle pill behind icon (`accent.subtle`) + `#E64840` icon + `#F4F5F7` `11px` SemiBold label (never color-alone; pill shape + bold weight differentiate active tab).

---

## 2. Buttons (`ZenkaiButton`)

| Variant | Fill | Text / Icon | Border | Height (Desktop / Mobile) | Radius |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Primary Light (Hero CTA)** | `#F4F5F7` | `#0B0C0F` | None | `40px` / `44px` | `8px` |
| **Primary Accent (Play / Confirm)** | `#E64840` | `#FFFFFF` | None | `40px` / `44px` | `8px` |
| **Secondary** | `#1B1F28` | `#F4F5F7` | `1px solid border.default` | `40px` / `44px` | `8px` |
| **Ghost / Subtle** | Transparent | `#9CA3B4` | None | `36px` / `40px` | `6px` |
| **Destructive** | `rgba(229,83,83,0.14)` | `#FF736B` | `1px solid rgba(229,83,83,0.35)` | `40px` / `44px` | `8px` |
| **Icon Button** | `rgba(27,31,40,0.75)` | `#F4F5F7` | `1px solid border.subtle` | `36px` / `44px` | `8px` |

- **Interactive States:** Hover lightens surface by `+6%` white overlay; Pressed scales `0.98` over `80ms`; Disabled sets `opacity: 0.40` and `pointer-events: none`.

---

## 3. Anime Poster Card (`ZenkaiPosterCard`)

Used in Trending, Popular, Seasonal, Recommended, Discover Grid, and My Anime Grid.

- **Aspect Ratio:** `2:3` poster artwork (`width: 176px` desktop carousel / fluid grid `minmax(160px, 1fr)`; `136px` mobile horizontal strip / 2–3 col grid).
- **Radius:** `8px` (`radius.md`) on poster image container.
- **Metadata Slot (Below Poster, 8px gap):**
  - Title (`type.cardTitle`, max 2 lines, `#F4F5F7`).
  - Meta row (`type.meta`, `#9CA3B4`): e.g. `TV • 2026 • 24 eps` + subtle score `★ 8.9`.
- **Optional Overlays (Max 2 corners, never cluttered):**
  - *Top-left:* Status or New Episode chip (`EP 08` or `AIRING` in dark frosted `#0B0C0FCC` with `1px border.subtle`).
  - *Bottom-edge (if on user list):* `3px` progress bar (`#E64840` fill over `rgba(255,255,255,0.18)` track).
- **Hover State (Desktop):** Poster image smoothly scales `1.03` (`220ms cubic-bezier(0.2, 0.8, 0.2, 1)`), subtle `border.strong` frame appears, and a clean bottom-right `36px` Quick-Play circular button fades in (`opacity 0 -> 1`).
- **Missing Artwork Fallback:** Atmospheric dark obsidian placeholder (`#14171E`) with centered subtle Zenkai aperture watermark (`opacity: 0.16`) and centered anime initials/title — never a broken image icon.

---

## 4. Anime Landscape Card (`ZenkaiLandscapeCard`)

Used in **Continue Watching**, **Recently Updated**, and **Episode Previews**.

- **Aspect Ratio:** `16:9` widescreen thumbnail (`width: 300px` desktop / `260px` mobile carousel).
- **Radius:** `8px` (`radius.md`).
- **Progress Indicator:** `3px` height track pinned flush inside bottom edge of thumbnail (`#E64840` watched fraction + remaining subtle track).
- **Time-Left Pill:** Bottom-right inside thumbnail (`9m left` in `type.mono`, `#0B0C0FD9` pill).
- **Play Affordance:** Centered `44px` circular play badge on hover (desktop) or subtle bottom-left play icon (mobile).
- **Below Thumbnail (8px gap):**
  - Series title (`type.cardTitle`, 1 line ellipsis).
  - Episode line (`EP 04 • Rain Over Shiodome`, `type.meta`, `#9CA3B4`, 1 line).

---

## 5. Featured Anime Hero Banner (`ZenkaiHeroBanner`)

Used on Home screen.

- **Desktop Height:** `440px` (max `52vh`, never full-screen takeover so Continue Watching peeks cleanly below).
- **Mobile Height:** `360px` (compact cinematic card/banner with `12px` radius or full-bleed top fade).
- **Scrims:** Dual linear gradient (`90deg` left-to-right `rgba(11,12,15,0.94)` -> `0.45` -> `0.10`, plus `0deg` bottom-to-top `rgba(11,12,15,1)` at `0%` -> transparent at `55%`) guaranteeing `>= 7:1` text contrast over any bright anime artwork.
- **Content Stack (Left-aligned, max width `540px`):**
  1. Eyebrow (`FEATURED • SEASONAL` + format/rating pill).
  2. Hero Title (`type.hero`).
  3. Metadata Strip (`2026 • 24 Episodes • Action, Sci-Fi • ★ 8.9`).
  4. Concise Synopsis (`maxLines: 3` desktop / `2` mobile).
  5. Action Row: Primary Light CTA (`Watch Ep 01` or `Resume Ep 05`) + Secondary Icon/Text CTA (`Details` / `+ My List`).
- **Carousel Controls:** Subtle slide indicator bars (`20px × 3px` active `#E64840` vs `10px × 3px` inactive `rgba(255,255,255,0.28)`) + hover Previous/Next circular icon buttons on Desktop.

---

## 6. Episode Card (`ZenkaiEpisodeCard`)

Used on Anime Details and Watch Screen Episode Drawer.

- **Desktop Row Variant:** `16:9` thumbnail (`160 × 90px`, `6px` radius) on left + `EP 04` mono eyebrow + Episode Title (`14.5px` SemiBold) + `24m` duration + 2-line synopsis + watched checkmark or progress bar.
- **Watch Sidebar Compact Variant:** `112 × 63px` thumbnail + EP number + title + active `#E64840` left border & `Playing` indicator.
- **Unavailable Episode Info State:** When AniBridge/metadata lacks episode titles or thumbnails, renders clean numbered tile (`Episode 04`, `No synopsis available`) without collapsing layout alignment.

---

## 7. Progress Indicator (`ZenkaiProgressBar`)

- **Linear Track:** `3px` (card) / `4px` (detail) / `4px -> 6px` on hover (video scrubber).
- **Colors:** Track `rgba(255,255,255,0.16)`, Buffered `rgba(255,255,255,0.34)`, Fill `#E64840`.
- **AniList Episode Progress Pill (My Anime):** `-  4 / 12  +` stepper with `32 × 32px` (desktop) / `40 × 40px` (mobile) increment/decrement touch targets and tabular numerals.

---

## 8. Search Field, Filter Chips & Category Selector

- **Search Field (`ZenkaiSearchField`):** Height `42px` (desktop) / `46px` (mobile), `surface.elevated` (`#1B1F28`), `1px solid border.default`, `8px` radius, leading search icon, `Ctrl+K` keyboard shortcut hint pill on Desktop, clear `×` button when populated. Focus transitions border to `border.strong` + subtle `accent.border`.
- **Filter Chips (`ZenkaiFilterChip`):** Height `32px` (desktop) / `36px` (mobile), horizontal padding `12px`, `6px` radius. Selected state uses `accent.subtle` fill + `1px solid accent.border` + `#F4F5F7` text + optional check/dot.
- **Category Selector (`ZenkaiSegmentedTabs`):** Used in My Anime (`Watching`, `Planning`, `Completed`, `Paused`, `Dropped`) and Settings. Clean horizontal tab strip with count badges (`Watching 6`) and a `2px` `#E64840` bottom indicator bar.

---

## 9. Dialogs, Bottom Sheets & Toasts

- **Dialogs (Desktop & Confirmation Modals):** `surface.modal` (`#212631`), `1px solid border.default`, `12px` radius, `max-width: 440px`, `24px` padding, `rgba(7,8,10,0.72)` backdrop scrim. Always uses native `<dialog>` semantics / Flutter `showDialog`.
- **Bottom Sheets (Android Mobile):** `surface.modal` (`#212631`), top-left/top-right `16px` radius, centered `36 × 4px` drag handle (`rgba(255,255,255,0.22)`), safe-area bottom padding. Used for Source Picker, Subtitle Picker, Filter Drawer, and List Status Editor.
- **Toast Notifications (`ZenkaiToast`):** `surface.modal` (`#212631`), `1px solid border.default`, `8px` radius, `4px` left semantic stripe (Success/Warning/Error/Info), concise single-line message + optional `Undo` / `Retry` ghost action. Auto-dismiss `4000ms` (paused on hover).

---

## 10. Loading Skeletons, Empty States & Error States

- **Loading Skeletons:** Base `#14171E`, subtle shimmer sweep `#1D212B` (`1600ms` ease-in-out, disabled when `prefers-reduced-motion` is active). Skeletons match exact card `2:3` / `16:9` aspect ratios so zero layout shift occurs on load.
- **Empty States:** Centered `max-width: 360px` stack: `48px` monochrome geometric icon inside `64px` `#14171E` container, `type.h3` title, `type.body` muted explanation, single clear CTA button (`Browse Discover` or `Connect AniList`).
- **Error States:** Same calm layout with `#E55353` subtle status badge, human-readable cause (e.g., *AniBridge source unreachable* or *No internet connection*), and `Retry` + `Switch Source` actions.
