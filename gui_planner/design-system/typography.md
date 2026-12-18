# Zenkai Design System — Typography

**Version:** 1.0  
**Primary Display Family:** `Plus Jakarta Sans` (Geometric, crisp humanist terminals, clean uppercase tracking)  
**Primary UI / Body Family:** `Inter` (High legibility at 11–15px on Windows ClearType & Android)  
**Monospace / Technical Family:** `JetBrains Mono` (Episode numbers, durations, bitrate/source tags, timestamps)

---

## 1. Font Assets & Flutter Integration

All three typefaces are open-source (SIL Open Font License 1.1) and map directly to `pubspec.yaml` local font assets or `google_fonts` fallback:

- **Display:** `PlusJakartaSans-SemiBold.ttf` (600), `PlusJakartaSans-Bold.ttf` (700)
- **Body/UI:** `Inter-Regular.ttf` (400), `Inter-Medium.ttf` (500), `Inter-SemiBold.ttf` (600)
- **Mono:** `JetBrainsMono-Medium.ttf` (500)

In `gui_planner/assets/fonts/README.md`, download sources and `pubspec.yaml` configuration are documented. Prototypes load Google Fonts with clean system fallbacks (`'Plus Jakarta Sans', 'Segoe UI', system-ui, sans-serif`).

---

## 2. Type Scale

| Token | Role | Font Family | Weight | Desktop Size / Line Height | Mobile Size / Line Height | Letter Spacing |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `type.hero` | Hero Banner Title | Plus Jakarta Sans | `700` Bold | `44px / 48px` (1.09) | `28px / 32px` (1.14) | `-0.025em` |
| `type.h1` | Screen Page Title | Plus Jakarta Sans | `700` Bold | `28px / 34px` (1.21) | `22px / 28px` (1.27) | `-0.02em` |
| `type.h2` | Section Header | Plus Jakarta Sans | `600` SemiBold | `20px / 26px` (1.30) | `18px / 24px` (1.33) | `-0.015em` |
| `type.h3` | Sub-section / Dialog Title | Plus Jakarta Sans | `600` SemiBold | `17px / 22px` (1.29) | `16px / 22px` (1.37) | `-0.01em` |
| `type.cardTitle` | Anime Card Title (max 2 lines) | Inter | `600` SemiBold | `14px / 19px` (1.36) | `13.5px / 18px` (1.33) | `-0.005em` |
| `type.body` | Synopsis, Descriptions, Settings | Inter | `400` Regular | `14.5px / 23px` (1.59) | `14px / 21px` (1.50) | `0` |
| `type.bodyStrong` | Buttons, Active Tabs, Nav Items | Inter | `500` Medium | `14px / 20px` (1.43) | `14px / 20px` (1.43) | `0` |
| `type.meta` | Studio, Year, Format, Subtitles | Inter | `500` Medium | `12.5px / 17px` (1.36) | `12px / 16px` (1.33) | `0.005em` |
| `type.caption` | Chips, Badges, Bottom Nav Labels | Inter | `600` SemiBold | `11.5px / 14px` (1.22) | `11px / 13px` (1.18) | `0.02em` |
| `type.overline` | Section Eyebrow / Category Tag | Inter | `600` SemiBold | `11px / 14px` (1.27) | `10.5px / 13px` (1.24) | `0.08em` (UPPER) |
| `type.mono` | `EP 04`, `14:22 / 23:40`, `1080p` | JetBrains Mono | `500` Medium | `12px / 16px` (1.33) | `11.5px / 15px` (1.30) | `0.01em` |

---

## 3. Typographic Rules

1. **Tabular Numerals Everywhere:** Apply `font-variant-numeric: tabular-nums` (`FontFeature.tabularFigures()` in Flutter) on episode numbers, progress counters (`4 / 12`), ratings (`8.9`), and player scrubbers so counters never jitter during updates.
2. **Japanese / Romaji Dual Titles:** When displaying native Japanese titles (`陽炎の残響`) alongside Romaji/English titles on Anime Details, style the native title in `type.meta` at `text.secondary` (`#9CA3B4`) directly beneath the primary title. Never crowd poster cards with dual titles.
3. **Line Clamping:**
   - Poster card titles: `maxLines: 2`, `TextOverflow.ellipsis`.
   - Hero synopsis: `maxLines: 3` on Desktop, `maxLines: 2` on Mobile.
   - Episode card description: `maxLines: 2` on Desktop, omitted or `maxLines: 1` on compact Mobile.
4. **No All-Caps Overload:** Only `type.overline` (short 1–3 word labels like `FEATURED`, `EPISODE 04`, `ANIBRIDGE SOURCE`) uses uppercase with `0.08em` tracking. Navigation items, buttons, and headings always use Title Case or Sentence case.
