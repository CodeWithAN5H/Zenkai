# Desktop — Discover Specifications

**Target Viewport:** `1360 × 840 dp`  
**Visual Reference:** `gui_planner/desktop/discover/discover-desktop.png`  
**Interactive Prototype:** `gui_planner/prototypes/index.html#discover`

---

## 1. Layout & Information Architecture

Discover combines instant search, quick curated presets, and multi-faceted AniList filtering in a single spacious workspace without a cluttered sidebar-within-a-sidebar.

### Top Sticky Search & Filter Header (`#0B0C0FE8` with subtle bottom hairline on scroll)
1. **Row 1 — Search & Quick Modes:**
   - **Search Field (`flex: 1`, `max-width: 520px`, `42px` height):** Placeholder `"Search anime by title, studio, or genre..."`, `Ctrl+K` badge when empty, clear `×` button when active.
   - **Mode Segmented Control:** `All` | `Trending` | `Popular` | `This Season`.
   - **Sort Dropdown (`180px`):** `Popularity`, `Trending`, `Score`, `Newest`, `Title (A–Z)`.
2. **Row 2 — Horizontal Filter Bar (Scrollable + Expandable):**
   - **Genre Chips:** `Action`, `Sci-Fi`, `Drama`, `Slice of Life`, `Mystery`, `Fantasy`, `Mecha`, `Romance`, `Thriller`. Multi-select using `accent.subtle` active fill.
   - **Facet Popovers:** `Year (Any / 2026 / 2025 / 2020s / Classic)`, `Format (TV / Movie / OVA / ONA)`, `Status (Airing / Finished / Upcoming)`.
   - **Clear Filters Ghost Button:** Appears automatically whenever >= 1 filter or query is active (`Reset (3)`).

### Results Grid
- **Responsive Grid:** `repeat(auto-fill, minmax(172px, 1fr))` with `20px` column gap and `28px` row gap (`5–6` columns at `1360px`).
- **Result Count Bar:** Subtle metadata line (`Showing 24 titles • Filtered by Action, 2026`) + active removable filter pills.
- **Pagination / Infinite Scroll:** Smooth incremental loading with a `2-row` bottom loading skeleton while fetching the next page.

---

## 2. Genre Exploration Strip (Default Empty-Query Mode)

When no search query or filters are active, a compact `Genre Exploration` row sits cleanly above the main results grid, featuring `160 × 72px` understated tonal cards (`Action`, `Sci-Fi`, `Slice of Life`, `Mystery`, `Fantasy`, `Mecha`) with subtle color-tinted corner hairlines rather than loud gradients.

---

## 3. States Covered

| State | Visual Treatment |
| :--- | :--- |
| **Loading** | Grid of `2:3` `#14171E` poster skeletons + `14px` and `10px` title/meta skeleton bars. |
| **No Search Results** | Centered magnifying-glass mark, `"No anime matched 'xyz'"`, suggestion `"Try removing genre filters or checking alternate Romaji spelling."`, and `Clear Filters` button. |
| **API / Network Error** | Calm error card (`Failed to reach AniList metadata`), diagnostic hint, and `Retry Request` button. |
| **Offline Mode** | Non-blocking top status strip (`Offline — showing cached results`) when local cache exists, or full offline state if empty. |

---

## 4. Asset References

- All poster assets in `gui_planner/assets/images/poster_*.png`.
