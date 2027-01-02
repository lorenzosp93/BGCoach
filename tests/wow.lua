-- A small stand-in for the game. Strict where the real client is strict: no chat from addon code, no changes to secure
-- frames in combat, no peeking at secret values, macros of at most 255 bytes.
local sim = { now = 1000, combat = false, sent = {}, printed = {}, events = {}, poi = {}, widgets = {}, units = {}, icon = {} }
_G.sim = sim
local PROTECTED = {} for m in ("SetFrameRef SetFrameLevel Show Hide SetShown SetPoint SetAllPoints ClearAllPoints SetSize SetWidth SetHeight SetScale SetAttribute SetParent StartMoving EnableMouse"):gmatch("%S+") do PROTECTED[m] = true end
-- methods that exist in the game but do nothing here; anything else that is called is a mistake
local NOOP = {} for m in ([[SetMovable SetClampedToScreen RegisterForDrag StopMovingOrSizing SetFrameStrata SetToplevel RegisterForClicks SetAutoFocus SetFocus ClearFocus SetCursorPosition SetMaxBytes HighlightText
  SetOwner AddLine SetDefaultText SetMovable]]):gmatch("%S+") do NOOP[m] = true end
local M = {}
local meta = { __index = function(self, k)
  if PROTECTED[k] then
    return function(s, ...)
      if sim.combat and s.protected then error("BLOCKED in combat: " .. k .. " on " .. tostring(s.name), 2) end
      return M[k](s, ...)
    end
  end
  if M[k] then return M[k] end
  if NOOP[k] then return function() end end
  if type(k) == "string" and (k:match("^Set%u") or k:match("^Get%u") or k:match("^Is%u") or k:match("^Create%u") or k:match("^Register%u")) then error("no such method: " .. k, 2) end
end }
local function new(kind, name, parent, template)
  local o = setmetatable({ kind = kind, name = name, parent = parent, shown = true, attr = {}, scripts = {}, hooks = {}, template = template, kids = {}, points = {}, alpha = 1 }, meta)
  if parent then table.insert(parent.kids, o) end
  if template and template:find("Secure") then local p = o while p and p ~= UIParent do p.protected = true; p = p.parent end end
  return o
