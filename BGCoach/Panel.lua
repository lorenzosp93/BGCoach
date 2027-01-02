-- The window in a battleground: advice, the SEND button, one button per play, and the callouts.
-- Chat from addons is blocked in battlegrounds, so every button is a secure macro button: your click sends the line, the
-- same as a macro you wrote. The game locks these buttons in combat. Therefore:
--   * out of combat SEND carries the full advice, with names, numbers and timers;
--   * in combat the play buttons with their fixed lines do the job, and the right one lights up.
-- The window can shrink to one button (BGCoachMini) that sends the same as SEND. Both are always there, one is shown.
local _, ns = ...
local R, S = ns.Rules, ns.Strategy
local Pn = { plays = {}, calls = {} }
ns.Panel = Pn
local UI = ns.UI
local NPLAY, NCALL, W = 12, 25, 344
local TOP = 270                 -- where the play buttons start
local ICON, CALLW = 38, 52      -- size of a play button, width of the names in front of the callouts

BINDING_HEADER_BGCOACH = "BG Coach"
_G["BINDING_NAME_CLICK BGCoachSend:LeftButton"] = "Send the current advice"
_G["BINDING_NAME_CLICK BGCoachToggle:LeftButton"] = "Show or minimize the window"
for i = 1, NPLAY do _G["BINDING_NAME_CLICK BGCoachPlay" .. i .. ":LeftButton"] = "Play button " .. i end
for i = 1, NCALL do _G["BINDING_NAME_CLICK BGCoachCall" .. i .. ":LeftButton"] = "Callout button " .. i end

-- ---------------------------------------------------------------- build once
function Pn.build()
  if Pn.built then return end
  Pn.built = true
  local f = CreateFrame("Frame", "BGCoachPanel", UIParent, "DefaultPanelTemplate")
  Pn.frame = f
  f.secure = true
  f:SetFrameStrata("MEDIUM"); f:SetWidth(W)
  UI.movable(f, "panel", 420, 40)
  local P, IN = UI.PAD, W - 2 * UI.PAD

  f.head = UI.text(f, "GameFontHighlight", IN - 26, 1); f.head:SetPoint("TOPLEFT", P, -29)
  local gear = UI.gear(f); gear:SetPoint("TOPRIGHT", -10, -26)
  local coach = UI.button(f, "", 120, function() ns.run(ns.Peers.toggle) end); coach:SetPoint("TOPLEFT", P - 2, -47)
  f.coach = coach
  UI.tip(coach, function()
    return "One coach per team", "Two people sending plans is worse than none. If someone else already sent one (look for [BG Coach addon]), click here: your copy stops asking you to send. Click again to take over.\n\nCallouts are for everyone."
  end)
  local teams = UI.button(f, "Teams", 60, function() ns.Teams.toggle() end); teams:SetPoint("TOPLEFT", P + 120, -47)
  f.plan = UI.dropdown(f, 132, function() return Pn.bg and Pn.plans(Pn.bg) or {} end, function() return Pn.bg and ns.db.plan[Pn.bg] end, function(i) Pn.setPlan(Pn.bg, i) end)
  f.plan:SetPoint("TOPRIGHT", -P, -46)

  local box = UI.inset(f); box:SetPoint("TOPLEFT", 8, -75); box:SetSize(W - 16, 78)
  f.title = UI.text(box, "GameFontNormalLarge", IN - 8, 1); f.title:SetPoint("TOPLEFT", 8, -8)
  f.why = UI.text(box, "GameFontHighlightSmall", IN - 8); f.why:SetPoint("TOPLEFT", 8, -28); f.why:SetHeight(48); f.why:SetJustifyV("TOP")

  local b = UI.message(f, "BGCoachSend", W - 16, 106)
  Pn.send = b
  b:SetPoint("TOPLEFT", 8, -157)
  b:HookScript("PostClick", function() ns.run(Pn.sent) end)

  local cell = (W - 16) / 6
  for i = 1, NPLAY do
    local p = UI.action(f, "BGCoachPlay" .. i, ICON)
    Pn.plays[i] = p
    p:SetPoint("TOPLEFT", 8 + ((i - 1) % 6) * cell + (cell - ICON) / 2, -TOP - math.floor((i - 1) / 6) * (ICON + 17))
    UI.tip(p, function() return p.play and p.play.label, p.line end)
    p:HookScript("PostClick", function() ns.run(Pn.played, p) end)
  end
  Pn.buildMini(f)
  f.rows = {}
  for i = 1, 5 do f.rows[i] = UI.text(f, "GameFontNormalSmall", CALLW, 1) end
  for i = 1, NCALL do
    local c = UI.secure(f, "BGCoachCall" .. i, 50, 21)
    Pn.calls[i] = c
    UI.tip(c, function() return "Callout", c.line end)
  end
  f:Hide()

  local acc = 0
  local tick = CreateFrame("Frame")
  tick:SetScript("OnUpdate", function(_, dt)
    acc = acc + dt
    if acc < 0.5 then return end
    acc = 0
    if Pn.bg then ns.run(Pn.update) end
  end)
