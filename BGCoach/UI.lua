-- Widgets shared by all windows. They are the game's own templates, fonts and art, so the addon looks like the rest of
-- Forever and follows along when Blizzard changes the style.
local _, ns = ...
local UI = {}
ns.UI = UI
UI.GOLD, UI.GREEN, UI.GREY = "|cffffd100", "|cff40ff40", "|cff9d9d9d"
UI.PAD = 12

-- fonts: GameFontNormalLarge (gold title), GameFontNormal(Small) (gold), GameFontHighlight(Small) (white), GameFontDisableSmall
function UI.text(f, font, width, lines)
  local t = f:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
  t:SetJustifyH("LEFT")
  t:SetWordWrap(lines ~= 1)
  if width then t:SetWidth(width) end
  if lines then t:SetMaxLines(lines); t:SetJustifyV("TOP") end
  return t
end
function UI.icon(f, size, layer)
  local t = f:CreateTexture(nil, layer or "ARTWORK"); t:SetSize(size, size)
  return t
end
-- the dark marble area inside a window
function UI.inset(f)
  local i = CreateFrame("Frame", nil, f, "InsetFrameTemplate")
  return i
end

function UI.movable(f, key, x, y)
  f:SetMovable(true); f:EnableMouse(true); f:SetClampedToScreen(true); f:RegisterForDrag("LeftButton")
  f.place = function()
    local p, dock = ns.db.pos[key], f.dock and f.dock()
    f:ClearAllPoints()
    if p then f:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    elseif dock then f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", dock[1], dock[2])
    else f:SetPoint("CENTER", UIParent, "CENTER", x, y) end
    f:SetScale(ns.db.scale)
  end
  f:SetScript("OnDragStart", function() if not ns.db.locked and not (f.secure and InCombatLockdown()) then f.moving = true; f:StartMoving() end end)
  f:SetScript("OnDragStop", function()
    if not f.moving then return end
    f.moving = nil
    f:StopMovingOrSizing()
    local p, _, rp, px, py = f:GetPoint()
    ns.db.pos[key] = { p, rp, px, py }
    if f.dropped then f.dropped() end
  end)
end

-- a standard window: metal frame, round portrait, title, close button. secure = it holds buttons that send chat.
function UI.window(name, title, icon, w, h, key, x, y, secure, close)
  local f = CreateFrame("Frame", name, UIParent, "PortraitFrameTemplate")
  f:SetFrameStrata("HIGH"); f:SetToplevel(true); f:SetSize(w, h)
  f.secure = secure
  f.TitleContainer.TitleText:SetText(title)
  f.PortraitContainer.portrait:SetTexture(icon)
  f.CloseButton:SetScript("OnClick", close or function() f:Hide() end)
  UI.movable(f, key, x, y)
  f:Hide()
  -- Escape closes it. Not for windows with secure buttons: the game may not hide those in combat.
  if not secure then table.insert(UISpecialFrames, name) end
  return f
end

local function small(b)
  b:SetNormalFontObject("GameFontNormalSmall"); b:SetHighlightFontObject("GameFontHighlightSmall"); b:SetDisabledFontObject("GameFontDisableSmall")
end
-- the red button
function UI.button(parent, label, w, fn, h)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(w, h or 22); small(b); b:SetText(label)
  b:SetScript("OnClick", fn)
  return b
