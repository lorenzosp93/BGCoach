-- Scoring rules and the maths built on them. Pure functions: no game API.
-- Numbers are for WoW Forever, as measured by Capping (BigWigsMods) and ForeverBG.
local _, ns = ...
local R = {}
ns.Rules = R
local INF = math.huge

R.AB = {
  name = "Arathi Basin", size = 15, total = 5, max = 2000,
  rate = { [0] = 0, 10 / 12, 10 / 9, 10 / 6, 10 / 3, 30 }, -- points per second by bases held
  keys = { "ST", "LM", "BS", "GM", "FARM" },
  label = { ST = "ST", LM = "LM", BS = "BS", GM = "GM", FARM = "Farm" },                 -- in the window
  full = { ST = "Stables", LM = "Lumber Mill", BS = "Blacksmith", GM = "Gold Mine", FARM = "Farm" },  -- for the team
  home = { Alliance = { "ST" }, Horde = { "FARM" } },
  -- what to take next: your own home first, then the triangle around it, their home last
  order = { Alliance = { "ST", "LM", "BS", "GM", "FARM" }, Horde = { "FARM", "LM", "BS", "GM", "ST" } },
}
R.DI = {
  name = "Darkspear Islands", size = 15, total = 4, max = 2000,
  rate = { [0] = 0, 1, 1.5, 2, 25 },                       -- yes, 25: +50 every 2 s with all four
  flag = { [0] = 0, 75, 85, 100, 200 },                    -- one flag capture, by bases held
  respawn = 23,
  keys = { "COVE", "TOW", "CAMP", "RUIN" },
  label = { COVE = "Cove", TOW = "Tower", CAMP = "Camp", RUIN = "Ruins" },
  full = { COVE = "Shipwreck Cove", TOW = "Abandoned Tower", CAMP = "Camp", RUIN = "Ruins" },
  home = { Alliance = { "COVE", "TOW" }, Horde = { "CAMP", "RUIN" } },
  -- the Tower-Ruins bridge is the shortest way across, so that is the first away target
  order = { Alliance = { "TOW", "COVE", "RUIN", "CAMP" }, Horde = { "RUIN", "CAMP", "TOW", "COVE" } },
}
R.WSG = { name = "Warsong Gulch", size = 10, max = 3, respawn = 12, drop = 12, wave = 30 }

R.CAPTURE = 60        -- an assaulted base turns after this long
R.FLIP = 70           -- 10 s cast + 60 s: the soonest a new base can pay
R.FLAG_CYCLE = 75     -- rough time for one flag run on Darkspear: respawn, fight, carry

-- Play the match forward from s = { us, them, max, ob, tb, pending = { { side = "us"|"them", left = secs } } }.
-- switch = { at, ob, tb } forces new base counts at a moment. Returns winner, seconds, our and their final score.
function R.project(bg, s, switch)
  local r = R[bg]
  local max, us, them, ob, tb = s.max or r.max, s.us, s.them, s.ob, s.tb
  local ev = {}
  if switch then
    ev[1] = { left = switch.at, ob = switch.ob, tb = switch.tb }
  else
    for _, p in ipairs(s.pending or {}) do ev[#ev + 1] = { left = p.left or 30, side = p.side } end
    table.sort(ev, function(a, b) return a.left < b.left end)
  end
  local t, i = 0, 1
  while true do
    local ru, rt = r.rate[ob] or 0, r.rate[tb] or 0
    local nu = us >= max and 0 or (ru > 0 and (max - us) / ru or INF)
    local nt = them >= max and 0 or (rt > 0 and (max - them) / rt or INF)
    local ne = ev[i] and math.max(0, ev[i].left - t) or INF
    local step = math.min(nu, nt, ne)
    if step == INF then return nil, nil, us, them end
    us, them, t = us + ru * step, them + rt * step, t + step
    if step == nu or step == nt then
      if nu == nt then return "tie", t, max, max end
      if nu < nt then return "us", t, max, math.min(max - 1, math.floor(them)) end
      return "them", t, math.min(max - 1, math.floor(us)), max
    end
    local e = ev[i]; i = i + 1
    if e.ob then ob, tb = e.ob, e.tb
    elseif e.side == "us" then ob = math.min(r.total - tb, ob + 1)
    else tb = math.min(r.total - ob, tb + 1) end
  end
end

-- Fewest bases that win if the other side holds all the rest. More than we have now takes R.FLIP to arrive.
-- nil: bases alone can no longer win it.
function R.need(bg, s)
  local total = R[bg].total
  for k = 1, total do
    local w = R.project(bg, s, { at = k <= s.ob and 0 or R.FLIP, ob = k, tb = total - k })
    if w == "us" then return k end
  end
end

-- Darkspear: about how many flag captures turn a losing projection around (nil if more than 8).
function R.flagsNeeded(s)
  local v = R.DI.flag[math.max(1, s.ob)]
  for n = 1, 8 do
    local w = R.project("DI", { us = math.min((s.max or 2000) - 1, s.us + n * v), them = s.them, max = s.max, ob = s.ob, tb = s.tb, pending = s.pending })
    if w == "us" then return n end
  end
end

-- Share n players out: fixed = { 1, 2 } are kept, the rest is split evenly over `parts` groups, bigger first.
function R.share(n, parts)
  local out = {}
  for i = 1, parts do
    out[i] = math.ceil(n / (parts - i + 1)); n = n - out[i]
  end
  return out
end

function R.mmss(s)
  s = math.max(0, math.floor((s or 0) + 0.5))
  return string.format("%d:%02d", math.floor(s / 60), s % 60)
end