end

-- The window as one button: an icon, what a click sends, and how it stands. Also the buttons to get there and back.
function Pn.buildMini(f)
  local w = 252
  local m = UI.plate(UIParent, "BGCoachMini", w, 42)
  Pn.mini = m
  m.secure = true
  m:SetFrameStrata("MEDIUM")
  UI.movable(m, "mini", 420, 200)
  m.dock = function() local l, t = f:GetLeft(), f:GetTop() if l and t then return { l, t } end end   -- where the window was
  f.dropped = function() ns.safely("mini", m.place) end
  m.icon = UI.icon(m.skin, 28); m.icon:SetPoint("LEFT", 7, 0); m.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  m.title = UI.text(m.skin, "GameFontNormal", w - 72, 1); m.title:SetPoint("TOPLEFT", 42, -7)
  m.sub = UI.text(m.skin, "GameFontHighlightSmall", w - 72, 1); m.sub:SetPoint("TOPLEFT", 42, -23)
  m:HookScript("PostClick", function() ns.run(Pn.sent) end)
  UI.tip(m, function() return m.fits and (m.line and "Click to send" or "Nothing to send") or "Locked in combat. A click still sends:", m.line end)
  m:Hide()

  local both = { full = f, mini = m }
  local function switch(name, parent, art, size, program, tip, after)
    local b = UI.switch(parent, name, art, size, both, program)
    b:HookScript("PostClick", function() ns.run(after); ns.Options.sync() end)
    if tip then UI.tip(b, function() return tip[1], tip[2] end) end
    return b
  end
  local x = switch("BGCoachClose", f, "RedButton-Exit", 28, [[ self:GetFrameRef("full"):Hide() ]], { "Close", "For this match. /bgc brings it back." }, function()
    Pn.closed = true
    if ns.testing then ns.safely("test", function() Pn.test("off") end) else ns.print("closed for this match. /bgc brings it back.") end
  end)
  local c = switch("BGCoachMinimize", f, "RedButton-Condense", 28, [[ self:GetFrameRef("full"):Hide() self:GetFrameRef("mini"):Show() ]],
    { "Minimize", "To one button that sends the advice." }, function() ns.db.mini = true end)
  local e = switch("BGCoachExpand", m, "RedButton-Expand", 24, [[ self:GetFrameRef("mini"):Hide() self:GetFrameRef("full"):Show() ]],
    { "Show the whole window" }, function() ns.db.mini = false end)
  x:SetPoint("TOPRIGHT", 0, 3); c:SetPoint("TOPRIGHT", -28, 3); e:SetPoint("RIGHT", -4, 0)
  x:SetFrameLevel(511); c:SetFrameLevel(511)   -- above the title bar, which sits at 510
  -- no picture: only for the key binding, which also works in combat
  Pn.key = switch("BGCoachToggle", UIParent, nil, 1, [[
    if not self:GetAttribute("on") then return end
    local full, mini = self:GetFrameRef("full"), self:GetFrameRef("mini")
    if full:IsShown() then full:Hide() mini:Show() else mini:Hide() full:Show() end
  ]], nil, function() if Pn.bg then Pn.closed = false; ns.db.mini = not f:IsShown() end end)
