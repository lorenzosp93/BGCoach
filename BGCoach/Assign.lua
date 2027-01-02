-- Puts players into the teams and tasks of a plan. Pure functions: no game API.
-- A player is { name, class = "WARRIOR", role = "HEALER"|"TANK"|"DAMAGER"|nil, me = bool, group = raid group or nil }.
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

local function place(base) return ns.Rules.AB.full[base] or ns.Rules.DI.full[base] end
-- the plan for n players: teams of tasks, without the empty ones and with the home base filled in
local function template(plan, n, faction, groups, sizes)
  local teams = plan.teams(n, faction, groups, sizes)
  for _, team in ipairs(teams) do
    for i = #team, 1, -1 do if team[i].n <= 0 then table.remove(team, i) end end
    for _, task in ipairs(team) do
      if not plan.custom then task.text = task.text:gsub("%%s", faction == "Alliance" and "Stables" or "Farm") end
      task.players, task.place = {}, task.base and place(task.base)
    end
  end
  return teams
end
A.template = template
-- a small job for a certain kind of player: these stand on their own, the others can be joined
local function special(task) return task.carrier or task.trait and task.n <= 2 or false end

-- deal the players out over the tasks of these teams; returns who is left (should be empty)
local function fill(teams, players)
  local tasks = {}
  for t, team in ipairs(teams) do for _, task in ipairs(team) do task.players, task.team = {}, t; tasks[#tasks + 1] = task end end
  local heal, rest = {}, {}
  for _, p in ipairs(players) do table.insert(A.isHealer(p) and heal or rest, p) end
  local function byName(a, b) return a.name < b.name end
  table.sort(heal, byName); table.sort(rest, byName)
  local function room(task) return task.n - #task.players end
  local function take(list, i, task) table.insert(task.players, table.remove(list, i)) end

  -- 1. one- and two-player jobs that need a certain kind of class, the carrier first
  local small = {}
  for _, task in ipairs(tasks) do if special(task) then small[#small + 1] = task end end
  table.sort(small, function(a, b)
    if (a.carrier or false) ~= (b.carrier or false) then return a.carrier or false end
    return (a.team * 10 + a.n) < (b.team * 10 + b.n)
  end)
  for _, task in ipairs(small) do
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
  for _, p in ipairs(heal) do rest[#rest + 1] = p end
  return rest
end

-- teams from the plan, filled without looking at the raid groups. Returns teams, leftovers (should be empty)
function A.build(plan, players, faction)
  local teams = template(plan, #players, faction)
  return teams, fill(teams, players)
end

-- ---------------------------------------------------------------- raid groups as teams
-- Fit the teams of the plan to groups of these sizes. What a group is too small for goes to one with room: a small job
-- stays a job of its own, the rest joins the main job of that group.
local function shape(teams, sizes)
  local out, pool, spare = {}, {}, {}
  local function put(team, task, n)
    local c = {} for k, v in pairs(task) do c[k] = v end
    c.n, c.players = n, {}; team[#team + 1] = c
  end
  for i, team in ipairs(teams) do
    local cap, keep = sizes[i] or 0, {}
    for pass = 1, 2 do for k, task in ipairs(team) do
      if special(task) == (pass == 1) then
        keep[k] = math.min(task.n, cap); cap = cap - keep[k]
        if task.n > keep[k] then pool[#pool + 1] = { task = task, n = task.n - keep[k], i = #pool } end
      end
    end end
    if sizes[i] then
      out[i], spare[i] = {}, cap
      for k, task in ipairs(team) do if keep[k] > 0 then put(out[i], task, keep[k]) end end
    end
  end
  local function rank(x) return x.task.carrier and 1 or x.task.trait == "guard" and 2 or special(x.task) and 3 or 4 end
  table.sort(pool, function(a, b) if rank(a) ~= rank(b) then return rank(a) < rank(b) end return a.i < b.i end)
  for _, x in ipairs(pool) do
    while x.n > 0 do
      local g
      for i in ipairs(out) do if not g or spare[i] > spare[g] then g = i end end
      local n = math.min(x.n, spare[g])
      if n <= 0 then break end
      local main
      for _, task in ipairs(out[g]) do if not special(task) and (not main or task.n > main.n) then main = task end end
      if special(x.task) or not main then put(out[g], x.task, n) else main.n = main.n + n end
      x.n, spare[g] = x.n - n, spare[g] - n
    end
  end
  return out
end

-- how well the groups can do their jobs; a missing healer or a poor carrier weighs most
local function score(teams)
  local v = 0
  for _, team in ipairs(teams) do for _, task in ipairs(team) do
    local heals = 0
    for _, p in ipairs(task.players) do
      if A.isHealer(p) then heals = heals + 1 end
      if special(task) then v = v + (A.isHealer(p) and -3 or fit(p, task.trait) * (task.carrier and 1 or 0.5)) end
    end
    for k = 1, math.min(task.heal or 0, task.n) do if heals < k then v = v - (k == 1 and 7 or 2) end end
  end end
  return v
end

-- The raid groups as teams: team i is out[i], with .group = the number of the raid group. nil when that is not possible.
-- move = you lead the raid: swap players between groups, but only where it clearly helps, so that parties stay together.
local WORTH, SWAPS = 3, 6
function A.parties(plan, players, faction, move)
  local by, nums, sorted = {}, {}, {}
  for i, p in ipairs(players) do sorted[i] = p end
  table.sort(sorted, function(a, b) return a.name < b.name end)
  for _, p in ipairs(sorted) do
    if not p.group then return end
    if not by[p.group] then by[p.group] = {}; nums[#nums + 1] = p.group end
    table.insert(by[p.group], p)
  end
  table.sort(nums)
  local want = plan.groups or #template(plan, #players, faction)
  if #nums == 0 or #nums > want then return end
  for _, g in ipairs(nums) do if #by[g] > 5 then return end end
  -- which group does which part of the plan: try them all (at most six ways)
  local function try(order)
    local sizes, out = {}, nil
    for i, g in ipairs(order) do sizes[i] = #by[g] end
    -- your own plan already says which group does what, and fits itself to their sizes
    out = plan.custom and template(plan, #players, faction, order, sizes) or shape(template(plan, #players, faction), sizes)
    for i, g in ipairs(order) do out[i].group = g; fill({ out[i] }, by[g]) end
    return score(out), out
  end
  local best, teams, order
  local function permute(k, list)
    if k > #list then
      local v, t = try(list)
      if not best or v > best + 0.001 then best, teams, order = v, t, { unpack(list) } end
      return
    end
    for i = k, #list do list[k], list[i] = list[i], list[k]; permute(k + 1, list); list[k], list[i] = list[i], list[k] end
  end
  if plan.custom then order = nums; best, teams = try(nums) else permute(1, { unpack(nums) }) end
  for _ = 1, move and SWAPS or 0 do
    local gain, a, b, i, k = WORTH - 0.001, nil, nil, nil, nil
    for x = 1, #nums do for y = x + 1, #nums do
      local A1, B1 = by[nums[x]], by[nums[y]]
      for m = 1, #A1 do for n = 1, #B1 do
        A1[m], B1[n] = B1[n], A1[m]
        local v = try(order)
        if v - best > gain + 0.001 then gain, a, b, i, k = v - best, A1, B1, m, n end
        A1[m], B1[n] = B1[n], A1[m]
      end end
    end end
    if not a then break end
    a[i], b[k] = b[k], a[i]
    best, teams = try(order)
  end
  table.sort(teams, function(x, y) return x.group < y.group end)
  for t, team in ipairs(teams) do for _, task in ipairs(team) do task.team = t end end
  return teams
end

-- someone joined or left after the teams were made: keep everyone where they are, and only place the new ones
function A.reconcile(teams, players)
  local now, placed, new, changed = {}, {}, {}, false
  for _, p in ipairs(players) do now[p.name] = p end
  for _, team in ipairs(teams) do for _, task in ipairs(team) do
    for i = #task.players, 1, -1 do
      local p = now[task.players[i].name]
      -- the raid leader moved them: then they belong to that group now
      if p and (not team.group or p.group == team.group) then task.players[i] = p; placed[p.name] = true else table.remove(task.players, i); changed = true end
    end
  end end
  local function own(p) for _, team in ipairs(teams) do if team.group and team.group == p.group then return team end end end
  for _, p in ipairs(players) do
    if not placed[p.name] then
      local best, bv
      local mine = own(p)
      for _, team in ipairs(teams) do if not mine or team == mine then for _, task in ipairs(team) do
        local v = (task.n - #task.players) / task.n + fit(p, task.trait) * 0.05 + (#task.players == 0 and 1 or 0)
        if A.isHealer(p) then v = task.heal and v + 0.5 or v - 1 end
        if not bv or v > bv then best, bv = task, v end
      end end end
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

-- "GROUP 2" when the team is a raid group, which everybody can look up; else "TEAM 2", and the names have to be said.
function A.label(teams, t) return teams[t].group and "GROUP " .. teams[t].group or "TEAM " .. t end

local function names(list, short)
  local out = {} for i, p in ipairs(list) do out[i] = short[p.name] or p.name end
  local last = table.remove(out)
  return #out > 0 and table.concat(out, ", ") .. " and " .. last or last
end

-- One line per job: who, then what to do.
--   GROUP 1: take Lumber Mill and defend it.
--   GROUP 3, Anna: take Stables and stay there to defend it.
--   GROUP 3, everyone else: help the base that is attacked.
-- your own orders go out as you typed them. quiet = players your own plan has no order for.
local function said(task) return task.exact and task.text or task.text .. "." end
function A.lines(teams, short)
  local out = {}
  for t, team in ipairs(teams) do
    local head, jobs, main, quiet = A.label(teams, t), {}, nil, false
    for _, task in ipairs(team) do if task.quiet and #task.players > 0 then quiet = true end end
    for _, task in ipairs(team) do if #task.players > 0 and not task.quiet then
      jobs[#jobs + 1] = task
      if team.group and not quiet and #task.players > 2 and (not main or #task.players > #main.players) then main = task end
    end end
    for _, task in ipairs(jobs) do if task ~= main or #jobs == 1 then
      out[#out + 1] = head .. ((#jobs > 1 or quiet) and team.group and ", " .. names(task.players, short) or team.group and "" or " (" .. names(task.players, short) .. ")") .. ": " .. said(task)
    end end
    if main and #jobs > 1 then out[#out + 1] = head .. ", everyone else: " .. said(main) end
  end
  return out
end

-- Lines that go out with one click: { { line, line }, ... }. A macro holds 255 characters, prefix is what each line costs.
function A.pack(lines, prefix, max)
  local out, left = {}, 0
  for _, line in ipairs(lines) do
    if prefix + #line > max then line = line:sub(1, max - prefix - 3) .. "..." end
    local need = prefix + #line + 1
    if not out[1] or need > left then out[#out + 1] = {}; left = max + 1 end
    table.insert(out[#out], line); left = left - need
  end
  return out
end

function A.summary(plan, faction)
  if plan.custom then return "PLAN: " .. plan.goal end
  return "PLAN: " .. plan.goal:gsub("%%s", faction == "Alliance" and "Stables" or "Farm")
end

-- how to do a job that decides matches, with the names filled in. nil for the others.
local function detail(team, task, p, short)
  local text = task.tip
  if A.isHealer(p) and task.healTip ~= nil then text = task.healTip end   -- false: this tip is not for healers
  if not text then return end
  local carrier, healer
  for _, t in ipairs(team) do for _, q in ipairs(t.players) do
    if t.carrier then carrier = carrier or q elseif q ~= p and A.isHealer(q) then healer = healer or q end
  end end
  local function name(q, other) return q and (short[q.name] or q.name) or other end
  local fillIn = { carrier = name(carrier, "our carrier"), healer = name(healer, "a healer"), base = task.place or "the base" }
  return (text:gsub("{(%a+)}", fillIn))
end

-- What to tell each player in private: { { name, key, line, big, me } }, the jobs that matter most first. A whisper is
-- complete, also for somebody who read nothing in chat. big: one of the jobs that decide matches. key only changes when the
-- player's own job does, so nobody is told twice because someone else joined. say = the same as a short chat line. room(name) = how long the line may be.
function A.whispers(teams, short, room)
  local out = {}
  for t, team in ipairs(teams) do
    for _, task in ipairs(team) do
      for _, p in ipairs(task.quiet and {} or task.players) do
        local heals, with = A.isHealer(p), {}
        for _, q in ipairs(task.players) do if q ~= p then with[#with + 1] = q end end
        local how = detail(team, task, p, short)
        local head = "You are in " .. A.label(teams, t) .. ". "
        local job = how or "Your job: " .. task.text .. (task.exact and task.text:find("[%.!%?]$") and "" or ".") .. (heals and not task.exact and " You are a healer: stay behind the others and keep them alive." or "")
        local mates = #with == 0 and "" or (team.group and #with > 2) and " Stay with your group." or " You do this with " .. names(with, short) .. "."
        local line, max = nil, room(p.name)
        if how and task.exact then head, mates = "", "" end
        for _, try in ipairs({ head .. job .. mates, job .. mates, head .. job, job }) do if not line and #try <= max then line = try end end
        local rank = task.carrier and 1 or task.trait == "guard" and 2 or task.defend and 3 or heals and 4 or task.trait == "fast" and 5 or 6
        out[#out + 1] = { name = p.name, key = t .. ":" .. task.text, line = line or job:sub(1, max), big = how ~= nil, me = p.me,
          say = A.label(teams, t) .. (team.group and ", " .. names({ p }, short) or " (" .. names({ p }, short) .. ")") .. ": " .. said(task), rank = rank, i = #out }
      end
    end
  end
  table.sort(out, function(a, b) if a.rank ~= b.rank then return a.rank < b.rank end return a.i < b.i end)
  return out
end

-- where everyone should be so that the raid groups are the teams. Returns { [name] = group }, nil if a team is over five.
function A.raidGroups(teams)
  local out = {}
  for t, team in ipairs(teams) do
    local n = 0
    for _, task in ipairs(team) do for _, p in ipairs(task.players) do out[p.name] = team.group or t; n = n + 1 end end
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
