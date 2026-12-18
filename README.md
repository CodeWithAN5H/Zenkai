# Zenkai

Anime discovery, tracking and streaming for Windows 11 and Android.

Zenkai uses the AniList GraphQL API for metadata, authentication and lists, and
the AniBridge backend for episode catalogs and video streams. The interface
follows the design system and screens in `gui_planner/`.

## Features

- **Home** — seasonal hero banner, Continue Watching, Trending, seasonal,
  popular and personalised shelves. Cached metadata is shown when AniList is
  briefly unreachable.
- **Discover** — search by title, studio or genre with filters (genre, year,
  format, status), sort, presets and pagination.
- **Anime details** — banner, synopsis, metadata, related titles,
  recommendations, episode list from AniBridge with audio (sub/dub) and range
  chunks.
- **My Anime** — AniList lists by status with progress, status and score
  updates, optimistic UI and rollback on failure.
- **Watch** — HLS playback with `media_kit`: play/pause, seek, volume, speed,
  subtitle tracks and styling, next/previous episode, skip intro/outro,
  fullscreen, keyboard shortcuts on Windows, touch gestures and orientation on
  Android. Progress is saved locally and synced to AniList at most once per
  episode at 80%.
- **Continue Watching** — local playback history that survives restarts.
- **Settings** — appearance, playback, subtitles, AniList account connection,
  AniBridge endpoint test, cache clearing, startup screen, automatic update
  checks and in-app updates from GitHub Releases.
- **Updates** — checks `CodeWithAN5H/Zenkai` releases. Android downloads the
  APK and opens the system package installer. Windows downloads the portable
  ZIP and applies it after the app exits.

## Requirements

- Flutter 3.50+ (Dart 3.14+)
- Windows 11 with Visual Studio 2022 C++ desktop workload (for Windows builds)
- Android SDK and a device or emulator (for Android builds)

## Run

```bash
flutter pub get
flutter run -d windows      # Windows 11
flutter run -d android      # Android device/emulator
```

## Build

```bash
flutter build windows --release   # build/windows/x64/runner/Release/zenkai.exe
flutter build apk --release       # build/app/outputs/flutter-apk/app-release.apk
```

For Windows, distribute the whole folder next to `zenkai.exe` (DLLs and `data/`).
The release workflow packages it as `Zenkai-<version>-windows-x64.zip`.

## AniList account setup

Zenkai connects with an AniList access token (implicit grant):

1. Create an AniList API client at <https://anilist.co/settings/developer>.
   Use redirect URL `https://anilist.co/api/v2/oauth/pin`.
2. In Zenkai open **Settings → AniList Account**.
3. Enter your Client ID (4–6 digits) and press **Authorize**. The browser opens
   the AniList consent page.
4. After approving, copy the access token shown on the AniList PIN page and
   paste it into **Access Token**, then press **Connect**.

The token is stored in the OS secure storage (Windows Credential Manager /
Android Keystore) with a preferences fallback. It is never written to the
repository.

## AniBridge backend

Default endpoint: `https://anibridge.anshsingh411k.workers.dev`.

Contract used (Anivexa API 2.3):

- `GET /` — provider list and routes.
- `GET /episodes/:provider/:anilistId?map=true` — episode catalog per provider.
  Providers are queried in parallel batches in reliability order; `anikoto`
  (standard HLS) is preferred, and `reanime` (encrypted playlists) is used only
  as a fallback.
- `GET /watch/...` (episode route id) — stream sources, subtitles and
  intro/outro timestamps, plus required `headers`.

The endpoint can be changed in **Settings → Application**.

## Updates and releases

See [docs/RELEASING.md](docs/RELEASING.md) for versioning, Android signing
keys, GitHub secrets and the release workflow.

## Project layout

```
lib/
  main.dart                 app bootstrap (MediaKit, preferences, window manager)
  app.dart                  GoRouter routes, theme, window setup, update check
  core/theme/               colors, typography, radii, Material theme
  core/widgets/             buttons, chips, cards, hero, skeletons, toast
  data/models/              models (Anime, details, streams, progress, settings)
  data/api/                 AniList, AniBridge, GitHub Releases clients
  data/local_store.dart     preferences, secure token, cache, watch progress
  state/                    Riverpod providers and notifiers
  features/                 shell, home, discover, details, watch, my anime,
                            continue watching, settings, shared actions
  services/updater.dart     download + platform install of release assets
assets/                     fonts, images, icons, app logos
windows/ android/           platform runners and configuration
test/                       unit tests
scripts/                    icon generation and screenshot helpers
docs/                       progress log and release guide
gui_planner/                original design reference (read-only)
```

## Design reference

`gui_planner/` contains the original design system, wireframes, screenshots
and branding. The app reproduces those layouts, tokens and states on Windows
(desktop shell) and Android (compact shell).
