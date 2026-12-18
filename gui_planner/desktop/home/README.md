# Desktop — Home & Continue Watching Specifications

**Target Viewport:** `1360 × 840 dp` (scales fluidly from `960px` to `2560px`)  
**Visual Reference:** `gui_planner/desktop/home/home-desktop.png` (and `continue-watching-empty-desktop.png`)  
**Interactive Prototype:** `gui_planner/prototypes/index.html#home`

---

## 1. Shell & Navigation Structure

- **Custom Title Bar (`38px` height):** Blended `#0B0C0F` top strip with Zenkai `20px` Z-monogram + `ZENKAI` micro-wordmark on the left, subtle `Ctrl+K` quick-search pill in the center-right, and native Windows Min / Max / Close controls on the far right.
- **Left Persistent Sidebar (`220px` expanded / `72px` collapsed):**
  - Top: Primary Nav (`Home`, `Discover`, `My Anime`, `Continue Watching`, `Settings`).
  - Bottom: Compact AniList Profile Chip (`Akira_K` • Synced indicator dot in `#34C77B`, or `Connect AniList` ghost button when signed out) + Sidebar Collapse toggle (`<`).
- **Content Area:** Starts directly at `#0B0C0F` with `32px` horizontal padding (`max-width: 1520px`, left-aligned/centered for ultrawide monitors).

---

## 2. Home Screen Vertical Rhythm

Sections intentionally vary in card geometry and visual weight so the page never feels like repetitive uniform rows:

### Section 1: Featured Anime Hero Banner (`ZenkaiHeroBanner`)
- **Dimensions:** Full content width, `440px` height (`radius.lg` `12px`, `1px solid border.subtle`).
- **Content:**
  - Left column (`max-width: 520px`, `36px` inner padding): `FEATURED • SPRING 2026` overline, `44px` display title (*Kagero: Echoes of Rain*), metadata strip (`TV • 24 Episodes • Action, Cyberpunk • ★ 8.9`), 3-line synopsis, and Action Row:
    - Primary CTA (`#F4F5F7` bg, `#0B0C0F` text): `Resume Ep 05` (or `Watch Ep 01`).
    - Secondary CTA (`#1B1F28` bg, `border.default`): `Details`.
    - Tertiary Icon CTA: `+ My List` / `Watching ✓`.
  - Right/Background: Full-bleed `16:9` anime key visual (`hero_kagero.png`) with dual-axis obsidian scrims.
  - Bottom-right: Slide indicator bars (`3` slides) + subtle Previous/Next arrow buttons (revealed on banner hover).

### Section 2: Continue Watching (`ZenkaiLandscapeCard` Horizontal Row)
- **Header:** `Continue Watching` (`type.h2`) + `View All ->` link (routes to dedicated Continue Watching view).
- **Card Geometry:** `300 × 169px` (`16:9`) episode stills (`still_ep_kagero_04.png`, `still_ep_orbital_09.png`, `still_ep_iron_03.png`) with flush `3px` Torii Vermilion bottom progress bar, `14m left` pill, and hover-only centered Play button.
- **Empty State:** If the user has no watch history yet, this section collapses cleanly (or on the dedicated **Continue Watching** view, displays the intentional empty state with a `Browse Trending` CTA).

### Section 3: Trending Now (`ZenkaiPosterCard` with Rank Numbers)
- **Visual Variation:** Displays subtle large numeral indices (`01`, `02`, `03`...) tucked cleanly beside the top-left of each `2:3` poster (`176 × 264px`) so Trending feels distinct from Popular.

### Section 4: Seasonal — Spring 2026 (`ZenkaiPosterCard` Standard Row)
- **Metadata Emphasis:** Highlights airing status badge (`EP 08 • AIRING`) in top-left frosted chip.

### Section 5: Popular All-Time (`ZenkaiPosterCard` Row)
- **Metadata Emphasis:** Score + Format (`TV • ★ 9.1`).

### Section 6: Recommended For You & Recently Updated (Optional Data-Dependent)
- **Recommended:** Driven by AniList affinity/genres; displays subtle reason micro-caption (`Because you watched Kagero`).
- **Recently Updated:** Compact `16:9` or horizontal mini-grid showing newly indexed AniBridge episodes when available; hidden gracefully if provider returns empty.

---

## 3. Dedicated Continue Watching View (`#continue-watching`)

- Accessible from the Desktop Sidebar (`Continue Watching`) and Home's `View All`.
- **Populated Layout:** Responsive `3-column` (`>= 1200px`) / `2-column` (`< 1200px`) grid of `16:9` Landscape Cards with quick `Remove from History` `×` hover button (with Toast `Undo`), `Resume Ep XX` primary hover action, and `Go to Series` link.
- **Empty State (`continue-watching-empty-desktop.png`):** Centered architectural empty state featuring a muted film-frame glyph, `"Nothing in progress yet"`, `"Start an episode from Home or Discover and your exact playback timestamp will appear here."`, and a `Explore Discover` CTA.

---

## 4. Interactions & Keyboard Support

- **Horizontal Row Scrolling:** Native smooth scroll + left/right hover arrow paddles on each shelf.
- **Card Hover:** `220ms` poster image zoom (`1.03`), border lift to `border.strong`, quick-play button fade-in.
- **Keyboard Shortcuts:** `Ctrl+K` focuses Discover search; `Arrow` keys traverse cards with visible `2px` `#F4F5F7` focus ring; `Enter` opens Anime Details.

---

## 5. Asset References

- `assets/images/hero_kagero.png`, `hero_meridian.png`
- `assets/images/still_ep_kagero_04.png`, `still_ep_orbital_09.png`, `still_ep_iron_03.png`
- `assets/images/poster_kagero.png`, `poster_iron_blossom.png`, `poster_shinano.png`, `poster_meridian.png`, `poster_valkyrie.png`, `poster_orbital.png`, `poster_solstice.png`, `poster_glass_atelier.png`
