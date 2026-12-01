-- Cheer Chase: pure game model. No GUI, no Defold APIs - the GUI
-- and the autoplay bot both drive through this module.
--
-- Side-view auto-runner down a festival street. The player car
-- stays at x = 220 and the street scrolls past; 3 lanes at GUI y
-- 430 / 320 / 210. W/S or Up/Down switches lane, Space jumps.
-- Balloons float over the lanes: drive through one to collect it
-- (+50 cheers, gold +150); high balloons need a jump. Traffic
-- obstacles (cones, crates, parked carts, puddles) in your lane
-- crash you if you do not dodge or jump over them: -100 cheers,
-- brief slowdown, and the rival gains +100 cheers. Jumping over an
-- obstacle in your lane is stylish (+40); passing one in an
-- adjacent lane is a near-miss (+15).
-- The rival's cheer meter grows steadily (faster on later levels)
-- and jumps on every player crash. At the end of the street, more
-- cheers than the rival wins the level. Crashes never end a level;
-- in endless mode 3 crashes end the run.
local levels = require("main.levels")

local M = {}

M.LANES = levels.LANES
M.CAR_X = levels.CAR_X
M.PX_PER_M = levels.PX_PER_M
M.JUMP_TIME = 0.55
M.JUMP_HEIGHT = 95
M.JUMP_CLEAR = 40 -- jump height above which an obstacle is cleared
M.CRASH_PENALTY = 100
M.RIVAL_CRASH_BONUS = 100
M.NEARMISS_ADJ = 15
M.NEARMISS_JUMP = 40
M.CRASH_SLOW_TIME = 1.2
M.CRASH_SLOW_MULT = 0.4
M.LANE_SPEED = 620 -- px/s lane-change speed

function M.new(def)
  local s = {
    def = def,
    endless = def.endless or false,
    dist = 0,
    target = def.target,
    speed = def.speed,
    rival_rate = def.rival_rate,
    lane = 2,
    lane_y = M.LANES[2],
    jump_t = 0,
    jump_h = 0,
    jumping = false,
    cheers = 0,
    rival = 0,
    balloons = 0,
    -- Endless only: crashes persist across waves (3 crashes end the
    -- run). The controller passes the running total in def.
    crashes = def.initial_crashes or 0,
    near_misses = 0,
    slow_t = 0,
    over = false,
    won = false,
    reason = nil,
    mission_ok = false,
    stars = 0,
    time = 0,
    events = {},
    ent_i = 1,
    rival_lane = 2,
    rival_lane_y = M.LANES[2],
    rival_next = 40,
  }
  s.ents = {}
  for i, e in ipairs(def.entities) do
    s.ents[i] = {
      kind = e.kind, dist = e.dist, lane = e.lane,
      gold = e.gold, high = e.high, value = e.value,
      otype = e.otype, done = false,
    }
  end
  s.total_balloons = 0
  for _, e in ipairs(s.ents) do
    if e.kind == "balloon" then s.total_balloons = s.total_balloons + 1 end
  end
  return s
end

-- Screen x of an entity at the current distance.
function M.screen_x(s, e)
  return M.CAR_X + (e.dist - s.dist) * M.PX_PER_M
end

function M.switch_lane(s, dir)
  if s.over then return end
  local nl = s.lane + dir
  if nl >= 1 and nl <= 3 then
    s.lane = nl
  end
end

