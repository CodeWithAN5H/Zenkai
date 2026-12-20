# Local AniBridge PoC results

**Status: abandoned.** The local AniBridge server approach is not part of the
roadmap. Do not implement it in Zenkai. Production keeps the remote Cloudflare
AniBridge endpoint (`https://anibridge.anshsingh411k.workers.dev`). This page
keeps the PoC findings for reference only.

Isolated proofs of concept for running AniBridge locally on Windows and Android.
No production Zenkai files were changed. The Cloudflare AniBridge endpoint stays
the default.

All PoC files were kept in the system temp folder
(`C:/Users/alfa/AppData/Local/Temp/zenkai_poc/`). Android tests ran on the
connected phone (I2011, Android 13, arm64-v8a) through ADB.

## 1. Windows PoC

Setup: AniBridge source and production dependencies plus a bundled
`runtime/node.exe` (Node 24, 93.6 MB). The test scripts picked a free random
port and passed it through `PORT`. `CACHE_ENABLED=false`, `PROXY_URL=`.

Results:

- Server start to first HTTP 200: 278 ms, 283 ms and 361 ms (3 runs).
- Local root `/`: 200 with the static HTML landing page (12,311 bytes).
  Remote root returns JSON API metadata (1,163 bytes, cache enabled).
- Node server memory (Windows process working set): 55.7 MB idle, 84.8-90.2 MB
  after provider and stream requests.
- Bundle size: about 114 MB (`node.exe` 93.6 MB, `node_modules` 23 MB).
- `server.listen(PORT)` has no host argument. It binds all interfaces, not
  only loopback. This needs a fix for production.
- Port is chosen by the launcher. `server.js` only reads `PORT`; it does not
  pick a free port itself.

### Zenkai client check

A temporary Flutter test used the real `AniBridgeClient` against the local
Windows server, then was deleted.

- `testConnection()` failed with `FormatException: Unexpected character` on
  `<!DOCTYPE html>` because the local server serves HTML at `/`, not JSON.
- `providers()` caught that error and used its built-in fallback list of 14
  providers.
- `fetchEpisodes(16498)` returned Anikoto with 25 sub and 25 dub episodes.
- `fetchStreams()` returned 8 streams for episode 1.
- Direct Pahenime call: 25 sub / 25 dub; proxied manifest 200, 85,242 bytes,
  955 ms; first segment 200, 1,741,509 bytes, `video/mp4`.
- Direct AnimeSalt call: episode list worked (25/25), but `fetchStreams()`
  hit Zenkai's 35 s timeout because the first cold AnimeSalt proxy request took
  36.8 s in a separate test. A later request was faster.

Conclusion: episodes and streams work through the real Zenkai client, but the
root HTML response breaks the Settings connection test. The local server needs
an API metadata/health endpoint at `/` or a separate health path, or the client
must accept a local health response.

### Windows provider results (AniList 16498, Attack on Titan)

Episodes are shown as sub/dub. "Watch" is source extraction.

| Provider | Episodes | Watch extraction | Notes |
|---|---|---|---|
| anikoto | 25/25 | 200, 8 streams | Works |
| reanime | 25/25 | 200, 3 streams | Works |
| anizone | 25/0 | 200, 1 stream | Works locally; remote watch fails with match error |
| pahenime | 25/25 | 200, 2 streams, proxied HLS | Works; remote watch returns 403 |
| animesalt | 25/25 | 200, 3 streams, proxied HLS | Works; cold proxy manifest 36.8 s |
| anipm | 25/25 | 200, 2 streams | Works; remote watch returns 403 (Cloudflare block) |
| mmani | 25/0 | 200, 1 stream | Works |
| animeonsen | 25/0 (5.9 s) | timed out at 60 s | Episodes only; extraction needs work |
| animeheaven | 25/0 (2.3 s) | 500 `fetch failed` | Episodes only; extraction needs work |
| animegg | timeout at 50 s on 16498 | not tested | On AniList 21: 2.4 s, 1161 sub / 593 dub |
| animedunya | 0/0 | not tested | Empty list; needs modification |
| anihq | error: HTTP 403 | not tested | Upstream block |
| kaa | error: no search results | not tested | Matching fails |
| animenosub | error: match not found | not tested | Matching fails; also uses wreq |

