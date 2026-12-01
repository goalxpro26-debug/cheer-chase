# Cheer Chase - GameDistribution (HTML5) notes

## Status
- SDK: gd-defold (https://github.com/GameDistribution/gd-defold, main
  branch), vendored locally under `gamedistribution/` (upstream folder,
  verbatim, copied from the night-bell project) with
  `[library] include_dirs = gamedistribution` in `game.project`. The URL
  dependency line was removed: bob cannot fetch the zip through the
  egress proxy.
- `[gamedistribution] game_id = PLACEHOLDER` - the parent fills the
  real HEX Game ID from the portal Upload tab before upload. The
  bundle's index.html already carries `GD_OPTIONS` (verified present in
  `dist/html5/Cheer Chase/`).
- Game: original side-view festival street racer, Defold 1.14.0.
  **12 streets** with missions (collect N balloons, cheers target,
  no crashes) and 1-3 stars per street by cheers, progress saved;
  plus an endless mode (streets keep coming, 3 crashes end the run).
  You drive a decorated festival car down a Bolivian courtyard street
  while a rival car runs ahead. Balloons earn cheers (+50, gold +150);
  high balloons need a jump. Traffic (cones, crates, parked carts,
  puddles) crashes you: -100 cheers, slowdown, rival +100. Jumping
  over traffic earns +40 style cheers, a close pass in the next lane
  +15. The rival's cheer meter grows steadily and jumps on every
  player crash. Whoever has more cheers at the end of the street wins.
  Controls: W/S or arrows to switch lane, Space to jump, on-screen
  UP/DOWN/JUMP buttons, P pause, M mute. Hidden verification aids:
  press **A** (quick tap) to toggle an auto-play bot (steers to the
  nearest balloon, jumps close obstacles, prefers near-miss lines);
  press **U** on the title screen to unlock all levels (QA aid, not a
  player feature).
- Audio: 11 synthesized SFX + 2 music loops, all generated locally by
  `tools/synth_audio.py` (numpy, no AI audio, no downloads). Art: all
  sprites drawn in code by `tools/make_art.py` (PIL, no AI images, no
  copied assets). Bolivian festival street: warm sky, colourful
  houses, bunting, market stalls, waving crowd.

## Ads
- `main/gd_ads.lua` wraps `gdsdk` with pcall guards (copied verbatim
  from Night Bell's gd_ads.lua), so the game runs fine with no SDK /
  no network. Listener registered in `game.script` init() via
  `gd_ads.init(pause_cb, resume_cb)`.
- Pre-roll interstitial on the **first Play tap only** (`ui_play`,
  gated by the saved `played_once` flag, persisted so it fires once
  ever). Never on load, never on a timer.
- Interstitial when the player taps **Next** on a level-complete screen
  (`ui_next` -> `show_interstitial`).
- `SDK_GAME_PAUSE` sets `ad_paused`, mutes audio and posts `ad_pause`
  to the GUI, which sets `paused = true` and blocks gameplay input.
  `SDK_GAME_START` / `CONTENT_RESUME_REQUESTED` clears the ad pause,
  restores the player's own mute preference and posts `ad_resume`,
  which restores `paused` to the user's own pause state
  (`user_paused or false`). `SDK_ERROR` / `AD_ERROR` /
  `AD_SDK_CANCELED` also resume if ad-paused (ad-error resume fix:
  with a PLACEHOLDER id every ad errors instantly, and a failed
  interstitial must not freeze the game).
- `show_play` resets `user_paused` (stale-pause-flag fix: after
  pause -> quit-to-title -> new game, the next gd_resume would
  otherwise re-pause the game). `show_title` also resets it.

## Animations
- `main/gui.gui_script` - car bounce, balloon bob + pop sparkle, crowd
  fans waving, dust puffs behind the car, win confetti, mission banner
  slide-in, button squash. All tweens are callback-free where nodes
  can be deleted mid-tween.

## Lessons applied from the start
- Forward-declared EVERY local function referenced in an earlier
  closure (One Pan serve_slot lesson).
- Mission banner: deleted DIRECTLY on timer expiry even when paused
  (banner-stuck-behind-ads bug).
- Overlay panels gate play-screen input with the `overlay_up` panel
  flag only (Second Glance input-overlay fix - never gate on
  screen ~= "play" alone).
- Every `function(self, ...)` call site audited for a missing `self`
  (Pigeon Post DELIVER-did-nothing lesson).
- GD_OPTIONS gameId is the UNQUOTED literal PLACEHOLDER (quoted gets
  HTML-escaped to &quot;).
- Headless SwiftShader runs the engine at ~1 FPS, and dt is the REAL
  frame delta (not capped at 1/30): game time runs at real time, so
  a street advances ~16 m/s even with the bot off. The autoplay bot
  fast-forwards: while the bot is on, the model runs 30 substeps per
  frame (bot act + update each), so L1 wins in ~1s of fast-forward
  after the bot turns on. Game-time budgets (speeds, rival rate, jump
  arcs) are unchanged, so the bot still has to win inside the same
  race a player faces. Human play is never fast-forwarded.
- Endless crashes persist across streets: the controller carries the
  running crash total into each new endless wave, so 3 crashes end
  the run even across a won street.

## Verification (verify/verify.js, headless Chromium)
- Final run 8 on build 5 (Dec 1, 2026): **55/55 checks passed** (exit 0).
  Earlier runs found and fixed: the bot steering inversion, the
  held-S pin unreliability, the X-latch race, the tapKeyExpect
  wasTrue/U-unlock bug, the transient NEXT STREET / tile predicates,
  and the jump-test miss (see README verification notes for the full
  history). Rival rates retuned after sweep 1 (L3 lost) and stars
  calibrated to ~55/75/92% of bot sweep scores.
- Sweep (verify/sweep_levels.js, Dec 1, 2026): **12/12 levels won by
  autoplay** (exit 0, build 5). Scores: L1 1260/1050, L2 1470/1158,
  L3 1325/1268, L4 1830/1583, L5 2400/1861, L6 2245/1935,
  L7 2725/2306, L8 2925/2537, L9 3275/2562, L10 3640/3014,
  L11 4540/3257, L12 4655/3507 (cheers vs rival, all 3 stars).
  L3 is the tightest (margin 57); its mission (no crashes) failed
  on the bot's single crash.

## Pack (dist/gd-upload/)
- Zip: `Cheer Chase-gd-upload.zip` (3,594,732 bytes, index.html at root, testzip clean).
- 5 thumbnails from real gameplay, all viewed clean (bold unclipped
  "CHEER CHASE" on the main sizes, no text or buttons on 200x120 and
  1280x550).
- description.txt (372 chars), instructions.txt (413 chars),
  description-long.txt (283 words), see docs/gd-listing.md; tags:
  arcade, logic, thinking, relaxing, platform. Zero em-dashes in all
  listing copy.

## Repo
- Intended: https://github.com/goalxpro26-debug/cheer-chase (public,
  main). **NOT yet created** (see the task's git rules: create only if
  no system execution-risk notice trips; night-bell, one-pan and
  others tripped it).

## Rebuild
Use the exact command from the project README.md (extender reverse
proxy on 127.0.0.1:8080 + egress truststore + run-bob.sh wasm-web
build+bundle). Under a COOP/COEP server the GD SDK script is blocked
by COEP - verify SDK presence over a PLAIN http server, not the COOP one.
