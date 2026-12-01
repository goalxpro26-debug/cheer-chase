# Cheer Chase

An original side-view festival street racer for GameDistribution
(HTML5), built with Defold 1.14.0. Game 15 of the GD factory queue.
Landscape 1136x640. Category: Racing.

## The game

A festival street run in a housing-block courtyard in Bolivia.
You drive a small decorated festival car down a street lined with
bunting, market stalls and a cheering crowd, while a rival car runs
ahead of you. The CROWD decides the winner.

- **Balloons**: plain balloons float over the lanes (+50 cheers),
  gold balloons are worth +150. High balloons float above the lane
  and need a jump to reach.
- **Traffic**: cones, crates, parked carts and puddles. Hitting one
  is a crash: -100 cheers, a brief slowdown, and the rival gains
  +100 cheers. Jumping over traffic earns +40 style cheers; a close
  pass in the next lane earns +15.
- **The rival**: the rival's cheer meter grows steadily (faster on
  later streets) and jumps on every player crash. The rival car is
  visible ahead, and its cheer total is shown in the HUD next to
  yours.
- **Win**: reach the end of the street with MORE cheers than the
  rival. Crashes never end a level; in endless mode 3 crashes end
  the run.
- **12 streets**, each with its own mission (collect N balloons,
  beat a cheers target, finish with no crashes). Stars by cheers.
  Progress saved. Streets ramp: longer, faster, more traffic, a
  faster-growing rival.
- **Endless mode**: streets keep coming, the rival grows faster,
  3 crashes end the run.
- **Controls**: W/S or Up/Down to switch lane, Space to jump,
  on-screen UP/DOWN/JUMP buttons, P pause, M mute. Hidden
  verification aids: quick-tap **A** to toggle an auto-play bot
  (steers to the nearest balloon, jumps close obstacles, prefers
  near-miss lines); **U** on the title screen unlocks all levels.
- **Audio**: 11 synthesized SFX + 2 music loops, all generated
  locally by `tools/synth_audio.py` (numpy, no AI audio, no
  downloads).
- **Art**: all sprites drawn in code by `tools/make_art.py` (PIL, no
  AI images, no copied assets). Bolivian festival street: warm sky,
  colourful houses, bunting, market stalls, waving crowd.
- **Animations**: car bounce, balloon bob + pop sparkle, crowd
  waving/cheering, confetti on win, button squash, mission banner
  slide-in, dust puffs.

## Antialgorithm rationale

Seed roll: verb "queue", constraint "the crowd decides", scale "a
street", pressure "a rival", setting "a housing block courtyard",
region "Bolivia", anchor "balloon". The default pick was a street
racer where you drive fast, dodge traffic and beat a rival to the
finish line ("Street Racer" / "Courtyard Grand Prix"). The move
kept the street, the rival, the crowd and the balloon anchor, and
dropped "first across the line wins": the game is a festival street
run where the CROWD decides the winner by cheers, so the crowd's
verdict, not the finish line, is the mechanic.

## GameDistribution SDK

- Extension vendored locally under `gamedistribution/` (bob cannot
  fetch the zip through the egress proxy) + `[library] include_dirs =
  gamedistribution` in `game.project`.
- `game.project` has `[gamedistribution] game_id = PLACEHOLDER` - the
  parent fills the real HEX Game ID from the portal Upload tab before
  upload.
- Ads only on user input: pre-roll interstitial on the first Play tap,
  interstitial when the player taps Next on a level-complete screen.
- `SDK_GAME_PAUSE` pauses the game + mutes audio; `SDK_GAME_START` /
  `CONTENT_RESUME_REQUESTED` resumes + unmutes; `SDK_ERROR` / `AD_ERROR`
  / `AD_SDK_CANCELED` also resume if ad-paused (ad-error resume fix).
  `show_play` resets `user_paused` (stale-pause fix). All `gdsdk` calls
  are guarded (`if gdsdk then pcall(...) end`) so the game runs fine
  with no SDK / no network.

