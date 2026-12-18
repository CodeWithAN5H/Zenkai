# Desktop — Settings Specifications

**Target Viewport:** `1360 × 840 dp`  
**Visual Reference:** `gui_planner/desktop/settings/settings-desktop.png`  
**Interactive Prototype:** `gui_planner/prototypes/index.html#settings`

---

## 1. Layout Architecture

Settings uses a clean **Two-Pane Centered Layout** (`max-width: 960px`) inside the main content area:
- **Left Category Anchor Rail (`200px`):** `Appearance`, `Playback`, `Subtitles`, `Application`, `AniList Account`, `About Zenkai`.
- **Right Settings Form Column (`flex: 1`, `#14171E` grouped cards with `1px solid border.subtle` and `12px` radius):** Each setting row has a crisp title, 1-line helper description, and right-aligned control (Toggle, Segmented Pill, Dropdown, or Action Button).

---

## 2. Setting Categories & Feature Status Honesty

Per requirements, **all existing vs proposed backend features are explicitly distinguished** so the Flutter implementation agent never invents unsupported backend functionality:

### A. Appearance
- **Theme Surface:** `Obsidian Dark` (Default) | `Pure OLED Black` (`#000000` canvas) | `Light` *(Proposed)*
- **Card Density:** `Comfortable` | `Compact`
- **Reduced Motion:** Toggle (respects OS `prefers-reduced-motion` / `MediaQuery.disableAnimations`)

### B. Playback Preferences
- **Default Stream Quality:** `Auto` | `1080p` | `720p` | `480p`
- **Auto-Play Next Episode:** Toggle (On by default)
- **Skip Intro / Outro Prompt:** Toggle — tagged `[Proposed Feature — requires AniSkip / intro timestamp support]`
- **Hardware Video Acceleration:** Toggle (Windows `media_kit` / Android ExoPlayer)

### C. Subtitle Preferences
- **Preferred Subtitle Language:** `English` | `Japanese` | `Off`
- **Subtitle Font Size:** `Small (16px)` | `Medium (20px)` | `Large (24px)`
- **Subtitle Background Box:** `None (Drop Shadow)` | `Subtle Scrim (45%)` | `Solid`
- **Note:** Applies only when the selected AniBridge provider supplies soft/external subtitle tracks.

### D. Application Preferences
- **AniBridge Backend Endpoint:** Read-only or configurable local/self-hosted URL (`http://localhost:8080`) + `Test Connection` status pill (`Connected • 24ms`).
- **Default Startup Screen:** `Home` | `Discover` | `My Anime` | `Continue Watching`
- **Clear Image & Metadata Cache:** Action button showing current cache size (`42.8 MB`).

### E. AniList Account Connection
- **Connected State:** Avatar (`avatar_user.png`), Username (`@Akira_K`), Token Status (`Active`), `Auto-sync episode progress on 80% watched` toggle, and `Disconnect Account` destructive button (triggers confirmation dialog).
- **Disconnected State:** Clean AniList OAuth card with `Connect AniList Account` button.

### F. About Zenkai
- Stacked Zenkai logo (`zenkai-logo-stacked-dark.svg`), Version (`v1.0.0-design`), Framework (`Flutter Windows & Android`), Credits (`Powered by AniBridge & AniList`), and `Open Source Licenses` row.
