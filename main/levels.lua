-- Cheer Chase: level definitions for a festival street run in a
-- housing-block courtyard in Bolivia. 12 streets + endless.
-- Side view, 3 lanes. The CROWD decides the winner: balloons earn
-- cheers, stylish near-misses earn cheers, crashes lose cheers and
-- hand cheers to the rival. Whoever has more cheers at the end of
-- the street wins the level, even if the rival crossed first.
--
-- Layout (shared with main/model.lua and main/gui.gui_script):
-- lanes at GUI y 430 (top), 320 (middle), 210 (bottom). Player car
-- x = 220. Rival car runs ahead at x ~ 560. Entities are placed by
-- distance (metres) along the street; 14 px per metre on screen.
-- A street is 400m (L1) rising to ~1000m (L12).
local M = {}

M.LANES = { 430, 320, 210 }
M.CAR_X = 220
M.PX_PER_M = 14
M.RIVAL_X = 560

M.STREET_NAMES = {
  "Bunting Street", "Market Row", "Plaza Corner",
  "Festival Lane", "Courtyard Loop", "Stall Alley",
  "Balloon Avenue", "Parade Street", "Fiesta Road",
  "Carnival Way", "Courtyard Grand", "Grand Parade",
}

-- Missions rotate: collect N balloons, reach a cheers target,
-- finish with no crashes.
M.MISSIONS = {
  { type = "balloons", target = 12, text = "Collect 12 balloons" },
  { type = "score", target = 900, text = "Score 900 cheers or more" },
  { type = "nocrash", target = 0, text = "Finish with no crashes" },
  { type = "balloons", target = 16, text = "Collect 16 balloons" },
  { type = "score", target = 1300, text = "Score 1300 cheers or more" },
  { type = "nocrash", target = 0, text = "Finish with no crashes" },
  { type = "balloons", target = 20, text = "Collect 20 balloons" },
  { type = "score", target = 1700, text = "Score 1700 cheers or more" },
  { type = "nocrash", target = 0, text = "Finish with no crashes" },
  { type = "balloons", target = 24, text = "Collect 24 balloons" },
  { type = "score", target = 2100, text = "Score 2100 cheers or more" },
  { type = "balloons", target = 28, text = "Collect 28 balloons" },
}

-- Star thresholds by cheers. Set from the autoplay sweep scores at
-- roughly 55% / 75% / 92% of the bot score for each level (see
-- verify/sweep_results.json). Placeholder values here are replaced
-- after the first sweep run.
M.STARS = {
  { 750, 1020, 1250 }, { 730, 990, 1210 }, { 700, 960, 1170 },
  { 1010, 1370, 1680 }, { 1320, 1800, 2210 }, { 1230, 1680, 2070 },
  { 1500, 2040, 2510 }, { 1640, 2230, 2740 }, { 1690, 2310, 2830 },
  { 2020, 2750, 3370 }, { 2500, 3410, 4180 }, { 2560, 3490, 4280 },
}
-- Calibrated Dec 1 from the autoplay sweep (bot scores L1..L12:
-- 1360, 1320, 1275, 1830, 2400, 2245, 2725, 2975, 3075, 3665, 4540,
-- 4655): 1/2/3 stars at ~55/75/92% of the bot score per level.

-- Per-level ramp: street length (m), base speed (m/s), rival cheer
-- rate (cheers per second), balloon spacing (m), obstacle spacing
-- (m), gold balloon chance, high balloon chance.
M.RAMP = {
  { target = 400, speed = 16.0, rival = 42, bspace = 19, ospace = 30, gold = 0.18, high = 0.25 },
  { target = 455, speed = 16.5, rival = 42, bspace = 19, ospace = 29, gold = 0.18, high = 0.28 },
  { target = 510, speed = 17.0, rival = 38, bspace = 18, ospace = 28, gold = 0.20, high = 0.30 },
  { target = 565, speed = 17.5, rival = 49, bspace = 18, ospace = 27, gold = 0.20, high = 0.30 },
  { target = 620, speed = 18.0, rival = 54, bspace = 18, ospace = 26, gold = 0.22, high = 0.32 },
  { target = 675, speed = 18.5, rival = 53, bspace = 17, ospace = 25, gold = 0.22, high = 0.32 },
  { target = 730, speed = 19.0, rival = 60, bspace = 17, ospace = 24, gold = 0.24, high = 0.34 },
  { target = 785, speed = 19.5, rival = 63, bspace = 17, ospace = 24, gold = 0.24, high = 0.34 },
  { target = 840, speed = 20.0, rival = 61, bspace = 16, ospace = 23, gold = 0.25, high = 0.36 },
  { target = 895, speed = 20.5, rival = 69, bspace = 16, ospace = 22, gold = 0.25, high = 0.36 },
  { target = 950, speed = 21.0, rival = 72, bspace = 16, ospace = 22, gold = 0.26, high = 0.38 },
  { target = 1005, speed = 21.5, rival = 75, bspace = 15, ospace = 21, gold = 0.26, high = 0.38 },
}

