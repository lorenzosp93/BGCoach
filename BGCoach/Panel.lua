-- The window in a battleground: advice, the SEND button, one button per play, and the callouts.
-- Chat from addons is blocked in battlegrounds, so every button is a secure macro button: your click sends the line, the
-- same as a macro you wrote. The game locks these buttons in combat. Therefore:
--   * out of combat SEND carries the full advice, with names, numbers and timers;
--   * in combat the play buttons with their fixed lines do the job, and the right one lights up.
local _, ns = ...
local R, S = ns.Rules, ns.Strategy
local Pn = { plays = {}, calls = {} }
ns.Panel = Pn
local NPLAY, NCALL, W = 12, 25, 312
local WHITE = "Interface\\Buttons\\WHITE8X8"

BINDING_HEADER_BGCOACH = "BG Coach"
_G["BINDING_NAME_CLICK BGCoachSend:LeftButton"] = "Send the current advice"
for i = 1, NPLAY do _G["BINDING_NAME_CLICK BGCoachPlay" .. i .. ":LeftButton"] = "Play button " .. i end
for i = 1, NCALL do _G["BINDING_NAME_CLICK BGCoachCall" .. i .. ":LeftButton"] = "Callout button " .. i end

-- ---------------------------------------------------------------- small widgets, also used by the other windows
local UI = {}
ns.UI = UI
function UI.back(f, a)
  f.bg = f:CreateTexture(nil, "BACKGROUND"); f.bg:SetAllPoints(); f.bg:SetColorTexture(0.05, 0.06, 0.08, a or 0.88)
end
function UI.text(f, size, r, g, b)
  local t = f:CreateFontString(nil, "OVERLAY")
  t:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", size or 11, "")
  t:SetTextColor(r or 1, g or 1, b or 1); t:SetJustifyH("LEFT"); t:SetWordWrap(true)
  return t
end
function UI.movable(f, key, x, y)
  f:SetMovable(true); f:EnableMouse(true); f:SetClampedToScreen(true); f:RegisterForDrag("LeftButton")
  f.place = function()
    local p = ns.db.pos[key]
    f:ClearAllPoints()
    if p then f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else f:SetPoint("CENTER", UIParent, "CENTER", x, y) end
    f:SetScale(ns.db.scale)
  end
  f:SetScript("OnDragStart", function() if not ns.db.locked and not (f.secure and InCombatLockdown()) then f.moving = true; f:StartMoving() end end)
  f:SetScript("OnDragStop", function()
    if not f.moving then return end
    f.moving = nil
    f:StopMovingOrSizing()
    local p, _, rp, px, py = f:GetPoint()
    ns.db.pos[key] = { p, rp, px, py }
  end)
end
function UI.button(parent, label, w, fn)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w, 18)
  b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints(); b.bg:SetColorTexture(0.2, 0.24, 0.3, 1)
  b.label = UI.text(b, 10); b.label:SetPoint("CENTER"); b.label:SetText(label)
  b:SetHighlightTexture(WHITE); b:GetHighlightTexture():SetVertexColor(1, 1, 1, 0.12)
  b:SetScript("OnClick", fn)
  return b