### Windows streaming proxy playback

- Pahenime (`/stream/pahenime?...`): manifest 200 (750 ms, 85,242 bytes),
  init 200 (4,494 ms, 1,377 bytes, `video/mp4`), first segment 200 (2,409 ms,
  1,741,509 bytes, `video/mp4`). Remote proxy could not be compared because the
  remote watch request returns 403 for Pahenime.
- AnimeSalt (`/stream/animesalt/...`): manifest 200 (cold 36,760 ms, 8,432
  bytes), variant playlist 200 (8,696 ms, 215,968 bytes, `mpegurl`), next
  playlist 200 (2,607 ms, 215,968 bytes). Remote with warm Cloudflare cache:
  1,257 ms, 2,277 ms and 2,684 ms. Cold local start is slow and exceeds the
  current 35 s Zenkai request timeout.

## 2. Android PoC

Approach: a separate Flutter app (`com.zenkai.localnode_poc`) in the temp
folder. It bundles nodejs-mobile `libnode.so` (Node 24.20.0, arm64-v8a), a small
JNI shim (`native-lib.cpp`), `libc++_shared.so`, AniBridge source and
`node_modules` with the Android wreq binding. On launch it copies the asset
tree to `filesDir`, starts `server.js` with `PORT=41337` on a background
thread, and exposes it through `adb forward tcp:41337 tcp:41337`.

Build issues found and fixed in the PoC only:
- Kotlin JNI symbol must encode `_poc` as `_1poc`
  (`Java_com_zenkai_localnode_1poc_MainActivity_startNode`).
- Node 24 headers need C++20.
- Gradle needed `externalNativeBuild.cmake.abiFilters.add("arm64-v8a")` to stop
  trying to build the other two ABIs.

### Android results

- Server start: root returned 200 about 3-4 s after relaunch. Each launch
  copies about 26-27 MB of assets again; this copy is part of the delay.
- `adb forward` root request: 48-152 ms.
- `/map/16498`: 1,288 ms cold, about 607-626 ms warm.
- Memory (debug app, `dumpsys meminfo`): TOTAL PSS 383-400 MB, TOTAL RSS
  359-493 MB, swap PSS about 118 MB, VmHWM about 431 MB, 41 threads.
- CPU snapshot while foreground/idle: about 1.9%. No app-created wake locks
  were listed. Long-run battery drain was not measured.
- Background: after HOME and 20 s, the process stayed alive and `/` returned
  200 in 27 ms.
- Termination: `am kill` while in background killed the process and the local
  server stopped (HTTP 000). Relaunch restarted it in about 3 s. Task removal
  during testing also killed the app and server. There is no foreground
  service or auto-restart in the PoC.
- Zenkai production app was not pointed at this Android PoC; communication was
  tested with HTTP requests through ADB forward.

### wreq Android arm64 compatibility

The Android wreq binding (`@wreq-js/binding-android-arm64/wreq-js.android-arm64.node`)
does not work with nodejs-mobile's `libnode.so`. When a wreq-using provider is
first called, the native addon aborts the whole app process with SIGABRT
(`APP CRASH(NATIVE)`, status 6).

Crash stack includes `napi_module_register_by_symbol` and
`node::Environment::TryLoadAddon` / `node::binding::DLOpen`, inside
`wreq-js.android-arm64.node`. This was reproduced with both Pahenime and
AnimeNoSub requests. The four providers that call `wreqFetch` are Pahenime,
AnimeNoSub, Ani.pm and MMani. All four cannot run on Android until wreq is
fixed or replaced for Android.

### Android provider results (Wi-Fi, AniList 16498)

