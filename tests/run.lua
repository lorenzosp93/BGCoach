-- lua5.1 tests/run.lua   (from the repository root), or sh tests/all.sh for the same in parallel
local out = io.write
dofile("tests/wow.lua")
local ns = {}
for line in io.lines("BGCoach/BGCoach.toc") do if line:match("%.lua$") then assert(loadfile("BGCoach/" .. line))("BGCoach", ns) end end
local R, A, S, P, St, Pn, T, G = ns.Rules, ns.Assign, ns.Strategy, ns.Plays, ns.State, ns.Panel, ns.Teams, ns.Group
local n, bad = 0, 0
local function ok(v, what) n = n + 1 if not v then bad = bad + 1; out("FAIL ", what, "\n", debug.traceback("", 2):match("run.lua:%d+") or "", "\n") end end
local function eq(a, b, what) ok(a == b, what .. ": got " .. tostring(a) .. ", want " .. tostring(b)) end
math.randomseed(7)
-- tests/all.sh runs the slow loops beside the rest: PART=copies, PART=advice and PART=rest. Without PART everything runs.
local PART = os.getenv("PART")
local function part(name) return not PART or PART == name end
local pick = function(t) return t[math.random(#t)] end
local CL = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
local function people(k, roles)
  local t = {}
  for i = 1, k do
    local c = pick(CL)
    t[i] = { name = "Longername" .. string.char(64 + i) .. " Surnamelong" .. i, class = c, me = i == 1,
      role = roles and (({ PRIEST = "HEALER", DRUID = pick { "HEALER", "TANK" }, PALADIN = pick { "HEALER", "DAMAGER" }, SHAMAN = pick { "HEALER", "DAMAGER" }, WARRIOR = "TANK" })[c] or "DAMAGER") or nil }
  end
  return t
end

-- The same message in jargon: same lines, groups, names and times, never longer.
local used, shown = {}, {}
local function jargon(text, names)
  if shown[text] then return end
  local t = text
  for i, x in ipairs(P.JARGON) do local k; t, k = t:gsub(x[1], x[2]); if k > 0 then used[i] = true end end
  eq(P.word(text, true), t, "word"); eq(P.word(text, false), text, "plain")
  local function marks(y) local m = {} for _, l in ipairs { "\n", "GROUP %d", "TEAM %d", "%d+:%d%d", "NameX%u+" } do for z in y:gmatch(l) do m[z] = (m[z] or 0) + 1 end end return m end
  local a, b = marks(text), marks(t)
  for k, v in pairs(a) do ok(k:find("NameX") and b[k] or b[k] == v, "lost '" .. k .. "' in: " .. t) end
  ok(#t <= #text, "longer: " .. t); ok(not t:find("%%"), "pattern left: " .. t)
  shown[text] = t
end
-- texts: what a stranger has to understand in the middle of a fight. At most three short lines, no slang, and one click
-- must be able to send it (255 characters, /bgcecho is the longest command).
local SLANG = { "peel", "float", "roam", "trickl", "EFC", "FC", "cap", "caps", "LM", "BS", "GM", "ST", "efc", "rez", "mid", "INC +", "poke", "tag", "//", ">", "+" }
local function clear(text, what, calls)
  local lines, size = 0, 0
  for l in (text .. "\n"):gmatch("(.-)\n") do lines = lines + 1; size = size + 10 + #l; ok(#l <= 125, what .. ": line of " .. #l .. ": " .. l); ok(l:find("[%.!%d]$") or calls or l:find("%]$"), what .. ": no end: " .. l) end
  ok(lines <= 3, what .. ": " .. lines .. " lines"); ok(size - 1 <= 255, what .. ": too long for one click: " .. text)
  for _, w in ipairs(SLANG) do ok(not (" " .. text .. " "):find("[%s%p]" .. w:gsub("%p", "%%%0") .. "[%s%p]"), what .. ": slang '" .. w .. "': " .. text) end
end
for bg, list in pairs(P) do if type(list) == "table" and list[1] and list[1].id then
  ok(#list <= 12, bg .. " has more plays than buttons")
  for _, p in ipairs(list) do if p.id ~= "open" then clear(p.text, bg .. " " .. p.id); jargon(p.text) end end
end end
for bg, rows in pairs(P.calls) do local c = 0; ok(#rows <= 5, "rows") for _, r in ipairs(rows) do for _, x in ipairs(r) do c = c + 1; clear(x.text, "call", true); jargon(x.text) end end ok(c <= 25, bg .. " calls " .. c) end

-- scoring
eq(({ R.project("AB", { us = 0, them = 0, ob = 3, tb = 2 }) })[2], 1200, "3 bases win in 20 minutes")
eq(R.need("AB", { us = 400, them = 1400, ob = 2, tb = 3 }), 4, "need four")
eq(R.need("DI", { us = 1000, them = 1100, ob = 2, tb = 2 }), 3, "need three")
eq(({ R.project("DI", { us = 0, them = 1000, ob = 3, tb = 0, pending = { { side = "us", left = 10 } } }) })[1], "us", "fourth base turning wins")
ok(({ R.project("DI", { us = 0, them = 0, ob = 4, tb = 0 }) })[2] == 80, "four bases: 80 s")

-- assignment: everyone placed once, for every plan, size, faction
for bg, plans in pairs(P.openers) do for _, plan in ipairs(plans) do for size = 3, R[bg].size do for rep = 1, 12 do
  local f = pick { "Alliance", "Horde" }
  local pl = people(size, rep % 2 == 0)
  local teams, rest = A.build(plan, pl, f)
  local seen, count = {}, 0
  for _, t in ipairs(teams) do for _, task in ipairs(t) do
    ok(#task.players <= task.n, "over-full task"); ok(not task.text:find("%%"), "unfilled text")
    for _, p in ipairs(task.players) do ok(not seen[p.name], "twice"); seen[p.name] = true; count = count + 1 end
  end end
  eq(count, size, bg .. "/" .. plan.name .. " size " .. size .. " placed"); eq(#rest, 0, "left over")
  if size == R[bg].size then ok(A.raidGroups(teams), bg .. "/" .. plan.name .. " fits raid groups") end
  local short = A.shortNames(pl)
  for _, l in ipairs(A.pack(A.lines(teams, short), 4, 255)) do local sum = -1 for _, x in ipairs(l) do sum = sum + 5 + #x end; ok(sum <= 255, "click length " .. sum) end
  local full = {}; local function room(name) return 255 - #name - 4 end
  local w = A.whispers(teams, short, room)
  eq(#w, size, "a whisper for everyone")
  for _, x in ipairs(w) do
    ok(#x.line <= room(x.name), "whisper length"); ok(x.line:find("[%.!]$") and x.line:find("Your job: "), "whole sentences: " .. x.line); ok(not x.line:find("[{}]"), "filled in: " .. x.line)
    full[#full + 1] = x.name
  end
  clear(A.summary(plan, f) .. T.NOTE, "summary " .. plan.name)
  table.remove(pl, 2); pl[#pl + 1] = { name = "Newbie Late", class = "PRIEST" }
  local ch, new = A.reconcile(teams, pl)
  ok(ch and #new == 1 and new[1].p.name == "Newbie Late", "reconcile places the new player")
end end end end

-- raid groups as teams: everyone stays in their own group, every job that matters is there, and only the leader moves people
local function count(teams, what) local k = 0 for _, t in ipairs(teams) do for _, task in ipairs(t) do if what(task) then k = k + #task.players end end end return k end
local moved, tried = 0, 0
for bg, plans in pairs(P.openers) do for _, plan in ipairs(plans) do for size = 3, R[bg].size do for rep = 1, 6 do
  local pl, left, g = people(size, rep % 2 == 0), size, 0
  local i = 1
  while left > 0 do g = g + 1; local k = rep <= 3 and math.min(5, left) or math.min(left, math.random(2, 5)); for _ = 1, k do pl[i].group = g; i = i + 1 end left = left - k end
  for _, move in ipairs { false, true } do
    local teams = A.parties(plan, pl, "Horde", move)
    if g > #plan.teams(size, "Horde") then ok(not teams, "too many groups")
    else
      local seen, sizes = 0, {}
      for _, t in ipairs(teams) do for _, task in ipairs(t) do
        eq(#task.players, task.n, bg .. "/" .. plan.name .. " " .. size .. " job filled")
        for _, p in ipairs(task.players) do seen = seen + 1; sizes[t.group] = (sizes[t.group] or 0) + 1; if move then if p.group ~= t.group then moved = moved + 1 end else eq(p.group, t.group, "stays in the party") end end
      end end
      if move then tried = tried + size end
      eq(seen, size, "everyone has a job")
      for k, n in pairs(sizes) do local have = 0 for _, p in ipairs(pl) do if p.group == k then have = have + 1 end end eq(n, have, "groups keep their size") end
      if size >= 6 then
        local want = plan.teams(size, "Horde")
        for _, t in ipairs(want) do for _, task in ipairs(t) do task.players = {} for k = 1, task.n do task.players[k] = k end end end
        for _, kind in ipairs { "guard" } do eq(count(teams, function(x) return x.trait == kind end), count(want, function(x) return x.trait == kind end), plan.name .. " " .. size .. " " .. kind) end
        eq(count(teams, function(x) return x.carrier end), count(want, function(x) return x.carrier end), plan.name .. " carrier")
      end
      for _, l in ipairs(A.lines(teams, A.shortNames(pl))) do ok(l:find("^GROUP %d"), "says the group: " .. l); ok(#l <= 150, "short line: " .. l) end
    end
  end
end end end end
out(string.format("raid leader moves %d%% of the players in random groups\n", moved / tried * 100))
do -- a good premade is left alone; a group without its healer gets one
  local pl, c = {}, { "PRIEST", "WARRIOR", "MAGE", "WARLOCK", "HUNTER", "PALADIN", "WARRIOR", "MAGE", "WARLOCK", "HUNTER", "SHAMAN", "ROGUE", "DRUID", "HUNTER", "MAGE" }
  for i, x in ipairs(c) do pl[i] = { name = "P" .. string.char(64 + i), class = x, group = math.ceil(i / 5), role = (i % 5 == 1) and "HEALER" or x == "WARRIOR" and "TANK" or "DAMAGER" } end
  local function away(t) local k = 0 for _, team in ipairs(t) do for _, task in ipairs(team) do for _, p in ipairs(task.players) do if p.group ~= team.group then k = k + 1 end end end end return k end
  eq(away(A.parties(P.openers.AB[1], pl, "Alliance", true)), 0, "nobody moves")
  pl[1].group, pl[7].group = 2, 1
  local t = A.parties(P.openers.AB[1], pl, "Alliance", true); eq(away(t), 2, "one swap repairs it")
  for _, l in ipairs(A.lines(t, {})) do out("  ", l, "\n") end
end

-- every plan, line and whisper in jargon
for bg, plans in pairs(P.openers) do for _, plan in ipairs(plans) do for _, f in ipairs { "Alliance", "Horde" } do for rep = 1, 20 do
  local pl = people(R[bg].size, true); for i, p in ipairs(pl) do p.name, p.group = "NameX" .. string.char(64 + i), math.ceil(i / 5) end
  local t = A.parties(plan, pl, f); jargon(A.summary(plan, f))
  for _, l in ipairs(A.lines(t, {})) do jargon(l) end
  for _, x in ipairs(A.whispers(t, {}, function() return 220 end)) do jargon(x.line) end
end end end end

-- two copies must make the same teams, whatever order the raid comes in
if part("copies") then for bg, plans in pairs(P.openers) do for _, plan in ipairs(plans) do for _ = 1, 40 do
  local pl = people(R[bg].size, true)
  local function text(t) return table.concat(A.lines(t, {}), ";") end
  local one = text(A.build(plan, pl, "Horde"))
  for i = #pl, 2, -1 do local k = math.random(i); pl[i], pl[k] = pl[k], pl[i] end
  eq(text(A.build(plan, pl, "Horde")), one, "same teams on every copy")
  for i, p in ipairs(pl) do p.group = (i - 1) % math.ceil(#pl / 5) + 1 end
  local two = text(A.parties(plan, pl, "Horde", true))
  for i = #pl, 2, -1 do local k = math.random(i); pl[i], pl[k] = pl[k], pl[i] end
  eq(text(A.parties(plan, pl, "Horde", true)), two, "same groups on every copy")
end end end end

-- healers are spread and no healer sits alone at home when it can be avoided
do
  local pl = {}
  for i, c in ipairs { "PRIEST", "PRIEST", "PALADIN", "DRUID", "WARRIOR", "WARRIOR", "HUNTER", "ROGUE", "ROGUE", "MAGE", "WARLOCK", "HUNTER", "MAGE", "SHAMAN", "DRUID" } do pl[i] = { name = "P" .. i, class = c, role = i <= 4 and "HEALER" or i == 15 and "TANK" or "DAMAGER" } end
  local t = A.build(P.openers.AB[1], pl, "Alliance")
  local function h(team) local k = 0 for _, task in ipairs(team) do for _, p in ipairs(task.players) do if A.isHealer(p) then k = k + 1 end end end return k end
  ok(h(t[1]) >= 1 and h(t[2]) >= 1, "healers in both big teams")
  ok(not A.isHealer(t[3][1].players[1]), "guard is no healer")
  ok(({ ROGUE = 1, DRUID = 1 })[t[3][2].players[1].class], "sneak team is stealthy")
  local w = A.build(P.openers.WSG[1], { unpack(pl, 1, 10) }, "Horde")
  ok(({ WARRIOR = 1, PALADIN = 1, DRUID = 1 })[w[2][1].players[1].class], "carrier is tough")
end

-- random situations: always something useful to say, always sendable
local function base() local r = math.random(5); if r == 1 then return { known = true } end
  if r == 2 then return { known = true, owner = "us" } elseif r == 3 then return { known = true, owner = "them" } end
  local a = pick { "us", "them" }; return { known = true, attacker = a, was = pick { a == "us" and "them" or "us", nil }, left = pick { math.random(60), nil } } end
local plays = {}
if part("advice") then for i = 1, 20000 do
  local bg = pick { "AB", "DI", "WSG" }
  local s = { bg = bg, faction = pick { "Alliance", "Horde" }, phase = "live", elapsed = pick { 20, 60, 200, 900 }, max = R[bg].max, readable = true }
  if bg == "WSG" then
    s.us, s.them, s.ours, s.theirs, s.wave = math.random(0, 2), math.random(0, 2), pick { "home", "taken", "dropped" }, pick { "home", "taken", "dropped" }, 12
    if s.ours == "taken" and s.theirs == "taken" then s.bothSince = math.random(300) end
    if i % 9 == 0 then s.flagDown = 8 end
  else
    s.us, s.them, s.bases, s.pending, s.ob, s.tb = math.random(0, 1999), math.random(0, 1999), {}, {}, 0, 0
    for _, k in ipairs(R[bg].keys) do local b = base(); s.bases[k] = b
      if b.owner == "us" then s.ob = s.ob + 1 elseif b.owner then s.tb = s.tb + 1 end
      if b.attacker then table.insert(s.pending, { side = b.attacker, left = b.left or 30 }) end end
    if bg == "DI" then s.carrier = pick { "us", "them", "none" }; if s.carrier == "none" then s.carrier = nil; s.flagDown = pick { 10, nil } end end
  end
  if i % 2 == 0 then local pl = people(R[bg].size, true); if i % 4 == 0 then for k, p in ipairs(pl) do p.group = math.ceil(k / 5) end end s.teams = A.parties(pick(P.openers[bg]), pl, s.faction) or A.build(pick(P.openers[bg]), pl, s.faction); s.short = A.shortNames(pl) end
  local good, list = pcall(S.advise, s)
  if good and i % 4 ~= 2 then for _, a in ipairs(list) do jargon(a.msg) end end
  ok(good, "advise: " .. tostring(list))
  if good then
    ok(#list > 0, "no advice for " .. bg .. " " .. tostring(s.us) .. " " .. tostring(s.ob) .. ":" .. tostring(s.tb))
    for _, a in ipairs(list) do
      plays[bg .. a.play] = true
      ok(a.why and #a.why <= 170, bg .. " " .. a.play .. " why " .. #a.why .. ": " .. a.why)
      if i % 4 ~= 2 then clear(a.msg, bg .. " " .. a.play) else ok(#ns.macro(a.msg) <= 255, "one click: " .. a.msg) end   -- i % 4 == 2: teams with names
      local has for _, p in ipairs(P[bg]) do has = has or p.id == a.play end; ok(has, "no button for " .. a.play)
    end
  end
end end

-- particular situations
local function B(o, a, w, l) return { owner = o, attacker = a, was = w, left = l, known = true } end
local function top(s) s.phase = s.phase or "live"; s.max = s.max or R[s.bg].max; s.elapsed = s.elapsed or 500; s.pending = s.pending or {}; s.faction = s.faction or "Alliance"; return S.advise(s)[1] end
local U, E = B("us"), B("them")
eq(top { bg = "AB", us = 500, them = 500, ob = 0, tb = 5, bases = { ST = E, LM = E, BS = E, GM = E, FARM = E } }.play, "tag", "five-capped")
local a = top { bg = "AB", us = 500, them = 700, ob = 2, tb = 3, bases = { ST = U, LM = E, BS = E, GM = U, FARM = E } }
eq(a.play .. a.target, "pushLM", "one short: push")
a = top { bg = "AB", us = 700, them = 500, ob = 2, tb = 2, bases = { ST = U, LM = U, BS = B(nil, "them", "us", 40), GM = E, FARM = E }, pending = { { side = "them", left = 40 } } }
eq(a.play .. a.target, "retakeBS", "click it back")
ok(top { bg = "AB", us = 700, them = 500, ob = 2, tb = 2, bases = { ST = U, LM = U, BS = B(nil, "them", "us", 5), GM = E, FARM = E }, pending = { { side = "them", left = 5 } } }.play ~= "retake", "too late to click it back")
eq(top { bg = "AB", us = 1900, them = 1000, ob = 3, tb = 2, bases = { ST = U, LM = U, BS = U, GM = E, FARM = E } }.play, "close", "close it out")
eq(top { bg = "AB", us = 900, them = 500, ob = 3, tb = 2, bases = { ST = U, LM = U, BS = U, GM = E, FARM = E } }.play, "hold", "hold three")
local d2 = function(x) x.bg = "DI"; x.bases = x.bases or { COVE = U, TOW = U, CAMP = E, RUIN = E }; x.ob = x.ob or 2; x.tb = x.tb or 2; return top(x) end
eq(d2 { us = 600, them = 600 }.play, "flag", "2-2: the flag")
eq(d2 { us = 600, them = 600, carrier = "us" }.play, "escort", "escort")
eq(d2 { us = 1920, them = 600, carrier = "us" }.title, "THIS CAP WINS", "winning flag")
eq(d2 { us = 600, them = 1920, carrier = "them" }.title, "KILL THE CARRIER OR LOSE", "losing flag")
eq(d2 { us = 600, them = 600, ob = 0, tb = 4, carrier = "us", bases = { COVE = E, TOW = E, CAMP = E, RUIN = E } }.play, "tag", "four-capped beats the flag")
eq(d2 { us = 600, them = 600, ob = 4, tb = 0, bases = { COVE = U, TOW = U, CAMP = U, RUIN = U } }.play, "fourth", "hold four")
eq(d2 { us = 600, them = 600, ob = 0, tb = 3, bases = { COVE = B(nil, "them", "us", 30), TOW = E, CAMP = E, RUIN = E }, pending = { { side = "them", left = 30 } } }.play, "last", "last base")
local function w(x) x.bg = "WSG"; return top(x) end
eq(w { us = 0, them = 0, ours = "taken", theirs = "home" }.play, "chase", "chase")
eq(w { us = 0, them = 0, ours = "home", theirs = "taken" }.play, "cap", "cap")
eq(w { us = 0, them = 0, ours = "taken", theirs = "taken", bothSince = 30 }.play, "stand", "stand-off")
eq(w { us = 0, them = 0, ours = "taken", theirs = "taken", bothSince = 200 }.play, "wave", "long stand-off")
eq(w { us = 0, them = 0, ours = "dropped", theirs = "taken" }.play, "return", "return")
eq(w { us = 0, them = 2, ours = "home", theirs = "home" }.play, "def", "0-2 defend")

if part("advice") then for i, x in ipairs(P.JARGON) do ok(used[i], "jargon never used: " .. x[1]) end end
if os.getenv("JARGON") then local l = {} for a, b in pairs(shown) do l[#l + 1] = (b:gsub("\n", " / "):gsub("%d+:%d%d", "T"):gsub("NameX%u", "N")) end table.sort(l); local last for _, x in ipairs(l) do if x ~= last then out("J ", x, "\n") end last = x end end
local unused = {} for bg, list in pairs({ AB = P.AB, DI = P.DI, WSG = P.WSG }) do for _, p in ipairs(list) do if not plays[bg .. p.id] then unused[#unused + 1] = bg .. ":" .. p.id end end end
if part("advice") then out("plays the advisor never picked in 20000 random situations: ", #unused == 0 and "none" or table.concat(unused, ", "), "\n") end
if PART and PART ~= "rest" then out(string.format("%d checks, %d failed\n", n, bad)); os.exit(bad == 0 and 0 or 1) end

-- ------------------------------------------------------------ in the "game"
local function raid(k)
  sim.units = {}
  for i = 1, k do sim.units[i] = { first = "Name" .. string.char(64 + i), last = "Sur" .. i, class = CL[(i - 1) % 9 + 1], role = i % 4 == 1 and "HEALER" or "DAMAGER", group = math.ceil(i / 5), friend = true, level = 60 } end
end
local function noErrors(what) ok(not ns.db.errors, what .. ": " .. tostring(ns.db.errors and ns.db.errors[1])); ns.db.errors = nil; ok(not ns.db.blocked, what .. " blocked") end
sim.fire("ADDON_LOADED", "BGCoach"); sim.fire("PLAYER_LOGIN"); noErrors("login")
ok(not BGCoachPanel.shown, "hidden in the open world")
local function icons(k, total) local t = {} for i = 1, total do t[i] = { iconState = i <= k and 2 or 0, state2Tooltip = "base" .. i } end return t end

raid(15); sim.zone, sim.match, sim.faction = 529, 2, "Alliance"
sim.widgets[7467] = { leftBarValue = 0, rightBarValue = 0, leftBarMax = 2000 }; sim.widgets[1645] = { leftIcons = icons(0, 5), rightIcons = icons(0, 5) }
sim.poi = { [1] = 16, [2] = 21, [3] = 26, [4] = 31, [5] = 36 }
sim.fire("PLAYER_ENTERING_WORLD"); sim.fire("START_TIMER", 0, 40, 60); sim.advance(1); noErrors("enter AB")
ok(BGCoachPanel.shown, "shown in AB")
ok(BGCoachSend.attr.macrotext:find("^/i PLAN: We hold Stables, Lumber Mill and Blacksmith"), "the plan goes first: " .. BGCoachSend.attr.macrotext)
sim.click(BGCoachSend)
ok(BGCoachSend.attr.macrotext:find("^/i GROUP 1[^\n]+%.\n/i GROUP [^\n]+%."), "then the teams in chat: " .. BGCoachSend.attr.macrotext)
for _ = 1, 5 do if BGCoachSend.attr.macrotext:find("^/i ") then sim.click(BGCoachSend) end end
ok(BGCoachSend.attr.macrotext:find("^/w Name%u Sur%d+ You are in GROUP %d%. Your job: guard Stables%."), "then the details, the guard first: " .. BGCoachSend.attr.macrotext)
local clicks = 0
while BGCoachSend.attr.macrotext ~= "" and clicks < 30 do sim.click(BGCoachSend); clicks = clicks + 1 end
local told = {} for _, l in ipairs(sim.sent) do local who = l:match("^/w (%S+ %S+) ") if who then ok(not told[who], who .. " told twice"); told[who] = true end end
local c = 0 for _ in pairs(told) do c = c + 1 end
eq(c, 3, "a guard and two for GM"); ok(not told["NameA Sur1"], "not whispering myself")
out("clicks for 15 players, plan included: ", #sim.sent - 1, "\n"); ok(BGCoachSend.tag.text_:find("^All sent"), "says it is done: " .. BGCoachSend.tag.text_)
noErrors("prep")

-- the match runs; a base is clicked in combat
sim.match, sim.elapsed = 3, 300
sim.widgets[7467] = { leftBarValue = 500, rightBarValue = 420, leftBarMax = 2000 }; sim.widgets[1645] = { leftIcons = icons(3, 5), rightIcons = icons(2, 5) }
sim.poi = { [1] = 20, [2] = 23, [3] = 28, [4] = 35, [5] = 38 }
sim.advance(8); eq(Pn.top.play, "hold", "3:2 ahead")
ok(BGCoachSend.attr.macrotext:find("^/i We win with 3 bases in %d+:%d%d%. Everyone: stay at our bases%.\n/i "), BGCoachSend.attr.macrotext)
sim.setCombat(true)
sim.poi[3] = 29; sim.widgets[1645].leftIcons = icons(2, 5); sim.fire("AREA_POIS_UPDATED"); sim.advance(3)
eq(Pn.top.play, "retake", "retake in combat"); ok(BGCoachPlay3.glow.shown, "RETAKE lights up"); ok(BGCoachPlay3.attr.macrotext:find("^/i Everyone close by: recap our base!"), "its line is ready")
sim.click(BGCoachPlay3); sim.advance(1); ok(not BGCoachPlay3.glow.shown, "quiet after it was sent")
SlashCmdList.BGCOACH("calls"); SlashCmdList.BGCOACH("group"); SlashCmdList.BGCOACH("teams"); SlashCmdList.BGCOACH("teams")
noErrors("combat")
sim.setCombat(false); sim.advance(1); SlashCmdList.BGCOACH("calls"); noErrors("after combat")
eq(math.floor(St.read().bases.BS.left or 0), 55, "capture timer")

-- a push names a team, and a late joiner is told his job
sim.poi[3] = 30; sim.widgets[1645] = { leftIcons = icons(2, 5), rightIcons = icons(3, 5) }; sim.widgets[7467].rightBarValue = 900; sim.advance(8)
eq(Pn.top.play, "push", "push when behind"); ok(BGCoachSend.attr.macrotext:find("^/i GROUP %d: attack [%a ]+ together and take it%.\n/i Everyone else"), "names a team: " .. BGCoachSend.attr.macrotext)
sim.click(BGCoachSend)
table.remove(sim.units, 5); sim.units[15] = { first = "Late", last = "Comer", class = "MAGE", level = 60, group = 1 }
sim.fire("GROUP_ROSTER_UPDATE"); sim.advance(2)
ok(BGCoachSend.attr.macrotext:find("^/w Late Comer You are in GROUP %d%. Your job: "), "late joiner: " .. BGCoachSend.attr.macrotext)
sim.click(BGCoachSend); sim.advance(1); ok(not BGCoachSend.attr.macrotext:find("/w"), "only the new one")
noErrors("live AB")

-- raid groups
sim.leader = true
do -- healers all in one group: put in place before the gates open, and no group is named before that is done
  local function scene() sim.match, sim.moves = 2, 0; for i, u in ipairs(sim.units) do u.group = math.ceil(i / 5); u.role = i <= 4 and "HEALER" or "DAMAGER"; u.class = i <= 4 and "PRIEST" or u.class end; T.reset(); sim.advance(1) end
  local set, swap = SetRaidSubgroup, SwapRaidSubgroup
  scene(); ok(sim.moves > 0 and sim.moves <= 6, "arranged by itself: " .. sim.moves); ok(T.settled() and not T.sorting, "settled")
  sim.click(BGCoachSend); ok(BGCoachSend.attr.macrotext:find("^/i GROUP 1"), "then the groups")
  for _, l in ipairs(A.lines(T.teams, T.short)) do for k, u in ipairs(sim.units) do if l:find("GROUP %d, [^:]*" .. u.first .. "[ ,:]") then eq(tonumber(l:match("GROUP (%d)")), u.group, "the right group number") end end end
  SetRaidSubgroup, SwapRaidSubgroup = function() sim.moves = sim.moves + 1 end, function() sim.moves = sim.moves + 1 end      -- the game ignores it
  scene(); sim.click(BGCoachSend); eq(BGCoachSend.attr.macrotext, "", "waits while moving"); ok(BGCoachSend.tag.text_:find("^Moving"), BGCoachSend.tag.text_)
  sim.advance(6); ok(T.stuck and T.settled(), "gave up, and uses the groups as they are"); ok(BGCoachSend.attr.macrotext:find("^/i GROUP 1"), "goes on"); eq(sim.moves, 1, "tried once")
  SetRaidSubgroup, SwapRaidSubgroup = set, swap
  ns.db.arrange = false; scene(); eq(sim.moves, 0, "can be turned off"); ok(T.settled(), "groups as they are"); T.sort(); ok(sim.moves > 0 and T.settled(), "the button still does it"); ns.db.arrange = true
  sim.leader = false; scene(); eq(sim.moves, 0, "not without being leader")
  local a, b = T.teams[1][1], T.teams[2][1]; T.toggle(); local x = a.players[1]; T.click({ player = x, task = a }, "LeftButton"); T.click({ player = b.players[1], task = b }, "LeftButton"); eq(a.players[1], x, "no swap across groups"); T.toggle()
  sim.leader = true; scene(); a, b = T.teams[1][1], T.teams[2][1]; local y = b.players[1]; x = a.players[1]; T.toggle()
  T.click({ player = x, task = a }, "LeftButton"); T.click({ player = y, task = b }, "LeftButton"); T.toggle(); sim.advance(2)
  local function groupOf(p) for _, u in ipairs(sim.units) do if u.first .. " " .. u.last == p.name then return u.group end end end
  eq(groupOf(x), T.teams[2].group, "the leader's swap moves them too"); eq(groupOf(y), T.teams[1].group, "both"); eq(T.teams[1][1].players[1].name, y.name, "and it stays that way")
  sim.leader = true; sim.match = 3; noErrors("arrange"); T.reset(); sim.advance(1)
end
T.rebuild(); T.sort()
local want, fine = A.raidGroups(T.teams), true
for i, u in ipairs(sim.units) do if (u.group or math.ceil(i / 5)) ~= want[u.first .. " " .. u.last] then fine = false end end
ok(fine, "raid sorted into teams in " .. tostring(sim.moves) .. " moves"); noErrors("sort")

-- hidden values must not break anything
sim.widgets[7467].leftBarValue = sim.secret; sim.advance(1); noErrors("secret score")

-- Darkspear: icons, carrier, flag capture
sim.zone, sim.elapsed, sim.faction = 2997, 300, "Horde"
local function row(k, flag) local t = icons(k, 4); t[5] = { iconState = flag and 1 or 0, state2Tooltip = "" } return t end
sim.widgets[7467] = { leftBarValue = 600, rightBarValue = 640, leftBarMax = 2000 }; sim.widgets[7860] = { leftIcons = row(2), rightIcons = row(2) }
sim.poi = { [8768] = 35, [8771] = 216, [8772] = 153, [8773] = 148 }
sim.fire("PLAYER_ENTERING_WORLD"); sim.advance(1)
local s = St.read()
eq(s.bases.CAMP.owner .. s.bases.RUIN.owner .. s.bases.TOW.owner .. s.bases.COVE.owner, "ususthemthem", "Darkspear owners"); eq(s.us, 640, "our score on the right")
eq(Pn.top.play, "flag", "2:2 flag")
sim.widgets[7860].rightIcons = row(2, true); sim.advance(6); eq(Pn.top.play, "escort", "we carry it")
sim.widgets[7860].rightIcons = row(2); sim.widgets[7467].rightBarValue = 725; sim.advance(1)
ok((St.read().flagDown or 0) > 20, "flag respawn after a capture"); noErrors("DI")

-- Warsong
raid(10); sim.zone, sim.faction = 489, "Alliance"
sim.widgets[1891], sim.widgets[1892] = { text = "0/3", state = 1 }, { text = "1/3", state = 2 }
sim.fire("PLAYER_ENTERING_WORLD"); sim.advance(1); s = St.read()
eq(s.ours .. s.theirs .. s.us .. s.them, "takenhome01", "Horde carries our flag"); eq(Pn.top.play, "chase", "chase")
sim.widgets[1892].state = 1; sim.advance(2); eq(St.read().ours, "dropped", "drop seen"); sim.advance(8); eq(St.read().ours, "home", "back home")
sim.widgets[1891].state = 2; sim.advance(6); eq(Pn.top.play, "cap", "bring it home")
sim.widgets[1891] = { text = "1/3", state = 1 }; sim.advance(1); s = St.read(); ok(s.flagDown and s.theirs == "home", "captured, not dropped"); noErrors("WSG")
ns.db.brief = "chat"; sim.match = 2; T.restart(); T.sent = nil; sim.advance(1); sim.click(BGCoachSend)
ok(BGCoachSend.attr.macrotext:find("^/i GROUP 1: "), "chat mode: " .. BGCoachSend.attr.macrotext); sim.click(BGCoachSend); noErrors("chat mode"); ns.db.brief = "both"

-- combat in the prep phase, and a match that ends in combat
do
  sim.match = 2; sim.fire("PLAYER_ENTERING_WORLD"); ns.db.brief = "whisper"; T.restart(); sim.advance(1); sim.click(BGCoachSend)
  local who = BGCoachSend.attr.macrotext:match("^/w (%S+ %S+)"); ok(who, "a whisper is waiting")
  sim.setCombat(true); sim.advance(1); sim.click(BGCoachSend); ok(T.told[who], "sent in combat counts"); sim.advance(1)
  local n1 = 0 for _ in pairs(T.told) do n1 = n1 + 1 end
  sim.click(BGCoachSend); sim.advance(1); local n2 = 0 for _ in pairs(T.told) do n2 = n2 + 1 end
  eq(n2, n1, "the button is frozen: a second click tells the same people"); ns.db.brief = "both"
  sim.match = 5; sim.advance(1); sim.click(BGCoachSend); noErrors("match over in combat")
  sim.setCombat(false); sim.advance(1); eq(BGCoachSend.attr.macrotext, "", "nothing to send after the match"); sim.match = 3; noErrors("after the match")
end

-- every key has a name, a line in Bindings.xml and a button
do
  local file, listed = io.open("BGCoach/Bindings.xml"), {}
  for b in file:read("*a"):gmatch('<Binding name="([^"]+)"') do listed[b] = true; ok(_G["BINDING_NAME_" .. b], "no name for " .. b); ok(_G[b:match("CLICK (%w+):")], "no button for " .. b) end
  file:close()
  for k in pairs(_G) do local b = type(k) == "string" and k:match("^BINDING_NAME_(.+)"); if b then ok(listed[b], "not in Bindings.xml: " .. b) end end
end

-- the window as one button, closed, and back
do
  local full, mini, close, min, exp, key = BGCoachPanel, BGCoachMini, BGCoachClose, BGCoachMinimize, BGCoachExpand, BGCoachToggle
  local function is(f, m, what) eq(full.shown, f, what .. ": window"); eq(mini.shown, m, what .. ": small button") end
  raid(15); sim.zone, sim.match, sim.elapsed, sim.faction = 529, 2, 0, "Alliance"
  sim.widgets[7467] = { leftBarValue = 500, rightBarValue = 420, leftBarMax = 2000 }; sim.widgets[1645] = { leftIcons = icons(3, 5), rightIcons = icons(2, 5) }
  sim.poi = { [1] = 20, [2] = 23, [3] = 28, [4] = 35, [5] = 38 }
  sim.fire("PLAYER_ENTERING_WORLD"); sim.fire("START_TIMER", 0, 40, 60); sim.advance(1); is(true, false, "a match opens the window")
  sim.click(min); is(false, true, "minimized"); eq(ns.db.mini, true, "remembered")
  local k = 0
  while mini.attr.macrotext ~= "" and k < 20 do eq(mini.attr.macrotext, BGCoachSend.attr.macrotext, "same message"); ok(mini.lit, "asks for a click"); sim.click(mini); k = k + 1 end
  eq(k, 6, "the small button sends the plan, the teams and the jobs"); eq(mini.title.text_, "All sent", "done")
  sim.match, sim.elapsed = 3, 300; sim.advance(8)
  eq(mini.title.text_, Pn.top.title, "names the advice"); ok(mini.attr.macrotext:find("%d:%d%d"), "with a clock: " .. mini.attr.macrotext)
  -- a fight: no clock, and honest about what it sends
  local was = Pn.top.title
  sim.setCombat(true); sim.advance(1); ok(not mini.attr.macrotext:find("%d:%d%d"), "no clock in a fight: " .. mini.attr.macrotext); ok(mini.lit and mini.fits, "still the right advice")
  sim.click(mini); sim.advance(1); ok(not mini.lit, "sent in combat"); ok(mini.sub.text_:find("^Sent %ds ago"), mini.sub.text_)
  sim.poi[3] = 29; sim.widgets[1645].leftIcons = icons(2, 5); sim.fire("AREA_POIS_UPDATED"); sim.advance(6)
  eq(Pn.top.title, "RETAKE BS", "new advice"); eq(mini.title.text_, was, "the title is what a click sends"); ok(mini.sub.text_:find("Now: RETAKE BS"), mini.sub.text_); ok(not mini.lit, "not asking")
  local at = Pn.sentAt["retakeBS"]; sim.click(mini); eq(Pn.sentAt["retakeBS"], at, "a click on the old line does not count for the new one")
  sim.click(exp); is(true, false, "opened in combat"); ok(BGCoachPlay3.glow.shown, "the icon is lit"); sim.click(BGCoachPlay3); sim.click(min); is(false, true, "and back in combat")
  sim.key(key); is(true, false, "the key"); sim.key(key); is(false, true, "the key again")
  sim.click(exp); sim.click(close); is(false, false, "closed in combat"); sim.fire("GROUP_ROSTER_UPDATE"); sim.advance(2)
  sim.setCombat(false); sim.advance(1); sim.fire("GROUP_ROSTER_UPDATE"); is(false, false, "stays closed")
  ok(mini.attr.macrotext:find("^/i "), "keys keep working while it is closed")
  SlashCmdList.BGCOACH(""); is(true, false, "/bgc brings it back"); SlashCmdList.BGCOACH(""); is(false, true, "/bgc minimizes"); ok(not G.open, "no group builder in a match")
  sim.setCombat(true); SlashCmdList.BGCOACH(""); is(false, true, "/bgc waits in combat"); sim.setCombat(false); is(true, false, "and follows after it"); sim.click(min)
  noErrors("minimize")
  -- two people swapped after the teams went out: only those two hear about it
  T.toggle(); local a, b = T.teams[1][1], T.teams[2][1]
  local x = a.players[a.players[1].me and 2 or 1]; T.click({ player = x, task = a }, "LeftButton"); T.click({ player = b.players[1], task = b }, "LeftButton"); T.toggle()
  local who = {} for _, e in ipairs(T.outbox()) do for _, w in ipairs(e.who) do who[#who + 1] = w.name end end; eq(#who, 2, "a swap: two whispers"); noErrors("swap")
  sim.zone = nil; sim.fire("PLAYER_ENTERING_WORLD"); is(false, false, "out of the match"); sim.key(key); is(false, false, "the key does nothing there")
  sim.zone = 529; sim.fire("PLAYER_ENTERING_WORLD"); is(false, true, "the next match starts small"); sim.click(exp); sim.click(close)
  sim.zone = 489; sim.fire("PLAYER_ENTERING_WORLD"); is(true, false, "closing was for one match"); sim.zone = nil; sim.fire("PLAYER_ENTERING_WORLD")
  raid(1); SlashCmdList.BGCOACH("test ab"); sim.click(close); is(false, false, "closing a preview"); ok(not ns.testing, "ends it"); noErrors("close")
end

-- a premade, or a party among strangers
do
  local function enter(mine, all)
    sim.zone, sim.match = nil, 2; raid(mine); for i, u in ipairs(sim.units) do u.role = i % 5 == 1 and "HEALER" or "DAMAGER" end
    sim.fire("GROUP_ROSTER_UPDATE"); sim.fire("PLAYER_ENTERING_WORLD")
    local home = sim.units; raid(all); for i = 1, mine do sim.units[i] = home[i]; home[i].group = math.ceil(i / 5) end
    sim.zone = 489; sim.fire("GROUP_ROSTER_UPDATE"); sim.fire("PLAYER_ENTERING_WORLD"); sim.advance(1)
  end
  enter(10, 10); ok(T.premade(), "ten of ten"); ok(Pn.frame.head.text_:find("premade"), "the window says so")
  ok(BGCoachSend.attr.macrotext:find("^/i PLAN: win mid while our FC goes in%. %[BG Coach addon%]$"), "plan in jargon: " .. BGCoachSend.attr.macrotext)
  eq(BGCoachPlay2.line, P.word(P.WSG[2].text, true), "play buttons too"); ok(BGCoachCall1.line:find("^EFC"), "and callouts")
  sim.click(BGCoachSend); ok(BGCoachSend.attr.macrotext:find("GROUP %d: mid, stay grouped%."), "groups: " .. BGCoachSend.attr.macrotext)
  sim.fire("PLAYER_ENTERING_WORLD"); sim.fire("GROUP_ROSTER_UPDATE"); ok(T.premade(), "still after a reload")
  ns.db.wording = "strangers"; sim.advance(1); ok(not Pn.premade and BGCoachPlay2.line == P.WSG[2].text, "by hand: strangers"); ns.db.wording = "auto"
  enter(7, 10); ok(T.premade(), "seven of ten"); enter(5, 10); ok(not T.premade(), "a party of five is not a premade"); eq((T.mates()), 5, "five friends")
  enter(1, 10); ok(not T.premade(), "alone"); noErrors("premade")
  sim.zone = nil; raid(1); sim.fire("PLAYER_ENTERING_WORLD"); eq(next(ns.db.home), nil, "forgotten when alone")
end

-- the role check in /bgc dump: whatever the game answers, it ends and writes that down
do
  local Pr, after, queue = ns.Probe, C_Timer.After, {}
  local function flush(reply) for _ = 1, 60 do if #queue == 0 then break end if reply then reply() end local q = table.remove(queue, 1); sim.now = sim.now + (q and q[1] or 0); if q then q[2]() end end end
  C_Timer.After = function(t, f) queue[#queue + 1] = { t, f } end
  sim.zone = nil; raid(10); ns.db.roleCheck = nil
  SlashCmdList.BGCOACH("dump"); ok(Pr.busy, "runs"); flush(); ok(not Pr.busy, "ends without any of the functions"); eq(#ns.db.roleCheck[1].inspected, 0, "nobody to inspect")
  eq(ns.db.roleCheck[1].me.trees, "no talent functions", "says what is missing")
  local asked = {}
  CanInspect = function(u) return u ~= "raid2" end; NotifyInspect = function(u) asked[#asked + 1] = u end; local guid = UnitGUID; UnitGUID = function(u) return "G" .. u end
  C_SpecializationInfo = { GetInspectSpecialization = function() return 257 end, GetSpecialization = function() return 2 end, GetSpecializationInfo = function(i, inspect, _, u) return 255 + i, "Tree" .. i, "", 1, "HEALER", 1, inspect and 10 * i or i end }
  SlashCmdList.BGCOACH("dump"); SlashCmdList.BGCOACH("dump"); sim.fire("INSPECT_READY", "Gother"); ok(Pr.pending, "another player's answer is not ours")
  flush(function() if Pr.pending and #asked ~= 2 then sim.fire("INSPECT_READY", "G" .. asked[#asked]) end end)
  local c = ns.db.roleCheck[2]; eq(#ns.db.roleCheck, 2, "one at a time"); eq(#c.inspected, 5, "five at most"); eq(c.inspected[2].answer, "no answer", "goes on after silence"); eq(c.inspected[1].spec, "257", "spec")
  for _, u in ipairs(asked) do ok(u ~= "raid2", "only who may be inspected") end
  local pv = C_PvP; C_PvP = setmetatable({ GetScoreInfo = function(i) if i <= 3 then return { classToken = "PRIEST", faction = 0, talentSpec = sim.secret, roleAssigned = sim.secret } end end }, { __index = pv })
  C_SpecializationInfo.GetInspectSpecialization = function() return sim.secret end
  SlashCmdList.BGCOACH("dump"); flush(function() if Pr.pending then sim.fire("INSPECT_READY", sim.secret) end end)
  c = ns.db.roleCheck[3]; eq(c.inspected[1].spec, "hidden", "hidden is not missing"); eq(c.board.rows[3], "PRIEST team=0 spec=hidden role=hidden", "scoreboard")
  local function named(v) if type(v) == "table" then for k, x in pairs(v) do if named(x) then return true end end elseif type(v) == "string" then return v:find("Name%u") or v:find("Sur%d") end end
  ok(not named(ns.db.roleCheck), "no names"); for _ = 1, 9 do SlashCmdList.BGCOACH("dump"); flush() end; eq(#ns.db.roleCheck, 8, "keeps eight")
  C_PvP, C_SpecializationInfo, CanInspect, NotifyInspect, UnitGUID, C_Timer.After, ns.db.roleCheck = pv, nil, nil, nil, guid, after, nil; raid(1); noErrors("role check")
end

-- who heals: read from the talents, because the game marks everybody as damage
do
  local Ta = ns.Talents
  -- points to role
  local function t(...) local o = {} for i, v in ipairs { ... } do o[i] = { v[1], v[2] } end return o end
  eq(Ta.heals("PALADIN", t({ "Holy", 31 }, { "Protection", 20 }, { "Retribution", 0 })), true, "holy paladin")
  eq(Ta.heals("PALADIN", t({ "Holy", 11 }, { "Protection", 9 }, { "Retribution", 31 })), false, "retribution")
  eq(Ta.heals("PRIEST", t({ "Discipline", 20 }, { "Holy", 20 }, { "Shadow", 11 })), true, "two healing trees count together")
  eq(Ta.heals("PRIEST", t({ "Discipline", 14 }, { "Holy", 0 }, { "Shadow", 37 })), false, "shadow")
  eq(Ta.heals("DRUID", t({ "Restauration", 1 }, { "x", 1 }, { "y", 31 })), true, "another language: by position")
  eq(Ta.heals("DRUID", t({ "Restoration", 31 }, { "Feral Combat", 5 }, { "Balance", 9 })), true, "the name beats the position")
  eq(Ta.heals("SHAMAN", t({ "Elemental", 1 }, { "Enhancement", 0 }, { "Restoration", 2 })), nil, "too few points")
  eq(Ta.heals("DRUID", nil), nil, "unreadable"); eq(Ta.heals("ROGUE", nil), false, "rogues never heal")

  -- a few real PvP builds that are easy to get wrong: class, spec, split, heals?, talents
  for _, b in ipairs {
    { "DRUID", "balance", { 33, 0, 18 }, false, "16814=5 1223081=5 16845=3 16821=2 1223082=2 16819=2 1223083=1 5570=1 16909=5 16850=2 16880=1 408248=3 24858=1 17063=5 17069=5 17106=3 16833=3 1328621=1 18562=1" },
    { "DRUID", "restoration", { 21, 0, 30 }, true, "16814=4 1223081=5 16845=3 16821=2 1223082=2 16819=2 1223083=1 5570=1 16880=1 17063=5 17069=5 17106=3 16833=3 1328621=1 17111=3 18562=1 17116=1 1309631=3 17074=5" },
    { "PALADIN", "holy", { 31, 7, 13 }, true, "20205=5 20237=3 1310899=2 429144=1 20216=1 20210=5 1310904=2 426065=2 1328548=1 1311606=1 1328550=2 5923=5 1310911=1 20257=5 1224697=2 20101=5 20117=3 1311074=3 26022=2" },
    { "PALADIN", "shockadin", { 21, 0, 30 }, false, "20262=5 1310899=2 20224=5 429144=2 20216=1 1237268=2 1310904=2 1328548=1 1311606=1 20101=5 25956=2 20117=3 1311074=3 20375=1 26022=2 1311087=1 20111=3 1328370=1 20066=1 20049=3 1311084=5" },
    { "SHAMAN", "elemental", { 31, 4, 16 }, false, "16039=3 16035=5 16578=3 16038=3 16164=1 16086=2 29062=3 1222988=1 16120=1 408438=3 16089=5 16166=1 16255=4 16179=5 1223033=3 29187=1 16173=5 408510=1 16190=1" },
    { "PALADIN", "shockadin with most points in Holy", { 27, 0, 24 }, false, "20237=3 20205=5 1310899=2 429144=2 20210=5 20216=1 1310904=2 1311606=1 1310905=2 1237268=2 1328550=2 20101=5 25956=2 20117=3 9452=3 20375=1 26022=2 9799=2 1311087=1 20049=3 9453=2" },
  } do
    local class, spec, split, want = unpack(b)
    local o, sum = { heal = 0, hurt = 0 }, 0
    for i, v in ipairs(split) do o[i] = { ({ PALADIN = { "Holy", "Protection", "Retribution" }, PRIEST = { "Discipline", "Holy", "Shadow" }, DRUID = { "Balance", "Feral Combat", "Restoration" }, SHAMAN = { "Elemental", "Enhancement", "Restoration" } })[class][i], v } end
    for id, k in b[5]:gmatch("(%d+)=(%d)") do id, k = tonumber(id), tonumber(k); sum = sum + k; if Ta.HEAL[id] then o.heal = o.heal + k elseif Ta.HURT[id] then o.hurt = o.hurt + k end end
    local what = class .. " " .. spec .. " " .. table.concat(split, "/") .. ": healing " .. o.heal .. ", damage " .. o.hurt
    eq(Ta.heals(class, o), want, what); ok(math.abs(o.heal - o.hurt) >= 3, "clear enough, " .. what)
  end
  for id in pairs(Ta.HEAL) do ok(not Ta.HURT[id], "in both lists: " .. id) end

  -- the game: answers come later, the inspected talents belong to the last player asked
  local TREES = { PRIEST = { "Discipline", "Holy", "Shadow" }, PALADIN = { "Holy", "Protection", "Retribution" }, DRUID = { "Balance", "Feral Combat", "Restoration" }, SHAMAN = { "Elemental", "Enhancement", "Restoration" } }
  local ID, last, asked, silent, hide, guid = { PRIEST = 1, PALADIN = 2, DRUID = 3, SHAMAN = 4 }, nil, {}, {}, false, UnitGUID
  local function who(config) return config == -1 and last or config == 7 and sim.units[1] or nil end
  local function of(u) return sim.units[u == "player" and 1 or tonumber(u:match("%d+"))] end
  UnitGUID = function(u) return of(u) and "G" .. of(u).first end
  CanInspect = function(u) return not of(u).far end
  NotifyInspect = function(u) asked[#asked + 1] = of(u).first; if not silent[of(u).first] then last = of(u) end end
  C_ClassTalents = { GetActiveConfigID = function() return 7 end, GetTraitTreeForSpec = function(s) return s end }
  C_SpecializationInfo = { GetInspectSpecialization = function(u) return ID[of(u).class] or 9 end }
  C_Traits = { GetConfigInfo = function(c) local p = who(c); return p and { treeIDs = { ID[p.class] or 9 } } end,
    GetGroupDisplayInfoByTreeID = function(id) for c, i in pairs(ID) do if i == id then local o = {} for k, v in ipairs(TREES[c]) do o[k] = { groupID = id * 10 + k, displayName = v } end return o end end return {} end,
    GetGroupCurrencyInfo = function(c, ids) local o = {} for k, id in ipairs(ids) do local v = (who(c).talents or {})[k]; if v then o[#o + 1] = { traitNodeGroupID = id, currencyInfos = { { spent = hide and sim.secret or v } } } end end return o end }
  C_Traits.GetTreeNodes = function() return { 1, 2, 3 } end                 -- the third talent is not taken
  C_Traits.GetNodeInfo = function(c, id) local x = who(c).picks; x = x and x[id]; return { ranksPurchased = x and (hide and sim.secret or x[2]) or 0, activeEntry = x and { entryID = x[1], rank = x[2] } or nil } end
  C_Traits.GetEntryInfo = function(_, id) return { definitionID = id } end; C_Traits.GetDefinitionInfo = function(id) return { spellID = id } end
  GetServerTime = function() return math.floor(sim.now) end
  local function answer() for _ = 1, 2 do local p = Ta.pending; if p and not silent[p.name:match("^%S+")] then sim.fire("INSPECT_READY", p.guid) end end end
  local function play(seconds) for _ = 1, seconds * 2 do sim.advance(0.5); answer() end end
  local function enter(units)
    sim.zone = nil; sim.units = {}; sim.fire("PLAYER_ENTERING_WORLD"); ns.db.talents, asked, last = {}, {}, nil
    for i, x in ipairs(units) do sim.units[i] = { first = "Name" .. string.char(64 + i), last = "Sur" .. i, class = x[1], talents = x[2], picks = x[3], role = "DAMAGER", group = math.ceil(i / 5), friend = true, level = 60 } end
    sim.zone, sim.match, sim.elapsed = 2997, 2, 0; sim.fire("PLAYER_ENTERING_WORLD"); sim.fire("START_TIMER", 0, 90, 120)
  end
  local function role(i) for _, p in ipairs(T.roster()) do if p.index == i then return tostring(p.role) .. "/" .. tostring(p.from) end end end
  local BG = { { "PALADIN", { 5, 10, 31 } }, { "ROGUE" }, { "PRIEST", { 20, 31, 0 } }, { "PALADIN", { 31, 15, 0 } }, { "HUNTER" }, { "DRUID", { 0, 15, 31 } }, { "ROGUE" }, { "HUNTER" }, { "PALADIN", { 0, 31, 9 } },
    { "DRUID", { 31, 0, 20 } }, { "WARRIOR" }, { "DRUID", { 0, 40, 5 } }, { "PRIEST", { 10, 0, 40 } } }
  enter(BG); ok(A.isHealer(T.roster()[3]), "marked as damage, still a priest: heals until we know better")
  sim.advance(1); ok(Ta.holding(), "the teams wait"); eq(BGCoachSend.attr.macrotext and BGCoachSend.attr.macrotext:find("PLAN") ~= nil, true, "the plan does not")
  sim.click(BGCoachSend); sim.advance(0.5); ok(not (BGCoachSend.attr.macrotext or ""):find("GROUP"), "no teams before we know who heals")
  play(18); ok(not Ta.holding(), "done in time"); eq(#asked, 7, "one look at each possible healer, nobody else, not yourself")
  for i, want in pairs { [1] = "DAMAGER/talents", [2] = "nil/nil", [3] = "HEALER/talents", [4] = "HEALER/talents", [6] = "HEALER/talents", [9] = "DAMAGER/talents", [10] = "DAMAGER/talents", [12] = "DAMAGER/talents", [13] = "DAMAGER/talents" } do eq(role(i), want, "player " .. i) end
  sim.advance(1); ok(BGCoachSend.attr.macrotext:find("GROUP"), "then the teams go out: " .. tostring(BGCoachSend.attr.macrotext))
  for _, p in ipairs(T.roster()) do local found; for _, team in ipairs(T.teams) do for _, task in ipairs(team) do for _, q in ipairs(task.players) do if q.name == p.name then found = q end end end end; ok(found and found.role == p.role, "the teams know the role of " .. p.name) end
  noErrors("talents")
  ok(select(2, Ta.of(T.fullName("raid4"))) == "31/15/0", "the split is kept for the Teams window")
  enter { { "PRIEST", { 20, 31, 0 } }, { "ROGUE" }, { "PALADIN", { 27, 0, 24 }, { { 20210, 5 }, { 20049, 3 } } }, { "PALADIN", { 27, 0, 24 }, { { 20224, 5 }, { 20049, 3 } } }, { "MAGE" }, { "MAGE" } }
  play(8); eq(role(3), "HEALER/talents", "same split, healing talents"); eq(role(4), "DAMAGER/talents", "same split, a shockadin"); noErrors("hybrids"); enter(BG); play(18)
  -- your correction wins, and a tank who set it stays a tank
  ns.db.roles[T.fullName("raid4")] = "DAMAGER"; eq(role(4), "DAMAGER/you", "corrected"); ns.db.roles = {}
  sim.units[12].role = "TANK"; eq(role(12), "TANK/set", "a bear"); sim.units[3].role = "HEALER"; sim.units[13].role = "HEALER"; eq(role(13), "DAMAGER/talents", "shadow, whatever the role says")
  -- old knowledge: looked at again after ten minutes, forgotten after an hour
  asked = {}; play(20); eq(#asked, 0, "no second look"); sim.now = sim.now + 700; play(20); eq(#asked, 7, "again after ten minutes")
  sim.now = sim.now + 4000; eq(role(4), "nil/nil", "forgotten")
  -- no answer, too far, hidden, in combat, your own inspect window
  enter(BG); silent.NameD = true; sim.units[6].far = true; play(25); eq(role(4), "nil/nil", "silent"); eq(role(6), "nil/nil", "too far away"); eq(role(3), "HEALER/talents", "the others are read")
  local c = 0 for _, x in ipairs(asked) do if x == "NameD" then c = c + 1 end end; eq(c, 2, "asked twice at most"); sim.units[6].far = nil; play(5); eq(role(6), "HEALER/talents", "read when near"); silent = {}
  enter(BG); hide = true; play(40); eq(next(ns.db.talents), nil, "hidden points teach nothing"); hide = false; ok(not Ta.holding(), "and nothing waits for them")
  enter(BG); sim.setCombat(true); play(10); eq(#asked, 0, "not in combat"); ok(not Ta.holding(), "no waiting in combat"); sim.setCombat(false)
  InspectFrame = { IsShown = function() return true end }; play(10); eq(#asked, 0, "not while you inspect somebody"); InspectFrame = nil
  -- wrong player or wrong class in the answer
  enter(BG); sim.advance(1.5); ok(Ta.pending, "asked"); sim.fire("INSPECT_READY", "Gsomebody"); ok(Ta.pending, "not our answer"); local name = Ta.pending.name
  last = sim.units[4]; if name:find("NameC") then sim.fire("INSPECT_READY", Ta.pending.guid); eq(ns.db.talents[name], nil, "a paladin's talents don't describe a priest") else ok(false, "priest first: " .. name) end
  enter(BG); silent = setmetatable({}, { __index = function() return true end }); for _ = 1, 60 do sim.advance(0.5) end; ok(not Ta.holding(), "never waits for long"); silent = {}
  noErrors("talents, trouble")
  UnitGUID, CanInspect, NotifyInspect, C_ClassTalents, C_SpecializationInfo, C_Traits, GetServerTime = guid, nil, nil, nil, nil, nil, nil
  ns.db.talents = {}; sim.zone = nil; raid(1); sim.fire("PLAYER_ENTERING_WORLD")
end

-- players of another ruleset can't be whispered
do
  local function whispered() local o = {} for _, e in ipairs(T.outbox()) do for n in e.macro:gmatch("/w (%S+ %S+)") do o[#o + 1] = n end end return o end
  local function enter(mode, friends)
    sim.zone = nil; raid(friends or 1); sim.fire("PLAYER_ENTERING_WORLD"); sim.fire("GROUP_ROSTER_UPDATE"); ns.db.brief = mode
    raid(15); sim.zone, sim.match, sim.elapsed = 529, 2, 0; sim.fire("PLAYER_ENTERING_WORLD"); sim.fire("START_TIMER", 0, 90, 120); sim.advance(1)
  end
  local function fail(name) sim.fire("CHAT_MSG_SYSTEM", ERR_CHAT_PLAYER_NOT_FOUND_S:format(name)) end
  local function sendAll(f) for _ = 1, 40 do local e = T.outbox()[1]; if not e then return end; if f then f(e) end; e.done() end ok(false, "never ends") end
  ERR_CHAT_PLAYER_NOT_FOUND_S = "No player named '%s' is currently playing."
  local function failing(all) local tried, lines, single = 0, 0, 0
    sendAll(function(e) local w = {} for n in e.macro:gmatch("/w (%S+ %S+)") do w[#w + 1] = n end
      if e.macro:find("^/i GROUP") then lines = lines + 1 end; if e.does == "say their jobs" then single = single + 1 end
      local d = e.done; e.done = function() d(); for i, n in ipairs(w) do tried = tried + 1; if all or tried == 1 then fail(n) end end end end)
    return tried, lines, single
  end
  enter("both"); eq(#whispered(), 3, "strangers are tried"); local tried, lines, single = failing(true)
  eq(tried, 3, "each once"); eq(single, 0, "chat already told them"); noErrors("failing whispers")
  enter("both"); eq(#whispered(), 3, "a new match, a new try")
  enter("whisper"); tried, lines, single = failing(true); ok(tried <= 6 and lines >= 2, "only whispers, all fail: " .. tried .. " tried, then " .. lines .. " clicks of team lines"); eq(single, 0, "no extra lines")
  sim.fire("CHAT_MSG_SYSTEM", sim.secret); local k = 0 for _ in pairs(T.lost) do k = k + 1 end; sim.fire("CHAT_MSG_SYSTEM", "No player named 'Some Body' is currently playing."); local k2 = 0 for _ in pairs(T.lost) do k2 = k2 + 1 end; eq(k2, k, "somebody else's whisper")
  -- who joins later: a whisper, and if that fails one short line
  sim.units[15] = { first = "Newbie", last = "Late", class = "MAGE", role = "DAMAGER", group = 3, friend = true, level = 60 }; sim.advance(1)
  eq(whispered()[1], "Newbie Late", "a whisper first"); T.outbox()[1].done(); eq(#T.outbox(), 0, "sent"); fail("Newbie Late")
  local o = T.outbox(); eq(#o, 1, "one line"); ok(o[1].macro:find("^/i GROUP 3, Newbie: [^\n]+%.$"), "in chat: " .. o[1].macro); o[1].done(); eq(#T.outbox(), 0, "once"); noErrors("unreachable")
  ERR_CHAT_PLAYER_NOT_FOUND_S = nil; ns.db.brief = "both"; sim.zone = nil; raid(1); sim.fire("PLAYER_ENTERING_WORLD")
end

-- several copies in one team
do
  local Pe = ns.Peers
  local function hear(m, from) sim.fire("CHAT_MSG_ADDON", "BGCoach", m, "RAID", from) end
  sim.zone, sim.match, sim.leader = nil, 3, false; sim.fire("PLAYER_ENTERING_WORLD"); raid(10); sim.addon = {}; sim.fire("GROUP_ROSTER_UPDATE")
  ok(Pe.leading(), "alone: I coach")
  hear("H|0", "NameB Sur2"); ok(Pe.leading(), "A before B"); ok(#sim.addon > 0, "answered")
  sim.leaderIs = 2; eq(Pe.coach(), "NameB Sur2", "group leader first"); sim.leaderIs = nil
  hear("L", "NameC-Sur3"); eq(Pe.coach(), "NameC Sur3", "C took over")
  hear("P|WSG|2", "NameC Sur3"); eq(ns.db.plan.WSG, 2, "plan follows the coach"); hear("P|WSG|99", "NameC Sur3"); hear("garbage", "NameC Sur3"); hear(sim.secret, sim.secret); eq(ns.db.plan.WSG, 2, "nonsense ignored")
  -- into the match, where addon messages no longer work: the agreement stays
  sim.lockdown, sim.zone, sim.match = true, 489, 2; sim.fire("PLAYER_ENTERING_WORLD"); sim.advance(1)
  eq(Pe.coach(), "NameC Sur3", "still C"); eq(BGCoachSend.attr.macrotext, "", "nothing to send for me"); ok(not BGCoachSend.lit, "no glow")
  sim.match = 3; sim.widgets[1892] = { text = "0/3", state = 2 }; sim.advance(6)
  ok(Pn.top and not BGCoachSend.lit and BGCoachSend.attr.macrotext ~= "", "quiet, but possible"); ok(BGCoachCall1.attr.macrotext ~= "", "callouts stay")
  for _, p in ipairs(Pn.plays) do ok(not p.glow.shown, "no lit play") end
  sim.leader = true; T.sort(); ok(not T.sorting, "only the coach sorts"); sim.leader = false
  Pn.frame.coach.scripts.OnClick(); ok(Pe.leading() and BGCoachSend.lit, "took over by hand")
  Pn.frame.coach.scripts.OnClick(); ok(not Pe.leading(), "stepped back")
  table.remove(sim.units, 3); table.remove(sim.units, 2); eq(Pe.coach(), "other", "stepped back, nobody known")
  sim.setCombat(true); SlashCmdList.BGCOACH("coach"); ok(Pe.leading(), "take over in combat"); sim.setCombat(false)
  Pn.frame.coach.scripts.OnClick()
  noErrors("peers"); ns.db.plan.WSG = 1
  sim.zone, sim.lockdown = nil, nil; sim.fire("PLAYER_ENTERING_WORLD"); ok(Pe.leading(), "fresh start after the match")
  sim.units = { sim.units[1] }; sim.fire("GROUP_ROSTER_UPDATE"); eq(next(Pe.seen), nil, "group left: forgotten")
end
-- the note
ok(T.planLine(P.openers.AB[1]):find("[BG Coach addon]", 1, true), "note on"); SlashCmdList.BGCOACH("note"); ok(not T.planLine(P.openers.AB[1]):find("addon"), "note off"); SlashCmdList.BGCOACH("note")

-- out again; previews; group window
sim.zone, sim.match = nil, 3; sim.fire("PLAYER_ENTERING_WORLD"); ok(not BGCoachPanel.shown, "hidden again")
raid(1)
for _, bg in ipairs { "ab", "di", "wsg" } do for _ = 1, 6 do
  SlashCmdList.BGCOACH("test " .. bg); sim.advance(1)
  for _, l in ipairs { BGCoachSend.attr.macrotext, BGCoachPlay2.attr.macrotext, BGCoachCall1.attr.macrotext } do for x in l:gmatch("[^\n]+") do ok(x:find("^/bgcecho "), "preview stays private: " .. x) end end
  sim.click(BGCoachSend)
end end
SlashCmdList.BGCOACH("test off"); ok(not BGCoachPanel.shown, "preview off"); SlashCmdList.BGCOACH("dump"); noErrors("preview")

raid(4); ns.db.group = { bg = "WSG", full = true, channel = "auto", note = "" }
SlashCmdList.BGCOACH(""); noErrors("group window")
local m = BGCoachPost.attr.macrotext
ok(m:find("^/2 LFM Warsong Gulch premade 4/10, lvl 60: need "), "LFM: " .. m)
sim.click(BGCoachPost)
local function chat(ev, text, name, class) sim.fire(ev, text, name, "", "", "", "", 0, 2, "LFG", 0, 1, class) end
chat("CHAT_MSG_WHISPER", "resto druid here, inv pls", "Heal Bot", "DRUID"); chat("CHAT_MSG_WHISPER", "how are you?", "Friend Ly", "MAGE")
chat("CHAT_MSG_CHANNEL", "Rogue LFG WSG", "Sneak Y", "ROGUE"); chat("CHAT_MSG_CHANNEL", "LFM AB need heals", "Other Lead", "MAGE"); chat("CHAT_MSG_CHANNEL", "mage LFG AB", "Wrong Bg", "MAGE")
chat("CHAT_MSG_WHISPER", sim.secret, sim.secret, sim.secret)
eq(#G.people, 2, "two candidates"); eq(G.people[2].role, "HEALER", "healer recognised")
BGCoachGroup.rows[1].inv.scripts.OnClick(); ok(sim.invited == "Heal Bot" or sim.invited == "Sneak Y", "invited"); noErrors("answers")
eq(G.parse("join our discord").role, nil, "discord is not a healer"); eq(G.parse("prot warr LFG arathi").class, "WARRIOR", "class"); ok(G.parse("LF2M wsg").lfm, "lf2m")

-- listing yourself in the Group Finder opens the group builder
do
  local db = ns.db.group
  local function list(ids, created) sim.listing = ids; sim.fire("LFG_LIST_ACTIVE_ENTRY_UPDATE", created) end
  local function shut() if G.open then G.toggle() end; list(nil); db.bg = "WSG" end
  shut(); raid(1)
  list({ 930 }, true); ok(G.open and db.bg == "AB", "opens for Arathi"); shut()
  list({ 1992 }, true); ok(G.open and db.bg == "DI", "opens for Darkspear")
  list({ 924 }, false); eq(db.bg, "WSG", "follows an edited listing"); db.bg = "AB"; list({ 924 }, false); eq(db.bg, "AB", "keeps your own choice after that")
  list(nil); ok(G.open, "stays open when the listing ends"); shut()
  list({ 930, 924 }, true); ok(G.open and db.bg == "WSG", "several: keeps the one you had"); shut()
  list({ 932 }, true); ok(not G.open, "not for Alterac Valley"); list({ 700 }, true); ok(not G.open, "not for a dungeon")
  list({ 930 }, false); ok(not G.open, "not for an old listing after a reload"); shut()
  raid(3); list({ 930 }, true); ok(not G.open, "not when the leader listed the group"); sim.leader = true; list({ 930 }, true); ok(G.open, "but for the leader"); shut(); sim.leader = false; raid(1)
  ns.db.autoOpen = false; list({ 930 }, true); ok(not G.open, "can be turned off"); ns.db.autoOpen = true; shut()
  sim.setCombat(true); list({ 930 }, true); ok(not G.open, "waits in combat"); sim.setCombat(false); ok(G.open, "opens after combat"); shut()
  sim.setCombat(true); list({ 930 }, true); list(nil); sim.setCombat(false); ok(not G.open, "listing gone before combat ended"); shut()
  -- beside the Group Finder, without being tied to it
  LFGParentFrame = CreateFrame("Frame", "LFGParentFrame", UIParent); LFGParentFrame:SetSize(458, 535); LFGParentFrame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 16, -116)
  local saved = ns.db.pos.group; ns.db.pos.group = nil
  list({ 924 }, true); local l = sim.rect(BGCoachGroup); ok(l >= 474 + 36, "beside the Group Finder: " .. l); ok(BGCoachGroup.points[1][2] == UIParent, "not anchored to it"); shut()
  ns.db.pos.group = saved; LFGParentFrame = nil
  noErrors("listing")
end

-- settings
do
  local O = ns.Options
  eq(sim.category, "BG Coach", "in the game's options")
  SlashCmdList.BGCOACH("config"); local f = BGCoachOptions; ok(f.shown, "config opens")
  for i, k in ipairs { "autoOpen", "calls", "sound", "note", "locked", "mini", "arrange" } do
    local c, was = f.checks[i], ns.db[k]
    eq(c.checked, was, k .. " shows the setting"); c.checked = not was; c.scripts.OnClick(c); eq(ns.db[k], not was, k .. " changes"); c.checked = was; c.scripts.OnClick(c)
  end
  eq(f.drops[1].Text.text_, "Chat, then whispers", "brief"); f.drops[1]:Pick(2); eq(ns.db.brief, "chat", "brief chat"); f.drops[1]:Pick(1)
  f.drops[3]:Pick(3); eq(ns.db.plan.AB, 3, "plan"); f.drops[3]:Pick(1)
  f.drops[5]:Pick(4); eq(ns.db.scale, 1.1, "size"); f.drops[5]:Pick(3)
  SlashCmdList.BGCOACH("note"); eq(f.checks[4].checked, false, "follows the slash command"); SlashCmdList.BGCOACH("note")
  BGCoach_OnAddonCompartmentClick("BGCoach", "RightButton"); ok(not f.shown, "closes"); noErrors("options")
end

-- your own plan
local C = ns.Custom
local function typeIn(e, t) e:SetText(t); e.scripts.OnTextChanged(e, true) end
local function choose(d, text) d:GenerateMenu(); for i, x in ipairs(d.items) do if x.text == text then d:Pick(i) return end end ok(false, "no choice " .. text) end
local function row(i, g, n, who, text, tip)
  local r = C.frame.rows[i]
  choose(r.g, "Group " .. g); choose(r.n, n == 0 and "The rest" or n == 1 and "1 player" or n .. " players"); choose(r.who, who); typeIn(r.text, text); typeIn(r.tip, tip or "")
end
do
  eq(C.clean(" |cffa335ee|Hitem:1|h[Sword]|h|r at\n50% |x "), "[Sword] at 50 percent x", "cleaned")
  for _, bg in ipairs { "WSG", "AB", "DI" } do for i, p in ipairs(P.openers[bg]) do            -- a copy of a built-in plan says the same
    local d = C.from(bg, i); ok(#d.jobs <= C.ROWS, "fits the rows: " .. #d.jobs); eq(C.check(bg, d), nil, bg .. i .. " copy is fine")
    for _, j in ipairs(d.jobs) do ok(#j.text <= C.MAX.text and #j.tip <= C.MAX.tip, "fits the box: " .. #j.tip); eq(C.clean(j.text), j.text, "clean already") end
    ok(#d.goal <= C.MAX.goal, "goal fits")
    local own, size = C.make(bg, d), R[bg].size
    local function chat(t) local l = A.lines(t, {}) for k, x in ipairs(l) do l[k] = x:gsub("[^:]*: ", "", 1) end table.sort(l) return table.concat(l, "\n") end
    local pl = people(size, true); eq(chat(A.build(own, pl, "Alliance")), chat(A.build(p, pl, "Alliance")), bg .. i .. " same orders")
  end end
  -- any raid, any plan: everybody is somewhere, nobody changes group, and nothing is sent that you did not write
  for rep = 1, 3000 do
    local bg = pick { "WSG", "AB", "DI" }; local d = { name = "", goal = "", jobs = {} }
    for g = 1, C.groups(bg) do local left = 5; while left > 0 and math.random() < 0.8 do local k = math.random(0, left); d.jobs[#d.jobs + 1] = { g = g, n = k, who = pick(C.WHO)[1], text = "ORDER" .. #d.jobs .. pick { "", " Lumber Mill", "!" }, tip = pick { "", "TIP {carrier} {healer} {base}" } }; if k == 0 then break end left = left - k; if left == 0 then break end end end
    local pl = people(math.random(3, R[bg].size), rep % 2 == 0); for i, p in ipairs(pl) do p.group = rep % 3 == 0 and (i - 1) % math.ceil(#pl / 5) + 1 or math.ceil(i / 5) end
    local plan, seen = C.make(bg, d), 0
    for _, teams in ipairs { A.parties(plan, pl, "Horde", false), (A.build(plan, pl, "Horde")) } do
      seen = 0; for _, t in ipairs(teams) do for _, x in ipairs(t) do seen = seen + #x.players; for _, p in ipairs(x.players) do if t.group then eq(p.group, t.group, "own group") end end
        if t.group and not x.quiet then local mine for _, j in ipairs(d.jobs) do mine = mine or j.g == t.group and j.text == x.text end; ok(mine, "the group gets its own orders") end end end
      eq(seen, #pl, "everybody placed")
      for _, l in ipairs(A.lines(teams, {})) do ok(l:find(": ORDER") and not l:find("%.$"), "as typed: " .. l) end
      for _, w in ipairs(A.whispers(teams, {}, function() return 220 end)) do ok(w.line:find("ORDER") or w.line:find("^TIP [^{]+$"), "whisper: " .. w.line) end
    end
  end
  do -- raid groups 1, 2 and 4: the third part of the plan is for group 4
    local pl = people(15, true); for i, p in ipairs(pl) do p.group = ({ 1, 2, 4 })[math.ceil(i / 5)] end
    local l = A.lines(A.parties(C.make("AB", { name = "", goal = "", jobs = { { g = 1, n = 0, who = "any", text = "one", tip = "" }, { g = 2, n = 0, who = "any", text = "two", tip = "" }, { g = 3, n = 0, who = "any", text = "three", tip = "" } } }), pl, "Horde", false), {})
    eq(table.concat(l, ";"), "GROUP 1: one;GROUP 2: two;GROUP 4: three", "a gap in the group numbers")
  end
  -- through the window, before a real match
  raid(15); for i, u in ipairs(sim.units) do u.group = math.ceil(i / 5); u.role = i % 5 == 1 and "HEALER" or "DAMAGER" end
  SlashCmdList.BGCOACH("plan"); ok(C.frame.shown, "opens"); choose(C.frame.bg, R.AB.name); ok(C.frame.preview.text_:find("GROUP 1"), "starts from the built-in plan")
  choose(C.frame.from, P.openers.AB[2].name); ok(C.frame.status.text_:find("Not saved"), "changed"); eq(ns.db.plan.AB, 1, "nothing in use yet")
  typeIn(C.frame.name, "Blitz"); typeIn(C.frame.goal, "BS first, we hold 3")
  row(1, 1, 2, "Base guard", "sit on LM", "Call INC early, {healer} helps you at {base}"); row(2, 1, 0, "Anyone", "peel at BS!"); row(3, 2, 0, "Anyone", "zerg BS")
  for i = 4, C.ROWS do row(i, 3, 1, "Anyone", "") end
  ok(C.frame.status.text_:find("Group 3 gets no order"), "hint: " .. C.frame.status.text_); ok(not C.frame.save.off, "a hint is no error")
  row(4, 2, 0, "Anyone", "twice"); ok(C.frame.save.off and C.frame.status.text_:find("two jobs for everyone"), "error"); row(4, 2, 1, "Anyone", "", "psst"); ok(C.frame.status.text_:find("whisper but no order"), "no order"); row(4, 3, 4, "Anyone", "farm GM with 100% effort")
  ok(C.frame.status.text_:find("1 of group 3 get no order"), C.frame.status.text_)
  C.frame.save.scripts.OnClick(C.frame.save); eq(ns.db.plan.AB, "custom", "in use"); eq(#ns.db.custom.AB.jobs, 4, "empty lines are dropped"); ok(C.frame.status.text_:find("Saved and in use"), C.frame.status.text_)
  C.frame:Hide()
  sim.zone, sim.match, sim.leader = 529, 2, false; ns.db.wording = "premade"; sim.fire("PLAYER_ENTERING_WORLD"); sim.advance(1)
  local from = #sim.sent; for _ = 1, 15 do if BGCoachSend.attr.macrotext ~= "" then sim.click(BGCoachSend) end end
  local all = table.concat(sim.sent, "\n", from + 1)
  for _, x in ipairs { "/i PLAN: BS first, we hold 3 %[BG Coach addon%]", "/i GROUP 1, Name%u and Name%u: sit on LM\n", "/i GROUP 1, everyone else: peel at BS!\n", "/i GROUP 2: zerg BS\n", "/i GROUP 3, [^:]+: farm GM with 100 percent effort", "/w Name%u Sur%d+ Call INC early, Name%u helps you at Lumber Mill" } do ok(all:find(x), "sent " .. x .. " in\n" .. all) end
  ok(not all:find("no order") and not all:find("/w [^\n]*zerg"), "nothing extra:\n" .. all); eq(BGCoachPanel.title.text_, "PLAN: Blitz", "named")
  -- in the match the advice goes on, with the groups of your plan
  local s = St.read(); s.phase = "live"; local g = A.strike(T.teams, function(k) return k == "LM" end, "GM"); ok(g, "a group to send"); T.move("GM")
  -- the match window offers it, and the way back
  choose(Pn.frame.plan, P.openers.AB[1].name); eq(ns.db.plan.AB, 1, "back"); choose(Pn.frame.plan, "Blitz (yours)"); eq(ns.db.plan.AB, "custom", "and again")
  choose(Pn.frame.plan, "Edit your plan..."); ok(C.frame.shown and ns.db.plan.AB == "custom", "edit from there"); typeIn(C.frame.goal, ""); C.frame.save.scripts.OnClick(C.frame.save)
  sim.advance(1); ok(BGCoachSend.attr.macrotext:find("^/i GROUP 1"), "no plan line when it is empty: " .. BGCoachSend.attr.macrotext); ok(not BGCoachPlay1.line, "nor on the button")
  sim.setCombat(true); C.save(); sim.setCombat(false)
  C.frame.del.scripts.OnClick(C.frame.del); eq(ns.db.plan.AB, 1, "deleted"); eq(ns.db.custom.AB, nil, "gone"); ok(C.draft.AB.jobs[1].text == "sit on LM", "text still in the window")
  ns.db.plan.AB = "custom"; eq(P.plan("AB"), P.openers.AB[1], "a missing plan is no problem"); ns.db.plan.AB = 1
  C.frame:Hide(); ns.db.wording = "auto"; sim.zone = nil; raid(1); sim.fire("PLAYER_ENTERING_WORLD"); noErrors("own plan")
end

for bg in pairs(G.NEEDS) do for _, full in ipairs { true, false } do
  local size, sum = full and R[bg].size or 5, 0
  for _, x in ipairs(G.NEEDS[bg][full and "full" or "five"]) do sum = sum + x[2] end
  eq(sum, size, bg .. " template adds up")
  for k = 1, size do local pl = people(k, true); local slots, left = G.seat(bg, full, pl)
    local seated = 0 for _, x in ipairs(slots) do if x.p then seated = seated + 1; ok(G.fits(x.p, x.kind), "fits") end end
    eq(seated + #left, k, "all accounted for"); local msg = G.message(bg, size, k, slots, 60); ok((msg == nil) == (k >= size), "message"); ok(not msg or #msg <= 245, "LFM length")
  end
end end
local warn = table.concat(G.warnings("WSG", 10, { { name = "A", level = 60 }, { name = "B", level = 58 }, { name = "C", level = 60, deserter = true } }), ";")
ok(warn:find("bracket") and warn:find("C has Deserter"), "warnings: " .. warn)

-- every window, in every state: texts fit, buttons stay inside and don't cover each other
local function look(f, what)
  local L, B, Rr, Tt = sim.rect(f)
  local buttons = {}
  local function walk(o)
    if not o.shown then return end
    local l, b, r, t = sim.rect(o)
    if o.kind == "FontString" and o.text_ and o.text_ ~= "" then
      local w, h = sim.measure(o, r - l)
      local room = o.label_ and select(3, sim.rect(o.parent)) - sim.rect(o.parent) - 8 or r - l
      -- a cut-off name in a list is fine; those have maxLines
      if not o.maxLines then ok(w <= room + 3, what .. ": too wide (" .. math.floor(w) .. " > " .. math.floor(room) .. "): " .. o.text_) end
      if not o.nowrap then ok(h <= t - b + 3, what .. ": too high (" .. math.floor(h) .. " > " .. math.floor(t - b) .. "): " .. o.text_) end
      ok(b >= B - 1 and r <= Rr + 1, what .. ": outside the window: " .. o.text_)
    elseif (o.kind == "Button" or o.kind == "CheckButton" or o.kind == "DropdownButton" or o.kind == "EditBox") and o.skin_ ~= "close" and not (o.parent.kind == "Button") and not o.refs then
      ok(l >= L and b >= B and r <= Rr and t <= Tt, what .. ": button outside the window " .. tostring(o.name or o.text_))
      for _, x in ipairs(buttons) do
        ok(r <= x[1] + 1 or l >= x[3] - 1 or t <= x[2] + 1 or b >= x[4] - 1, what .. ": " .. tostring(o.name or o.text_ or o.kind) .. " covers " .. tostring(x[5].name or x[5].text_ or x[5].kind))
      end
      buttons[#buttons + 1] = { l, b, r, t, o }
    end
    for _, k in ipairs(o.kids) do walk(k) end
  end
  walk(f)
end
for _, bg in ipairs { "wsg", "ab", "di" } do for i = 1, 5 do
  SlashCmdList.BGCOACH("test " .. bg); sim.advance(1); look(BGCoachPanel, "panel " .. bg .. " " .. i)
  BGCoachMini.shown = true; look(BGCoachMini, "small " .. bg .. " " .. i)
  ok(sim.measure(BGCoachMini.title) <= BGCoachMini.title.w and sim.measure(BGCoachMini.sub) <= BGCoachMini.sub.w, "the small button cuts nothing off: " .. BGCoachMini.title.text_ .. " / " .. BGCoachMini.sub.text_)
  if os.getenv("SHOTS") then dofile(os.getenv("SHOTS"))(BGCoachPanel, bg .. i); dofile(os.getenv("SHOTS"))(BGCoachMini, "mini_" .. bg .. i) end
  if i == 3 and bg == "ab" and os.getenv("SHOTS") then
    sim.setCombat(true); ns.testing.i = 1; local f = St.fake; St.fake = function() local s = f(); s.bases.GM.attacker, s.bases.GM.owner = nil, "us"; s.bases.BS = { owner = "them", known = true }; s.ob, s.tb = 3, 2; return s end; Pn.topAt = 0; Pn.update(); sim.advance(6)
    dofile(os.getenv("SHOTS"))(BGCoachMini, "mini_locked"); dofile(os.getenv("SHOTS"))(BGCoachPanel, "ab_locked"); St.fake = f; ns.testing.i = 3; sim.setCombat(false)
  end
  BGCoachMini.shown = false
end end
if not BGCoachTeams.shown then T.toggle() end; T.draw(); look(BGCoachTeams, "teams")
if os.getenv("SHOTS") then dofile(os.getenv("SHOTS"))(BGCoachTeams, "teams") end
-- the plan editor: with a built-in plan, empty, and with every box full
for _, bg in ipairs { "WSG", "AB", "DI" } do
  C.open(bg); look(C.frame, "plan " .. bg); if os.getenv("SHOTS") then dofile(os.getenv("SHOTS"))(C.frame, "plan_" .. bg) end
  for i = 1, C.ROWS do row(i, math.min(C.groups(bg), math.ceil(i / 4)), 1, "Anyone", ("long words "):rep(20):sub(1, C.MAX.text), ("tip "):rep(50)) end
  ok(not C.frame.save.off, C.frame.status.text_); local all = C.frame.preview.text_; C.frame.preview.text_ = ""; look(C.frame, "full plan " .. bg); C.frame.preview.text_ = all
  typeIn(C.frame.goal, ("plan "):rep(40)); C.save()
  ns.db.plan[bg] = "custom"; SlashCmdList.BGCOACH("test off"); SlashCmdList.BGCOACH("test " .. bg); sim.advance(1)
  for _ = 1, 40 do look(BGCoachPanel, bg .. " own plan"); if BGCoachSend.attr.macrotext == "" then break end ok(not BGCoachSend.attr.macrotext:find("%.%.%."), "nothing cut off"); sim.click(BGCoachSend) end
  C.open(bg); C.delete(); C.draft[bg] = nil
end
C.frame:Hide()
-- the message box with every plan and every whisper, long names included
SlashCmdList.BGCOACH("test off"); raid(15)
for i, u in ipairs(sim.units) do u.first, u.last = "Longername" .. string.char(64 + i), "Surnamelong" end
for bg, list in pairs { ab = P.openers.AB, di = P.openers.DI, wsg = P.openers.WSG } do for i = 1, #list do
  ns.db.plan[bg:upper()] = i; SlashCmdList.BGCOACH("test off"); SlashCmdList.BGCOACH("test " .. bg); sim.advance(1)
  for _ = 1, 20 do look(BGCoachPanel, bg .. " plan " .. i); if BGCoachSend.attr.macrotext == "" then break end sim.click(BGCoachSend) end
end ns.db.plan[bg:upper()] = 1 end
raid(1)
SlashCmdList.BGCOACH("test off"); ns.Options.toggle(); look(BGCoachOptions, "options")
if os.getenv("SHOTS") then dofile(os.getenv("SHOTS"))(BGCoachOptions, "options") end
raid(7); ns.db.group = { bg = "WSG", full = true, channel = "auto", note = "" }; if not G.open then G.toggle() end
chat("CHAT_MSG_WHISPER", "resto druid here, inv pls", "Healia Moss", "DRUID"); chat("CHAT_MSG_CHANNEL", "Rogue LFG WSG, can also play my mage if needed", "Sneaky Quickfoot", "ROGUE"); chat("CHAT_MSG_WHISPER", "inv, tank warrior", "Borin Stonehand", "WARRIOR")
for _, bg in ipairs { "AB", "WSG", "DI" } do ns.db.group.bg = bg; G.copy(); ok(BGCoachGroup.edit.shown and not BGCoachPost.text.shown, "copy box"); BGCoachGroup.edit.scripts.OnEscapePressed(BGCoachGroup.edit); G.update(); look(BGCoachGroup, "group " .. bg) end
if os.getenv("SHOTS") then dofile(os.getenv("SHOTS"))(BGCoachGroup, "group") end
noErrors("layout")

out(string.format("%d checks, %d failed\n", n, bad)); os.exit(bad == 0 and 0 or 1)
