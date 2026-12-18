# Desktop — My Anime Specifications

**Target Viewport:** `1360 × 840 dp`  
**Visual Reference:** `gui_planner/desktop/my-anime/my-anime-desktop.png`  
**Interactive Prototype:** `gui_planner/prototypes/index.html#my-anime`

---

## 1. Purpose & AniList Alignment

A fast, tactile personal anime tracker backed by the user's AniList account. Designed so updating episode progress or switching list status takes a single click without opening heavy modal forms.

---

## 2. Layout & Controls

### Header & Category Bar
- **Top Row:** `My Anime` (`type.h1`), subtle connected account pill (`@Akira_K • Synced 2m ago` + manual `Sync` refresh button), and right-aligned `List Filter` input (`Filter your list...`) + `View Toggle` (`Poster Grid` / `Compact List`).
- **AniList Category Tabs (`ZenkaiSegmentedTabs`):**
  - `Watching (6)` — active `#E64840` underline bar.
  - `Planning (14)`
  - `Completed (42)`
  - `Paused (3)`
  - `Dropped (2)`
- **Secondary Sort Row:** `Sort by: Last Updated`, `Title`, `Score`, `Progress` + `Format: All / TV / Movie`.

### Card Variants
1. **Poster Grid View (Default):**
   - `2:3` poster card (`184px` min width) with:
     - Top-left status badge (`AIRING` or `EP 5 NEXT`).
     - Bottom progress bar (`#E64840`).
     - Below poster: Title, Progress Row (`4 / 24 eps`), and inline **`+1`** tactile increment button (`28 × 28px`, `border.default`) + quick `Status v` menu button.
2. **Compact List View (Power-User Mode):**
   - Clean horizontal rows (`72px` height, `#14171E` surface): Mini poster (`40 × 56px`), Title + Format, Progress bar + `-  4 / 24  +` stepper, Score pill (`★ 9`), Status badge dropdown, and `Resume` play button.

---

## 3. States Covered

- **No Connected AniList Account:** Centered architectural prompt explaining *"Connect your AniList account to track Watching, Planning, Completed, Paused, and Dropped lists across Windows and Android"*, with a prominent `Connect AniList` CTA (routes to OAuth flow / Settings) and `Browse Discover Locally` secondary link.
- **Empty Category State:** e.g. *Paused (0)* -> `"No paused anime right now"`.
- **Progress Sync Feedback:** Optimistic UI increment (`4 -> 5`) with non-blocking bottom-right Toast `"Updated Kagero to Ep 5 on AniList"` (`Undo` action).

---

## 4. Asset References

- `assets/images/poster_*.png`, `assets/images/avatar_user.png`
