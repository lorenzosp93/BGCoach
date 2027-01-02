-- BG Coach: settings, events, slash commands.
local ADDON, ns = ...
BGCoach = ns

ns.DEFAULTS = {
  scale = 1, locked = false, calls = true, sound = true, note = true, autoOpen = true, mini = false,
  arrange = true,        -- leading the raid: move players so that the raid groups are the teams
  brief = "both",        -- who hears the teams: both (teams in chat, key jobs by whisper), whisper, chat or off
  plan = { AB = 1, DI = 1, WSG = 1 }, pos = {},
  custom = {},           -- your own plan per battleground, see Custom.lua
  group = { bg = "WSG", full = false, channel = "auto", note = "" },
  wording = "auto",      -- auto, premade or strangers
  home = {},             -- who was in your group outside the battleground: [name] = true
  roles = {},            -- your corrections: [player name] = role
  talents = {},          -- what inspecting showed: [player name] = { heals, at, split }
}

-- Values this client marks "secret" may be stored and shown, but never compared or added up. Drop them.
function ns.plain(v)
  if issecretvalue and issecretvalue(v) then return nil end
  return v
end
-- call a game function that may be missing, and return only readable values
function ns.try(fn, ...)
  if not fn then return end
  local r = { pcall(fn, ...) }
  if not r[1] then return end
  for i = 2, 10 do r[i] = ns.plain(r[i]) end
  return r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9], r[10]
end
function ns.print(msg) print("|cff66e0ffBG Coach|r: " .. tostring(msg)) end
function ns.faction() return ns.plain(UnitFactionGroup("player")) == "Horde" and "Horde" or "Alliance" end

local frame, handlers = CreateFrame("Frame"), {}
function ns.on(event, fn)
  if not handlers[event] then handlers[event] = {}; pcall(frame.RegisterEvent, frame, event) end
  table.insert(handlers[event], fn)
end
local shown = {}
local function run(fn, ...)
  local ok, err = pcall(fn, ...)
  err = not ok and tostring(ns.plain(err) or "hidden error")
  if err and not shown[err] then
    shown[err] = true
    ns.print("|cffff6060error (shown once):|r " .. err)
    if ns.db then ns.db.errors = ns.db.errors or {}; if #ns.db.errors < 30 then table.insert(ns.db.errors, err) end end
  end
end
ns.run = run
frame:SetScript("OnEvent", function(_, event, ...)
  for _, fn in ipairs(handlers[event] or {}) do run(fn, ...) end
end)
ns.fire = function(event, ...) for _, fn in ipairs(handlers[event] or {}) do run(fn, ...) end end

-- Secure buttons can only change outside combat. Work that has to wait is done when the fight ends.
local waiting = {}
function ns.safely(key, fn)
  if InCombatLockdown() then waiting[key] = fn return false end
  waiting[key] = nil
  run(fn)
  return true
end
ns.on("PLAYER_REGEN_ENABLED", function()
  local todo = waiting; waiting = {}
  for _, fn in pairs(todo) do run(fn) end
end)

local function fill(dst, src)
  for k, v in pairs(src) do
    if type(v) == "table" then if type(dst[k]) ~= "table" then dst[k] = {} end fill(dst[k], v)
    elseif dst[k] == nil then dst[k] = v end
  end
end
ns.on("ADDON_LOADED", function(name)
  if name ~= ADDON then return end
  BGCoachDB = type(BGCoachDB) == "table" and BGCoachDB or {}
  fill(BGCoachDB, ns.DEFAULTS)
  ns.db = BGCoachDB
end)
ns.on("PLAYER_LOGIN", function() ns.safely("build", function() ns.Panel.build(); ns.enterCheck() end) end)

-- if the game refuses something we did, keep a note of it so it can be fixed
local function blocked(addon, fn)
  if addon ~= ADDON then return end
  fn = tostring(ns.plain(fn) or "?")
  if ns.db then ns.db.blocked = ns.db.blocked or {}; ns.db.blocked[fn] = (ns.db.blocked[fn] or 0) + 1 end
  if not shown[fn] then shown[fn] = true; ns.print("|cffff6060the game blocked " .. fn .. "|r. Please report this.") end