## Verification results (Dec 1, 2026, final build 5)
- `verify/verify.js`: **55/55 checks passed** (exit 0, run 8 on build 5).
  L1 won by autoplay 1260 vs rival 1050 (18/19 balloons, 3 stars);
  lose path L12 360 vs 4440 with 6 crashes (pinned car); endless
  street 1 won 1175 vs 891, NEXT STREET to wave 2, pause/resume/mute
  in endless, endless run ends after 3 crashes; spot checks L5/L8/L12
  won by autoplay (L12 4640 vs 3507, 3 stars); no page/console errors
  beyond favicon 404s and known GD ad-network noise.
- `verify/sweep_levels.js`: **12/12 levels won by autoplay** (exit 0).
  Bot scores (cheers vs rival): L1 1260/1050, L2 1470/1158,
  L3 1325/1268, L4 1830/1583, L5 2400/1861, L6 2245/1935,
  L7 2725/2306, L8 2925/2537, L9 3275/2562, L10 3640/3014,
  L11 4540/3257, L12 4655/3507. All 3 stars, all missions complete
  except L3 (no-crash mission; the bot crashed once).

## Verification notes (Dec 1, 2026)
- Headless SwiftShader runs the engine at ~1 FPS, and dt is the REAL
  frame delta (not capped at 1/30): game time runs at real time, so a
  street advances ~16 m/s even with the bot off, and a 0.55s jump
  lasts 0.55 real seconds. The autoplay bot fast-forwards: while the
  bot is on, the model runs 30 substeps per engine frame (bot act +
  update each), so L1 wins in ~1s of fast-forward after the bot turns
  on. Game-time budgets (speeds, rival rate, jump arcs) are unchanged,
  so the bot still has to win inside the same race a player faces.
  Human play is never fast-forwarded.
- Because the street advances in real time, the harness must be fast
  and race-aware: (a) the jump test re-presses Space every ~2.5s and
  samples tightly after each press (`expectJump`), because a single
  press is routinely missed and each failed 30s retry lets the street
  end before the bot turns on (run 6); (b) the bot is turned OFF
  before any navigation whose predicate is transient (NEXT LEVEL,
  NEXT STREET, level-tile clicks), because with the bot on the level
  is won inside the click poll and the play-screen sample is missed;
  (c) `tapKeyExpect` never short-circuits on an already-true
  predicate for one-shot keys (run 5: the U press was skipped and
  levels stayed locked); autoplay-off call sites guard with a state
  check instead (`ensureBotOff`), because pressing A with the bot
  already off toggles it ON (run 4 wave reset).
- Key-repeat debounce in `gui.gui_script` (`on_input`, 0.12s on frame
  time): a held key's repeated keydowns can land in one engine frame
  and double-fire toggles. Also a real-player fix (holding a key no
  longer double-toggles).
- State is reported to `document.title` every frame (0.1s threshold
  removed: the title is set every frame) so the harness observes
  flips within one engine frame.
- Lose path: the hidden X key latches the bot's steering OFF (same
  class of QA aid as A/U) while the fast-forward keeps running. The
  latch must be engaged BEFORE the bot is turned on, while the game
  advances in slow real time; latching after bot-on loses a race and
  the bot plays the level freely and wins it (runs 3-4). A held S key
  was tried first (runs 1-2) and proved unreliable through the
  headless CDP boundary. With the latch on, the car sits in lane 3
  from dist 0 and the crowd verdict at the end of the street is a
  loss (L12: 360 vs 4440, 6 crashes, 13 balloons).
- Endless run-over: 3 crashes end the run; crashes persist across
  endless streets (the controller carries the total forward).

## Building (this VM)

