-- Who is in which team. Reads the raid, runs the assigner, and shows the result in a window you can correct.
local _, ns = ...
local A, UI, R = ns.Assign, ns.UI, ns.Rules
local T = { rev = 0 }
ns.Teams = T
local ICON = { HEALER = "groupfinder-icon-role-micro-heal", TANK = "groupfinder-icon-role-micro-tank", DAMAGER = "groupfinder-icon-role-micro-dps" }
T.ICON = ICON
T.PICTURE = "Interface\\Icons\\INV_Misc_GroupLooking"
local NEXT = { HEALER = "TANK", TANK = "DAMAGER", DAMAGER = "HEALER" }

function T.reset()
  T.teams, T.short, T.sent, T.key, T.picked, T.sorting, T.stuck, T.phase = nil, nil, nil, nil, nil, nil, nil, nil
  T.lost = {}
  T.restart()
  T.rev = T.rev + 1
  if T.frame and T.frame:IsShown() then T.draw() end
end

-- forget what was sent, and start again with the plan
-- told: [name] = the job they heard by whisper. posted: [name] = the job the chat heard, once all team lines are out.
T.lost = {}                           -- [name] = true: a whisper did not reach them in this match
function T.restart() T.planSent, T.told, T.posted, T.step = nil, {}, nil, 1 end
T.restart()

local function fullName(unit)
  local n, second = ns.try(UnitName, unit)
  if type(n) ~= "string" or n == "" or n == UNKNOWNOBJECT then return end
  if type(second) == "string" and second ~= "" then
    return n .. (RegionalUniqueNamesEnabled and ns.try(RegionalUniqueNamesEnabled) and " " or "-") .. second
  end
  return n
end
T.fullName = fullName

-- Role and where it comes from: your correction, the talents, the role set in the game. "Damage" in the game is no news:
-- battlegrounds give it to everybody, healers too.
function T.role(unit, name, class)
  if ns.db.roles[name] then return ns.db.roles[name], "you" end
  local set, heals = ns.try(UnitGroupRolesAssigned, unit), nil
  if ns.Talents.TREES[class] then heals = ns.Talents.of(name) end
  if heals then return "HEALER", "talents" end
  if set == "TANK" then return set, "set" end
  if heals == false then return "DAMAGER", "talents" end
  if set == "HEALER" then return set, "set" end
