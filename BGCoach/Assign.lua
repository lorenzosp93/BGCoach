-- Puts players into the teams and tasks of a plan. Pure functions: no game API.
-- A player is { name, class = "WARRIOR", role = "HEALER"|"TANK"|"DAMAGER"|nil, me = bool }.
local _, ns = ...
local A = {}
ns.Assign = A

-- how well a class fits a job (role adds to it)
A.FIT = {
  carrier = { DRUID = 5, PALADIN = 4, WARRIOR = 4, SHAMAN = 2, ROGUE = 1 },
  tank = { WARRIOR = 4, PALADIN = 4, DRUID = 2, SHAMAN = 1 },
  guard = { HUNTER = 4, WARLOCK = 4, ROGUE = 3, MAGE = 2, PALADIN = 2, DRUID = 1 },  -- alone at home: see them early, stall, call it
  fast = { ROGUE = 5, DRUID = 4, HUNTER = 2, MAGE = 1 },
  slow = { HUNTER = 4, MAGE = 4, WARLOCK = 3, SHAMAN = 3, DRUID = 2 },
  defend = { HUNTER = 4, ROGUE = 4, MAGE = 3, WARLOCK = 3, WARRIOR = 2, SHAMAN = 1 },
}
local HYBRID = { PALADIN = true, SHAMAN = true, DRUID = true }

-- No role set: a priest most likely heals, a hybrid might.
function A.isHealer(p) return p.role == "HEALER" or ((p.role == nil or p.role == "NONE") and p.class == "PRIEST") end

local function fit(p, trait)
  local v = trait and A.FIT[trait] and A.FIT[trait][p.class] or 0
  if p.role == "TANK" and (trait == "carrier" or trait == "tank") then v = v + 4 end
  return v
end

