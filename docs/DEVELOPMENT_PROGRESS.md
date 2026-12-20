# Zenkai Development Progress

Last updated: 2026-12-20

## Milestones

| # | Milestone | Status | Notes |
| --- | --- | --- | --- |
| 0 | Project setup, design tokens, assets, dependencies | Done | Flutter project for Windows + Android, Riverpod 3, go_router, media_kit, window_manager; fonts bundled; icons generated from branding exports (`scripts/make_icons.py`). |
| 1 | Core theme, widgets and adaptive shell | Done | `zenkai_theme.dart`, `common.dart`, `cards.dart`, `zenkai_shell.dart` (desktop titlebar + sidebar, medium rail, compact mobile bar + bottom nav). |
| 2 | AniList client (metadata, OAuth token, lists) | Done | GraphQL trending/popular/seasonal/recommended/search/details/list/save/delete; token stored in secure storage. |
| 3 | AniBridge client and episode catalogs | Done | Parallel provider batches in reliability order (anikoto first, reanime last), per-anime caching, stream headers and top-level subtitles support. |
| 4 | Home, Discover, Details, My Anime, Continue Watching screens | Done | Responsive layouts, skeletons, error/empty/offline states, actions with optimistic updates. |
| 5 | Video player | Done | media_kit player: controls, subtitles, speed, quality/source switch, next/prev, skip intro/outro, keyboard and touch layouts, HUD auto-hide. |
| 6 | Progress persistence and AniList sync | Done | Local progress in SharedPreferences, resume position, Continue Watching, throttled saves, 80% AniList sync once per episode, auto next. |
| 7 | Settings and in-app updates | Done | Account, appearance, playback, subtitles, AniBridge test, cache clear, startup screen, startup + manual update checks, APK handoff (Android), ZIP self-update (Windows). |
| 8 | CI, release workflow, docs and verification | Mostly done | GitHub Actions CI + tag release workflow, README, RELEASING guide. Verified on Windows release and Android device. |

## Verification log

- `flutter analyze`: 0 errors, 0 warnings (49 info-level lints).
- `flutter test`: 4 unit tests pass (semver compare, Anime parsing, progress and settings round-trip).
- Windows release (`build/windows/x64/runner/Release/zenkai.exe`): home screen renders
  with live AniList data; sidebar, titlebar, hero, shelves verified by screenshot.
- Android release APK built (109.5 MB) and installed on device `I2011`.
  Home, hero, shelves and bottom navigation verified by screenshot.

## Fixed issues during verification

- `SkeletonBox` built an `AnimatedBuilder` whose builder returned the same
  `AnimatedBuilder` (variable capture after reassignment). This caused an
  infinite widget tree and a stack overflow in AOT (release/profile) builds.
  Fixed by building the container inside a function.
- Riverpod `AsyncValue.when` was replaced with `safeWhen` (in
  `lib/core/async_value_x.dart`) while isolating the crash; kept because it
  builds directly from `value`/`hasError` without extra callback layers.
- Kotlin incremental compilation failed on a project path containing spaces
  (`Could not close incremental caches`). Set `kotlin.incremental=false` in
  `android/gradle.properties`.
- AniList rate limiting (HTTP 429) falls back to cached home feeds and shows a
  non-blocking notice with Retry.
- Reanime streams are encrypted playlists; providers are now ordered so
  standard HLS providers (anikoto, animegg, ...) are preferred and reanime is
  last resort. Stream `headers` and top-level `subtitles` from AniBridge are
  passed to the player.

## Phone scrolling and playback error fixes

- Phone (compact) shell now wraps Home, Discover, My Anime, Continue Watching
  and Settings in one vertical scroll view. Details and Watch keep their own
  scroll handling.
- Watch sheets (Subtitles, Streaming Sources, Speed), the Discover filter sheet,
  the AniList status sheet and the update dialog now scroll inside a height
  limit (`ZenkaiSheetScroll`). This fixes the Subtitle picker in landscape
  fullscreen.
- Player errors no longer remove the video surface. mpv can report an error
  while audio keeps playing; the app now ignores errors while playback is
  moving, clears the banner when playback continues, and keeps the video
  mounted so the screen never goes black with audio only.
- Checked on phone: Home and Settings scroll; the Subtitle sheet opens and
  scrolls in landscape; The Apothecary Diaries S3 EP01 played to 1:15 with
  subtitles and no error banner.