```bash
# extender reverse proxy (127.0.0.1:8080) + egress forwarder (127.0.0.1:3129)
# must both be listening; restart per this README if dead:
setsid nohup python3 ~/workspace/tools/extender-reverse-proxy.py \
  >/tmp/extender-rproxy.log 2>&1 &
setsid nohup python3 ~/workspace/tools/egress-proxy-forward.py \
  >/tmp/egress-proxy.log 2>&1 &
cd ~/workspace/defold/projects/cheer-chase
export JAVA_TOOL_OPTIONS="-Djava.net.preferIPv4Stack=true \
  -Djavax.net.ssl.trustStore=$HOME/workspace/tools/egress-truststore.jks \
  -Djavax.net.ssl.trustStorePassword=changeit"
~/workspace/defold/run-bob.sh --build-server http://127.0.0.1:8080 \
  --platform wasm-web --variant release --archive \
  --bundle-output dist/html5 resolve build bundle
# -> dist/html5/Cheer Chase/
```

HTML5 platform is `wasm-web` (not `js-web`). Engine artifacts are
pre-seeded in `~/workspace/defold/bob-root/wasm_pthread-web/`. The
egress-proxy CA rotates: rebuild `egress-truststore.jks` from
`/run/hatch/egress-tls/ca-bundle.pem` (last cert only, on top of the
JDK cacerts) if extender builds start failing with PKIX errors.

## Verifying

The game reports live state in `document.title`
(`CHEERCHASE|screen=...|level=...|endless=...|wave=...|dist=...|
target=...|cheers=...|rival=...|balloons=...|totalbal=...|crashes=...|
lane=...|jump=...|near=...|slow=...|paused=...|muted=...|auto=...|
mission=...|missionok=...|stars=...|over=...|ovl=...|endp=...|dbg=...`)
which the verify script polls. Screenshots land in `verify/`.

```bash
# serve the bundle on port 8909 (PLAIN http server, not COOP/COEP,
# or the GD SDK script is blocked), then:
cd dist/html5/"Cheer Chase" && python3 -m http.server 8909 &
node verify/verify.js \
  "file:///home/hatch/workspace/defold/projects/cheer-chase/verify/redirect.html"
node verify/sweep_levels.js
```

**Headless-verification gotchas (carry over from the other games):**
1. Defold HTML5 input is **polled once per engine frame**; headless
   SwiftShader runs at ~1 FPS, so quick clicks fall between frames.
   Use **held inputs** (down, hold ~3s, up).
2. Input action x/y are in **GUI space (origin bottom-left, y up)**,
   but Playwright clicks in **page space (origin top-left, y down)**.
   A GUI point (x, y) in this 1136x640 game must be clicked at page
   (x, 640 - y).
3. Canvas blankness: decode the screenshot PNG and count distinct
   colors (drawImage returns blank without preserveDrawingBuffer).
4. `bob` without a command only **builds**; the bundle is written only
   when the `bundle` command is passed.
5. Keys are event-driven: a SHORT 150ms tap is reliable for toggles
   at normal FPS, but headless use 2.5s holds; the game debounces
   key repeats (0.12s), so a long hold cannot double-fire a toggle.
6. dt is the REAL frame delta (not capped at 1/30), so game time
   runs at real time headless: the street advances ~16 m/s and a
   0.55s jump lasts 0.55 real seconds even with the bot off. Manual
   checks must therefore be quick, or the street ends before they
   finish; the bot's fast-forward is what makes long levels testable.

## Files

- `main/` - `game.script` (controller/save/GD/music), `gui.gui_script`
  (all screens, street, cars, balloons, input, animations),
  `model.lua` (pure game model: lanes, jump, balloons, obstacles,
  rival favour, crowd verdict, bot), `levels.lua` (12 level defs +
  endless), `audio.lua`, `gd_ads.lua`
- `art/` - PIL-drawn PNGs + `atlas.atlas`
- `audio/` - synthesized WAVs + `.sound` files + `audio.go`
- `tools/` - `make_art.py`, `synth_audio.py`, `pack_gd_upload.py`,
  `make_thumbnails.py`
- `input/game.input_binding` - mouse + touch + keyboard
- `verify/` - Playwright verification script + level sweep + screenshots
