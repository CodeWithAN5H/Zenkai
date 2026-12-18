# Mobile (Android) — Home & Continue Watching Specifications

**Target Viewport:** `412 × 915 dp` (Portrait-first; adapts cleanly down to `360dp`)  
**Visual Reference:** `gui_planner/mobile/home/home-mobile.png`  
**Interactive Prototype:** `gui_planner/prototypes/mobile.html#home`

---

## 1. Mobile Shell & One-Handed Ergonomics

- **Top App Bar (`56dp` + status bar safe area):** Left: `24dp` Zenkai Z-monogram + `ZENKAI` compact wordmark. Right: `48 × 48dp` Search icon button (opens Discover focused on search) + `32dp` AniList avatar chip (routes to Settings/Account).
- **Bottom Navigation Bar (`64dp` + gesture bar inset):**
  - 4 primary destinations comfortable for thumb reach: **Home**, **Discover**, **My Anime**, **Settings**.
  - Active item displays a `56 × 28dp` `#E64840` subtle pill (`rgba(230,72,64,0.16)`) behind the icon + `#F4F5F7` SemiBold label.
  - Hides smoothly downward on vertical scroll down and returns on scroll up (`content-first` rule), keeping total vertical reading space open.

---

## 2. Home Screen Vertical Flow

1. **Compact Featured Hero Card (`340dp` height, `16dp` side margin, `12dp` radius):**
   - Full-bleed anime key visual with bottom obsidian gradient scrim (`0% -> 95%`).
   - Content anchored bottom-left: `FEATURED • SPRING 2026`, `26px` title, 1-line meta (`TV • 24 Eps • ★ 8.9`), 2-line synopsis, and thumb-friendly **`▶ Resume Ep 05`** (`44dp` height) + **`Details`** button row.
   - Swipeable horizontal `PageView` with `3` slim progress dot indicators below.
2. **Continue Watching Strip:**
   - Horizontal `ListView.builder` of `260 × 146dp` (`16:9`) Landscape Cards (`12dp` gap, peeking next card on right edge to signal horizontal scrollability).
   - Flush `3dp` Torii Vermilion progress bar + `14m left` pill + `View All` header link opening dedicated **Continue Watching** mobile screen (or bottom sheet).
3. **Trending Now / Seasonal / Popular:**
   - `136 × 204dp` (`2:3`) Poster Cards (`12dp` gap) with max 2 lines of title + 1-line metadata.
   - Trending includes subtle top-left rank pill (`#1`, `#2`, `#3`).
4. **Recommended & Recently Updated:**
   - Recommended uses compact `2:3` poster strip; Recently Updated uses compact 2-row horizontal tiles with `EP 08` badge.

---

## 3. Dedicated Continue Watching (Mobile)

- Reached via `View All` on Home's Continue Watching header.
- Full-width stacked horizontal resume rows (`128 × 72dp` `16:9` thumbnail on left, title + `EP 04 • 14m left` + progress bar in center, `48 × 48dp` Play icon button on right; swipe-left or `...` menu to remove with `Undo` snackbar).
- Clear empty state when history is empty.
