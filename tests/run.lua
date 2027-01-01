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
for bg, rows in pairs(P.calls) do local c = 0 for _, r in ipairs(rows) do for _, x in ipairs(r) do c = c + 1; ok(#x.text <= 240, "call") end end ok(c <= 25, bg .. " calls " .. c) end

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
  for _, x in ipairs(w) do ok(#x.line <= 190, "whisper length") end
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
ok(BGCoachSend.attr.macrotext:find("^/w Name%u Sur%d+ You are TEAM"), "then whispers: " .. BGCoachSend.attr.macrotext)
ok(BGCoachSend.attr.macrotext:find("cap ST %+ STAY"), "key job first: " .. BGCoachSend.attr.macrotext)
local clicks = 0
while BGCoachSend.attr.macrotext ~= "" and clicks < 30 do sim.click(BGCoachSend); clicks = clicks + 1 end
local told = {} for _, l in ipairs(sim.sent) do local who = l:match("^/w (%S+ %S+) ") if who then ok(not told[who], who .. " told twice"); told[who] = true end end
local c = 0 for _ in pairs(told) do c = c + 1 end
eq(c, 14, "everyone else was told"); ok(clicks <= 14, "clicks: " .. clicks); ok(not told["NameA Sur1"], "not whispering myself")
out("whisper clicks for 15 players: ", clicks, "\n")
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
ns.db.tell = "chat"; sim.match = 2; T.restart(); T.sent = nil; sim.advance(1); sim.click(BGCoachSend)
ok(BGCoachSend.attr.macrotext:find("^/i TEAM 1 > "), "chat mode: " .. BGCoachSend.attr.macrotext); sim.click(BGCoachSend); noErrors("chat mode"); ns.db.tell = "whisper"

-- combat in the prep phase, and a match that ends in combat
do
  sim.match = 2; sim.fire("PLAYER_ENTERING_WORLD"); T.restart(); sim.advance(1); sim.click(BGCoachSend)
  local who = BGCoachSend.attr.macrotext:match("^/w (%S+ %S+)"); ok(who, "a whisper is waiting")
  sim.setCombat(true); sim.advance(1); sim.click(BGCoachSend); ok(T.told[who], "sent in combat counts"); sim.advance(1)
  sim.match = 5; sim.advance(1); sim.click(BGCoachSend); noErrors("match over in combat")
  sim.setCombat(false); sim.advance(1); eq(BGCoachSend.attr.macrotext, "", "nothing to send after the match"); sim.match = 3; noErrors("after the match")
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
  eq(Pe.coach(), "NameC Sur3", "still C"); eq(BGCoachSend.attr.macrotext, "", "nothing to send for me"); ok(not BGCoachSend.glow.shown, "no glow")
  sim.match = 3; sim.widgets[1892] = { text = "0/3", state = 2 }; sim.advance(6)
  ok(Pn.top and not BGCoachSend.glow.shown and BGCoachSend.attr.macrotext ~= "", "quiet, but possible"); ok(BGCoachCall1.attr.macrotext ~= "", "callouts stay")
  for _, p in ipairs(Pn.plays) do ok(not p.glow.shown, "no lit play") end
  sim.leader = true; T.sort(); ok(not T.sorting, "only the coach sorts"); sim.leader = false
  Pn.frame.coach.scripts.OnClick(); ok(Pe.leading() and BGCoachSend.glow.shown, "took over by hand")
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

local unused = {} for bg, list in pairs({ AB = P.AB, DI = P.DI, WSG = P.WSG }) do for _, p in ipairs(list) do if not plays[bg .. p.id] then unused[#unused + 1] = bg .. ":" .. p.id end end end
out("plays the advisor never picked in 20000 random situations: ", #unused == 0 and "none" or table.concat(unused, ", "), "\n")
out(string.format("%d checks, %d failed\n", n, bad)); os.exit(bad == 0 and 0 or 1)
