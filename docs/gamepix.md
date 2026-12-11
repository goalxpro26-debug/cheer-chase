# Cheer Chase — GamePix conversion notes

GamePix build: `dist/html5/Cheer Chase/` + upload pack
`dist/gpx-upload/` (zip 3,591,384 bytes, cover 1360x850, icon
256x256, description/instructions/tags). GamePix SDK v3, manual
lifecycle. Cheer Chase has NO GameDistribution portal entry yet
(game_id was PLACEHOLDER; the GD pack in `dist/gd-upload/` is ready
but unlisted), so the GD lane for this game is just the local pack —
untouched here, except that the save-file fix below also needs to
reach the GD build before it is ever uploaded.

## What the conversion changed (GamePix SDK v3, no native extension)

- `main/gpx.lua` + `tools/inject_gamepix.py`: copied verbatim from
  Pigeon Post (diff-verified identical). Pure-Lua bridge over
  `html5.run` (`pcall(require, "html5")`, so the game runs fully
  without the SDK). `loaded()` (once: `lifecycle.loading(100)` +
  `loaded()`, sets `window.__gpx_loaded_called=1`), `game_start()`
  (once, sets `window.__gpx_started=1`), `show_interstitial()`
  (fire-and-forget `GamePix.ads.interstitial()`), `happy_moment(kind)`
  / `sad_moment(kind)`, `poll_paused()` (true when `__gpx_paused` or
  `__gpx_hidden` is 1), `sdk_present()`. All calls guarded.
- `main/game.script`: GD listener block (`gd_ads.init` with the
  SDK_GAME_PAUSE / SDK_GAME_START callbacks) removed; NEW `update()`
  added (Cheer Chase had none) polling `gpx.poll_paused()` once per
  frame and applying ad-pause transitions (mute + `ad_pause` /
  `ad_resume` GUI messages); `gpx.show_interstitial()` for the
  pre-roll on first Play tap and on Next Level / Next Street;
  `gpx.loaded()` in `show_title` (once-only guard inside);
  `gpx.game_start()` in `start_level`;
  `happy_moment("level_complete")` on `ui_level_won`;
  `sad_moment("game_over")` (endless) / `"level_failed"` (normal) on
  `ui_level_lost`. No message rename was needed: the GUI already
  handles `ad_pause` / `ad_resume`.
- `main/gd_ads.lua`: deleted (nothing references it after the
  game.script edit).
- `game.project`: `[library] include_dirs = gamedistribution` and
  `[gamedistribution] game_id = PLACEHOLDER` removed.
- `gamedistribution/` folder moved OUT of the project to sibling
  backup `~/workspace/defold/projects/cheer-chase-gd-extension/`
  (Defold discovers extensions by scanning for `ext.manifest`;
  removing the game.project lines alone does NOT stop bob from using
  it). The backup holds the extension contents at its top level
  (`api/`, `ext.manifest`, `include/`, `lib/`, `manifests/`, `src/`).
- `tools/inject_gamepix.py`: post-processes the built `index.html` —
  inserts `window.GamePixConfig = { lifecycle: 'manual' }` + the SDK
  script (`https://integration.gamepix.com/sdk/v3/gamepix.sdk.js`) +
  glue JS as the first scripts in `<head>`; glue registers
  pause/resume handlers setting `window.__gpx_paused`, tracks
  visibility in `window.__gpx_hidden`, calls `lifecycle.loading(0)`;
  adds `body{touch-action:none}`; verifies SDK present and NO
  GameDistribution residue; idempotent. Run after every rebuild.
- Ads: pre-roll interstitial on first Play tap, interstitial on
  Next Level / Next Street (level complete). Pause during ads is
  automatic (SDK calls our pause handler before the ad, resume
  after); the game also mutes audio while paused. No rewarded ads
  (no reward flow in the game).

## Bug fixed during conversion: save file never persisted on HTML5