end
local FROM = { you = "  set by you", set = "  role set" }
-- everyone in the group who is online: { name, class, role, unit, group, level }
function T.roster()
  if ns.testing and not IsInGroup() then return T.fakeRoster() end
  local out = {}
  local function add(unit, index)
    if not ns.try(UnitExists, unit) or ns.try(UnitIsConnected, unit) == false then return end
    local name = fullName(unit)
    local _, class = ns.try(UnitClass, unit)
    if not name or not class then return end
    local role, from = T.role(unit, name, class)
    local _, _, group = ns.try(index and GetRaidRosterInfo, index)
    local id = ns.try(UnitIsUnit, unit, "player")
    out[#out + 1] = { name = name, class = class, role = role, from = from, unit = unit, index = index, group = group, me = id, level = ns.try(UnitLevel, unit) }
  end
  if IsInRaid() then for i = 1, GetNumGroupMembers() do add("raid" .. i, i) end
  else add("player"); for i = 1, 4 do add("party" .. i) end end
  return out
end
function T.fakeRoster()
  local all = { { "Borin", "WARRIOR", "TANK" }, { "Selka", "PRIEST", "HEALER" }, { "Mira", "DRUID", "TANK" }, { "Tovik", "ROGUE" }, { "Ashe", "HUNTER" }, { "Wend", "MAGE" },
    { "Lumen", "PALADIN", "HEALER" }, { "Hexa", "WARLOCK" }, { "Ragan", "SHAMAN", "HEALER" }, { "Pike", "WARRIOR" }, { "Olin", "DRUID", "HEALER" }, { "Fenn", "ROGUE" },
    { "Quill", "HUNTER" }, { "Sable", "MAGE" }, { "Dorn", "PALADIN" } }
  local out = {}
  for i = 1, ns.testing and R[ns.testing.bg].size or 15 do out[i] = { name = all[i][1], class = all[i][2], role = ns.db.roles[all[i][1]] or all[i][3], group = math.ceil(i / 5) } end
  return out
end

-- ---------------------------------------------------------------- premade or strangers
-- Remember who is in the group outside a battleground. Kept in the settings, so that a /reload in the match is no problem.
function T.remember()
  local _, kind = ns.try(GetInstanceInfo)
  if ns.bg or ns.testing or kind == "pvp" or ns.try(IsInGroup, LE_PARTY_CATEGORY_INSTANCE or 2) then return end
  local home = {}
  if IsInGroup() then for _, p in ipairs(T.roster()) do home[p.name] = true end end
  ns.db.home = home
end
-- how many of the people here came with you, you included; 1 when you came alone
function T.mates()
  local k, all = 0, T.roster()
  for _, p in ipairs(all) do if p.me or ns.db.home[p.name] then k = k + 1 end end
  return k, #all
end
-- A premade: the group you queued with is most of the team. A party of five among strangers is not.
function T.premade()
  if ns.db.wording ~= "auto" then return ns.db.wording == "premade" end
  if not ns.bg then return false end
  local brought = 0
  for _ in pairs(ns.db.home) do brought = brought + 1 end
  local k, all = T.mates()
  return brought >= 0.6 * R[ns.bg].size and k >= 0.6 * all
end
ns.on("PLAYER_ENTERING_WORLD", function() ns.run(T.remember) end)
ns.on("GROUP_ROSTER_UPDATE", function() ns.run(T.remember) end)

-- The plan as it goes to chat. The name behind it tells other people where it comes from, and tells other BG Coach users
-- that somebody already coaches. Once per match, and no link: /bgc note turns it off.
T.NOTE = " [BG Coach addon]"
-- the addon's own words, in jargon for a premade. What you wrote yourself stays as it is.
local function word(line, plan) return plan.custom and line or ns.Plays.word(line, T.premade()) end
function T.planLine(plan)
  if plan.goal == "" then return "" end
  return word(A.summary(plan, ns.faction()), plan) .. (ns.db.note and T.NOTE or "")
end

-- the name in the colour of the class
function T.colored(p)
  local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[p.class or ""]
  return c and c.colorStr and "|c" .. c.colorStr .. p.name .. "|r" or p.name
end
local function bg() return ns.bg or ns.testing and ns.testing.bg or ns.db.group.bg end
function T.plan() return ns.Plays.plan(bg()) end

function T.rebuild()
  local players = T.roster()
  T.short = A.shortNames(players)
  T.teams = nil
  if #players >= 3 then
    -- the raid groups are the teams; the leader may improve them. Without usable groups: teams with names.
    local move = T.mayMove()
    T.teams = A.parties(T.plan(), players, ns.faction(), move)
    if not T.teams then
      T.teams = A.build(T.plan(), players, ns.faction())
      if move and A.raidGroups(T.teams) then for t, team in ipairs(T.teams) do team.group = t end end
    end
  end
  T.sent, T.picked, T.edited = nil, nil, nil
  T.rev = T.rev + 1
  if T.frame and T.frame:IsShown() then T.draw() end
end

-- keep up with people joining and leaving: free to reshuffle until the teams were sent, careful after that
function T.follow(phase)
  if phase ~= T.phase then T.phase = phase; if not T.sent then T.key = nil end end
  if T.sorting then return end
  local players = T.roster()
  local key = {}
  for i, p in ipairs(players) do key[i] = p.name .. (p.role or "") .. (p.group or "") end
  table.sort(key); key = table.concat(key, ";")
  if key == T.key then return end
  T.key = key
  if not T.teams or not (T.sent or T.edited) then T.rebuild() return end
  T.short = A.shortNames(players)
  if A.reconcile(T.teams, players) then T.rev = T.rev + 1 end
  if T.frame and T.frame:IsShown() then T.draw() end
end

-- What still has to be said, one click at a time: { does = "send the teams", show = text, macro = ..., done = function,
-- left = clicks to go }. First the plan. Then the teams in chat, so that everybody knows who goes where. Then a whisper with
-- the details for the few jobs that decide matches, and the whole story for who joined later. db.brief leaves parts out.
local function whisper(name, line)
  if ns.testing then return "/bgcecho (to " .. name .. ") " .. line end
  return "/w " .. name .. " " .. line
end
-- Battlegrounds mix players of different rulesets, and a whisper does not cross that line: "No player named ... is currently
-- playing". So whisper everybody, and who can't be reached hears their job in chat.
ns.on("CHAT_MSG_SYSTEM", function(msg)
  msg = ns.plain(msg)
  if not ns.bg or type(msg) ~= "string" or not ERR_CHAT_PLAYER_NOT_FOUND_S then return end
  for name in pairs(T.told) do
    if msg:lower() == ERR_CHAT_PLAYER_NOT_FOUND_S:format(name):lower() then
      T.lost[name], T.told[name] = true, nil
      return
    end
  end
end)
local function room(name) return ns.MAX - #whisper(name, "") end
local function key(t, task) return t .. ":" .. task.text end
function T.outbox()
  local out, mode = {}, ns.db.brief
  if not T.teams or mode == "off" then return out end
  local all = A.whispers(T.teams, T.short, room)
  -- only whispers, but one failed: then the teams go to chat after all
  if mode == "whisper" and not T.posted and T.phase == "prep" then
    for _, w in ipairs(all) do if T.lost[w.name] then mode = "both" break end end
  end
  if mode ~= "whisper" and not T.posted then
    local lines = A.lines(T.teams, T.short)
    for i, l in ipairs(lines) do lines[i] = word(l, T.plan()) end
    lines = A.pack(lines, #ns.slash(), ns.MAX)
    for i = T.step, #lines do
      out[#out + 1] = { does = "send the teams", icon = T.PICTURE, show = table.concat(lines[i], "\n"), macro = ns.macro(table.concat(lines[i], "\n")), done = function()
        T.step = i + 1; T.sent = true
        if i < #lines then return end
        T.posted = {}
        for t, team in ipairs(T.teams) do for _, task in ipairs(team) do for _, p in ipairs(task.players) do T.posted[p.name] = key(t, task) end end end
      end }
    end
  end
  if mode == "chat" then return out end
  local aloud = {}
  for _, w in ipairs(all) do
    -- who read their job in chat only gets a whisper when there is more to say about it
    local knows = mode == "both" and not T.posted or T.posted and T.posted[w.name] == w.key
    local line = word(w.line, T.plan())
    if not w.me and T.told[w.name] ~= w.key and T.lost[w.name] then
      if not knows then aloud[#aloud + 1] = w end
    elseif not w.me and (w.big or not knows) and T.told[w.name] ~= w.key then
      local m, into = whisper(w.name, line), nil
      local text = "|cffff9ad5To " .. (T.short[w.name] or w.name) .. ":|r " .. line
      for _, e in ipairs(out) do if not into and e.who and #e.macro + 1 + #m <= ns.MAX then into = e end end
      if into then
        into.macro, into.show = into.macro .. "\n" .. m, into.show .. "\n" .. text
        table.insert(into.who, w)
      else
        local e = { does = "whisper jobs", icon = "Interface\\Icons\\INV_Letter_15", macro = m, show = text, who = { w } }
        e.done = function() for _, x in ipairs(e.who) do T.told[x.name] = x.key end T.sent = true end
        out[#out + 1] = e
      end
    end
  end
  -- who can't be whispered and was not in the team lines, somebody who joined later for example: a short line in chat
  local lines = {}
  for i, w in ipairs(aloud) do lines[i] = word(w.say, T.plan()) end
  local i = 0
  for _, pack in ipairs(A.pack(lines, #ns.slash(), ns.MAX)) do
    local text, who = table.concat(pack, "\n"), {}
    for _ = 1, #pack do i = i + 1; who[#who + 1] = aloud[i] end
    out[#out + 1] = { does = "say their jobs", icon = T.PICTURE, show = text, macro = ns.macro(text), done = function()
      for _, x in ipairs(who) do T.told[x.name] = x.key end T.sent = true
    end }
  end
  return out
end
-- your own job: nobody whispers that to the coach
function T.myJob()
  for _, w in ipairs(T.teams and A.whispers(T.teams, T.short, room) or {}) do if w.me then return word(w.line, T.plan()) end end
end
function T.next(plan, live)
  local list = {}
  local wait = not live and (not T.sent and ns.Talents.holding() and "talents" or T.arrange())
  if not live and not T.planSent and plan.goal ~= "" then
    local line = T.planLine(plan)
    list[1] = { does = "send the plan", show = line, macro = ns.macro(line), done = function() T.planSent = true; ns.Peers.send("P|" .. bg() .. "|" .. ns.db.plan[bg()]) end }
  end
  -- during the match only finish what was started, and speak up for people who joined after that
  if not wait and (not live or T.sent) then
    for _, e in ipairs(T.outbox()) do list[#list + 1] = e end
  end
  if list[1] then list[1].left = #list end
  return list[1], wait
end
T.BRIEF = { { "both", "Chat, then whispers" }, { "chat", "Only chat" }, { "whisper", "Only whispers" }, { "off", "Only the plan" } }
function T.setBrief(v)
  ns.db.brief = v; T.step = 1
  if ns.Panel.bg then ns.Panel.update() end
  ns.Options.sync()
  if T.frame then T.frame.brief.sync() end
end

-- a team was sent to another base: remember it, so the next order makes sense
function T.move(target)
  if not (T.sent and T.teams and target) then return end
  local s = ns.Panel.state
  local t = A.strike(T.teams, function(k) local b = s.bases[k]; return b and b.owner == "us" and not b.attacker end, target)
  for _, task in ipairs(t and T.teams[t] or {}) do
    if task.trait ~= "guard" then
      task.base, task.place = target, R[s.bg].full[target]; task.text = "attack " .. task.place .. " together and take it"
      task.tip, task.healTip, task.exact, task.quiet = nil, nil, nil, nil
      for _, p in ipairs(task.players) do T.told[p.name] = key(t, task) end -- the chat line told them
    end
  end
  if T.frame and T.frame:IsShown() then T.draw() end
end

-- ---------------------------------------------------------------- the raid groups are the teams: leader or assistant only
local function leads() return IsInRaid() and (ns.try(UnitIsGroupLeader, "player") or ns.try(UnitIsGroupAssistant, "player")) and true or false end
function T.canSort() return leads() and not InCombatLockdown() end
-- may the teams differ from the raid groups as they are now? Not once the match runs: then people know their group.
function T.mayMove()
  return (ns.db.arrange or T.byHand) and not T.stuck and not (ns.bg and T.phase ~= "prep") and leads() and ns.Peers.leading()
end
-- is everybody in the raid group of their team?
function T.settled()
  local want = T.teams and T.teams[1] and T.teams[1].group and A.raidGroups(T.teams)
  if not want then return true end
  for _, p in ipairs(T.roster()) do if want[p.name] and p.group and want[p.name] ~= p.group then return false end end
  return true
end
-- Before the gates open: put people in place by itself. True while that is going on, so that no "GROUP 2" goes out
-- before it is right. If the game does not do it, take the groups as they are.
function T.arrange()
  if T.sorting and GetTime() - (T.sortAt or 0) > 4 then T.giveUp() end
  if T.sorting then return true end
  if T.sent or not ns.bg or T.settled() then return false end
  if not T.mayMove() then T.rebuild() return false end
  if not T.canSort() then return true end                     -- in combat: wait
  T.sorting = 1
  T.sortStep()
  return T.sorting ~= nil
end
function T.giveUp()
  T.sorting, T.stuck, T.byHand = nil, true, nil
  ns.print("the raid groups could not be changed, so the teams follow the groups as they are")
  if not T.sent then T.rebuild() end
end
-- one change at a time; the next follows when the game confirms it
function T.sortStep()
  if not T.sorting then return end
  if not T.canSort() or not T.teams then T.sorting = nil return end
  if T.sorting > 40 then T.giveUp() return end
  local want = A.raidGroups(T.teams)
  if not want then T.sorting = nil; ns.print("these teams don't fit groups of five") return end
  local size, list = {}, T.roster()
  for _, p in ipairs(list) do size[p.group or 0] = (size[p.group or 0] or 0) + 1 end
  for _, p in ipairs(list) do
    local g = want[p.name]
    if g and p.group and p.group ~= g then
      T.sorting, T.sortAt = T.sorting + 1, GetTime()
      if (size[g] or 0) < 5 then SetRaidSubgroup(p.index, g) return end
      for _, q in ipairs(list) do
        if q.group == g and want[q.name] ~= g then SwapRaidSubgroup(p.index, q.index) return end
      end
    end
  end
  T.sorting, T.byHand = nil, nil
  ns.print("the raid groups now match the teams")
end
-- the button: also outside a battleground, and when doing it by itself is off
function T.sort()
  if not T.canSort() then ns.print("you need to be raid leader or assistant, out of combat") return end
  if not ns.Peers.leading() then ns.print("someone else is coaching; two copies sorting would undo each other") return end
  T.stuck, T.byHand = nil, true
  if not T.sent and not T.edited then T.rebuild() end
  T.sorting, T.sortAt = 1, GetTime()
  T.sortStep()
end
ns.on("GROUP_ROSTER_UPDATE", function()
  if T.sorting then C_Timer.After(0.2, function() ns.run(T.sortStep) end) end
  if not ns.Panel.bg and T.frame and T.frame:IsShown() then T.follow() end
end)

-- ---------------------------------------------------------------- window
local W, ROW = 340, 17
local function line(f, i)
  local b = f.lines[i]
  if b then return b end
  b = CreateFrame("Button", nil, f.list)
  f.lines[i] = b
  b:SetSize(W - 28, ROW); b:SetPoint("TOPLEFT", 6, -6 - (i - 1) * ROW)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
  b.sel = b:CreateTexture(nil, "BACKGROUND"); b.sel:SetAllPoints(); b.sel:SetColorTexture(1, 0.82, 0, 0.25)
  b.role = UI.icon(b, 14); b.role:SetPoint("LEFT", 12, 0)
  b.text = UI.text(b, "GameFontHighlightSmall", nil, 1)
  b:SetScript("OnClick", function(self, button) ns.run(T.click, self, button) end)
  UI.tip(b, function(self) if self.player then return self.player.name, "Right click: change the role (and make the teams again).\nLeft click two players: swap them." end end)
  return b
end
function T.click(b, button)
  local p = b.player
  if not p then return end
  if button == "RightButton" then
    ns.db.roles[p.name] = NEXT[p.role or (A.isHealer(p) and "HEALER" or "DAMAGER")]
    T.key = nil
    T.rebuild(); ns.Panel.restart()
  elseif not T.picked then T.picked = { b.task, p }; T.draw()
  else
    local task, q = T.picked[1], T.picked[2]
    T.picked = nil
    local across = A.label(T.teams, task.team) ~= A.label(T.teams, b.task.team) and T.teams[task.team].group
    if across and not (T.canSort() and ns.Peers.leading()) then
      ns.print("these two are in different raid groups; only the raid leader can swap them")
    elseif q.name ~= p.name then
      local i, k
      for n, x in ipairs(task.players) do if x.name == q.name then i = n end end
      for n, x in ipairs(b.task.players) do if x.name == p.name then k = n end end
      if i and k then task.players[i], b.task.players[k] = p, q
        T.rev, T.edited = T.rev + 1, true
        if across then T.sort() end
        -- teams already in chat stay there and the two get a whisper; otherwise start the team lines again
        if ns.db.brief == "chat" or not T.posted then T.step, T.posted = 1, nil end
      end
    end
    T.draw()
  end
end

local function heading(f, n, text)
  local h = line(f, n)
  h.player, h.task = nil, nil
  h.text:SetFontObject("GameFontNormalSmall"); h.text:ClearAllPoints(); h.text:SetPoint("LEFT", 2, 0); h.text:SetWidth(W - 34); h.text:SetText(text)
  h.role:Hide(); h.sel:Hide(); h:Show()
end
function T.draw()
  local f = T.frame
  local n = 0
  f.plan.sync(); f.brief.sync()
  for t, team in ipairs(T.teams or {}) do
    for _, task in ipairs(team) do
      n = n + 1
      heading(f, n, (team.group and "Group " .. team.group or "Team " .. t) .. ": |cffffffff" .. task.text .. "|r")
      for _, p in ipairs(task.players) do
        n = n + 1
        local b = line(f, n)
        b.player, b.task = p, task
        b.text:SetFontObject("GameFontHighlightSmall"); b.text:ClearAllPoints(); b.text:SetPoint("LEFT", 32, 0); b.text:SetWidth(W - 64)
        b.text:SetText(T.colored(p) .. UI.GREY .. (p.from == "talents" and "  talents " .. (select(2, ns.Talents.of(p.name)) or "") or FROM[p.from or ""] or not p.role and ns.Talents.TREES[p.class] and "  role guessed" or "") .. "|r")
        b.role:SetAtlas(ICON[p.role or A.isHealer(p) and "HEALER" or "DAMAGER"]); b.role:SetDesaturated(not p.role and ns.Talents.TREES[p.class] ~= nil); b.role:Show()
        b.sel:SetShown(T.picked and T.picked[2].name == p.name or false)
        b:Show()
      end
    end
  end
  if n == 0 then n = 1; heading(f, 1, "Join a group of three or more to make teams.") end
  for i = n + 1, #f.lines do f.lines[i]:Hide() end
  f.list:SetHeight(n * ROW + 12)
  f:SetHeight(n * ROW + 12 + 60 + 62)
end

function T.toggle()
  if not ns.Panel.built then return end
  local f = T.frame
  if not f then
    f = UI.window("BGCoachTeams", "Teams", T.PICTURE, W, 300, "teams", 60, 40)
    T.frame = f
    f.lines = {}
    f.plan = UI.dropdown(f, 150, function() return ns.Panel.plans(bg()) end, function() return ns.db.plan[bg()] end, function(i) ns.Panel.setPlan(bg(), i); ns.Group.update() end)
    f.plan:SetPoint("TOPLEFT", 176, -29)
    local l = UI.text(f, "GameFontNormal"); l:SetPoint("TOPRIGHT", f.plan, "TOPLEFT", -6, -6); l:SetText("Plan:")
    f.list = UI.inset(f); f.list:SetPoint("TOPLEFT", 8, -60); f.list:SetSize(W - 16, 100)
    f.brief = UI.dropdown(f, 150, function() return T.BRIEF end, function() return ns.db.brief end, T.setBrief); f.brief:SetPoint("BOTTOMLEFT", 176, 33)
    local m = UI.text(f, "GameFontNormal"); m:SetPoint("TOPRIGHT", f.brief, "TOPLEFT", -6, -6); m:SetText("Tell the team:")
    local a = UI.button(f, "Make again", 110, function() T.rebuild(); ns.Panel.restart() end); a:SetPoint("BOTTOMLEFT", 8, 8)
    local c = UI.button(f, "Arrange raid", 110, function() ns.run(T.sort) end); c:SetPoint("BOTTOMRIGHT", -12, 8)
    UI.tip(a, function() return "Make again", "Deals the teams out again with the current players, roles and plan." end)
    UI.tip(c, function() return "Arrange the raid groups", "Moves players so that every team is one raid group. Parties stay together where possible. In a battleground this happens by itself before the gates open, unless you turned it off. Leader or assistant only." end)
  end
  if f:IsShown() then f:Hide() return end
  f.place()
  if not T.teams then T.rebuild() end
  f:Show(); T.draw()
end
