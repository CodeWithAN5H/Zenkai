# Desktop — Anime Details Specifications

**Target Viewport:** `1360 × 840 dp`  
**Visual Reference:** `gui_planner/desktop/anime-details/anime-details-desktop.png`  
**Interactive Prototype:** `gui_planner/prototypes/index.html#details`

---

## 1. Layout Hierarchy

Anime Details gives immediate clarity to **what the show is**, **where you are on your list**, and **how to start watching in one click**.

### Zone A: Cinematic Banner Backdrop (`320px` height)
- Full-bleed `16:9` banner artwork (`hero_kagero.png`) with soft bottom gradient merging seamlessly into `#0B0C0F` (zero hard horizontal seam).
- Top-left floating Back pill (`<- Back`, `#0B0C0FB8` translucent obsidian, `36px` height).

### Zone B: Hero Identity Header (Overlaps Banner by `110px`)
- **Left Column (`220px` fixed):** `2:3` Poster (`220 × 330px`, `8px` radius, `1px solid border.default`, subtle elevation shadow) + subtle below-poster **AniList Status Pill** (`Watching • Ep 4 / 24`).
- **Right Column (Fluid `max-width: 820px`):**
  1. **Format & Airing Eyebrow:** `TV SERIES • SPRING 2026 • STUDIO KAGEROU` (`type.overline`, `#9CA3B4`).
  2. **Primary Title:** `Kagero: Echoes of Rain` (`34px` Plus Jakarta Sans Bold).
  3. **Alternative Titles:** `陽炎の残響  •  Kagero no Zankyo` (`13px` `#9CA3B4`).
  4. **Quick Stat Pills:** `★ 8.9 Score`, `24 Episodes`, `24m / ep`, `Airing` (green dot).
  5. **Genre Tags:** Compact `28px` height chips (`Action`, `Cyberpunk`, `Mystery`, `Drama`) — clicking any chip navigates to Discover filtered by that genre.
  6. **Primary Action Bar (`16px` top margin):**
     - **Primary CTA (`44px` height, `#E64840` or `#F4F5F7`):** `▶ Resume Episode 5` (or `▶ Watch Episode 1` if unstarted).
     - **List Status Selector (`44px` height, `#1B1F28`):** Dropdown button showing current AniList status (`Watching v` / `+ Add to List`) opening a clean status popover (`Watching`, `Planning`, `Completed`, `Paused`, `Dropped`, `Remove`).
     - **Progress Stepper (shown when on list):** `-  4 / 24  +` inline control synced with AniList.
     - **Overflow / Refresh (`44 × 44px`):** Refresh AniBridge episode mapping.
  7. **Synopsis:** Expandable 4-line paragraph (`type.body`, `max-width: 68ch` for optimal reading comfort) with `Read more` toggle.

### Zone C: Two-Column Lower Content (`32px` gap)
- **Main Column (`flex: 1`, `min-width: 580px`) — Episodes:**
  - Header: `Episodes (24)` + Range Chunk Selector (`1–12`, `13–24` for long-running shows) + `Sort: Oldest / Newest` + Filter (`All / Unwatched`).
  - Vertical stack of `ZenkaiEpisodeCard` rows (`160 × 90px` thumbnail, `EP 04` mono badge, title, duration, 2-line description, watched badge or active progress bar, and hover Play button).
  - **Unavailable Episode Info State:** When provider metadata is sparse, rows cleanly degrade to `Episode 05` + `Source Ready` without broken thumbnail boxes.
- **Right Metadata Rail (`300px` fixed on `>= 1180px`, moves above episodes on narrow windows):**
  - Clean key-value `Metadata Card` (`#14171E`, `16px` padding, `12px` radius): Native Title, Synonyms, Format, Source (`Original`), Season, Studio, Mean Score, Popularity, AniBridge Mapping Status (`Matched • Sub/Dub`).
  - **Related Anime** compact list (`Sequel`, `Side Story`) with `56 × 84px` mini-posters.

---

## 2. Asset References

- `assets/images/hero_kagero.png`, `assets/images/poster_kagero.png`
- `assets/images/still_ep_kagero_04.png`, `assets/images/still_ep_kagero_05.png`