function M.jump(s)
  if s.over or s.jumping then return end
  s.jumping = true
  s.jump_t = 0
  s.events[#s.events + 1] = "jump"
end

local function mission_met(s)
  local m = s.def.mission
  if not m then return true end
  if m.type == "score" then return s.cheers >= (m.target or 0) end
  if m.type == "balloons" then return s.balloons >= (m.target or 0) end
  if m.type == "nocrash" then return s.crashes == 0 end
  return true
end

function M.stars_for(s)
  local th = s.def.stars or { 0, 0, 0 }
  if (th[3] or 0) > 0 and s.cheers >= th[3] then return 3 end
  if (th[2] or 0) > 0 and s.cheers >= th[2] then return 2 end
  return 1
end

local function finish(s, won, reason)
  if s.over then return end
  s.over = true
  s.won = won
  s.reason = reason
  if won then
    s.mission_ok = mission_met(s)
    s.stars = M.stars_for(s)
  end
end

local function check_end(s)
  if s.over then return end
  if s.endless and s.crashes >= 3 then
    finish(s, false, "Three crashes - the crowd turns away!")
    return
  end
  if s.dist >= s.target then
    if s.cheers > s.rival then
      finish(s, true, nil)
    else
      finish(s, false,
        "The crowd cheered louder for the rival! " ..
        math.floor(s.cheers) .. " to " .. math.floor(s.rival) .. ".")
    end
  end
end

-- Resolve one entity as it passes the player car (dist crossed).
local function resolve_entity(s, e)
  e.done = true
  if e.kind == "balloon" then
    if e.lane == s.lane and (not e.high or s.jump_h >= 45) then
      s.cheers = s.cheers + e.value
      s.balloons = s.balloons + 1
      s.events[#s.events + 1] = e.gold and "gold" or "pop"
    else
      s.events[#s.events + 1] = "missed"
    end
    return
  end
  -- Obstacle.
  if e.lane == s.lane then
    if s.jump_h >= M.JUMP_CLEAR then
      s.cheers = s.cheers + M.NEARMISS_JUMP
      s.near_misses = s.near_misses + 1
      s.events[#s.events + 1] = "stylish"
    else
      s.cheers = math.max(0, s.cheers - M.CRASH_PENALTY)
      s.rival = s.rival + M.RIVAL_CRASH_BONUS
      s.crashes = s.crashes + 1
      s.slow_t = M.CRASH_SLOW_TIME
      s.events[#s.events + 1] = "crash"
      check_end(s)
    end
  elseif math.abs(e.lane - s.lane) == 1 then
    s.cheers = s.cheers + M.NEARMISS_ADJ
    s.near_misses = s.near_misses + 1
    s.events[#s.events + 1] = "nearmiss"
  end
end

-- Autoplay bot (verification aid): steer to the lane with the
-- nearest balloon, jump when an obstacle is directly ahead and
-- close, prefer near-miss lines when safe.
function M.bot_act(s)
  if s.over then return nil end
  local ahead = nil
  local ahead_d = nil
  for i = s.ent_i, #s.ents do
    local e = s.ents[i]
    if not e.done then
      local d = e.dist - s.dist
      if d < 0 then
        -- Entity already passed without resolution (should not
        -- happen, but resolve it now rather than strand the bot).
        resolve_entity(s, e)
        s.ent_i = i + 1
      else
        ahead = e
        ahead_d = d
        break
      end
    else
      s.ent_i = i + 1
    end
  end
  if not ahead then return nil end
  -- Nearest obstacle in our lane.
  local ob = nil
  local ob_d = nil
  for i = s.ent_i, #s.ents do
    local e = s.ents[i]
    if not e.done and e.kind == "ob" and e.lane == s.lane then
      local d = e.dist - s.dist
      if d >= 0 and (not ob_d or d < ob_d) then
        ob, ob_d = e, d
      end
      break
    end
  end
  -- Jump over a close obstacle in our lane when there is no balloon
  -- pulling us elsewhere first.
  if ob and ob_d < 6.5 and not s.jumping then
    M.jump(s)
    return nil
  end
  if ob and ob_d < 16 then
    -- Look for a free lane with a balloon in it; otherwise any free
    -- lane. A lane is free if no obstacle sits within 12m of the
    -- obstacle's distance in that lane.
    local best_lane = nil
    local best_score = nil
    for lane = 1, 3 do
      local blocked = false
      for i = s.ent_i, #s.ents do
        local e = s.ents[i]
        if not e.done and e.kind == "ob" and e.lane == lane
            and math.abs(e.dist - ob.dist) < 12 then
          blocked = true
          break
        end
      end
      if not blocked then
        local score = 0
        for i = s.ent_i, #s.ents do
          local e = s.ents[i]
          if not e.done and e.kind == "balloon" and e.lane == lane
              and e.dist - s.dist < 40 then
            score = score + (e.gold and 3 or 1)
          end
        end
        if lane == s.lane then score = score - 0.5 end
        if not best_score or score > best_score then
          best_lane, best_score = lane, score
        end
      end
    end
    if best_lane and best_lane ~= s.lane then
      -- Lane numbers grow downward (lane 1 is the top lane), so
      -- moving to a higher-numbered lane is dir +1.
      M.switch_lane(s, best_lane > s.lane and 1 or -1)
      return nil
    end
    -- No free lane: stay and jump at the last moment (handled above).
    return nil
  end
  -- No close obstacle: chase the nearest balloon.
  local bal = nil
  local bal_d = nil
  for i = s.ent_i, #s.ents do
    local e = s.ents[i]
    if not e.done and e.kind == "balloon" then
      local d = e.dist - s.dist
      if d >= 0 and (not bal_d or d < bal_d) then
        bal, bal_d = e, d
      end
      break
    end
  end
  if bal then
    if bal.lane ~= s.lane then
      -- Only switch if no obstacle in the target lane within 14m.
      local blocked = false
      for i = s.ent_i, #s.ents do
        local e = s.ents[i]
        if not e.done and e.kind == "ob" and e.lane == bal.lane
            and e.dist - s.dist >= 0 and e.dist - s.dist < 14 then
          blocked = true
          break
        end
      end
      if not blocked then
        -- Lane numbers grow downward (lane 1 is the top lane), so
        -- moving to a higher-numbered lane is dir +1.
        M.switch_lane(s, bal.lane > s.lane and 1 or -1)
      end
    elseif bal.high and bal_d < 7 and not s.jumping then
      M.jump(s)
    end
  end
  return nil
end

function M.update(s, dt)
  if s.over then return end
  s.time = s.time + dt
  -- Crash slowdown.
  local mult = 1
  if s.slow_t > 0 then
    s.slow_t = s.slow_t - dt
    mult = M.CRASH_SLOW_MULT
  end
  s.dist = s.dist + s.speed * mult * dt
  s.rival = s.rival + s.rival_rate * dt
  -- Lane movement (smooth).
  local target_y = M.LANES[s.lane]
  local dy = target_y - s.lane_y
  local step = M.LANE_SPEED * dt
  if math.abs(dy) <= step then
    s.lane_y = target_y
  else
    s.lane_y = s.lane_y + (dy > 0 and step or -step)
  end
  -- Jump arc.
  if s.jumping then
    s.jump_t = s.jump_t + dt
    if s.jump_t >= M.JUMP_TIME then
      s.jumping = false
      s.jump_t = 0
      s.jump_h = 0
    else
      s.jump_h = math.sin(math.pi * s.jump_t / M.JUMP_TIME) * M.JUMP_HEIGHT
    end
  end
  -- Rival car drifts between lanes for show.
  if s.dist >= s.rival_next then
    s.rival_next = s.dist + 45 + math.floor(s.dist) % 30
    local nl = s.rival_lane + (s.rival_lane == 2 and (s.dist % 2 < 1 and 1 or -1)
      or (s.rival_lane == 1 and -1 or 1))
    if nl < 1 then nl = 2 elseif nl > 3 then nl = 2 end
    s.rival_lane = nl
  end
  local rdy = M.LANES[s.rival_lane] - s.rival_lane_y
  local rstep = 260 * dt
  if math.abs(rdy) <= rstep then
    s.rival_lane_y = M.LANES[s.rival_lane]
  else
    s.rival_lane_y = s.rival_lane_y + (rdy > 0 and rstep or -rstep)
  end
  -- Resolve entities as they pass the player car.
  while s.ent_i <= #s.ents do
    local e = s.ents[s.ent_i]
    if e.done then
      s.ent_i = s.ent_i + 1
    elseif e.dist <= s.dist then
      resolve_entity(s, e)
      s.ent_i = s.ent_i + 1
      if s.over then return end
    else
      break
    end
  end
  check_end(s)
end

return M
