# Mobile (Android) — Anime Details Specifications

**Target Viewport:** `412 × 915 dp`  
**Visual Reference:** `gui_planner/mobile/anime-details/anime-details-mobile.png`  
**Interactive Prototype:** `gui_planner/prototypes/mobile.html#details`

---

## 1. Portrait-First Vertical Composition

Instead of shrinking Desktop's side-by-side header, Mobile uses a focused vertical cinematic stack:

1. **Top Hero Backdrop (`240dp` height):**
   - Full-bleed `hero_kagero.png` with top status-bar scrim (`<- Back` circular button at top-left, `Share` / `Refresh` at top-right) and bottom fade into `#0B0C0F`.
2. **Identity Block (Overlapping Backdrop by `64dp`):**
   - Left: `108 × 162dp` `2:3` Poster (`8dp` radius, subtle shadow).
   - Right: Eyebrow (`TV • SPRING 2026`), Title (`22px` Bold), Native Title (`陽炎の残響`), `★ 8.9 • 24 Eps • Airing`.
3. **Full-Width Action Row (`16dp` margin):**
   - Primary CTA (`flex: 1`, `48dp` height, `#E64840`): **`▶ Resume Ep 05`**.
   - Secondary List Button (`48dp` height, `#1B1F28`): **`Watching (4/24) v`** — opens a clean **List & Progress Bottom Sheet** (`Status` selector, `-  4 / 24  +` stepper, `Score` slider, `Remove`).
4. **Genre Chip Strip:** Horizontal scrollable genre chips.
5. **Synopsis:** Collapsible 3-line summary with `Read more` tap target.
6. **Collapsible Details Accordion:** Studio, Format, Source, Season, Synonyms (kept collapsed by default so Episodes stay immediately reachable).
7. **Episodes List:**
   - Header: `Episodes (24)` + Range pill (`1–12 v`) + Sort toggle.
   - Compact full-width `ZenkaiEpisodeCard` rows (`116 × 65dp` thumbnail on left, `EP 04`, title, `24m`, watched state on right).