## Windows fullscreen fix

- Desktop fullscreen no longer uses the media_kit fullscreen page. That page
  showed only the video and hid the HUD, keyboard shortcuts and Exit button.
- Fullscreen now uses the app window (`windowManager.setFullScreen`) and keeps
  the player frame and HUD. F toggles fullscreen, Esc exits, and the HUD
  fullscreen button shows the exit icon. The desktop title bar is hidden while
  the window is fullscreen.
- Checked on Windows 11: The Apothecary Diaries S3 EP01 played in fullscreen at
  1920x1080 without the title bar; Esc returned the window to 1360x840. The
  fullscreen button in the HUD calls the same toggle.

## Animated start intro

- Added `lib/features/intro/zenkai_intro.dart`, shown on every cold start on
  Windows and Android. It sits above the app in the `MaterialApp.router`
  builder, so the router, home feeds and settings load behind it.
- The intro plays for about 3.4 seconds: breathing red glow, drifting sparks,
  rotating ring around the Zenkai mark, staggered ZENKAI wordmark and tagline,
  and a thin progress bar. Exit is a 560 ms fade with a slight zoom into the
  app. Reduced motion shortens it to a still card with a short fade.
- Checked on Windows 11: intro frames rendered, and the home screen appeared
  after the fade. The Android release APK builds with the same code.
- This intro and the Windows fullscreen fix are on `main` after the `v0.1.0`
  tag, so they are not in the published v0.1.0 release. Tag the next release
  (for example `v0.1.1`) to include them.

## Device verification (Android, I2011 / Android 15)

- Watch screen streamed The Apothecary Diaries Season 3 Episode 1 via the
  anikoto provider (HD-2 HLS). Video frames, subtitles, Skip Intro and the
  Up Next list were visible in the screenshot.
- Audio output and long playback were not measured, and Windows playback of a
  real stream was not clicked through (the Windows 11 release build renders the
  app shell, home feeds and navigation).

## Watch episode switch and AniList list edits

- Episode switching from the watch screen (Next chip, Up Next cards, HUD skip
  and the desktop drawer) did nothing. GoRouter builds a page key from the
  route pattern, so `/watch/:id/:ep` had the same page key for every episode.
  The router updated the old page instead of creating a new one, and
  `WatchScreen` never loaded the new episode. The watch route now uses a page
  key with the anime id and episode number (details route too).
- AniList list edits failed with `Variable "$score" of type "Float" used in
  position expecting type "Int"`. The save mutation now declares `$score: Int`
  and sends the 0-100 score directly (live API rejects scoreRaw over 100).
- The status variable now sends the enum name (`CURRENT`, `PLANNING`, ...)
  through the `ListStatus.apiValue` string instead of a number.
- Completing an episode always tries to save progress to AniList now. It uses
  the freshest cached list entry, never sends progress backwards, moves
  Planning entries to Watching when progress becomes greater than 0, and
  moves Watching entries to Completed when the last episode is reached.

## Phone pixel overflow fixes

- Switching to My Anime showed a short overflow blink. The shell wrapped the
  whole page navigator in one scroll view. When a tall page (Settings) faded
  out, the navigator shrank to the new page height and the old page overflowed
  by 2766 px. Each compact or medium page now has its own scroll view
  (`_PageScroll` in `lib/app.dart`), so the page keeps its height during the
  transition. Desktop widths still use the shell scroll view.
- Phone landscape used the medium rail layout, which had no scroll view, no
  safe area and no padding. Long pages like My Anime overflowed. The medium
  layout now uses `SafeArea` and padding, and pages in medium width scroll.
  My Anime now uses its mobile header below 1024 px width, because the wide
  header row overflowed in phone landscape.
- Settings > AniList Account overflowed on a phone: the redirect URL and the
  Client ID button shared a row with a text field, and the connected profile
  row had a non-flexible status text. In compact width the redirect URL sits
  on its own line, the Client ID and token fields stack above their buttons,
  and the profile card puts Sync Now below the name row.
- Checked on phone (I2011, 1080x2408): Settings to My Anime transition has no
  overflow strip in rapid frames; My Anime, Settings and the connected AniList
  card fit in portrait; My Anime and Settings fit and scroll in landscape.
- The logged-out AniList connect form was not shown on the phone because the
  phone account stays signed in. It was checked with a temporary widget test
  at phone size (1080x2408, DPR 2.75) and threw no overflow exceptions.