-- teams from the plan, filled: each task gets .players; returns teams, leftovers (should be empty)
function A.build(plan, players, faction)
  local teams = plan.teams(#players, faction)
  local tasks = {}
  for t, team in ipairs(teams) do
    for i = #team, 1, -1 do if team[i].n <= 0 then table.remove(team, i) end end
    for _, task in ipairs(team) do
      task.players, task.team = {}, t
      task.text = task.text:gsub("%%s", faction == "Alliance" and "ST" or "Farm")
      tasks[#tasks + 1] = task
    end
  end
  local heal, rest = {}, {}
  for _, p in ipairs(players) do table.insert(A.isHealer(p) and heal or rest, p) end
  local function byName(a, b) return a.name < b.name end
  table.sort(heal, byName); table.sort(rest, byName)
  local function room(task) return task.n - #task.players end
  local function take(list, i, task) table.insert(task.players, table.remove(list, i)) end

  -- 1. one- and two-player jobs that need a certain kind of class, the carrier first
  local special = {}
  for _, task in ipairs(tasks) do if task.trait and (task.n <= 2 or task.carrier) then special[#special + 1] = task end end
  table.sort(special, function(a, b)
    if (a.carrier or false) ~= (b.carrier or false) then return a.carrier or false end
    return (a.team * 10 + a.n) < (b.team * 10 + b.n)
  end)
  for _, task in ipairs(special) do
    while room(task) > 0 and #rest > 0 do
      local best, bv = 1, -1
      for i, p in ipairs(rest) do local v = fit(p, task.trait); if v > bv then best, bv = i, v end end
      take(rest, best, task)
    end
  end
  -- 2. healers, to whoever is furthest from the number it asked for; no healer alone on a guard job
  while #heal > 0 do
    local best, bv
    for _, task in ipairs(tasks) do
      if room(task) > 0 then
        local got = 0
        for _, p in ipairs(task.players) do if A.isHealer(p) then got = got + 1 end end
        local v = task.heal and ((got + 0.5) / task.heal) or 100 + got
        if not bv or v < bv then best, bv = task, v end
      end
    end
    if not best then break end
    take(heal, 1, best)
  end
  -- 3. everyone else: first spread the ones who can take a hit or off-heal, then fill up
  local function need(task, p)
    local same = 0
    for _, q in ipairs(task.players) do if q.class == p.class then same = same + 1 end end
    return room(task) / task.n + fit(p, task.trait) * 0.05 - same * 0.1
  end
  local function weight(p) return (p.role == "TANK" and 3 or 0) + (HYBRID[p.class] and 2 or p.class == "WARRIOR" and 1 or 0) end
  table.sort(rest, function(a, b) local x, y = weight(a), weight(b); if x ~= y then return x > y end; return a.name < b.name end)
  while #rest > 0 do
    local best, bv
    for _, task in ipairs(tasks) do
      if room(task) > 0 then local v = need(task, rest[1]); if not bv or v > bv then best, bv = task, v end end
    end
    if not best then break end
    take(rest, 1, best)
  end
  return teams, rest
end

-- someone joined or left after the teams were made: keep everyone where they are, and only place the new ones
function A.reconcile(teams, players)
  local now, placed, new, changed = {}, {}, {}, false
  for _, p in ipairs(players) do now[p.name] = p end
  for _, team in ipairs(teams) do for _, task in ipairs(team) do
    for i = #task.players, 1, -1 do
      local p = now[task.players[i].name]
      if p then task.players[i] = p; placed[p.name] = true else table.remove(task.players, i); changed = true end
    end
  end end
  for _, p in ipairs(players) do
    if not placed[p.name] then
      local best, bv
      for _, team in ipairs(teams) do for _, task in ipairs(team) do
        local v = (task.n - #task.players) / task.n + fit(p, task.trait) * 0.05 + (#task.players == 0 and 1 or 0)
        if A.isHealer(p) then v = task.heal and v + 0.5 or v - 1 end
        if not bv or v > bv then best, bv = task, v end
      end end
      if best then table.insert(best.players, p); new[#new + 1] = { p = p, task = best }; changed = true end
    end
  end
  return changed, new
end

-- Forever names are "First Last"; the first name is enough unless two people share it
function A.shortNames(players)
  local count, out = {}, {}
  local function first(n) return n:match("^([^%s%-]+)") or n end
  for _, p in ipairs(players) do local f = first(p.name); count[f] = (count[f] or 0) + 1 end
  for _, p in ipairs(players) do local f = first(p.name); out[p.name] = count[f] > 1 and p.name:gsub("%-.*$", "") or f end
  return out
end

local function taskLine(task, short)
  local dps, heal = {}, {}
  for _, p in ipairs(task.players) do table.insert(A.isHealer(p) and heal or dps, short[p.name] or p.name) end
  local who = table.concat(dps, ", ")
  if #heal > 0 then who = who .. (#dps > 0 and " + " or "") .. "heal " .. table.concat(heal, ", ") end
  return who
end
A.taskLine = taskLine

-- "TEAM 1 > LM: Anna, Bob, Carl + heal Dora; sneak GM: Eve". No "|": that is the game's escape character in chat.
function A.lines(teams, short)
  local out = {}
  for t, team in ipairs(teams) do
    local parts = {}
    for _, task in ipairs(team) do
      if #task.players > 0 then parts[#parts + 1] = task.text .. ": " .. taskLine(task, short) end
    end
    if #parts > 0 then out[#out + 1] = "TEAM " .. t .. " > " .. table.concat(parts, "; ") end
  end
  return out
end

-- cut lines to what one chat message may hold, and join short ones to save clicks
function A.pack(lines, max)
  local out = {}
  local function add(line)
    local last = out[#out]
    if last and #last + 4 + #line <= max then out[#out] = last .. "  //  " .. line:gsub("^%s+", "")
      if #out[#out] > max then out[#out] = last; out[#out + 1] = line end
    else out[#out + 1] = line end
  end
  for _, line in ipairs(lines) do
    while #line > max do
      local cut = max
      while cut > 1 and not line:sub(cut, cut):find("[,;]") do cut = cut - 1 end
      if cut <= 1 then cut = max end
      out[#out + 1] = line:sub(1, cut); line = "..." .. line:sub(cut + 1)
    end
    add(line)
  end
  return out
end

function A.summary(plan, faction)
  return "PLAN: " .. plan.goal:gsub("%%s", faction == "Alliance" and "ST" or "Farm") .. ". " .. plan.tail
end

-- How to do a job that decides matches, for somebody who already knows from chat what the job is. nil for the others.
function A.detail(team, task, p, short)
  local text = task.tip
  if A.isHealer(p) and task.healTip ~= nil then text = task.healTip end   -- false: this tip is not for healers
  if not text then return end
  local carrier, healer
  for _, t in ipairs(team) do for _, q in ipairs(t.players) do
    if t.carrier then carrier = carrier or q elseif q ~= p and A.isHealer(q) then healer = healer or q end
  end end
  local function name(q, other) return q and (short[q.name] or q.name) or other end
  local names = { carrier = name(carrier, "the carrier"), healer = name(healer, "a healer") }
  return (text:gsub("{(%a+)}", names))
end

-- Personal instructions. Returns { { name, key, line, detail } }, the jobs that matter most first. line is complete, detail
-- is for who read the teams in chat. key only changes when the player's own job does, so nobody is told twice because
-- someone else joined.
local ADVICE = {
  carrier = "You carry the flag: wait for your healer, don't go in alone.",
  guard = "Stay on that flag all game and call INC + number.",
  fast = "Be quiet and quick, stay until they come.",
  defend = "Slow whoever takes our flag and say which way they go.",
  slow = "Slows and roots on anyone who crosses.",
}
function A.whispers(teams, short, max)
  local out = {}
  for t, team in ipairs(teams) do
    local all = {}
    for _, task in ipairs(team) do for _, p in ipairs(task.players) do all[#all + 1] = p end end
    for _, task in ipairs(team) do
      for _, p in ipairs(task.players) do
        local heals = A.isHealer(p)
        -- whom they work with: the same task, or the whole team when they are alone on it
        local group = (#task.players > 1 or task.trait == "guard") and task.players or all
        local with = {}
        for _, q in ipairs(group) do
          if q ~= p then with[#with + 1] = (A.isHealer(q) and "heal " or "") .. (short[q.name] or q.name) end
        end
        local tip = heals and "You heal: stay behind them." or ADVICE[task.trait or ""] or ""
        local head = "You are TEAM " .. t .. ": " .. task.text .. "."
        local mates = #with > 0 and " With " .. table.concat(with, ", ") .. "." or ""
        local line = head .. mates .. (tip ~= "" and " " .. tip or "")
        if #line > max then line = head .. (tip ~= "" and " " .. tip or "") end
        local rank = task.carrier and 1 or task.trait == "guard" and 2 or task.defend and 3 or heals and 4 or task.trait == "fast" and 5 or 6
        if not p.me then out[#out + 1] = { name = p.name, key = t .. ":" .. task.text, line = line, detail = A.detail(team, task, p, short), rank = rank, i = #out } end
      end
    end
  end
  table.sort(out, function(a, b) if a.rank ~= b.rank then return a.rank < b.rank end return a.i < b.i end)
  return out
end

-- raid groups: where everyone should be so that raid group 1 = team 1. Returns { [name] = group }, nil if a team is over five.
function A.raidGroups(teams)
  local out = {}
  for t, team in ipairs(teams) do
    local n = 0
    for _, task in ipairs(team) do for _, p in ipairs(task.players) do out[p.name] = t; n = n + 1 end end
    if n > 5 then return nil end
  end
  return out
end

-- which team to send at a target: one whose own job is gone, else the one with the most free hands
-- held(base) -> do we own it now
function A.strike(teams, held, target)
  local best, bv
  for t, team in ipairs(teams) do
    local free, n = 0, 0
    for _, task in ipairs(team) do
      n = n + #task.players
      if task.base == target then free = free + 3 * #task.players
      elseif not task.base or not held(task.base) then free = free + 2 * #task.players
      else free = free + math.max(0, #task.players - 2) end
    end
    if n >= 2 and (not bv or free > bv) then best, bv = t, free end
  end
  return best
end
