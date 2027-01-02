-- Reads the match from the score display and the map. Battleground chat is hidden from addons on this client, so it is
-- never touched.
local _, ns = ...
local R = ns.Rules
local St = {}
ns.State = St
local plain, try = ns.plain, ns.try

local SCORE, BASES = 7467, { AB = 1645, DI = 7860 }
local WSG_ALLIANCE, WSG_HORDE = 1891, 1892
local MAPS = { AB = 1461, DI = 2524, WSG = 1460 }

-- Map icons: each base has five in a row: neutral, Alliance assault, Alliance held, Horde assault, Horde held.
-- Darkspear borrows its icons from other maps. The icon says which base it is, so this works in every language.
local ICON = { AB = {}, DI = {} }
local function five(bg, key, first)
  ICON[bg][first] = { key }
  ICON[bg][first + 1] = { key, nil, "Alliance" }
  ICON[bg][first + 2] = { key, "Alliance" }
  ICON[bg][first + 3] = { key, nil, "Horde" }
  ICON[bg][first + 4] = { key, "Horde" }
end
five("AB", "GM", 16); five("AB", "LM", 21); five("AB", "BS", 26); five("AB", "FARM", 31); five("AB", "ST", 36)
five("DI", "CAMP", 31); five("DI", "COVE", 146); five("DI", "TOW", 151)
ICON.DI[215] = { "RUIN", "Alliance" }; ICON.DI[216] = { "RUIN", "Horde" }
ICON.DI[217] = { "RUIN" }; ICON.DI[218] = { "RUIN", nil, "Alliance" }; ICON.DI[219] = { "RUIN", nil, "Horde" }
St.ICON = ICON
local DI_POI = { [8768] = "CAMP", [8771] = "RUIN", [8772] = "TOW", [8773] = "COVE" }

local mem
function St.reset(bg)
  mem = { bg = bg, bases = {}, flags = {}, names = {} }
  St.mem = mem
end
St.reset(nil)

local function side(f) if f then return f == ns.faction() and "us" or "them" end end
local function pair(alliance, horde) if ns.faction() == "Alliance" then return alliance, horde end return horde, alliance end

local function phase()
  local st = try(C_PvP and C_PvP.GetActiveMatchState)
  if type(st) == "number" then
    if st == 1 or st == 2 then return "prep" end
    if st >= 5 then return "done" end
    if st >= 3 then return "live" end
  end
  if mem.startsAt then return GetTime() < mem.startsAt and "prep" or "live" end
  return "live"
end
local function elapsed()
  local d = try(C_PvP and C_PvP.GetActiveMatchDuration)
  if type(d) == "number" and d > 0 then return d end
  if mem.startsAt and GetTime() >= mem.startsAt then return GetTime() - mem.startsAt end
end

ns.on("START_TIMER", function(kind, secs)
  kind, secs = plain(kind), plain(secs)
  if mem.bg and kind == 0 and type(secs) == "number" and secs > 0 then mem.startsAt = GetTime() + secs end
end)

-- ---------------------------------------------------------------- bases
local function readBases(bg)
  local map = try(C_Map and C_Map.GetBestMapForUnit, "player") or MAPS[bg]
  local ids = try(C_AreaPoiInfo and C_AreaPoiInfo.GetAreaPOIForMap, map)
  if type(ids) ~= "table" then return end
  for _, id in ipairs(ids) do
    local info = try(C_AreaPoiInfo.GetAreaPOIInfo, map, id)
    local icon = type(info) == "table" and plain(info.textureIndex)
    local d = icon and ICON[bg][icon]
    local key = bg == "DI" and DI_POI[id] or d and d[1]
    if key then
      local name = plain(info.name)
      if name then mem.names[key] = name end
      local b = mem.bases[key] or {}
      mem.bases[key] = b
      if not d or d[1] ~= key then b.odd = icon or plain(info.atlasName) or "?" -- unknown picture: keep what we knew
      else
        local owner, attacker = side(d[2]), side(d[3])
        if attacker and attacker ~= b.attacker then
          -- the timer is only known when we saw the click happen
          if b.known then b.was = b.owner or (b.attacker and b.was) or nil; b.turns = GetTime() + R.CAPTURE
          else b.was = attacker == "us" and "them" or "us"; b.turns = nil end
        elseif not attacker then b.turns, b.was = nil, nil end
        b.owner, b.attacker, b.known = owner, attacker, true
      end
      if b.attacker then
        local left = try(C_AreaPoiInfo.GetAreaPOISecondsLeft, id)
        if type(left) == "number" and left > 0 and left <= 90 then b.turns = GetTime() + left end
      end
    end
  end
