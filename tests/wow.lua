-- A small stand-in for the game. Strict where the real client is strict: no chat from addon code, no changes to secure
-- frames in combat, no peeking at secret values, macros of at most 255 bytes.
local sim = { now = 1000, combat = false, sent = {}, printed = {}, events = {}, poi = {}, widgets = {}, units = {}, icon = {} }
_G.sim = sim
local PROTECTED = {} for m in ("Show Hide SetShown SetPoint ClearAllPoints SetSize SetWidth SetHeight SetScale SetAttribute SetParent StartMoving EnableMouse"):gmatch("%S+") do PROTECTED[m] = true end
local M = {}
local meta = { __index = function(self, k)
  if PROTECTED[k] then
    return function(s, ...)
      if sim.combat and s.protected then error("BLOCKED in combat: " .. k .. " on " .. tostring(s.name), 2) end
      if M[k] then return M[k](s, ...) end
    end
  end
  if M[k] then return M[k] end
  if type(k) == "string" and k:match("^[A-Z]") then return function() end end
end }
local function new(kind, name, parent, template)
  local o = setmetatable({ kind = kind, name = name, parent = parent, shown = true, attr = {}, scripts = {}, hooks = {}, template = template }, meta)
  if template and template:find("Secure") then local p = o while p and p ~= UIParent do p.protected = true; p = p.parent end end
  return o
end
function M:Show() self.shown = true end
function M:Hide() self.shown = false end
function M:SetShown(v) assert(type(v) == "boolean" , "SetShown wants a boolean"); self.shown = v end
function M:IsShown() return self.shown end
function M:SetAttribute(k, v) if k == "macrotext" then assert(#v <= 255, "macro too long: " .. #v .. " " .. v) end self.attr[k] = v end
function M:SetText(t) assert(t == nil or type(t) == "string" or type(t) == "number"); self.text_ = t end
function M:GetText() return self.text_ end
function M:SetScript(k, f) self.scripts[k] = f end
function M:HookScript(k, f) table.insert(self.hooks, { k, f }) end
function M:SetFont(f) assert(f); end
function M:CreateTexture() return new("Texture", nil, self) end
function M:CreateFontString() return new("FontString", nil, self) end
function M:GetHighlightTexture() return new("Texture", nil, self) end
function M:RegisterEvent(e) sim.events[e] = sim.events[e] or {}; table.insert(sim.events[e], self) end
function M:GetPoint() return "CENTER", nil, "CENTER", 0, 0 end
UIParent = new("Frame", "UIParent")
sim.frames = {}
function CreateFrame(kind, name, parent, template)
  local o = new(kind, name, parent, template); sim.frames[#sim.frames + 1] = o
  if name then _G[name] = o end
  return o
end
GameTooltip = new("GameTooltip", "GameTooltip")
function sim.fire(e, ...) for _, f in ipairs(sim.events[e] or {}) do f.scripts.OnEvent(f, e, ...) end end
function sim.advance(s) for _ = 1, s / 0.5 do sim.now = sim.now + 0.5 for _, f in ipairs(sim.frames) do if f.scripts.OnUpdate then f.scripts.OnUpdate(f, 0.5) end end end end
function sim.click(b)
  assert(b.shown, "clicked a hidden button " .. tostring(b.name))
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
C_Map = { GetBestMapForUnit = function() return 1461 end }
C_AreaPoiInfo = { GetAreaPOIForMap = function() local t = {} for id in pairs(sim.poi) do t[#t + 1] = id end return t end, GetAreaPOIInfo = function(_, id) return { name = "p" .. id, textureIndex = sim.poi[id] } end }
C_PvP = { GetActiveMatchState = function() return sim.match or 3 end, GetActiveMatchDuration = function() return sim.elapsed or 0 end }
C_UIWidgetManager = {
  GetDoubleStatusBarWidgetVisualizationInfo = function(id) return sim.widgets[id] end, GetDoubleStateIconRowVisualizationInfo = function(id) return sim.widgets[id] end,
  GetIconAndTextWidgetVisualizationInfo = function(id) return sim.widgets[id] end }
strmatch, select = string.match, select
local real = _G.print
return sim