end
function UI.tip(b, fn)
  b:SetScript("OnEnter", function(self)
    local head, body = fn(self)
    if not head then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(head, 1, 0.82, 0)
    if body and body ~= "" then GameTooltip:AddLine(body, 1, 1, 1, true) end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
end
-- a button whose click runs b.line as chat. Fires once, on release, whatever the key-down setting is.
function UI.secure(parent, name, w, h)
  local b = CreateFrame("Button", name, parent, "SecureActionButtonTemplate")
  b:SetSize(w, h)
  b:RegisterForClicks("AnyUp")
  b:SetAttribute("useOnKeyDown", false)
  b:SetAttribute("type", "macro")
  b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints(); b.bg:SetColorTexture(0.14, 0.17, 0.22, 1)
  b:SetHighlightTexture(WHITE); b:GetHighlightTexture():SetVertexColor(1, 1, 1, 0.12)
  return b
end
-- only outside combat. line nil or "" = the button does nothing
function UI.setLine(b, line, macro)
  if InCombatLockdown() then return false end
  b.line = line and line ~= "" and line or nil
  local m = b.line and (macro or ns.slash() .. b.line) or ""
  if b.macro ~= m then b.macro = m; b:SetAttribute("macrotext", m) end
  return true
end

-- ---------------------------------------------------------------- build once
function Pn.build()
  if Pn.built then return end
  Pn.built = true
  local f = CreateFrame("Frame", "BGCoachPanel", UIParent)
  Pn.frame = f
  f.secure = true
  f:SetFrameStrata("MEDIUM"); f:SetWidth(W); UI.back(f)
  UI.movable(f, "panel", 420, 60)

  f.head = UI.text(f, 11, 0.4, 0.88, 1); f.head:SetPoint("TOPLEFT", 8, -7); f.head:SetWidth(W - 16)
  f.head:SetWordWrap(false)
  local teams = UI.button(f, "Teams", 50, function() ns.Teams.toggle() end); teams:SetPoint("TOPRIGHT", -62, -22)
  local plan = UI.button(f, "Plan >", 52, function() Pn.nextPlan() end); plan:SetPoint("TOPRIGHT", -6, -22)
  UI.tip(plan, function() local p = Pn.plan(); return p and "Plan: " .. p.name, p and p.why .. "\n\nClick for the next plan." end)

  local coach = UI.button(f, "", W - 130, function() ns.run(ns.Peers.toggle) end); coach:SetPoint("TOPLEFT", 8, -22)
  f.coach = coach
  UI.tip(coach, function()
    return "One coach per team", "Two people sending plans is worse than none. If someone else already sent one (look for [BG Coach addon]), click here: your copy stops asking you to send. Click again to take over.\n\nCallouts are for everyone."
  end)

  f.title = UI.text(f, 15, 1, 0.82, 0); f.title:SetPoint("TOPLEFT", 8, -44); f.title:SetWidth(W - 16); f.title:SetWordWrap(false)
  f.why = UI.text(f, 10, 0.78, 0.8, 0.84); f.why:SetPoint("TOPLEFT", 8, -63); f.why:SetSize(W - 16, 38); f.why:SetJustifyV("TOP")

  local b = UI.secure(f, "BGCoachSend", W - 16, 58)
  Pn.send = b
  b:SetPoint("TOPLEFT", 8, -104); b.bg:SetColorTexture(0.1, 0.3, 0.2, 1)
  b.tag = UI.text(b, 9, 0.6, 1, 0.7); b.tag:SetPoint("TOPLEFT", 6, -4)
  b.text = UI.text(b, 10); b.text:SetPoint("TOPLEFT", 6, -16); b.text:SetSize(W - 28, 40); b.text:SetJustifyV("TOP")
  b.glow = b:CreateTexture(nil, "BORDER"); b.glow:SetPoint("TOPLEFT", -2, 2); b.glow:SetPoint("BOTTOMRIGHT", 2, -2)
  b.glow:SetColorTexture(1, 0.82, 0, 0.22); b.glow:Hide()
  UI.tip(b, function() return b.line and "Click to send" or "Nothing to send", b.line end)
  b:HookScript("PostClick", function() ns.run(Pn.sent) end)

  local cell = math.floor((W - 16 + 3) / 6)
  for i = 1, NPLAY do
    local p = UI.secure(f, "BGCoachPlay" .. i, cell - 3, 34)
    Pn.plays[i] = p
    p:SetPoint("TOPLEFT", 8 + ((i - 1) % 6) * cell, -168 - math.floor((i - 1) / 6) * 37)
    p.icon = p:CreateTexture(nil, "BORDER"); p.icon:SetAllPoints(); p.icon:SetTexCoord(0.08, 0.92, 0.25, 0.75); p.icon:SetVertexColor(0.5, 0.5, 0.5)
    p.glow = p:CreateTexture(nil, "ARTWORK"); p.glow:SetAllPoints(); p.glow:SetColorTexture(1, 0.82, 0, 0.5); p.glow:Hide()
    p.label = UI.text(p, 9); p.label:SetPoint("CENTER"); p.label:SetJustifyH("CENTER")
    p.label:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 9, "OUTLINE")
    UI.tip(p, function() return p.play and p.play.label, p.line end)
    p:HookScript("PostClick", function() ns.run(Pn.played, p) end)
  end
  for i = 1, NCALL do
    local c = UI.secure(f, "BGCoachCall" .. i, 20, 25)
    Pn.calls[i] = c
    c.label = UI.text(c, 9); c.label:SetPoint("CENTER"); c.label:SetJustifyH("CENTER")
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