end
-- outside combat only
local function visible()
  local on = Pn.bg ~= nil and not Pn.closed
  Pn.frame:SetShown(on and not ns.db.mini); Pn.mini:SetShown(on and ns.db.mini)
  Pn.key:SetAttribute("on", Pn.bg and true or nil)
end
-- /bgc in a match: the same as the key
function Pn.toggle()
  local full = Pn.frame:IsShown()
  Pn.closed = false; ns.db.mini = full
  if not ns.safely("layout", Pn.layout) then ns.print("the game locks windows in combat, this one follows after the fight. The key under Keybindings > BG Coach works at once.") end
end

-- ---------------------------------------------------------------- what is on the buttons for this battleground
function Pn.show(bg)
  if not Pn.built then return end
  Pn.bg, Pn.advice, Pn.sentAt, Pn.top, Pn.closed = bg, nil, {}, nil, false
  ns.safely("layout", Pn.layout)
end
function Pn.refresh() if Pn.built then ns.safely("layout", Pn.layout) end end

function Pn.layout()
  local f, bg = Pn.frame, Pn.bg
  f.place(); Pn.mini.place()
  if ns.Teams.frame then ns.Teams.frame.place() end
  if ns.Group.frame then ns.Group.frame.place() end
  visible()
  if not bg then return end
  for i, p in ipairs(Pn.plays) do
    local play = ns.Plays[bg][i]
    p.play = play
    p:SetShown(play ~= nil)
    if play then p.icon:SetTexture(play.icon); p.label:SetText(play.label); UI.setLine(p, Pn.playLine(play)) end
  end
  f.TitleContainer.TitleText:SetText(R[bg].name)
  f.plan.sync()
  local y = TOP + 2 * (ICON + 17) + 2
  local i, calls = 0, ns.db.calls and ns.Plays.calls[bg] or {}
  for r, row in ipairs(calls) do
    local head = f.rows[r]
    local x = row.head and CALLW or 0
    head:SetShown(row.head ~= nil); head:SetText((row.color or "") .. (row.head or "")); head:ClearAllPoints(); head:SetPoint("TOPLEFT", UI.PAD, -y - 5)
    local w = (W - 2 * UI.PAD - x + 4) / #row
    for c, call in ipairs(row) do
      i = i + 1
      local b = Pn.calls[i]
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", UI.PAD - 2 + x + (c - 1) * w, -y); b:SetSize(w - 1, 21)
      b:SetText(call.label); UI.setLine(b, ns.Plays.word(call.text, ns.Teams.premade())); b:Show()
    end
    y = y + 22
  end
  for r = #calls + 1, #f.rows do f.rows[r]:Hide() end
  for k = i + 1, NCALL do UI.setLine(Pn.calls[k], nil); Pn.calls[k]:Hide() end
  f:SetHeight(y + 10)
  Pn.update()
end

function Pn.plan()
  return Pn.bg and ns.Plays.plan(Pn.bg)
