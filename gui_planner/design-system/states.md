# Zenkai Design System — Application States Specification

Zenkai treats every non-ideal state as an intentional, calm, recoverable part of the experience—never raw stack traces, broken image icons, or dead-end blank screens.

All 9 states below can be tested interactively in `prototypes/index.html` and `prototypes/mobile.html` via the bottom State selector.

---

## 1. Loading State
- **Visual:** `ZenkaiPosterCard` (`2:3`), `ZenkaiLandscapeCard` (`16:9`), and Hero (`440px` desktop / `330px` mobile) skeletons rendered in `surface.card` (`#14171E`) with a subtle `#1D222D` shimmer sweep (`1600ms` ease-in-out).
- **Layout Integrity:** Skeleton dimensions match populated cards identically so zero layout shift occurs when data arrives.
- **Reduced Motion:** Shimmer pauses on static `#171B24` when `MediaQuery.disableAnimationsOf(context)` is true.

## 2. Empty Content
- **Trigger:** Continue Watching has 0 entries (`continue-watching-empty-desktop.png`), or an AniList tab (`Paused`, `Dropped`) has 0 anime.
- **Visual:** Centered `420px` max-width panel with `56 × 56px` `#14171E` rounded icon container (`1px solid border.default`), concise heading (`Nothing in progress yet`), 2-line explanation, and 1 action (`Explore Discover`).

## 3. Failed API Requests
- **Trigger:** AniList GraphQL error, timeout, or AniBridge HTTP 5xx.
- **Visual:** Centered error panel with `56 × 56px` `status.error` (`rgba(229,83,83,0.14)`) icon container, plain-language summary (`Unable to load AniList data`), and two recovery actions: **`Retry Request`** (`accent.primary`) and **`Check Backend Settings`** (`secondary`).

## 4. Missing Anime Artwork
- **Trigger:** `coverImage` or episode thumbnail URL is `null` or returns `404`.
- **Visual:** Subtle obsidian gradient (`#161A24 -> #0E1016`), centered monochrome **Zenkai Z-Mark** at `22%` opacity, and muted `"Artwork unavailable"` / `"EP 04"` caption. Aspect ratio (`2:3` or `16:9`) is strictly preserved.

## 5. No Search Results
- **Trigger:** Query or combined genre/season filters match `0` titles in Discover.
- **Visual:** Magnifying-glass icon box, `"No anime found"`, exact echo of active query (`No results matched "xyz"`), and one-click **`Clear Filters`** button.

## 6. No Internet Connection
- **Visual (Cached Content Available):** Non-blocking top status strip (`status.error-bg`, `1px` border) reading *"No Internet Connection — Showing cached AniList metadata. Streaming requires a network connection."* with a **`Retry`** action.
- **Visual (No Cache Available):** Full-screen centered offline panel with `Retry Connection` CTA.

## 7. Unavailable Streaming Source
- **Trigger:** AniBridge returns empty stream array or broken stream URL for the selected episode.
- **Visual (Inside Watch Player Frame):** Obsidian `#030406` canvas, warning icon box, `"Streaming source unavailable"`, explanation (*"AniBridge did not return a playable stream for Episode XX on the selected provider"*), and immediate **`Switch Source`** + **`Back to Details`** buttons.

## 8. No Connected AniList Account
- **Trigger:** User opens `My Anime` or list controls before OAuth sign-in.
- **Visual:** Dedicated onboarding panel inside `My Anime` explaining Watching / Planning / Completed / Paused / Dropped sync across Windows & Android, with **`Connect AniList`** primary CTA and **`Browse Discover`** secondary CTA. Home and Discover remain fully usable without AniList login.

## 9. Unavailable Episode Information
- **Trigger:** Provider supplies playable episode index (`EP 06`) without title, synopsis, or thumbnail.
- **Visual:** Episode row gracefully renders `EP 06`, fallback title `Episode 6`, muted `Metadata unavailable from provider`, and a clean numbered `16:9` `#0E1016` thumbnail box (`EP 06`).