end
function M:Show() self.shown = true end
function M:Hide() self.shown = false end
function M:SetShown(v) assert(type(v) == "boolean" , "SetShown wants a boolean"); self.shown = v end
function M:IsShown() return self.shown end
function M:SetAttribute(k, v) if k == "macrotext" then assert(#v <= 255, "macro too long: " .. #v .. " " .. v); assert(not v:find("[|%%]"), "the game reads | and % in chat as codes: " .. v) end self.attr[k] = v end
function M:SetText(t) assert(t == nil or type(t) == "string" or type(t) == "number"); if self.Text then self.Text.text_ = t end self.text_ = t end
function M:GetText() return self.text_ end
function M:SetScript(k, f) self.scripts[k] = f end
function M:HookScript(k, f) table.insert(self.hooks, { k, f }) end
function M:StartMoving() end
function M:EnableMouse() end
function M:SetFrameLevel(n) assert(type(n) == "number"); self.level = n end
function M:SetParent(p) self.parent = p end
-- size and place
function M:SetSize(w, h) assert(w and h); self.w, self.h = w, h end
function M:SetWidth(w) assert(type(w) == "number"); self.w = w end
function M:SetHeight(h) assert(type(h) == "number"); self.h = h end
function M:GetWidth() return self.w or 0 end
function M:SetScale(v) self.scale = v end
function M:GetEffectiveScale() return self.scale or 1 end
function M:ClearAllPoints() self.points, self.all = {}, nil end
function M:SetAllPoints(o) self.all = o or self.parent end
function M:SetPoint(p, a, b, x, y)
  local rel, rp = self.parent, p
  if type(a) == "table" then rel = a; if type(b) == "string" then rp = b else x, y = b, x end
  elseif type(a) == "number" then x, y = a, b
  else assert(a == nil, "SetPoint: bad anchor") end
  self.points[#self.points + 1] = { p, rel, rp, x or 0, y or 0 }
end
function M:GetPoint() local p = self.points[1]; if p then return p[1], p[2], p[3], p[4], p[5] end return "CENTER", nil, "CENTER", 0, 0 end
function M:GetRight() return (select(3, sim.rect(self))) end
function M:GetLeft() return (sim.rect(self)) end
function M:GetTop() return (select(4, sim.rect(self))) end
-- looks
local ATLAS = {} for a in ([[OptionsIcon-Brown UI-HUD-ActionBar-IconFrame UI-HUD-ActionBar-IconFrame-Mouseover common-icon-checkmark common-icon-redx
  RedButton-Exit RedButton-Exit-Pressed RedButton-Condense RedButton-Condense-Pressed RedButton-Expand RedButton-Expand-Pressed RedButton-Highlight
  groupfinder-icon-role-micro-heal groupfinder-icon-role-micro-tank groupfinder-icon-role-micro-dps]]):gmatch("%S+") do ATLAS[a] = true end
local FONTS = { GameFontNormal = 12, GameFontNormalSmall = 10, GameFontHighlight = 12, GameFontHighlightSmall = 10, GameFontNormalLarge = 16, GameFontDisable = 12, GameFontDisableSmall = 10, GameFontRedSmall = 10 }
sim.FONTS = FONTS
function M:SetAtlas(a) assert(ATLAS[a], "unknown atlas " .. tostring(a)); self.atlas, self.file, self.color = a, nil, nil end
function M:SetTexture(f) assert(type(f) == "string"); self.file, self.atlas, self.color = f, nil, nil end
function M:SetColorTexture(r, g, b, a) self.color, self.file, self.atlas = { r, g, b, a or 1 }, nil, nil end
function M:SetVertexColor(r, g, b, a) self.vertex = { r, g, b, a or 1 } end
function M:SetTexCoord(...) self.coord = { ... } end
function M:SetBlendMode(m) self.blend = m end
function M:SetDesaturated(v) assert(type(v) == "boolean"); self.grey = v end
local function part(self, layer) local t = new("Texture", nil, self); t.layer = layer; t:SetAllPoints() return t end
function M:SetNormalAtlas(a) self.normal = self.normal or part(self, "ARTWORK"); self.normal:SetAtlas(a) end
function M:SetPushedAtlas(a) assert(ATLAS[a], "unknown atlas " .. tostring(a)) end
function M:SetHighlightAtlas(a, m) assert(ATLAS[a] and (m == nil or m == "ADD")) end
function M:SetHighlightTexture(f) assert(type(f) == "string") end
local function font(f) assert(FONTS[f], "unknown font " .. tostring(f)) return f end
function M:SetFontObject(f) self.font = font(f) end
function M:SetNormalFontObject(f) font(f); if self.Text then self.Text.font = f end end
function M:SetHighlightFontObject(f) font(f) end
function M:SetDisabledFontObject(f) font(f) end
function M:SetJustifyH(j) self.jh = j end
function M:SetJustifyV(j) self.jv = j end
function M:SetWordWrap(v) self.nowrap = not v end
function M:SetMaxLines(n) self.maxLines = n end
function M:SetEnabled(v) assert(type(v) == "boolean"); self.off = not v end
function M:SetChecked(v) self.checked = v and true or false end
function M:GetChecked() return self.checked end
function M:CreateTexture(_, layer) local t = new("Texture", nil, self); t.layer = layer or "ARTWORK" return t end
function M:CreateFontString(_, layer, f) local t = new("FontString", nil, self); t.layer = layer or "ARTWORK"; t.font = font(f) return t end
function M:RegisterEvent(e) sim.events[e] = sim.events[e] or {}; table.insert(sim.events[e], self) end

-- the game's templates, as far as they matter: the parts an addon touches, and where they are
local T = {}
local function child(o, key, kind, font_) local c = new(kind or "Frame", nil, o); if font_ then c.font = font_; c.layer = "OVERLAY" end o[key] = c return c end
local function title(f, left)
  child(f, "TitleContainer"); f.TitleContainer:SetPoint("TOPLEFT", left, -1); f.TitleContainer:SetPoint("TOPRIGHT", -24, -1); f.TitleContainer.h = 20
  local t = child(f.TitleContainer, "TitleText", "FontString", "GameFontNormal"); t:SetPoint("TOP", 0, -5); t:SetPoint("LEFT"); t:SetPoint("RIGHT"); t.h = 12; t.nowrap = true; t.jh = "CENTER"
end
function T.PortraitFrameTemplate(f)
  f.skin_ = "portrait"; f.w, f.h = 338, 424; title(f, 58)
  child(f, "PortraitContainer"); local p = child(f.PortraitContainer, "portrait", "Texture"); p.round = true; p:SetSize(62, 62); p:SetPoint("TOPLEFT", f, "TOPLEFT", -5, 7); p.layer = "OVERLAY"
  child(f, "CloseButton", "Button"); f.CloseButton:SetSize(28, 28); f.CloseButton:SetPoint("TOPRIGHT", 0, 3); f.CloseButton.skin_ = "close"
end
function T.DefaultPanelTemplate(f) f.skin_ = "panel"; f.w, f.h = 338, 424; title(f, 30) end
function T.InsetFrameTemplate(f) f.skin_ = "inset" end
function T.UIPanelButtonTemplate(b) b.skin_ = "red"; b.w, b.h = 40, 22; local t = child(b, "Text", "FontString", "GameFontNormal"); t:SetPoint("CENTER"); t.nowrap = true; t.jh = "CENTER"; t.label_ = true end
function T.TooltipBackdropTemplate(f)
  f.skin_ = "tooltip"
  f.SetBackdropColor = function(_, r, g, b, a) f.back = { r, g, b, a or 1 } end
  f.SetBackdropBorderColor = function(_, r, g, b) f.edge = { r, g, b } end
end
function T.UICheckButtonTemplate(c) c.skin_ = "check"; c.w, c.h = 32, 32; local t = child(c, "Text", "FontString", "GameFontNormalSmall"); t:SetPoint("LEFT", c, "RIGHT", -2, 0); t.nowrap = true end
function T.InputBoxTemplate(e) e.skin_ = "input" end
function T.WowStyle1DropdownTemplate(d)
  d.skin_ = "dropdown"; d.w, d.h = 120, 25
  local t = child(d, "Text", "FontString", "GameFontHighlight"); t:SetPoint("TOPLEFT", 8, -8); t:SetPoint("RIGHT", -24, 0); t.h = 10; t.nowrap = true
  d.SetupMenu = function(_, g) d.gen = g; d:GenerateMenu() end
  d.IsMenuOpen = function() return false end
  d.GenerateMenu = function()
    d.items = {}
    d.gen(d, { CreateRadio = function(_, text, is, set, data) assert(type(text) == "string"); table.insert(d.items, { text = text, is = is, set = set, data = data }) end })
    d.Text.text_ = nil
    for _, i in ipairs(d.items) do if i.is(i.data) then d.Text.text_ = i.text end end
  end
  d.Pick = function(_, n) d.items[n].set(d.items[n].data); d:GenerateMenu() end
end
function T.SecureActionButtonTemplate() end
-- its program runs in the game's sandbox: it sees handles instead of frames, and may show and hide secure windows in combat
function T.SecureHandlerClickTemplate(b)
  b.w, b.h, b.refs = 2, 2, {}
  b.SetFrameRef = function(_, k, f) assert(not sim.combat and type(k) == "string" and f.kind); b.refs[k] = f end
end
local function handle(f)
  local function may() assert(f.protected or not sim.combat, "Invalid frame handle") end
  return { Show = function() may(); f.shown = true end, Hide = function() may(); f.shown = false end, IsShown = function() return f.shown end,
    GetAttribute = function(_, k) return f.attr[k] end, GetFrameRef = function(_, k) return f.refs[k] and handle(f.refs[k]) end }
end

UIParent = new("Frame", "UIParent"); UIParent.w, UIParent.h = 1365, 768
UISpecialFrames = {}
sim.frames = {}
function CreateFrame(kind, name, parent, template)
  local o = new(kind, name, parent, template); sim.frames[#sim.frames + 1] = o
  for t in (template or ""):gmatch("[%w_]+") do assert(T[t], "unknown template " .. t)(o) end
  if name then _G[name] = o end
  return o
end
GameTooltip = new("GameTooltip", "GameTooltip")
Settings = { RegisterCanvasLayoutCategory = function(f, n) assert(f and n); return { name = n }, {} end, RegisterAddOnCategory = function(c) sim.category = c.name end }

-- how big a text gets, roughly, in the game's font
local function plainText(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function width(t, size)
  local w = 0
  for c in t:gmatch(".") do w = w + (c:find("[il.,:;'|!%[%]%(%) ]") and 0.3 or c:find("[mwMW]") and 0.84 or c:find("%u") and 0.66 or 0.53) end
  return w * size
end
function sim.measure(o, wrapAt)
  local size, lines, widest = FONTS[o.font or "GameFontNormal"], 0, 0
  for para in (plainText(o.text_) .. "\n"):gmatch("(.-)\n") do
    local x = 0; lines = lines + 1
    for word in para:gmatch("%S+%s*") do
      local w = width(word, size)
      if wrapAt and not o.nowrap and x > 0 and x + w > wrapAt + 2 then lines = lines + 1; x = 0 end
      x = x + w; widest = math.max(widest, x)
    end
  end
  return widest, lines * size * 1.2, lines
end
-- left, bottom, right, top on a 1365 x 768 screen
local FX = { LEFT = 0, TOPLEFT = 0, BOTTOMLEFT = 0, TOP = 0.5, CENTER = 0.5, BOTTOM = 0.5, RIGHT = 1, TOPRIGHT = 1, BOTTOMRIGHT = 1 }
local FY = { BOTTOM = 0, BOTTOMLEFT = 0, BOTTOMRIGHT = 0, LEFT = 0.5, CENTER = 0.5, RIGHT = 0.5, TOP = 1, TOPLEFT = 1, TOPRIGHT = 1 }
function sim.rect(o)
  if o == UIParent then return 0, 0, UIParent.w, UIParent.h end
  if o.all then return sim.rect(o.all) end
  local w, h = o.w, o.h
  if w == 0 then w = nil end
  local xs, ys = {}, {}
  for _, p in ipairs(o.points) do
    local l, b, r, t = sim.rect(p[2])
    xs[FX[p[1]]] = l + (r - l) * FX[p[3]] + p[4]; ys[FY[p[1]]] = b + (t - b) * FY[p[3]] + p[5]
  end
  local l, r, b, t = xs[0], xs[1], ys[0], ys[1]
  if l and r then w = r - l elseif not w and o.kind == "FontString" then w = (sim.measure(o)) end
  if b and t then h = t - b elseif not h and o.kind == "FontString" then h = select(2, sim.measure(o, o.w or w)) if o.maxLines then h = math.min(h, o.maxLines * FONTS[o.font] * 1.2) end end
  w, h = w or 0, h or 0
  l = l or r and r - w or xs[0.5] and xs[0.5] - w / 2 or 0
  b = b or t and t - h or ys[0.5] and ys[0.5] - h / 2 or 0
  return l, b, l + w, b + h
end
function sim.fire(e, ...) for _, f in ipairs(sim.events[e] or {}) do f.scripts.OnEvent(f, e, ...) end end
function sim.advance(s) for _ = 1, s / 0.5 do sim.now = sim.now + 0.5 for _, f in ipairs(sim.frames) do if f.scripts.OnUpdate then f.scripts.OnUpdate(f, 0.5) end end end end
function sim.click(b)
  local p = b while p do assert(p.shown, "clicked a hidden button " .. tostring(b.name)); p = p.parent end
  sim.key(b)
end
-- a key binding also works on a hidden button
function sim.key(b)
  if b.refs then
    local run = assert(loadstring("local self, button, down = ... " .. (b.attr._onclick or ""))); setfenv(run, {})
    run(handle(b), "LeftButton", false)
  end
  for l in (b.attr.macrotext or ""):gmatch("[^\n]+") do sim.sent[#sim.sent + 1] = l end
  for _, h in ipairs(b.hooks) do if h[1] == "PostClick" then h[2](b) end end
end
function sim.setCombat(v) if v then sim.fire("PLAYER_REGEN_DISABLED"); sim.combat = true else sim.combat = false; sim.fire("PLAYER_REGEN_ENABLED") end end
-- a secret: any use but passing it around is an error, as in the game
local secret = setmetatable({}, { __eq = function() error("secret") end, __lt = function() error("secret") end, __concat = function() error("secret") end, __add = function() error("secret") end, __index = function() error("secret") end })
sim.secret = secret
function issecretvalue(v) return rawequal(v, secret) end

function GetTime() return sim.now end
function InCombatLockdown() return sim.combat end
function print(m) sim.printed[#sim.printed + 1] = m end
function SendChatMessage() error("addon chat is blocked") end
sim.addon = {}
C_ChatInfo = { SendChatMessage = SendChatMessage, RegisterAddonMessagePrefix = function() return 0 end, InChatMessagingLockdown = function() return sim.lockdown or false end,
  SendAddonMessage = function(p, m, c) assert(#m <= 255 and c); if sim.lockdown then return 11 end sim.addon[#sim.addon + 1] = m return 0 end }
SlashCmdList, RAID_CLASS_COLORS, LE_PARTY_CATEGORY_INSTANCE, UNKNOWNOBJECT = {}, {}, 2, "Unknown"
function GetInstanceInfo() if sim.zone then return "x", "pvp", 0, "", 0, 0, false, sim.zone end return "World", "none", 0, "", 0, 0, false, 0 end
function UnitFactionGroup(u) return sim.faction or "Alliance" end
function IsInGroup(c) return #sim.units > 1 and (not c or sim.zone ~= nil) end
function IsInRaid() return #sim.units > 5 end
function GetNumGroupMembers() return #sim.units > 1 and #sim.units or 0 end
local function unit(u)
  if u == "player" then return sim.units[1] end
  local k, i = u:match("^(%a+)(%d+)$"); i = tonumber(i)
  if k == "raid" then return sim.units[i] elseif k == "party" then return sim.units[i + 1] elseif k == "arena" then return sim.arena and sim.arena[i] end
end
function UnitExists(u) return unit(u) ~= nil end
function UnitIsConnected(u) return not unit(u).offline end
function UnitName(u) local p = unit(u); if p then return p.first, p.last end end
function RegionalUniqueNamesEnabled() return true end
function UnitClass(u) return unit(u).class, unit(u).class end
function UnitLevel(u) return unit(u) and unit(u).level or 60 end
function UnitGroupRolesAssigned(u) return unit(u).role or "NONE" end
function UnitIsUnit(a, b) return unit(a) == unit(b) end
function UnitInRaid(u) return nil end
UnitInParty = UnitInRaid
function UnitIsFriend(_, u) return unit(u).friend end
function UnitIsGroupLeader(u) if sim.leaderIs then return unit(u) == sim.units[sim.leaderIs] end return unit(u) == sim.units[1] and sim.leader or false end
function UnitIsGroupAssistant() return false end
function GetRaidRosterInfo(i) local p = sim.units[i]; return p.first, 0, p.group or math.ceil(i / 5) end
function SetRaidSubgroup(i, g) sim.units[i].group = g; sim.moves = (sim.moves or 0) + 1; sim.fire("GROUP_ROSTER_UPDATE") end
function SwapRaidSubgroup(i, k) local a, b = sim.units[i], sim.units[k]; a.group, b.group = b.group or math.ceil(k / 5), a.group or math.ceil(i / 5); sim.moves = (sim.moves or 0) + 1; sim.fire("GROUP_ROSTER_UPDATE") end
C_Timer = { After = function(_, f) f() end }
C_PartyInfo = { InviteUnit = function(n) sim.invited = n end }
function GetChannelList() return 1, "General", false, 2, "LookingForGroup", false end
function IsInGuild() return true end
function GetPlayerInfoByGUID(g) return "Druid", g end
C_LFGList = { GetActiveEntryInfo = function() if sim.listing then return { activityIDs = sim.listing } end end,
  GetActivityInfoTable = function(id) return ({ [924] = { categoryID = 118, mapID = 489 }, [930] = { categoryID = 118, mapID = 529 }, [1992] = { categoryID = 118, mapID = 2997 }, [932] = { categoryID = 118, mapID = 30 }, [700] = { categoryID = 2, mapID = 36 } })[id] end }
C_Map = { GetBestMapForUnit = function() return 1461 end }
C_AreaPoiInfo = { GetAreaPOIForMap = function() local t = {} for id in pairs(sim.poi) do t[#t + 1] = id end return t end, GetAreaPOIInfo = function(_, id) return { name = "p" .. id, textureIndex = sim.poi[id] } end }
C_PvP = { GetActiveMatchState = function() return sim.match or 3 end, GetActiveMatchDuration = function() return sim.elapsed or 0 end }
C_UIWidgetManager = {
  GetDoubleStatusBarWidgetVisualizationInfo = function(id) return sim.widgets[id] end, GetDoubleStateIconRowVisualizationInfo = function(id) return sim.widgets[id] end,
  GetIconAndTextWidgetVisualizationInfo = function(id) return sim.widgets[id] end }
strmatch, select = string.match, select
local real = _G.print
return sim
