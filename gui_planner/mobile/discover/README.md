# Mobile (Android) — Discover Specifications

**Target Viewport:** `412 × 915 dp`  
**Visual Reference:** `gui_planner/mobile/discover/discover-mobile.png`  
**Interactive Prototype:** `gui_planner/prototypes/mobile.html#discover`

---

## 1. Search-First Mobile Layout

- **Sticky Search Header:**
  - `46dp` height `ZenkaiSearchField` (`16dp` side margin) + `46 × 46dp` **Filter** icon button with active badge count (`2`) on the right.
- **Horizontal Quick Mode & Genre Strip:**
  - Scrollable chip row (`Trending`, `Popular`, `Seasonal`, `Action`, `Sci-Fi`, `Drama`, `Fantasy`) with `36dp` height (`48dp` effective tap hitbox via vertical padding).
- **Results Grid:**
  - **Portrait (`< 480dp`):** `2-column` or `3-column` (`3-col` at `412dp` gives crisp `118 × 177dp` posters with `12dp` gap; `2-col` for wide readability when user prefers comfortable density).
  - **Bottom Sheet Filters (`FilterBottomSheet`):** Tapping the Filter button opens a `#212631` modal bottom sheet containing `Sort By`, `Genres` multi-select wrap, `Year`, `Format`, and `Status`, with sticky bottom `Reset` and `Apply Filters (18)` CTA bar.

---

## 2. States Covered

- Loading `3-col` poster skeletons.
- Empty Search Results (`"No matches for '...'"` + `Clear Filters`).
- Offline / API Failure inline retry card.