| Provider | Episodes | Watch extraction | Result |
|---|---|---|---|
| anikoto | 25/25 | 200, 8 streams | Works |
| reanime | 25/25 | 200, 3 streams | Works |
| anizone | 25/0 | 200, 1 stream | Works |
| animesalt | 25/25 | 200, 3 streams, proxied HLS | Works |
| animegg | 200 in 14.5 s once; later timed out at 25 s | not tested | Flaky/slow |
| animedunya | 0/0 | not tested | Needs modification |
| anihq | error: HTTP 403 | not tested | Upstream block |
| kaa | error: no search results | not tested | Matching fails |
| animeonsen | timeout 45 s on 16498; match error on 21 | not tested | Fails/needs work |
| animeheaven | match not found on 16498; fetch failed on 21 | not tested | Fails/needs work |
| pahenime | native crash when wreq loads | not possible | Needs wreq fix |
| animenosub | native crash when wreq loads | not possible | Needs wreq fix |
| anipm | native crash when wreq loads (same wreq call) | not tested | Needs wreq fix |
| mmani | native crash when wreq loads (same wreq call) | not tested | Needs wreq fix |

Example Android Wi-Fi timings: anikoto 3,275 ms, reanime 2,202 ms, anizone
5,179 ms, animesalt 1,949 ms, anihq 449 ms, animegg 14,513 ms (successful run),
kaa 3,508 ms, animedunya 1,701 ms, animeheaven 554 ms (error body), animeonsen
timeout 45,017 ms. Watch: reanime 2,107 ms, anikoto 3,843 ms, anizone 2,824 ms,
animesalt 4,556 ms.

### Android AnimeSalt proxy playback

- Watch: 200, 1,804 ms, proxied URL on `127.0.0.1:41337`.
- Master manifest: 200, 437 ms, 8,432 bytes, `application/vnd.apple.mpegurl`.
- Variant playlist: 200, 1,159 ms, 215,968 bytes.
- First media segment: 200, 528 ms, 43,466 bytes, `video/mp2t`.
- This was HTTP fetch of the real media segment. A video player UI was not
  used to render frames on Android.
- Pahenime playback could not run on Android because loading wreq crashes the
  app process.

### Wi-Fi vs mobile data

Wi-Fi was stable for all working providers above. On mobile data (Jio LTE,
verified `wifi=0`, `mobile_data=1`, default network MOBILE), a fresh run gave:

- map: 6,597 ms first, then 764 ms;
- anikoto 25/25 (1.2 s), reanime 25/25 (1.7 s), anizone 25/0 (4.2 s),
  animesalt 25/25 (5.4 s);
- then animegg failed after 7.1 s and all later provider requests failed almost
  at once with `fetch failed` (1-4 ms), even though device ping to 8.8.8.8 had
  worked earlier.

Mobile data access to provider sites was unreliable on this carrier/device.
The local server itself stayed reachable on localhost. Wi-Fi is the reliable
network for provider fetching in this PoC.

## 3. Provider compatibility summary

- Works on Windows: anikoto, reanime, anizone, pahenime, animesalt, anipm,
  mmani.
- Works on Android (non-wreq): anikoto, reanime, anizone, animesalt; animegg is
  slow/flaky.
- Needs modification: animeonsen (watch timeout), animeheaven (watch fetch
  failed), animegg (slow/timeout), animedunya (empty list; uses curl child
  process per earlier report), and all wreq providers on Android (pahenime,
  animenosub, anipm, mmani) because the wreq addon crashes the process.
- Cannot work as-is due upstream/matching: anihq (403), kaa (no search
  results), animenosub (match not found).
- Cloudflare comparison: local Windows works for Pahenime/Ani.pm watch while
  the remote returns 403; local anizone watch works while remote returns 500.
  Cloudflare responds faster when its cache is warm and it works.

## 4. Performance comparison (Windows local vs Cloudflare)

