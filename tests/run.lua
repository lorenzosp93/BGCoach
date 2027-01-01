-- lua5.1 tests/run.lua   (from the repository root)
local out = io.write
dofile("tests/wow.lua")
local ns = {}
for line in io.lines("BGCoach/BGCoach.toc") do if line:match("%.lua$") then assert(loadfile("BGCoach/" .. line))("BGCoach", ns) end end
local R, A, S, P, St, Pn, T, G = ns.Rules, ns.Assign, ns.Strategy, ns.Plays, ns.State, ns.Panel, ns.Teams, ns.Group
local n, bad = 0, 0
local function ok(v, what) n = n + 1 if not v then bad = bad + 1; out("FAIL ", what, "\n", debug.traceback("", 2):match("run.lua:%d+") or "", "\n") end end
local function eq(a, b, what) ok(a == b, what .. ": got " .. tostring(a) .. ", want " .. tostring(b)) end
math.randomseed(7)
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

-- texts
for bg, list in pairs(P) do if type(list) == "table" and list[1] and list[1].id then
  ok(#list <= 12, bg .. " has more plays than buttons")
  for _, p in ipairs(list) do ok(#p.text <= 240, bg .. " " .. p.id .. " too long") end
end end
for bg, rows in pairs(P.calls) do local c = 0; ok(#rows <= 5, "rows") for _, r in ipairs(rows) do for _, x in ipairs(r) do c = c + 1; ok(#x.text <= 240, "call") end end ok(c <= 25, bg .. " calls " .. c) end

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
  for _, l in ipairs(A.pack(A.lines(teams, short), 240)) do ok(#l <= 240, "line length " .. #l) end
  local w = A.whispers(teams, short, 190)
  eq(#w, size - 1, "whispers to everyone but me")
  for _, x in ipairs(w) do ok(#x.line <= 190, "whisper length"); ok(not x.detail or #x.detail <= 120 and not x.detail:find("[{}]"), "detail: " .. tostring(x.detail)) end
  ok(#A.summary(plan, f) + #T.NOTE <= 240, "summary " .. plan.name .. " " .. #A.summary(plan, f))
  table.remove(pl, 2); pl[#pl + 1] = { name = "Newbie Late", class = "PRIEST" }
  local ch, new = A.reconcile(teams, pl)
  ok(ch and #new == 1 and new[1].p.name == "Newbie Late", "reconcile places the new player")
end end end end

-- two copies must make the same teams, whatever order the raid comes in
for bg, plans in pairs(P.openers) do for _, plan in ipairs(plans) do for _ = 1, 40 do
  local pl = people(R[bg].size, true)
  local function text(t) return table.concat(A.lines(t, {}), ";") end
  local one = text(A.build(plan, pl, "Horde"))
  for i = #pl, 2, -1 do local k = math.random(i); pl[i], pl[k] = pl[k], pl[i] end
  eq(text(A.build(plan, pl, "Horde")), one, "same teams on every copy")
end end end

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
for i = 1, 20000 do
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
  if i % 2 == 0 then local pl = people(R[bg].size, true); s.teams = A.build(pick(P.openers[bg]), pl, s.faction); s.short = A.shortNames(pl) end
  local good, list = pcall(S.advise, s)
  ok(good, "advise: " .. tostring(list))
  if good then
    ok(#list > 0, "no advice for " .. bg .. " " .. tostring(s.us) .. " " .. tostring(s.ob) .. ":" .. tostring(s.tb))
    for _, a in ipairs(list) do
      plays[bg .. a.play] = true
      ok(#a.msg > 0 and #a.msg <= 240, bg .. " " .. a.play .. " message " .. #a.msg .. ": " .. a.msg); ok(a.why, "why")
      local has for _, p in ipairs(P[bg]) do has = has or p.id == a.play end; ok(has, "no button for " .. a.play)
    end
  end
end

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

-- ------------------------------------------------------------ in the "game"
local function raid(k)
  sim.units = {}
  for i = 1, k do sim.units[i] = { first = "Name" .. string.char(64 + i), last = "Sur" .. i, class = CL[(i - 1) % 9 + 1], role = i % 4 == 1 and "HEALER" or "DAMAGER", friend = true, level = 60 } end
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
ok(BGCoachSend.attr.macrotext:find("^/i PLAN: hold ST, LM and BS"), "the plan goes first: " .. BGCoachSend.attr.macrotext)
sim.click(BGCoachSend)
ok(BGCoachSend.attr.macrotext:find("^/i TEAM 1 > LM: "), "then the teams in chat: " .. BGCoachSend.attr.macrotext)
for _ = 1, 5 do if BGCoachSend.attr.macrotext:find("^/i ") then sim.click(BGCoachSend) end end
ok(BGCoachSend.attr.macrotext:find("^/w Name%u Sur%d+ Guard: "), "then the details, the guard first: " .. BGCoachSend.attr.macrotext)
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
ok(BGCoachSend.attr.macrotext:find("^/i We win with 3 bases"), BGCoachSend.attr.macrotext)
sim.setCombat(true)
sim.poi[3] = 29; sim.widgets[1645].leftIcons = icons(2, 5); sim.fire("AREA_POIS_UPDATED"); sim.advance(3)
eq(Pn.top.play, "retake", "retake in combat"); ok(BGCoachPlay3.glow.shown, "RETAKE lights up"); ok(BGCoachPlay3.attr.macrotext:find("^/i RETAKE"), "its line is ready")
sim.click(BGCoachPlay3); sim.advance(1); ok(not BGCoachPlay3.glow.shown, "quiet after it was sent")
SlashCmdList.BGCOACH("calls"); SlashCmdList.BGCOACH("group"); SlashCmdList.BGCOACH("teams"); SlashCmdList.BGCOACH("teams")
noErrors("combat")
sim.setCombat(false); sim.advance(1); SlashCmdList.BGCOACH("calls"); noErrors("after combat")
eq(math.floor(St.read().bases.BS.left or 0), 55, "capture timer")

-- a push names a team, and a late joiner is told his job
sim.poi[3] = 30; sim.widgets[1645] = { leftIcons = icons(2, 5), rightIcons = icons(3, 5) }; sim.widgets[7467].rightBarValue = 900; sim.advance(8)
eq(Pn.top.play, "push", "push when behind"); ok(BGCoachSend.attr.macrotext:find("TEAM %d %("), "names a team: " .. BGCoachSend.attr.macrotext)
sim.click(BGCoachSend)
table.remove(sim.units, 5); sim.units[15] = { first = "Late", last = "Comer", class = "MAGE", level = 60 }
sim.fire("GROUP_ROSTER_UPDATE"); sim.advance(2)
ok(BGCoachSend.attr.macrotext:find("^/w Late Comer You are TEAM"), "late joiner: " .. BGCoachSend.attr.macrotext)
sim.click(BGCoachSend); sim.advance(1); ok(not BGCoachSend.attr.macrotext:find("/w"), "only the new one")
noErrors("live AB")

-- raid groups
sim.leader = true; T.rebuild(); T.sort()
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
ok(BGCoachSend.attr.macrotext:find("^/i TEAM 1 > "), "chat mode: " .. BGCoachSend.attr.macrotext); sim.click(BGCoachSend); noErrors("chat mode"); ns.db.brief = "both"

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
  eq(k, 4, "the small button sends the plan, the teams and the jobs"); eq(mini.title.text_, "All sent", "done")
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
  for i, k in ipairs { "autoOpen", "calls", "sound", "note", "locked", "mini" } do
    local c, was = f.checks[i], ns.db[k]
    eq(c.checked, was, k .. " shows the setting"); c.checked = not was; c.scripts.OnClick(c); eq(ns.db[k], not was, k .. " changes"); c.checked = was; c.scripts.OnClick(c)
  end
  eq(f.drops[1].Text.text_, "Chat, then whispers", "brief"); f.drops[1]:Pick(2); eq(ns.db.brief, "chat", "brief chat"); f.drops[1]:Pick(1)
  f.drops[3]:Pick(3); eq(ns.db.plan.AB, 3, "plan"); f.drops[3]:Pick(1)
  f.drops[5]:Pick(4); eq(ns.db.scale, 1.1, "size"); f.drops[5]:Pick(3)
  SlashCmdList.BGCOACH("note"); eq(f.checks[4].checked, false, "follows the slash command"); SlashCmdList.BGCOACH("note")
  BGCoach_OnAddonCompartmentClick("BGCoach", "RightButton"); ok(not f.shown, "closes"); noErrors("options")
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

local unused = {} for bg, list in pairs({ AB = P.AB, DI = P.DI, WSG = P.WSG }) do for _, p in ipairs(list) do if not plays[bg .. p.id] then unused[#unused + 1] = bg .. ":" .. p.id end end end
out("plays the advisor never picked in 20000 random situations: ", #unused == 0 and "none" or table.concat(unused, ", "), "\n")
out(string.format("%d checks, %d failed\n", n, bad)); os.exit(bad == 0 and 0 or 1)