end
ns.on("ADDON_ACTION_BLOCKED", blocked)
ns.on("ADDON_ACTION_FORBIDDEN", blocked)

ns.ZONES = { [529] = "AB", [2107] = "AB", [1681] = "AB", [2177] = "AB", [489] = "WSG", [2106] = "WSG", [2997] = "DI" }
function ns.enterCheck()
  local _, kind, _, _, _, _, _, id = GetInstanceInfo()
  local bg = ns.plain(kind) == "pvp" and ns.ZONES[ns.plain(id) or 0] or nil
  if bg == ns.bg and not ns.testing then return end
  if ns.bg and not bg then ns.Peers.reset() end
  if not bg and ns.testing then return end
  ns.testing = nil
  ns.bg = bg
  ns.State.reset(bg)
  ns.Talents.reset()
  ns.Teams.reset()
  ns.Panel.show(bg)
end
ns.on("PLAYER_ENTERING_WORLD", function() if ns.Panel.built then ns.enterCheck() end end)
ns.on("ZONE_CHANGED_NEW_AREA", function() if ns.Panel.built then ns.enterCheck() end end)

-- chat command for the current kind of group
function ns.slash()
  if ns.testing then return "/bgcecho " end            -- preview: only you see it
  if IsInGroup and IsInGroup(LE_PARTY_CATEGORY_INSTANCE or 2) then return "/i " end
  if IsInRaid() then return "/ra " end
  if IsInGroup() then return "/p " end
  return "/bgcecho "
end
ns.MAX = 255            -- what the game lets one click do, in characters
-- a message as a macro: every line of it is a chat line
function ns.macro(text)
  local p = ns.slash()
  return p .. text:gsub("\n", "\n" .. p)
end

SLASH_BGCECHO1 = "/bgcecho"
SlashCmdList.BGCECHO = function(msg) ns.print("|cffffffffwould send:|r " .. msg) end

SLASH_BGCOACH1, SLASH_BGCOACH2 = "/bgc", "/bgcoach"
SlashCmdList.BGCOACH = function(msg)
  local cmd, arg = (msg or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
  if cmd == "" and ns.Panel.bg then ns.Panel.toggle()
  elseif cmd == "" or cmd == "group" or cmd == "lfg" then ns.Group.toggle()
  elseif cmd == "teams" then ns.Teams.toggle()
  elseif cmd == "plan" then ns.Custom.toggle()
  elseif cmd == "config" or cmd == "options" or cmd == "settings" then ns.Options.toggle()
  elseif cmd == "test" then ns.Panel.test(arg)
  elseif cmd == "lock" or cmd == "unlock" then ns.db.locked = cmd == "lock"; ns.print("windows " .. cmd .. "ed")
  elseif cmd == "calls" then ns.db.calls = not ns.db.calls; ns.Panel.refresh(); ns.print("callout buttons " .. (ns.db.calls and "on" or "off"))
  elseif cmd == "sound" then ns.db.sound = not ns.db.sound; ns.print("sound " .. (ns.db.sound and "on" or "off"))
  elseif cmd == "coach" then ns.Peers.toggle(); local c = ns.Peers.coach(); ns.print("coach: " .. (c == "other" and "someone else" or c))
  elseif cmd == "note" then ns.db.note = not ns.db.note; ns.Panel.refresh(); ns.print("addon name behind the plan " .. (ns.db.note and "on" or "off"))
  elseif cmd == "scale" and tonumber(arg) then ns.db.scale = math.max(0.5, math.min(2, tonumber(arg))); ns.Panel.refresh()
  elseif cmd == "reset" then ns.db.pos = {}; ns.db.scale = 1; ns.Panel.refresh(); ns.print("positions reset")
  elseif cmd == "dump" then ns.State.dump()
  else
    ns.print("/bgc  group builder, in a match: show or minimize  |  group  |  config  |  teams  |  plan  |  test ab, di, wsg or off  |  coach  |  note  |  calls  |  sound  |  lock, unlock  |  scale 1.2  |  reset  |  dump")
  end
  ns.Options.sync()
end