-- ---------------------------------------------------------------- what is on the buttons for this battleground
function Pn.show(bg)
  if not Pn.built then return end
  Pn.bg, Pn.advice, Pn.sentAt, Pn.top = bg, nil, {}, nil
  ns.safely("layout", Pn.layout)
end
function Pn.refresh() if Pn.built then ns.safely("layout", Pn.layout) end end

function Pn.layout()
  local f, bg = Pn.frame, Pn.bg
  f.place()
  if ns.Teams.frame then ns.Teams.frame.place() end
  if ns.Group.frame then ns.Group.frame.place() end
  if not bg then f:Hide() return end
  for i, p in ipairs(Pn.plays) do
    local play = ns.Plays[bg][i]
    p.play = play
    p:SetShown(play ~= nil)
    if play then p.icon:SetTexture(play.icon); p.label:SetText(play.label); UI.setLine(p, Pn.playLine(play)) end
  end
  local y = 168 + 2 * 37 + 2
  local i = 0
  for _, row in ipairs(ns.db.calls and ns.Plays.calls[bg] or {}) do
    local w = math.floor((W - 16 + 3) / #row)
    for c, call in ipairs(row) do
      i = i + 1
      local b = Pn.calls[i]
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", 8 + (c - 1) * w, -y); b:SetSize(w - 3, 25)
      b.label:SetText(call.color .. call.label .. "|r"); UI.setLine(b, call.text); b:Show()
    end
    y = y + 28
  end
  for k = i + 1, NCALL do UI.setLine(Pn.calls[k], nil); Pn.calls[k]:Hide() end
  f:SetHeight(y + 6)
  f:Show()
  Pn.update()
end

function Pn.plan()
  local list = Pn.bg and ns.Plays.openers[Pn.bg]
  return list and (list[ns.db.plan[Pn.bg]] or list[1])
end
function Pn.nextPlan()
  if not Pn.bg then return end
  local n = #ns.Plays.openers[Pn.bg]
  ns.db.plan[Pn.bg] = ns.db.plan[Pn.bg] % n + 1
  ns.Teams.rebuild()
  Pn.restart()
end
-- start the plan and team messages from the top
function Pn.restart()
  ns.Teams.restart()
  if Pn.bg then Pn.refresh() end
end
function Pn.playLine(play)
  if play.id == "open" then local p = Pn.plan(); return p and ns.Teams.planLine(p) end
  return play.text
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
  s.plan, s.teams, s.short = Pn.plan(), T.sent and T.teams or nil, T.short
  Pn.state = s
  local f, now, combat = Pn.frame, GetTime(), InCombatLockdown()
  f.head:SetText(R[bg].name .. "   |cffffffff" .. score(s) .. "|r")

  local coach = ns.Peers.coach()
  local lead = coach == "me"
  local who = coach == "other" and "Someone else" or coach
  f.coach.label:SetText(lead and "|cff60ff70You coach|r" or "|cffffd100" .. who .. " coaches|r")

  if s.phase == "prep" and not lead then
    f.title:SetText(who .. " is coaching")
    f.why:SetText("They send the plan and the jobs. You can still use the callouts. If nothing comes, click the button above to take over.")
    Pn.face("Nothing for you to send", nil, false); Pn.light(nil)
    return
  end
  if s.phase == "prep" then
    local e = T.next(s.plan)
    f.title:SetText("PLAN: " .. s.plan.name)
    local mine = T.myJob()
    f.why:SetText((mine and "|cff60ff70" .. mine .. "|r  " or "") .. s.plan.why)
    local when = s.startsIn and ("   gates open in " .. R.mmss(s.startsIn)) or ""
    Pn.face((e and string.format("SEND   %d click%s to go", e.left, e.left == 1 and "" or "s") or "Plan and teams sent") .. when,
      e and e.show, e and (T.planSent or not s.startsIn or s.startsIn <= 60), e and e.macro)
    Pn.sending = e and { entry = e }
    Pn.light(nil)
    return
  end
  if s.phase == "done" then
    f.title:SetText("Match over"); f.why:SetText(""); Pn.face("", nil, false); Pn.light(nil)
    return
  end

  local list = S.advise(s)
  -- steady hand: don't flip between two equal ideas; a more urgent one always gets through
  local top = list[1]
  if top and Pn.top and top.play ~= Pn.top.play and now - (Pn.topAt or 0) < 5 and top.p < (Pn.top.p or 0) + 10 then
    for _, a in ipairs(list) do if a.play == Pn.top.play and a.target == Pn.top.target then top = a break end end
  end
  if not top then
    f.title:SetText("Keep going"); f.why:SetText(""); Pn.face("", nil, false); Pn.light(nil)
    return
  end
  if not Pn.top or top.play ~= Pn.top.play or top.target ~= Pn.top.target then
    Pn.topAt = now
    if top.p >= 88 and ns.db.sound and PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then ns.try(PlaySound, SOUNDKIT.RAID_WARNING) end
  end
  Pn.top = top
  f.title:SetText(top.title)
  local second = list[2] and ("  |cff8a93a0Then: " .. list[2].title .. "|r") or ""
  f.why:SetText(top.why .. second)

  local key = top.play .. (top.target or "")
  local ago = Pn.sentAt[key] and now - Pn.sentAt[key]
  local fresh = not ago or ago > 45                 -- said recently: don't ask for it again
  local news = lead and (not fresh or top.p < 80) and T.next(s.plan, true)
  if combat then
    -- SEND is frozen with the text it had; say so, and point at the play button
    Pn.send.text:SetTextColor(0.6, 0.6, 0.6)
    Pn.send.tag:SetText(lead and "In combat: use the lit button below. This still sends:" or who .. " coaches. This still sends:")
    Pn.send.glow:Hide()
    Pn.light(lead and fresh and top.play)
  elseif news then
    Pn.face("SEND: tell a new player their job", news.show, true, news.macro); Pn.sending = { entry = news }
    Pn.light(nil)
  else
    Pn.face(ago and string.format("SEND   (sent %ds ago)", ago) or lead and "SEND to your team" or who .. " coaches. Click to send it anyway", top.msg, lead and fresh); Pn.sending = { key = key, advice = top }
    Pn.light(lead and fresh and top.play)
  end
end

-- text and macro of the SEND button, outside combat
function Pn.face(tag, line, glow, macro)
  local b = Pn.send
  Pn.sending = nil
  b.tag:SetText(tag)
  if InCombatLockdown() then return end
  UI.setLine(b, line, macro)
  b.text:SetTextColor(1, 1, 1)
  b.text:SetText(line or "")
  b.glow:SetShown(glow and line ~= nil or false)
end
function Pn.light(play)
  for _, p in ipairs(Pn.plays) do
    local on = play and p.play and p.play.id == play or false
    p.glow:SetShown(on)
    local c = on and 1 or 0.5
    p.icon:SetVertexColor(c, c, c)
  end
end

function Pn.said(key) Pn.sentAt[key] = GetTime(); ns.Peers.send("S|" .. key) end
-- after a click on SEND
function Pn.sent()
  local b, s = Pn.send, Pn.state
  if not (b.line and s) then return end   -- in combat SEND still sends its frozen line, so this counts too
  local x = Pn.sending
  if not x then return end
  if x.entry then x.entry.done()
  else
    Pn.said(x.key)
    if x.advice.play == "push" or x.advice.play == "third" then ns.Teams.move(x.advice.target) end
  end
  Pn.update()
end
function Pn.played(p)
  if not p.play then return end
  local t = Pn.top
  if t and t.play == p.play.id then Pn.said(t.play .. (t.target or "")) end
end

-- the last safe moment before a fight: give SEND the newest text
ns.on("PLAYER_REGEN_DISABLED", function() if Pn.bg then Pn.update() end end)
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