local OB_TYPES = { "cone", "crate", "cart", "puddle" }

-- Deterministic spawn schedule for a level, seeded by level number
-- so every replay (and every sweep run) sees the same street.
-- A local LCG is used (not math.random) so the schedule is identical
-- on every device and every run.
local function build_entities(n, r)
  local seed = (n * 2654435761) % 4294967296
  local function rnd()
    seed = (seed * 1664525 + 1013904223) % 4294967296
    return seed / 4294967296
  end
  local ents = {}
  -- Balloons first, spaced along the street from 25m in.
  local d = 25
  while d < r.target - 15 do
    local lane = 1 + math.floor(rnd() * 3)
    local gold = rnd() < r.gold
    local high = rnd() < r.high
    ents[#ents + 1] = {
      kind = "balloon", dist = d, lane = lane,
      gold = gold, high = high,
      value = gold and 150 or 50,
    }
    d = d + r.bspace * (0.8 + rnd() * 0.5)
  end
  -- Obstacles, kept at least 8m from any balloon in the same lane so
  -- a balloon grab never forces a crash, and at least one lane free
  -- at every obstacle distance (single obstacles only, never walls).
  d = 45
  while d < r.target - 10 do
    local lane = 1 + math.floor(rnd() * 3)
    local ok = true
    for _, e in ipairs(ents) do
      if e.kind == "balloon" and e.lane == lane
          and math.abs(e.dist - d) < 8 then
        ok = false
        break
      end
    end
    if ok then
      ents[#ents + 1] = {
        kind = "ob", dist = d, lane = lane,
        otype = OB_TYPES[1 + math.floor(rnd() * #OB_TYPES)],
      }
    end
    d = d + r.ospace * (0.8 + rnd() * 0.5)
  end
  -- Sort by distance so the model can sweep them in order.
  table.sort(ents, function(a, b) return a.dist < b.dist end)
  return ents
end

function M.level_def(n)
  local r = M.RAMP[n]
  return {
    number = n,
    name = M.STREET_NAMES[n],
    target = r.target,
    speed = r.speed,
    rival_rate = r.rival,
    entities = build_entities(n, r),
    mission = M.MISSIONS[n],
    stars = M.STARS[n],
  }
end

M.LEVELS = {}
for i = 1, 12 do M.LEVELS[i] = M.level_def(i) end

-- Endless: streets keep coming. Wave k is a 300m + 20m*k street,
-- rival rate grows, spacing tightens. 3 crashes end the run.
function M.endless_def(wave)
  local target = 300 + wave * 20
  local r = {
    target = target,
    speed = math.min(24, 17 + wave * 0.6),
    rival = 45 + wave * 4,
    bspace = math.max(14, 19 - wave * 0.4),
    ospace = math.max(19, 28 - wave * 0.7),
    gold = 0.22,
    high = 0.32,
  }
  local mission = { type = "balloons", target = 10 + wave * 2,
    text = "Collect " .. (10 + wave * 2) .. " balloons" }
  if wave % 3 == 0 then
    mission = { type = "score", target = 900 + wave * 100,
      text = "Score " .. (900 + wave * 100) .. " cheers or more" }
  elseif wave % 3 == 2 then
    mission = { type = "nocrash", target = 0,
      text = "Finish with no crashes" }
  end
  return {
    number = wave,
    name = M.STREET_NAMES[((wave - 1) % #M.STREET_NAMES) + 1],
    target = target,
    speed = r.speed,
    rival_rate = r.rival,
    entities = build_entities(100 + wave, r),
    mission = mission,
    stars = { 500, 800, 1100 },
    endless = true,
  }
end

return M