| Metric | Windows local | Cloudflare remote |
|---|---|---|
| Startup | 0.28-0.36 s for bundled server | Always running; request measured at edge |
| Root metadata | 200 HTML, 12.3 KB | 200 JSON, 1.2 KB, cache on |
| Map warm | 564-570 ms | 37-91 ms (cached) |
| Episodes anikoto | 396-459 ms warm (1,216 ms cold) | 437-411 ms |
| Episodes pahenime | 554-1,169 ms | 413-437 ms |
| Episodes animesalt | 1,372-1,542 ms | 429-651 ms |
| Episodes mmani | 481-2,170 ms | 419-466 ms |
| Episodes anizone | 2,063-2,215 ms | 410 ms |
| Episodes anipm | 775-1,029 ms | 405-578 ms |
| Watch anikoto | 1,631 ms (cold 5,932 ms) | 760 ms / 36 ms cached |
| Watch animesalt | 3,958 ms / 1,613 ms | 595 ms / 22 ms cached |
| Watch mmani | 1,220 ms / 1,129 ms | 705 ms / 22 ms cached |
| Watch pahenime | 3,671 ms / 2,846 ms | 403 error |
| Watch anipm | 4,376 ms / 4,387 ms | 403 error |
| Watch anizone | 2,075 ms / 1,885 ms | 500 error |
| RSS | 55.7 MB idle, 84.8-90.2 MB active | Not applicable |
| Android PSS/RSS (debug) | 383-400 MB PSS / 359-493 MB RSS | Not applicable |

Local is slower on cached paths and slower to fetch AniList/stream data on the
first call. It is better on providers that Cloudflare blocks (Pahenime,
Ani.pm). Android adds its own per-call latency (for example map warm about
600 ms, episodes 1.9-14.5 s on Wi-Fi).

## 5. Package size impact

- Android PoC release APK (arm64 only, minimal Flutter app): 85.2 MiB
  (89,364,587 bytes). Debug APK: 233.6 MB.
- Added components in the release APK: `libnode.so` 65.14 MB stored (87.47 MB
  before AGP strip), `libc++_shared.so` 1.25 MB, AniBridge assets 7.79 MB
  compressed (27 MB uncompressed), plus 30 KB `libnative-lib.so`.
- Impact on production arm64 release: about +74 MB (65.1 + 1.25 + 7.8). The
  existing Zenkai universal release APK (3 ABIs, with libmpv) is 114.8 MB.
  Adding the arm64 Node runtime to a universal APK would push it near 189 MB
  unless split APKs/App Bundle are used.
- Windows bundle: about 114 MB (`node.exe` 93.6 MB, `node_modules` 23 MB).
- Possible size cuts (not tested): use the lite nodejs-mobile `libnode.so`
  (68.9 MB before strip) and remove unused packages such as `playwright-core`.

## 6. Recommendation

1. **Windows: ready for opt-in integration after small fixes.** The bundled
   server starts in under 0.4 s, handles episodes, streams and Pahenime/
   AnimeSalt proxy media, and the real Zenkai client can use it. Before
   integration: bind to `127.0.0.1`, return API metadata/health at `/` or add a
   local health path for `testConnection()`, add dynamic free-port selection,
   enable the cache, and raise/handle the client timeout for cold AnimeSalt
   proxy requests.
2. **Android: not ready for integration.** The wreq Android binding kills the
   app process. It needs a runtime fix or an Android fetch fallback for
   Pahenime, AnimeNoSub, Ani.pm and MMani. Also address high memory, repeated
   asset copying, foreground service/restart policy, hardcoded port, and
   long-run battery testing. Keep Cloudflare as the Android default for now.
3. **Providers that work:** Windows — anikoto, reanime, anizone, pahenime,
   animesalt, anipm, mmani. Android — anikoto, reanime, anizone, animesalt;
   animegg is slow/flaky.
4. **Providers needing modification:** animedunya, animeonsen, animeheaven,
   animegg (Windows/Android), and the four wreq providers on Android.
5. **Performance:** local Windows server startup 0.28-0.36 s; local warm request
   latency is usually slower than warm Cloudflare (map 0.57 s vs 0.04-0.09 s;
   episodes 0.4-2.2 s vs 0.4-0.65 s; watch 1.1-9.6 s vs 0.02-1.2 s when cached),
   but local succeeds where Cloudflare returns 403/500. Windows memory is
   modest (56-90 MB), Android debug memory is high (about 0.38-0.40 GB PSS).
6. **Size impact:** about +74 MB to an arm64 Android release APK; Windows
   bundle about 114 MB.
7. **Remaining problems:** wreq Android native crash, Android memory and
   lifecycle/foreground service, asset copy per launch, loopback binding,
   root/testConnection mismatch, AnimeSalt cold timeout, mobile data provider
   failures, provider matching/extraction gaps, and no real video-player frame
   rendering or long-run battery test yet.