end
-- fn(self) returns a heading and a text
function UI.tip(b, fn)
  b:SetScript("OnEnter", function(self)
    local head, body = fn(self)
    if not head then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(head, 1, 0.82, 0)
    if body and body ~= "" then GameTooltip:AddLine(body, 1, 1, 1, true) end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
end
function UI.gear(parent)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(18, 18)
  b:SetNormalAtlas("OptionsIcon-Brown"); b:SetHighlightAtlas("OptionsIcon-Brown", "ADD")
  b:SetScript("OnClick", function() ns.Options.toggle() end)
  UI.tip(b, function() return "Settings and help" end)
  return b
end
-- options() returns { { value, text }, ... }
function UI.dropdown(parent, w, options, get, set)
  local d = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
  d:SetWidth(w)
  d:SetupMenu(function(_, root)
    for _, o in ipairs(options()) do
      root:CreateRadio(o[2], function(v) return get() == v end, function(v) ns.run(set, v) end, o[1])
    end
  end)
  -- the value or the choices changed somewhere else. Leave a menu that is open alone.
  d.sync = function() if not d:IsMenuOpen() then d:GenerateMenu() end end
  return d
end
function UI.check(parent, label, tip, get, set)
  local c = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
  c:SetSize(26, 26)
  c.Text:SetFontObject("GameFontHighlight"); c.Text:SetText(label)
  c.sync = function() c:SetChecked(get()) end
  c:SetScript("OnClick", function(self) ns.run(set, self:GetChecked() and true or false) end)
  UI.tip(c, function() return label, tip end)
  return c
end

-- ---------------------------------------------------------------- buttons that send chat
-- A click runs b.line as chat. Fires once, on release, whatever the key-down setting is.
local function arm(b)
  b:RegisterForClicks("AnyUp")
  b:SetAttribute("useOnKeyDown", false)
  b:SetAttribute("type", "macro")
end
-- a red button
function UI.secure(parent, name, w, h)
  local b = CreateFrame("Button", name, parent, "SecureActionButtonTemplate, UIPanelButtonTemplate")
  b:SetSize(w, h); small(b); arm(b)
  return b
end
-- a square icon with the frame of an action button and a label under it
function UI.action(parent, name, size)
  local b = CreateFrame("Button", name, parent, "SecureActionButtonTemplate")
  b:SetSize(size, size); arm(b)
  b.icon = b:CreateTexture(nil, "BACKGROUND"); b.icon:SetPoint("TOPLEFT", 2, -2); b.icon:SetPoint("BOTTOMRIGHT", -2, 2); b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  b.border = b:CreateTexture(nil, "ARTWORK"); b.border:SetAtlas("UI-HUD-ActionBar-IconFrame"); b.border:SetAllPoints()
  b.glow = b:CreateTexture(nil, "OVERLAY"); b.glow:SetAtlas("UI-HUD-ActionBar-IconFrame-Mouseover"); b.glow:SetBlendMode("ADD")
  b.glow:SetPoint("TOPLEFT", -3, 3); b.glow:SetPoint("BOTTOMRIGHT", 3, -3); b.glow:Hide()
  b:SetHighlightAtlas("UI-HUD-ActionBar-IconFrame-Mouseover", "ADD")
  b.label = UI.text(b, "GameFontHighlightSmall", nil, 1); b.label:SetPoint("TOP", b, "BOTTOM", 0, -1); b.label:SetJustifyH("CENTER")
  return b
end
-- an empty box that sends. The border turns gold when it should be clicked.
function UI.plate(parent, name, w, h)
  local b = CreateFrame("Button", name, parent, "SecureActionButtonTemplate")
  b:SetSize(w, h); arm(b)
  local s = CreateFrame("Frame", nil, b, "TooltipBackdropTemplate")
  b.skin = s; s:SetAllPoints()
  function b.mark(on)
    b.lit = on
    if on then s:SetBackdropBorderColor(1, 0.82, 0); s:SetBackdropColor(0.16, 0.12, 0.02, 1)
    else s:SetBackdropBorderColor(0.55, 0.55, 0.55); s:SetBackdropColor(0.04, 0.04, 0.05, 1) end
  end
  b.mark(false)
  return b
end
-- the message that goes out: a box with a heading and the text
function UI.message(parent, name, w, h)
  local b = UI.plate(parent, name, w, h)
  local s = b.skin
  b.tag = UI.text(s, "GameFontNormalSmall", w - 16, 1); b.tag:SetPoint("TOPLEFT", 8, -7)
  b.text = UI.text(s, "GameFontHighlightSmall", w - 16); b.text:SetPoint("TOPLEFT", 8, -21); b.text:SetHeight(h - 27); b.text:SetJustifyV("TOP")
  UI.tip(b, function() return b.line and "Click to send" or "Nothing to send", b.line end)
  return b
end
-- A button that shows and hides secure windows. Addon code may not do that in combat, but this small program may: it runs
-- in the game's own sandbox. refs = { name = window }, art = the name of a red title bar button, or nil for a key only.
function UI.switch(parent, name, art, size, refs, program)
  local b = CreateFrame("Button", name, parent, "SecureHandlerClickTemplate")
  b:SetSize(size, size)
  if art then b:SetNormalAtlas(art); b:SetPushedAtlas(art .. "-Pressed"); b:SetHighlightAtlas("RedButton-Highlight", "ADD") end
  for k, f in pairs(refs) do b:SetFrameRef(k, f) end
  b:SetAttribute("_onclick", program)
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