end

local function countIcons(list)
  local n = 0
  for _, i in ipairs(list or {}) do if plain(i.iconState) == 2 then n = n + 1 end end
  return n
end

-- Darkspear: the flag icon in the base row is the one without a tooltip; state 1 = that side carries it
local function rowCarrier(list)
  for _, i in ipairs(list or {}) do
    if plain(i.state2Tooltip) == "" then return plain(i.iconState) == 1 end
  end
end
-- fallback: the game keeps flag carriers in two unit slots
local function slotCarriers()
  local us, them
  for i = 1, 2 do
    local u = "arena" .. i
    if try(UnitExists, u) then
      if try(UnitInRaid, u) or try(UnitInParty, u) or try(UnitIsFriend, "player", u) then us = true else them = true end
    end
  end
  return us, them
end

local function readBaseMap(s)
  local bg, r = s.bg, R[s.bg]
  local w = C_UIWidgetManager
  local sc = try(w and w.GetDoubleStatusBarWidgetVisualizationInfo, SCORE)
  local row = try(w and w.GetDoubleStateIconRowVisualizationInfo, BASES[bg])
  local left, right = sc and plain(sc.leftBarValue), sc and plain(sc.rightBarValue)
  s.readable = type(left) == "number" and type(right) == "number"
  s.us, s.them = pair(left or 0, right or 0)
  s.max = sc and plain(sc.leftBarMax) or r.max
  if type(s.max) ~= "number" or s.max <= 0 then s.max = r.max end

  readBases(bg)
  s.bases, s.pending = {}, {}
  local ob, tb = 0, 0
  for _, k in ipairs(r.keys) do
    local b = mem.bases[k]
    if b then
      local l = b.turns and math.max(0, b.turns - GetTime())
      s.bases[k] = { owner = b.owner, attacker = b.attacker, was = b.was, known = b.known, left = l }
      if b.owner == "us" then ob = ob + 1 elseif b.owner == "them" then tb = tb + 1 end
      if b.attacker then s.pending[#s.pending + 1] = { side = b.attacker, left = l or 30 } end
    else s.bases[k] = {} end
  end
  -- the score display counts bases itself, and that count is what pays
  if row and (row.leftIcons or row.rightIcons) then
    local a, h = countIcons(row.leftIcons), countIcons(row.rightIcons)
    ob, tb = pair(a, h)
  end
  s.ob, s.tb = ob, math.min(tb, r.total - ob)

  if bg == "DI" then
    local a, h = rowCarrier(row and row.leftIcons), rowCarrier(row and row.rightIcons)
    local us, them = pair(a, h)
    if a == nil and h == nil then us, them = slotCarriers() end
    s.carrier = us and "us" or them and "them" or nil
    -- a jump of more than one tick (50 at most) is a flag capture
    for who, v in pairs({ us = s.us, them = s.them }) do
      if mem[who] and v - mem[who] > 65 then mem.flagBack = GetTime() + r.respawn end
      mem[who] = v
    end
    if s.carrier then mem.flagBack = nil end
    if mem.flagBack and mem.flagBack > GetTime() then s.flagDown = mem.flagBack - GetTime() end
  end
end

-- ---------------------------------------------------------------- Warsong Gulch
local function wsgSide(id)
  local t = try(C_UIWidgetManager and C_UIWidgetManager.GetIconAndTextWidgetVisualizationInfo, id)
  local text = t and plain(t.text)
  if type(text) ~= "string" then return end
  local a, b = text:match("(%d+)%D+(%d+)")
  return tonumber(a), tonumber(b), plain(t.state) == 2         -- 2 = this side is carrying the other side's flag
end
local function readWSG(s)
  local a, am, ac = wsgSide(WSG_ALLIANCE)
  local h, hm, hc = wsgSide(WSG_HORDE)
  s.readable = a ~= nil and h ~= nil
  s.us, s.them = pair(a or 0, h or 0)
  s.max = am or hm or 3
  local weCarry, theyCarry = pair(ac, hc)
  local now, f = GetTime(), mem.flags
  if mem.us and (s.us > mem.us or s.them > mem.them) then mem.flagBack = now + R.WSG.respawn; f.ours, f.theirs = nil, nil end
  mem.us, mem.them = s.us, s.them
  -- a carrier that is gone without a capture dropped the flag. We can't see it being returned, so only say so briefly.
  for which, carried in pairs({ ours = theyCarry or false, theirs = weCarry or false }) do
    if carried then f[which] = "taken"; f[which .. "At"] = nil
    elseif f[which] == "taken" then f[which] = "dropped"; f[which .. "At"] = now end
    if f[which] == "dropped" and now - f[which .. "At"] > 7 then f[which] = nil end
    s[which] = f[which] or "home"
  end
  if f.ours == "dropped" and now - f.oursAt < 1 then s.ours = "home" end       -- may still turn out to be a capture
  if f.theirs == "dropped" and now - f.theirsAt < 1 then s.theirs = "home" end
  if s.ours == "taken" or s.theirs == "taken" then mem.flagBack = nil end
  if mem.flagBack and mem.flagBack > now then s.flagDown = mem.flagBack - now end
  if s.ours == "taken" and s.theirs == "taken" then mem.both = mem.both or now; s.bothSince = now - mem.both else mem.both = nil end
  if s.elapsed then s.wave = R.WSG.wave - s.elapsed % R.WSG.wave end
end

-- ----------------------------------------------------------------
function St.read()
  if St.fake then return St.fake() end
  if not mem.bg then return end
  local s = { bg = mem.bg, faction = ns.faction(), phase = phase(), elapsed = elapsed() }
  if mem.startsAt and mem.startsAt > GetTime() then s.startsIn = mem.startsAt - GetTime() end
  if s.bg == "WSG" then readWSG(s) else readBaseMap(s) end
  return s
end

-- /bgc dump: what the game shows right now, saved for a bug report
function St.dump()
  local out = { bg = mem.bg, map = try(C_Map and C_Map.GetBestMapForUnit, "player"), poi = {}, widgets = {} }
  for _, id in ipairs(try(C_AreaPoiInfo and C_AreaPoiInfo.GetAreaPOIForMap, out.map or 0) or {}) do
    local i = try(C_AreaPoiInfo.GetAreaPOIInfo, out.map, id)
    if i then out.poi[#out.poi + 1] = string.format("%s name=%s icon=%s atlas=%s", id, tostring(plain(i.name)), tostring(plain(i.textureIndex)), tostring(plain(i.atlasName))) end
  end
  local w = C_UIWidgetManager
  for _, id in ipairs({ SCORE, 1645, 7860 }) do
    local sc, row = try(w and w.GetDoubleStatusBarWidgetVisualizationInfo, id), try(w and w.GetDoubleStateIconRowVisualizationInfo, id)
    if sc then out.widgets[#out.widgets + 1] = string.format("%d score %s %s %s", id, tostring(plain(sc.leftBarValue)), tostring(plain(sc.rightBarValue)), tostring(plain(sc.leftBarMax))) end
    for n, list in pairs({ left = row and row.leftIcons, right = row and row.rightIcons }) do
      local t = {}
      for _, i in ipairs(list) do t[#t + 1] = tostring(plain(i.iconState)) .. ":" .. tostring(plain(i.state2Tooltip)) end
      out.widgets[#out.widgets + 1] = id .. " " .. n .. " " .. table.concat(t, ", ")
    end
  end
  for _, id in ipairs({ WSG_ALLIANCE, WSG_HORDE }) do
    local t = try(w and w.GetIconAndTextWidgetVisualizationInfo, id)
    if t then out.widgets[#out.widgets + 1] = id .. " " .. tostring(plain(t.text)) .. " state " .. tostring(plain(t.state)) end
  end
  ns.db.dump = out
  ns.print(string.format("saved %d map points and %d score widgets. The file is WTF/.../SavedVariables/BGCoach.lua.", #out.poi, #out.widgets))
  ns.Probe.run()
end