## Local AniBridge PoC (abandoned)

- Decision: the local AniBridge server approach is abandoned for the current
  roadmap. Production keeps the remote Cloudflare AniBridge endpoint
  (`https://anibridge.anshsingh411k.workers.dev`). No Node.js, nodejs-mobile or
  local server code is bundled in Zenkai.
- Ran isolated Windows and Android proofs of concept outside the production
  code. Production Zenkai files and the Cloudflare AniBridge default are
  unchanged. Full results are in `docs/LOCAL_ANIBRIDGE_POC.md`.
- Windows: bundled Node 24 plus AniBridge started in 0.28-0.36 s on a random
  loopback port. Provider episodes, watch extraction and Pahenime/AnimeSalt
  proxy media worked for 7 providers. A temporary test with the real
  `AniBridgeClient` confirmed episodes and streams work, but `testConnection()`
  fails because the local root serves HTML instead of JSON.
- Android: a separate PoC Flutter app started nodejs-mobile `libnode.so` on
  arm64 through JNI. Server ready in about 3-4 s; Anikoto, Reanime, Anizone and
  AnimeSalt worked, and AnimeSalt proxy segments downloaded on Wi-Fi.
- Android block: the wreq Android arm64 binding aborts the app process
  (SIGABRT) when Pahenime, AnimeNoSub, Ani.pm or MMani is called. Pahenime
  playback could not run on Android.
- Android memory in debug build: about 383-400 MB PSS. The server stayed up
  after HOME for 20 s but died on `am kill` or task removal; relaunch restarted
  it in about 3 s. Mobile data provider access was unreliable (Jio LTE).
- Size: arm64 release PoC APK 85.2 MiB, adding about 74 MB to a production
  arm64 release. Windows bundle about 114 MB.
- PoC recommendation was to integrate Windows only after fixes and keep
  Cloudflare on Android. The roadmap decision is to abandon local AniBridge
  entirely and continue with Cloudflare.

## Real-account AniList test (Android phone)

- Tested the debug build on the phone (I2011, 1080x2408) signed in as @4NSH,
  using "Is It Wrong to Try to Pick Up Girls in a Dungeon? III" (Watching,
  0/12, Not rated). The account was restored to Watching (1), Planning (26),
  Completed (26), progress 0/12 and Not rated.
- Fixed score round-trip. List queries read `score` in the account's own
  format (5 stars), so saving 50 / 100 showed `3 / 100` after refresh. List
  queries now request `scoreRaw: score(format: POINT_100)` and keep writing
  `scoreRaw`. On the phone, 50 / 100 stayed 50 / 100 after refresh and
  clearing showed Not rated.
- Fixed missing toast and Undo after the status sheet closed. Sheet actions
  used the sheet context after `pop`. The sheet now gets the host context
  and ref. On the phone, progress, status and score all showed a toast;
  Undo on progress and status restored the previous value on AniList.
- Progress +1/-1, status changes and score saves survived a refresh.
- Not exercised yet: automatic playback sync (80% and Mark Watched on the
  watch screen) with the real account.

## Phone layout and touch follow-ups

- Settings segmented choices (theme, density, stream quality, subtitle
  options, default startup screen) stacked as full-width rows on the phone
  because each chip expanded inside `Wrap`. Chips now keep their text width
  and use 36 px height on compact widths. The switch gets a 44 px tall hit
  area.
- My Anime poster card +1 and menu buttons grew from 26 to 36 px (the phone
  grid shows +1 only).
- The Continue Watching compact header gives the title the free width with
  an ellipsis, so it does not overflow on narrow phones.
- Added a Continue Watching icon to the phone top bar when local watch
  progress exists. It opens `/continue-watching` from any tab.
- Checked on the phone (I2011, 393x876 dp): Settings chips sit on one row;
  the Continue Watching header fits; the top bar icon opens Continue
  Watching. During the account test, the My Anime rate-limit error panel
  also showed its message and Retry button worked after the limit reset.

## Known limitations / follow-ups

- AniList OAuth needs a user-created Client ID entered in Settings (see
  README). No default is bundled.
- Windows in-app update (ZIP robocopy self-update) was not exercised with a
  real published release yet; needs the first tagged release.
- `gui_planner/` is kept as the design reference in the repository.