end
function Pn.plans(bg)
  local out = {}
  for i, p in ipairs(ns.Plays.openers[bg]) do out[i] = { i, p.name } end
  local own = ns.Custom.plan(bg)
  if own then out[#out + 1] = { "custom", own.name .. " (yours)" } end
  out[#out + 1] = { "edit", own and "Edit your plan..." or "Write your own..." }
  return out
end
function Pn.setPlan(bg, i)
  if not bg then return end
  if i == "edit" then ns.Custom.open(bg) return end
  ns.db.plan[bg] = i
  ns.Teams.rebuild()
  if Pn.bg == bg then Pn.restart() end
  ns.Options.sync()
end
-- start the plan and team messages from the top
function Pn.restart()
  ns.Teams.restart()
  if Pn.bg then Pn.refresh() end
end
function Pn.playLine(play)
  if play.id == "open" then local p = Pn.plan(); return p and ns.Teams.planLine(p) end
  return ns.Plays.word(play.text, ns.Teams.premade())
end

-- ---------------------------------------------------------------- every half second
local function score(s)
  if not s.readable then return "score not readable yet" end
  if s.bg == "WSG" then return string.format("%d - %d", s.us, s.them) end
  local r = string.format("%d - %d   bases %d:%d", s.us, s.them, s.ob, s.tb)
  return r
end

function Pn.update()
  local bg = Pn.bg
  if not bg then return end
  local s = ns.State.read()
  if not s then return end
  local T = ns.Teams
  T.follow(s.phase)
  s.premade = T.premade()
  if s.premade ~= Pn.premade then Pn.premade = s.premade; Pn.refresh() return end    -- other lines on the play buttons
  s.plan, s.teams, s.short = Pn.plan(), T.sent and T.teams or nil, T.short
  Pn.state = s
  local f, now, combat = Pn.frame, GetTime(), InCombatLockdown()
  f.head:SetText(score(s) .. (s.premade and UI.GREY .. "   premade|r" or ""))

  local coach = ns.Peers.coach()
  local lead = coach == "me"
  local who = coach == "other" and "Someone else" or coach
  f.coach:SetText(lead and "You coach" or who .. " coaches")

  if s.phase == "prep" and not lead then
    f.title:SetText(who .. " is coaching")
    f.why:SetText("They send the plan and the jobs. You can still use the callouts. If nothing comes, click the button above to take over.")
    Pn.face { tag = "Nothing for you to send" }; Pn.light(nil)
    return
  end
  if s.phase == "prep" then
    local e, wait = T.next(s.plan)
    f.title:SetText("PLAN: " .. s.plan.name)
    f.why:SetText(T.myJob() or s.plan.why)
    local when = s.startsIn and "gates open in " .. R.mmss(s.startsIn)
    if e then
      local go = string.format("%d to go", e.left)
      Pn.entry(e, "Click to " .. e.does .. ". " .. go .. (when and "   " .. when or ""), go .. (when and ", " .. when or ""), T.planSent or not s.startsIn or s.startsIn <= 60)
    elseif wait == "talents" then Pn.face { tag = "Checking who heals...", title = "Checking talents", short = "One moment" }
    elseif wait then Pn.face { tag = "Moving players to their groups...", title = "Arranging groups", short = "One moment" }
    else Pn.face { tag = "All sent" .. (when and "   " .. when or ""), title = "All sent", short = when or "" } end
    Pn.light(nil)
    return
  end
  if s.phase == "done" then
    f.title:SetText("Match over"); f.why:SetText(""); Pn.face {}; Pn.light(nil)
    return
  end

  local list = S.advise(s)
  -- steady hand: don't flip between two equal ideas; a more urgent one always gets through
  local top = list[1]
  if top and Pn.top and top.play ~= Pn.top.play and now - (Pn.topAt or 0) < 5 and top.p < (Pn.top.p or 0) + 10 then
    for _, a in ipairs(list) do if a.play == Pn.top.play and a.target == Pn.top.target then top = a break end end
  end
  if not top then
    f.title:SetText("Keep going"); f.why:SetText(""); Pn.face {}; Pn.light(nil)
    return
  end
  if not Pn.top or top.play ~= Pn.top.play or top.target ~= Pn.top.target then
    Pn.topAt = now
    if top.p >= 88 and ns.db.sound and not Pn.closed and PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then ns.try(PlaySound, SOUNDKIT.RAID_WARNING) end
  end
  Pn.top = top
  f.title:SetText(top.title)
  local second
  for _, a in ipairs(list) do if not second and a.play ~= top.play and (not a.target or a.target ~= top.target) then second = a.title end end
  f.why:SetText(top.why .. (second and "  " .. UI.GREY .. "Then: " .. second .. "|r" or ""))

  local key = top.play .. (top.target or "")
  local ago = Pn.sentAt[key] and now - Pn.sentAt[key]
  local fresh = not ago or ago > 45                 -- said recently: don't ask for it again
  local news = not combat and lead and (not fresh or top.p < 80) and T.next(s.plan, true)
  if news then
    Pn.entry(news, "Click to " .. news.does, "New or not told yet", true)
    Pn.light(nil)
  else
    local sent = ago and string.format("Sent %ds ago. ", ago)
    Pn.face { id = key, advice = top, title = top.title, icon = Pn.icon(top.play), line = top.msg, glow = lead and fresh,
      tag = sent and sent .. "Click to say it again" or lead and "Click to tell your team" or who .. " coaches. Click to send it anyway",
      short = sent and sent .. "Click to repeat" or lead and "Click to tell your team" or who .. " coaches",
      frozen = lead and "In combat: use the lit button below." or who .. " coaches." }
    Pn.light(lead and fresh and top.play)
  end
end

function Pn.icon(id) for _, p in ipairs(ns.Plays[Pn.bg]) do if p.id == id then return p.icon end end end
-- the plan, the teams or the jobs, from Teams.lua
function Pn.entry(e, tag, short, glow)
  Pn.face { id = e.show, entry = e, line = e.show, macro = e.macro, glow = glow, tag = tag, short = short,
    title = e.does:gsub("^%l", string.upper), icon = e.icon or Pn.icon("open") }
end

-- What SEND and the small button say and send. a = { line, macro, id, title, icon, tag, short, glow, entry or advice }.
-- In combat they keep what they had (Pn.loaded). If that is still the right message they stay as they are; if not, they
-- say so. The small button always names what a click really sends, with the newer advice under it.
function Pn.face(a)
  local b, m = Pn.send, Pn.mini
  local title, held, fits = a.title or Pn.frame.title:GetText() or "", nil, true
  if InCombatLockdown() then
    held = Pn.loaded
    fits = (held and held.id) == (a.line and a.id or nil)
  else
    Pn.loaded = a.line and a or nil
    UI.setLine(b, a.line, a.macro); UI.setLine(m, a.line, a.macro)
    b.text:SetText(a.line or "")
  end
  local lit = fits and a.glow and a.line ~= nil or false
  m.fits = fits
  b.mark(lit); m.mark(lit)
  b.text:SetFontObject(fits and "GameFontHighlightSmall" or "GameFontDisableSmall")
  m.title:SetFontObject(fits and "GameFontNormal" or "GameFontDisable")
  m.icon:SetDesaturated(not fits)
  if fits then
    b.tag:SetText(a.tag or "")
    m.title:SetText(title); m.sub:SetText(a.short or a.tag or ""); m.icon:SetTexture(a.icon or Pn.icon("open"))
  else
    b.tag:SetText((a.frozen or "In combat.") .. (held and " This still sends:" or ""))
    m.title:SetText(held and held.title or "Locked in combat"); m.sub:SetText("|cffffd100Now: " .. title .. "|r")
  end
end
function Pn.light(play)
  for _, p in ipairs(Pn.plays) do
    local on = play and p.play and p.play.id == play or false
    p.glow:SetShown(on)
    local c = (on or not play) and 1 or 0.6   -- dim the others while one is lit
    p.icon:SetVertexColor(c, c, c)
  end
end

function Pn.said(key) Pn.sentAt[key] = GetTime(); ns.Peers.send("S|" .. key) end
-- after a click on SEND
function Pn.sent()
  local x = Pn.loaded                      -- what was sent, also in combat
  if not (x and Pn.state) then return end
  if x.entry then x.entry.done()
  else
    Pn.said(x.id)
    if x.advice.play == "push" or x.advice.play == "third" then ns.Teams.move(x.advice.target) end
  end
  Pn.update()
end
function Pn.played(p)
  if not p.play then return end
  local t = Pn.top
  if t and t.play == p.play.id then Pn.said(t.play .. (t.target or "")) end
end

-- The last safe moment before a fight: give SEND the newest text. A message with a clock in it would be wrong within
-- seconds, so the fight starts with the fixed line of that play instead.
ns.on("PLAYER_REGEN_DISABLED", function()
  if not Pn.bg then return end
  Pn.update()
  local x = Pn.loaded
  if x and x.advice and (x.line:find("%d:%d%d") or x.line:find("in %d+s")) then x.line = ns.Plays.word(S.playText(Pn.bg, x.advice.play), Pn.premade); Pn.face(x) end
end)
ns.on("PLAYER_REGEN_ENABLED", function() if Pn.bg then Pn.update() end end)
ns.on("UPDATE_UI_WIDGET", function() if Pn.bg and GetTime() - (Pn.last or 0) > 0.2 then Pn.last = GetTime(); Pn.update() end end)
ns.on("AREA_POIS_UPDATED", function() if Pn.bg then Pn.update() end end)
ns.on("GROUP_ROSTER_UPDATE", function() if Pn.bg then Pn.refresh() end end) -- the chat command may change

-- ---------------------------------------------------------------- preview outside a battleground
local function B(owner, attacker, was, left) return { owner = owner, attacker = attacker, was = was, left = left, known = true } end
Pn.scenes = {
  AB = {
    { phase = "prep", startsIn = 30 },
    { us = 820, them = 900, ob = 2, tb = 3, elapsed = 400, bases = { ST = B("us"), LM = B("them"), BS = B("them"), GM = B("us"), FARM = B("them") } },
    { us = 820, them = 700, ob = 2, tb = 2, elapsed = 400, bases = { ST = B("us"), LM = B("us"), BS = B(nil, "them", "us", 42), GM = B("them"), FARM = B("them") } },
    { us = 900, them = 1100, ob = 0, tb = 5, elapsed = 600, bases = { ST = B("them"), LM = B("them"), BS = B("them"), GM = B("them"), FARM = B("them") } },
    { us = 1850, them = 1400, ob = 3, tb = 2, elapsed = 1000, bases = { ST = B("us"), LM = B("us"), BS = B("us"), GM = B("them"), FARM = B("them") } },
  },
  DI = {
    { phase = "prep", startsIn = 30 },
    { us = 600, them = 700, ob = 2, tb = 2, elapsed = 400, bases = { COVE = B("us"), TOW = B("us"), CAMP = B("them"), RUIN = B("them") } },
    { us = 600, them = 700, ob = 2, tb = 2, elapsed = 400, carrier = "us", bases = { COVE = B("us"), TOW = B("us"), CAMP = B("them"), RUIN = B("them") } },
    { us = 600, them = 700, ob = 0, tb = 4, elapsed = 500, bases = { COVE = B("them"), TOW = B("them"), CAMP = B("them"), RUIN = B("them") } },
    { us = 1500, them = 1920, ob = 2, tb = 2, elapsed = 900, carrier = "them", bases = { COVE = B("us"), TOW = B("us"), CAMP = B("them"), RUIN = B("them") } },
  },
  WSG = {
    { phase = "prep", startsIn = 30 },
    { us = 0, them = 0, ours = "home", theirs = "home", elapsed = 90, wave = 12 },
    { us = 1, them = 1, ours = "taken", theirs = "taken", bothSince = 150, elapsed = 400, wave = 8 },
    { us = 1, them = 2, ours = "taken", theirs = "home", elapsed = 500, wave = 20 },
    { us = 2, them = 1, ours = "home", theirs = "taken", elapsed = 600, wave = 20 },
  },
}
function Pn.test(arg)
  arg = (arg or ""):upper()
  if ns.bg then ns.print("not inside a battleground") return end
  if InCombatLockdown() then ns.print("not in combat") return end
  if arg == "OFF" or (arg == "" and ns.testing) then
    ns.testing, ns.State.fake = nil, nil
    ns.Teams.reset(); Pn.show(nil)
    return
  end
  if arg == "" then arg = "AB" end
  if arg == "WG" then arg = "WSG" end
  local list = Pn.scenes[arg]
  if not list then ns.print("/bgc test ab, di, wsg or off") return end
  local i = ns.testing and ns.testing.bg == arg and ns.testing.i % #list + 1 or 1
  local new = not (ns.testing and ns.testing.bg == arg)
  ns.testing = { bg = arg, i = i }
  ns.State.fake = function()
    local s = { bg = arg, faction = ns.faction(), phase = "live", max = R[arg].max, readable = true, us = 0, them = 0, ob = 0, tb = 0, bases = {}, pending = {} }
    for k, v in pairs(list[i]) do s[k] = v end
    for _, b in pairs(s.bases) do if b.attacker then s.pending[#s.pending + 1] = { side = b.attacker, left = b.left } end end
    return s
  end
  if new then ns.Teams.reset(); Pn.show(arg) else Pn.top, Pn.topAt = nil, nil; if i == 1 then ns.Teams.restart() end Pn.update() end
  ns.print(string.format("preview %d of %d for %s. Only you see the messages. Same command again: next situation. /bgc test off: stop.", i, #list, R[arg].name))
end