`SAVE_FILE` was the bare filename `"cheer_chase"`. On HTML5 that
writes to the in-memory FS root, outside the persistent mount, so
progress (unlocked levels, stars, mute, played-once) was lost on
every page reload. Found on Night Bell in the same conversion batch
(probe: mute on, wait 20s, IndexedDB `/data` held only the
`.Defold` dir, reload read muted=0) and fixed the same way here
before the first build:
`sys.get_save_file("cheer_chase", "cheer_chase.save")`, which lands
in the persistent root. The verify save/load reload check passes
(muted 1 -> 1). **The same bare-filename pattern is in the GD build
(and, by grep, every factory game) — the GD pack needs this fix
before upload; the 12 live GamePix games were NOT touched here.**

## Audits: banner fix already in place, no missing-self calls

- The mission banner (2.5s timer) was ALREADY fixed before this
  conversion: the banner node is tracked as `self.banner_node` and
  deleted directly on timer expiry, paused or not. Verify shot 04
  (mid-jump, after the pre-roll pause) shows NO banner.
- Colon-defined functions: NONE in the project
  (`grep 'function [A-Za-z_]*:' main/` empty), so no missing-self
  call site of the Pigeon Post DELIVER kind exists.

## Build (canonical, proven Nov 24, 2026)

From the project dir, with the egress truststore in JAVA_TOOL_OPTIONS:

```
export JAVA_TOOL_OPTIONS="-Djava.net.preferIPv4Stack=true -Djavax.net.ssl.trustStore=$HOME/workspace/tools/egress-truststore.jks -Djavax.net.ssl.trustStorePassword=changeit"
export _JAVA_OPTIONS="-Djava.io.tmpdir=$HOME/workspace/tmp-bob"
~/workspace/defold/run-bob.sh --platform wasm-web --variant release --archive --bundle-output dist/html5 resolve build bundle
python3 tools/inject_gamepix.py "dist/html5/Cheer Chase"
```

No `--build-server` needed (no native extensions in the GamePix
build). The `resolve build bundle` verbs are REQUIRED. `build/`,
`.internal/` and `dist/html5/` were cleaned before the build
(extension removed — bob's incremental build reuses the cached GD
template otherwise).

## Verify — Chrome 157 LNA lesson (Nov 24, 2026)

Headless Chrome 157 blocks navigation to ANY loopback http origin
with `ERR_BLOCKED_BY_LOCAL_NETWORK_ACCESS_CHECKS`. The working route
is **file://**: load
`file:///.../dist/html5/Cheer%20Chase/index.html` directly and call
`EngineLoader.load("canvas", "CheerChase")` manually. The GamePix
SDK script loads fine from file:// (https CDN via the 3129
forwarding proxy — start `~/workspace/tools/egress-proxy-forward.py`
first). Harness: `verify/verify_gpx.js` (adapted from the GD
`verify.js` plus the GamePix checks), full 12-level sweep in
`verify/gpx/sweep_gpx.js`, save probe `verify/gpx/probe_save.js`.
WebGL policy file in `verify/gpx/webgl-policy-all.txt`.
Harness lessons carried from Night Bell: observe the pre-roll
before reading level-content state and wait for the game-side
`paused=0` flag; save/load reload check forces muted=1 first and
waits 5s for the IDBFS sync.

Verify final run (Dec 11, 2026): **61/61 PASS** — GamePix SDK
loads, lifecycle/ads/events API, loaded()/gameStart() from Lua,
pre-roll + level-complete (L1->L2) + endless Next Street
interstitials pause then resume with sawPause=true, no GD residue,
no errors; gameplay: how-to overlay, lane switch W/S, Space jump,
on-screen JUMP button, balloon collect, near-miss cheers, L1 won
by crowd verdict (1310 vs rival 1051, 3 stars, mission complete),
NEXT LEVEL to L2, lose path (cheers 405 vs rival 4439, 6 crashes,
TRY AGAIN restarts L12), endless street 1 won (1175 vs 891) +
NEXT STREET to street 2, pause/resume + mute in endless, endless
run ends after 3 crashes, U-unlock L5 won (2400 vs 1861), L8
manual lane switch, L12 won (4790 vs 3506, 59 balloons), mute on
title, save/load reload (muted 1 -> 1). One earlier run was cut
short at 24 checks by a service restart that also killed the
egress proxy; the full re-run above is clean. See
`verify/gpx/results.json`.

