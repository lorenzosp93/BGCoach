-- Who is in which team. Reads the raid, runs the assigner, and shows the result in a window you can correct.
local _, ns = ...
local A, UI, R = ns.Assign, ns.UI, ns.Rules
local T = { rev = 0 }
ns.Teams = T
local ROLE = { HEALER = "|cff60ff70heal|r", TANK = "|cff6fb7fftank/FC|r", DAMAGER = "|cffff9a7adps|r" }
local NEXT = { HEALER = "TANK", TANK = "DAMAGER", DAMAGER = "HEALER" }

function T.reset()
  T.teams, T.short, T.sent, T.key, T.picked = nil, nil, nil, nil, nil
  T.restart()
  T.rev = T.rev + 1
  if T.frame and T.frame:IsShown() then T.draw() end
end

-- forget what was sent, and start again with the plan
function T.restart() T.planSent, T.told, T.step = nil, {}, 1 end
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

-- everyone in the group who is online: { name, class, role, unit, group, level }
function T.roster()
  if ns.testing and not IsInGroup() then return T.fakeRoster() end
  local out = {}
  local function add(unit, index)
    if not ns.try(UnitExists, unit) or ns.try(UnitIsConnected, unit) == false then return end
    local name = fullName(unit)
    local _, class = ns.try(UnitClass, unit)
    if not name or not class then return end
    local role = ns.try(UnitGroupRolesAssigned, unit)
    if role == "NONE" then role = nil end
    local _, _, group = ns.try(index and GetRaidRosterInfo, index)
    local id = ns.try(UnitIsUnit, unit, "player")
    out[#out + 1] = { name = name, class = class, role = ns.db.roles[name] or role, unit = unit, index = index, group = group, me = id, level = ns.try(UnitLevel, unit) }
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
  for i = 1, ns.testing and R[ns.testing.bg].size or 15 do out[i] = { name = all[i][1], class = all[i][2], role = ns.db.roles[all[i][1]] or all[i][3] } end
  return out
end

-- The plan as it goes to chat. The name behind it tells other people where it comes from, and tells other BG Coach users
-- that somebody already coaches. Once per match, and no link: /bgc note turns it off.
T.NOTE = " [BG Coach addon]"
function T.planLine(plan) return A.summary(plan, ns.faction()) .. (ns.db.note and T.NOTE or "") end

local function bg() return ns.bg or ns.testing and ns.testing.bg or ns.db.group.bg end
function T.plan()
  local list = ns.Plays.openers[bg()]
  return list[ns.db.plan[bg()]] or list[1]
end

function T.rebuild()
  local players = T.roster()
  T.short = A.shortNames(players)
  T.teams = #players >= 3 and A.build(T.plan(), players, ns.faction()) or nil
  T.sent, T.picked = nil, nil
  T.rev = T.rev + 1
  if T.frame and T.frame:IsShown() then T.draw() end
end

-- keep up with people joining and leaving: free to reshuffle until the teams were sent, careful after that
function T.follow()
  local players = T.roster()
  local key = {}
  for i, p in ipairs(players) do key[i] = p.name .. (p.role or "") end
  table.sort(key); key = table.concat(key, ";")
  if key == T.key then return end
  T.key = key
  if not T.sent or not T.teams then T.rebuild() return end
  T.short = A.shortNames(players)
  if A.reconcile(T.teams, players) then T.rev = T.rev + 1 end
  if T.frame and T.frame:IsShown() then T.draw() end
end

-- What still has to be said, one click at a time: { show = text, macro = ..., done = function, left = clicks to go }.
-- First the plan in chat, then the teams: whispered to each player, or as team lines in chat (db.tell).
local function whisper(w)
  if ns.testing then return "/bgcecho (whisper to " .. w.name .. ") " .. w.line end
  return "/w " .. w.name .. " " .. w.line
end
function T.outbox()
  local out = {}
  if not T.teams or ns.db.tell == "off" then return out end
  if ns.db.tell == "chat" then
    local lines = A.pack(A.lines(T.teams, T.short), ns.MAX)
    for i = T.step, #lines do
      out[#out + 1] = { show = lines[i], macro = ns.slash() .. lines[i], done = function() T.step = i + 1; T.sent = true
        for _, w in ipairs(A.whispers(T.teams, T.short, 200)) do T.told[w.name] = w.key end end }
    end
    return out
  end
  for _, w in ipairs(A.whispers(T.teams, T.short, 190)) do
    if T.told[w.name] ~= w.key then
      local m, last = whisper(w), out[#out]
      local text = "|cffff9ad5To " .. (T.short[w.name] or w.name) .. ":|r " .. w.line
      if last and #last.macro + 1 + #m <= 255 then
        last.macro, last.show = last.macro .. "\n" .. m, last.show .. "\n" .. text
        table.insert(last.who, w)
      else
        local e = { macro = m, show = text, who = { w } }
        e.done = function() for _, x in ipairs(e.who) do T.told[x.name] = x.key end T.sent = true end
        out[#out + 1] = e
      end
    end
  end
  return out
end
-- the player's own job: nobody whispers it to the coach
function T.myJob()
  for t, team in ipairs(T.teams or {}) do for _, task in ipairs(team) do for _, p in ipairs(task.players) do
    if p.me then return "You: TEAM " .. t .. ", " .. task.text .. "." end
  end end end
end
function T.next(plan, live)
  local list = {}
  if not live and not T.planSent then
    local line = T.planLine(plan)
    list[1] = { show = line, macro = ns.slash() .. line, done = function() T.planSent = true; ns.Peers.send("P|" .. bg() .. "|" .. ns.db.plan[bg()]) end }
  end
  -- during the match only speak up for people who joined after the teams were sent
  if not live or (T.sent and ns.db.tell == "whisper") then
    for _, e in ipairs(T.outbox()) do list[#list + 1] = e end
  end
  if list[1] then list[1].left = #list end
  return list[1]
end
local TELL = { whisper = "chat", chat = "off", off = "whisper" }
T.TELL = { whisper = "Tell: whisper", chat = "Tell: chat", off = "Tell: plan only" }

-- a team was sent to another base: remember it, so the next order makes sense
function T.move(target)
  if not (T.sent and T.teams and target) then return end
  local s = ns.Panel.state
  local t = A.strike(T.teams, function(k) local b = s.bases[k]; return b and b.owner == "us" and not b.attacker end, target)
  for _, task in ipairs(t and T.teams[t] or {}) do
    if task.trait ~= "guard" then
      task.base = target; task.text = R[s.bg].label[target]
      for _, p in ipairs(task.players) do T.told[p.name] = t .. ":" .. task.text end -- the chat line told them
    end
  end
  if T.frame and T.frame:IsShown() then T.draw() end
end

-- ---------------------------------------------------------------- sort the raid groups to match: leader or assistant only
function T.canSort() return IsInRaid() and not InCombatLockdown() and (ns.try(UnitIsGroupLeader, "player") or ns.try(UnitIsGroupAssistant, "player")) and true or false end
-- one change at a time; the next follows when the game confirms it
function T.sortStep()
  if not T.sorting then return end
  if not T.canSort() or not T.teams or T.sorting > 40 then T.sorting = nil return end
  local want = A.raidGroups(T.teams)
  if not want then T.sorting = nil; ns.print("these teams don't fit groups of five") return end
  local size, list = {}, T.roster()
  for _, p in ipairs(list) do size[p.group or 0] = (size[p.group or 0] or 0) + 1 end
  for _, p in ipairs(list) do
    local g = want[p.name]
    if g and p.group and p.group ~= g then
      T.sorting = T.sorting + 1
      if (size[g] or 0) < 5 then SetRaidSubgroup(p.index, g) return end
      for _, q in ipairs(list) do
        if q.group == g and want[q.name] ~= g then SwapRaidSubgroup(p.index, q.index) return end
      end
    end
  end
  T.sorting = nil
  ns.print("raid groups now match the teams")
end
function T.sort()
  if not T.canSort() then ns.print("you need to be raid leader or assistant, out of combat") return end
  if not ns.Peers.leading() then ns.print("someone else is coaching; two copies sorting would undo each other") return end
  T.sorting = 1
  T.sortStep()
end
ns.on("GROUP_ROSTER_UPDATE", function()
  if T.sorting then C_Timer.After(0.2, function() ns.run(T.sortStep) end) end
  if not ns.Panel.bg and T.frame and T.frame:IsShown() then T.follow() end
end)

-- ---------------------------------------------------------------- window
local function line(f, i)
  local b = f.lines[i]
  if b then return b end
  b = CreateFrame("Button", nil, f)
  f.lines[i] = b
  b:SetSize(284, 15); b:SetPoint("TOPLEFT", 8, -28 - (i - 1) * 15)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.sel = b:CreateTexture(nil, "BACKGROUND"); b.sel:SetAllPoints(); b.sel:SetColorTexture(1, 0.82, 0, 0.25)
  b.text = UI.text(b, 10); b.text:SetPoint("LEFT"); b.text:SetWidth(210); b.text:SetWordWrap(false)
  b.role = UI.text(b, 10); b.role:SetPoint("RIGHT"); b.role:SetWidth(66); b.role:SetJustifyH("RIGHT")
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
    if q.name ~= p.name then
      local i, k
      for n, x in ipairs(task.players) do if x.name == q.name then i = n end end
      for n, x in ipairs(b.task.players) do if x.name == p.name then k = n end end
      if i and k then task.players[i], b.task.players[k] = p, q; T.rev = T.rev + 1; T.step = 1 end
    end
    T.draw()
  end
end

function T.draw()
  local f = T.frame
  local n = 0
  f.title:SetText("Teams: " .. T.plan().name)
  for t, team in ipairs(T.teams or {}) do
    for _, task in ipairs(team) do
      n = n + 1
      local h = line(f, n)
      h.player, h.task = nil, nil
      h.text:SetWidth(280); h.text:SetText("|cff66e0ffTEAM " .. t .. "|r  |cffffd100" .. task.text .. "|r"); h.role:SetText(""); h.sel:Hide(); h:Show()
      for _, p in ipairs(task.players) do
        n = n + 1
        local b = line(f, n)
        b.player, b.task = p, task
        local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[p.class]
        b.text:SetWidth(210)
        b.text:SetText("   " .. (c and c.colorStr and ("|c" .. c.colorStr .. p.name .. "|r") or p.name))
        b.role:SetText(p.role and ROLE[p.role] or A.isHealer(p) and ROLE.HEALER .. "?" or "|cff8a93a0?|r")
        b.sel:SetShown(T.picked and T.picked[2].name == p.name or false)
        b:Show()
      end
    end
  end
  if n == 0 then
    n = 1
    local h = line(f, 1)
    h.player = nil; h.text:SetWidth(280); h.text:SetText("Join a group of 3 or more to make teams."); h.role:SetText(""); h.sel:Hide(); h:Show()
  end
  for i = n + 1, #f.lines do f.lines[i]:Hide() end
  f.foot:SetPoint("TOPLEFT", 8, -34 - n * 15)
  f:SetHeight(n * 15 + 62)
end

function T.toggle()
  if not ns.Panel.built then return end
  local f = T.frame
  if not f then
    f = CreateFrame("Frame", "BGCoachTeams", UIParent)
    T.frame = f
    f.lines = {}
    f:SetFrameStrata("HIGH"); f:SetWidth(300); UI.back(f, 0.94); UI.movable(f, "teams", 120, 60)
    f.title = UI.text(f, 12, 0.4, 0.88, 1); f.title:SetPoint("TOPLEFT", 8, -8)
    local x = UI.button(f, "x", 18, function() f:Hide() end); x:SetPoint("TOPRIGHT", -5, -5)
    f.foot = CreateFrame("Frame", nil, f); f.foot:SetSize(284, 20)
    local a = UI.button(f.foot, "Make again", 68, function() T.rebuild(); ns.Panel.restart() end); a:SetPoint("LEFT")
    local b = UI.button(f.foot, "Plan >", 52, function()
      if ns.Panel.bg then ns.Panel.nextPlan() return end
      local k = bg(); ns.db.plan[k] = ns.db.plan[k] % #ns.Plays.openers[k] + 1; T.rebuild(); ns.Group.update()
    end); b:SetPoint("LEFT", 72, 0)
    local c = UI.button(f.foot, "Sort raid", 62, function() ns.run(T.sort) end); c:SetPoint("LEFT", 128, 0)
    local d = UI.button(f.foot, T.TELL[ns.db.tell], 90, function(self)
      ns.db.tell = TELL[ns.db.tell] or "whisper"; self.label:SetText(T.TELL[ns.db.tell])
      T.step = 1; if ns.Panel.bg then ns.Panel.update() end
    end); d:SetPoint("LEFT", 194, 0)
    UI.tip(d, function() return "How players hear their job", "Whisper: each player gets a personal line, one or two players per click, the key jobs first.\nChat: one line per team for everyone.\nPlan only: just the plan in chat." end)
    UI.tip(c, function() return "Sort raid groups", "Puts team 1 in raid group 1, team 2 in group 2 and so on. Leader or assistant only." end)
    f:Hide()
  end
  if f:IsShown() then f:Hide() return end
  f.place()
  if not T.teams then T.rebuild() end
  f:Show(); T.draw()
end
