-- Your own plan, one per battleground: which raid group does what, and the words your team gets to read.
-- Saved as ns.db.custom[bg] = { name, goal, jobs = { { g = raid group, n = players or 0 for the rest, who, text, tip } } }.
-- It is one more plan in the list ("custom" instead of a number). Your words go out as you typed them, also in a premade.
local _, ns = ...
local UI, R, A = ns.UI, ns.Rules, ns.Assign
local C = { draft = {}, dirty = {} }
ns.Custom = C
C.ROWS = 8
C.MAX = { name = 24, goal = 200, text = 170, tip = 200 }      -- bytes; a click can send 255, with the command and the names
local EMPTY = "no order"

-- what kind of player fits a job. only = the battlegrounds where it makes sense
C.WHO = {
  { "any", "Anyone" }, { "healer", "Healer" }, { "carrier", "Flag carrier", only = { WSG = true, DI = true } },
  { "guard", "Base guard", only = { AB = true, DI = true } }, { "defend", "Flag defender", only = { WSG = true } },
  { "fast", "Fast or stealth" }, { "slow", "Slows enemies" }, { "tank", "Tank" },
}
function C.groups(bg) return R[bg].size / 5 end

-- One line, without links and colours. A macro can't hold a line break, and the game reads "|" and "%" in chat as codes.
function C.clean(s)
  s = tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|H.-|h(.-)|h", "%1"):gsub("|r", "")
  return (s:gsub("%%", " percent"):gsub("[%c|]", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
end
local function copy(p)
  local out = { name = C.clean(p.name), goal = C.clean(p.goal), jobs = {} }
  for i, j in ipairs(p.jobs) do out.jobs[i] = { g = j.g, n = j.n, who = j.who, text = C.clean(j.text), tip = C.clean(j.tip) } end
  return out
end

-- The base an order is about, so that the advice during the match knows who is busy where: the first one it names.
local function baseOf(bg, text)
  local best, at
  for k, full in pairs(R[bg].full or {}) do
    local i = text:lower():find(full:lower(), 1, true) or text:lower():find("%f[%w]" .. R[bg].label[k]:lower() .. "%f[%W]")
    if i and (not at or i < at) then best, at = k, i end
  end
  return best
end
local function task(bg, j, n)
  local t = { n = n, text = j.text, exact = true, base = baseOf(bg, j.text), tip = j.tip ~= "" and j.tip or nil }
  if j.who == "healer" then t.heal = 10 * n
  elseif j.who ~= "any" then t.trait = j.who; t.carrier = j.who == "carrier" or nil; t.defend = j.who == "defend" or nil end
  if not t.heal and (not t.trait or n > 2) then t.heal = 1 end
  return t
end

-- A saved or draft plan in the form of the plans in Plays.lua. teams(players, faction, groups, sizes): groups are the raid
-- groups there are, sizes how many players each has; without them the players are dealt out in fives.
function C.make(bg, saved)
  local own = { custom = true, groups = C.groups(bg), name = saved.name ~= "" and saved.name or "My plan", goal = saved.goal, why = "Your own plan." }
  function own.teams(n, _, groups, sizes)
    local out = {}
    if not groups then
      groups, sizes = {}, {}
      for i = 1, math.ceil(n / 5) do groups[i], sizes[i] = i, math.min(5, n - 5 * (i - 1)) end
    end
    for i, g in ipairs(groups) do
      local part, left, team, rest = groups[#groups] <= own.groups and g or i, sizes[i], {}, nil
      for _, j in ipairs(saved.jobs) do if j.g == part and j.text ~= "" then
        if j.n == 0 then rest = rest or j
        elseif left > 0 then local k = math.min(j.n, left); team[#team + 1] = task(bg, j, k); left = left - k end
      end end
      if left > 0 then team[#team + 1] = rest and task(bg, rest, left) or { n = left, text = EMPTY, quiet = true } end
      out[i] = team
    end
    return out
  end
  return own
end
function C.plan(bg)
  local saved = ns.db.custom[bg]
  return type(saved) == "table" and type(saved.jobs) == "table" and C.make(bg, saved) or nil
end

-- a built-in plan as a starting point
function C.from(bg, i)
  local p, f = ns.Plays.openers[bg][i], ns.faction()
  local out = { name = "My plan", goal = (A.summary(p, f):gsub("^PLAN: ", "")), jobs = {} }
  for g, team in ipairs(A.template(p, R[bg].size, f)) do
    local main
    for _, t in ipairs(team) do if not t.carrier and not (t.trait and t.n <= 2) and (not main or t.n > main.n) then main = t end end
    for _, t in ipairs(team) do
      out.jobs[#out.jobs + 1] = { g = g, n = t == main and 0 or t.n, who = t.trait or "any", text = t.text .. ".", tip = (t.tip or ""):gsub("{base}", t.place or "the base") }
    end
  end
  return out
end

-- what is wrong with it: a text that stops you from saving, and a hint that does not
function C.check(bg, p)
  local any, hint = false, nil
  for g = 1, C.groups(bg) do
    local sum, rest, jobs = 0, 0, 0
    for i, j in ipairs(p.jobs) do if j.g == g then
      if C.clean(j.text) == "" then
        if C.clean(j.tip) ~= "" then return "Line " .. i .. " has a whisper but no order." end
      else
        jobs = jobs + 1; any = true
        if j.n == 0 then rest = rest + 1 else sum = sum + j.n end
      end
    end end
    if rest > 1 then return "Group " .. g .. " has two jobs for everyone else." end
    if sum > 5 then return "Group " .. g .. " has jobs for " .. sum .. " players, but a raid group is five." end
    if rest == 1 and sum == 5 then return "Group " .. g .. " has nobody left for the job of everyone else." end
    if jobs == 0 then hint = hint or "Group " .. g .. " gets no order."
    elseif rest == 0 and sum < 5 then hint = hint or (5 - sum) .. " of group " .. g .. " get no order." end
  end
  if not any then return "Write at least one order." end
  return nil, hint
end

-- ---------------------------------------------------------------- window
local W, TOP, ROW = 790, 124, 26
local X = { 12, 92, 192, 332, 560 }          -- group, players, who, order, whisper
local WHISPER = "Optional. Goes to each player with this job. {carrier}, {healer} and {base} become the flag carrier's name, a healer's name and the base of the order."

local function pad(p) for i = #p.jobs + 1, C.ROWS do p.jobs[i] = { g = 1, n = 1, who = "any", text = "", tip = "" } end return p end
local function current() return C.draft[C.bg] end
local function input(f, w, max, tip, get, set)
  local e = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
  e:SetSize(w, 20); e:SetAutoFocus(false); e:SetFontObject("GameFontHighlightSmall"); e:SetMaxBytes(max + 1)
  e:SetScript("OnTextChanged", function(self, typed) if typed then set(self:GetText()); C.dirty[C.bg] = true; ns.run(C.show) end end)
  e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  e.sync = function() e:SetText(get() or ""); e:SetCursorPosition(0) end
  UI.tip(e, function() local t = e:GetText(); return tip[1], (t ~= "" and t .. "\n\n" or "") .. tip[2] end)
  C.inputs[#C.inputs + 1] = e
  e:SetScript("OnTabPressed", function(self)
    for i, x in ipairs(C.inputs) do if x == self then self:ClearFocus(); C.inputs[i % #C.inputs + 1]:SetFocus() return end end
  end)
  return e
end

local function build()
  local f = UI.window("BGCoachCustom", "Your own plan", "Interface\\Icons\\INV_Misc_Note_01", W, 510, "custom", 0, 20)
  C.frame, C.inputs, C.syncs = f, {}, {}
  local function label(text, x, y) local t = UI.text(f, "GameFontNormalSmall"); t:SetPoint("TOPLEFT", x, y); t:SetText(text) return t end
  local function at(w, x, y) w:SetPoint("TOPLEFT", x, y); C.syncs[#C.syncs + 1] = w.sync return w end
  local function drop(w, x, y, options, get, set)
    return at(UI.dropdown(f, w, options, get, function(v) set(v); C.dirty[C.bg] = true; C.show() end), x, y)
  end
  f.bg = UI.dropdown(f, 150, function() return { { "WSG", R.WSG.name }, { "AB", R.AB.name }, { "DI", R.DI.name } } end, function() return C.bg end, function(v) C.open(v) end)
  at(f.bg, 66, -30)
  label("Start from:", 236, -37)
  f.from = drop(170, 304, -30, function() local o = {} for i, p in ipairs(ns.Plays.openers[C.bg]) do o[i] = { i, p.name } end return o end,
    function() return current().from end, function(i) C.draft[C.bg] = pad(C.from(C.bg, i)); C.draft[C.bg].from = i; C.sync() end)
  f.from:SetDefaultText("Built-in plan")
  UI.tip(f.from, function() return "Start from a built-in plan", "Replaces everything below. What you saved stays until you save again." end)
  label("Name:", 496, -37)
  f.name = at(input(f, 236, C.MAX.name, { "Name", "How the plan is called in the list. Your team doesn't see it." }, function() return current().name end, function(v) current().name = v end), 538, -33)
  label("Plan for chat:", 14, -69)
  f.goal = at(input(f, W - 128, C.MAX.goal, { "Plan for chat", "The first message, after \"PLAN:\". Leave it empty to send only the orders." }, function() return current().goal end, function(v) current().goal = v end), 112, -65)
  for i, t in ipairs({ "Raid group", "Players", "Best suited", "Order in chat", "Whisper (optional)" }) do label(t, X[i] + 4, -TOP + 16) end

  f.rows = {}
  for i = 1, C.ROWS do
    local y, r = -TOP - (i - 1) * ROW, {}
    local function job() return current().jobs[i] end
    f.rows[i] = r
    r.g = drop(76, X[1], y, function() local o = {} for g = 1, C.groups(C.bg) do o[g] = { g, "Group " .. g } end return o end, function() return job().g end, function(v) job().g = v end)
    r.n = drop(96, X[2], y, function() return { { 1, "1 player" }, { 2, "2 players" }, { 3, "3 players" }, { 4, "4 players" }, { 0, "The rest" } } end, function() return job().n end, function(v) job().n = v end)
    r.who = drop(130, X[3], y, function() local o = {} for _, x in ipairs(C.WHO) do if not x.only or x.only[C.bg] then o[#o + 1] = x end end return o end, function() return job().who end, function(v) job().who = v end)
    r.text = at(input(f, 210, C.MAX.text, { "Order in chat", "Goes to chat after the group, and after the names if the job is not for the whole group. An empty line is not used." }, function() return job().text end, function(v) job().text = v end), X[4] + 6, y - 2)
    r.tip = at(input(f, 210, C.MAX.tip, { "Whisper", WHISPER }, function() return job().tip end, function(v) job().tip = v end), X[5] + 6, y - 2)
  end
  local y = -TOP - C.ROWS * ROW - 6
  local box = UI.inset(f); box:SetPoint("TOPLEFT", 8, y); box:SetSize(W - 16, 136)
  label("Your team reads, with made-up names:", 16, y - 7)
  f.preview = UI.text(box, "GameFontHighlightSmall", W - 36, 9); f.preview:SetPoint("TOPLEFT", 8, -22)
  box:EnableMouse(true); UI.tip(box, function() return "Your team reads", f.preview:GetText() end)
  f.status = UI.text(f, "GameFontNormalSmall", 400, 1); f.status:SetPoint("BOTTOMLEFT", 14, 14)
  f.del = UI.button(f, "Delete", 90, function() ns.run(C.delete) end); f.del:SetPoint("BOTTOMRIGHT", -256, 8)
  f.undo = UI.button(f, "Undo changes", 110, function() C.draft[C.bg] = nil; ns.run(C.open, C.bg) end); f.undo:SetPoint("BOTTOMRIGHT", -140, 8)
  f.save = UI.button(f, "Save and use", 124, function() ns.run(C.save) end); f.save:SetPoint("BOTTOMRIGHT", -12, 8)
  UI.tip(f.del, function() return "Delete", "Removes the saved plan and goes back to the built-in one. The text stays here until you close the game." end)
end

-- the chat messages of the draft, as they would go out
function C.preview()
  local p = copy(current())
  local plan, people = C.make(C.bg, p), {}
  for i, q in ipairs(ns.Teams.fakeRoster()) do if i <= R[C.bg].size then people[#people + 1] = q end end
  local lines = A.lines(A.parties(plan, people, ns.faction(), false) or {}, {})
  if p.goal ~= "" then table.insert(lines, 1, A.summary(plan, ns.faction())) end
  return lines
end
function C.show()
  local f = C.frame
  local wrong, hint = C.check(C.bg, current())
  f.preview:SetText(wrong and "" or table.concat(C.preview(), "\n"))
  f.save:SetEnabled(not wrong)
  f.del:SetEnabled(ns.db.custom[C.bg] ~= nil)
  f.undo:SetEnabled(C.dirty[C.bg] and true or false)
  local state = C.dirty[C.bg] and "Not saved yet." or not ns.db.custom[C.bg] and "" or ns.db.plan[C.bg] == "custom" and "Saved and in use." or "Saved, not in use."
  f.status:SetText(wrong and "|cffff6060" .. wrong .. "|r" or (hint and hint .. " " or "") .. state)
end
function C.sync() for _, s in ipairs(C.syncs) do s() end C.show() end

function C.open(bg)
  C.bg = bg
  if not C.draft[bg] then
    local n = ns.db.plan[bg]
    C.draft[bg] = pad(C.plan(bg) and copy(ns.db.custom[bg]) or C.from(bg, ns.Plays.openers[bg][n] and n or 1))
    C.dirty[bg] = nil
  end
  if not C.frame then build() end        -- after that: the menus are filled while they are made
  C.sync()
  if not C.frame:IsShown() then C.frame.place(); C.frame:Show() end
end
function C.toggle(bg)
  if not ns.Panel.built then ns.print("still loading, try again after combat") return end
  if C.frame and C.frame:IsShown() then C.frame:Hide() else C.open(bg or ns.bg or ns.testing and ns.testing.bg or C.bg or ns.db.group.bg) end
end
function C.save()
  if C.check(C.bg, current()) then return end
  local p, jobs = copy(current()), {}
  for _, j in ipairs(p.jobs) do if j.text ~= "" then jobs[#jobs + 1] = j end end
  p.jobs = jobs
  ns.db.custom[C.bg], C.draft[C.bg] = p, nil
  ns.Panel.setPlan(C.bg, "custom"); ns.Group.update()
  C.open(C.bg)
end
function C.delete()
  ns.db.custom[C.bg] = nil
  C.dirty[C.bg] = true
  if ns.db.plan[C.bg] == "custom" then ns.Panel.setPlan(C.bg, 1); ns.Group.update() end
  C.sync()
end