Sweep (Dec 11, 2026): **12/12 levels won by autoplay, all 3
stars** — cheers/rival: L1 1410/1050, L2 1470/1159, L3 1325/1268
(1 crash, no-crash mission missed — the known hardest mission),
L4 1830/1583, L5 2400/1860, L6 2245/1933, L7 2665/2305,
L8 2990/2536, L9 3175/2562, L10 3665/3014, L11 4690/3257,
L12 4790/3506. All other missions complete. See
`verify/gpx/sweep_results.json`.

## Assets (all from real GamePix-build gameplay, verify/gpx/)

- Cover 1360x850 (`dist/gpx-upload/cover_1360x850.jpg`, 149,623
  bytes): shot 04 (mid-jump over traffic, balloons, both cars, no
  mission banner). Mirrors the GD 1280x720 crop (130,60,1000,549);
  title over the empty road at 0.47.
- Icon 256x256 (`dist/gpx-upload/icon_256x256.jpg`, 19,979 bytes):
  same shot, GD 512x512 mirror crop (140,60,620,540), both cars +
  balloons, title over the road.
- Built with `~/workspace/defold/projects/tools/make_gpx_assets.py
  cheer-chase` (scoped run; the cheer-chase job was appended to the
  tool in this conversion).

## Listing (GamePix dashboard)

- Title: Cheer Chase (11 chars, no colon; check not taken globally
  at submission).
- Description: `dist/gpx-upload/description.txt` (372 chars, no
  em-dashes) — reused verbatim from the GD listing copy.
  Instructions: `dist/gpx-upload/instructions.txt` (413 chars) —
  also reused verbatim from GD. Tags: `dist/gpx-upload/tags.txt` —
  racing (main), arcade, driving, jumping, casual. All extras are
  from the verified GamePix tag list; the GD tags logic/thinking/
  relaxing/platform do NOT exist on GamePix and were dropped.
- Orientation: Landscape (1136x640). Engine: HTML5-JS. SDK
  integration: checked. Desktop + Mobile friendly: both checked.
- "Allow Distribution": ON.
- REVIEW LOCK: submit only the verified final build.
- Owed preview tests: NONE specific to this game — every
  click-through was verified headless and all three interstitials
  were observed pausing then resuming. The dashboard preview still
  gets its normal play-test.

## Re-enable GameDistribution (GD lane, do NOT do this for GamePix)

1. Copy the contents of
   `~/workspace/defold/projects/cheer-chase-gd-extension/` back into
   the project as `gamedistribution/` (api/, ext.manifest, include/,
   lib/, manifests/, src/).
2. Restore `game.project`: `[library] include_dirs =
   gamedistribution` + `[gamedistribution] game_id = PLACEHOLDER`
   (no GD portal entry exists yet — get the real HEX ID from the
   portal Upload tab when one is created).
3. Restore `main/gd_ads.lua` and the GD listener block in
   `main/game.script` from git (the GamePix edit replaced the
   `gd_ads.init` block with the `update()` poll and deleted
   gd_ads.lua). KEEP the `sys.get_save_file` save fix.
4. Rebuild with the extender reverse proxy + `--build-server
   http://127.0.0.1:8080` (GD extension needs the extender), verbs
   `resolve build bundle`, then re-zip into `dist/gd-upload/`.
5. The GamePix files (`main/gpx.lua`, injector, verify_gpx.js) stay
   in the repo unused by the GD build.
