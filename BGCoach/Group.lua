-- Before the queue: what the group still needs, the message that asks for it, and a list of people who answer.
local _, ns = ...
local A, UI, R = ns.Assign, ns.UI, ns.Rules
local G = { people = {} }
ns.Group = G

-- ---------------------------------------------------------------- what a good group looks like (pure)
-- kinds: which players can fill a slot. Healers only ever fill healer slots.
local KIND = {
  carrier = { DRUID = true, PALADIN = true, WARRIOR = true },
  stealth = { ROGUE = true, DRUID = true },
  anchor = { WARRIOR = true, PALADIN = true, WARLOCK = true, HUNTER = true },
  slow = { HUNTER = true, MAGE = true, WARLOCK = true, SHAMAN = true },
}
local ASK = {
  heal = { "healer", "healers" }, carrier = { "flag carrier (druid/paladin/warrior)", "flag carriers" },
  stealth = { "rogue/feral druid", "rogues/feral druids" }, anchor = { "base defender (warrior/paladin/warlock/hunter)", "base defenders (warrior/paladin/warlock/hunter)" },
  slow = { "hunter/mage/warlock/ele shaman", "hunters/mages/warlocks/ele shamans" }, dps = { "dps", "dps" },
}
G.WHY = {
  heal = "Groups win fights that single players lose, and healers make it a group.",
  carrier = "Someone who survives the run home. Prot paladin and feral druid are the favourites.",
  stealth = "Takes unguarded bases and flags, and sees attacks coming.",
  anchor = "Holds a base alone long enough for help to arrive.",
  slow = "Slows and roots stop carriers and clicks on a base.",
  dps = "Damage, preferably on the same target.",
}
G.NEEDS = {
  WSG = { full = { { "carrier", 1 }, { "heal", 3 }, { "stealth", 1 }, { "slow", 2 }, { "dps", 3 } }, five = { { "carrier", 1 }, { "heal", 2 }, { "slow", 1 }, { "dps", 1 } } },
  AB = { full = { { "heal", 4 }, { "anchor", 3 }, { "stealth", 2 }, { "slow", 2 }, { "dps", 4 } }, five = { { "heal", 1 }, { "anchor", 1 }, { "stealth", 1 }, { "dps", 2 } } },
  DI = { full = { { "carrier", 1 }, { "heal", 4 }, { "anchor", 2 }, { "slow", 3 }, { "stealth", 1 }, { "dps", 4 } }, five = { { "carrier", 1 }, { "heal", 2 }, { "slow", 1 }, { "dps", 1 } } },
}
local function fits(p, kind)
  if kind == "heal" then return A.isHealer(p) end
  if A.isHealer(p) then return false end
  return kind == "dps" or KIND[kind][p.class] or false
end
G.fits = fits

-- best possible seating: returns slots = { { kind, p = player or nil } }, leftover players
function G.seat(bg, full, players)
  local slots, left = {}, {}
  for _, n in ipairs(G.NEEDS[bg][full and "full" or "five"]) do for _ = 1, n[2] do slots[#slots + 1] = { kind = n[1] } end end
  local function place(p, seen)
    for i, s in ipairs(slots) do
      if not seen[i] and fits(p, s.kind) then
        seen[i] = true
        if not s.p or place(s.p, seen) then s.p = p return true end
      end
    end
  end
  for _, p in ipairs(players) do if not place(p, {}) then left[#left + 1] = p end end
  return slots, left
end

function G.missing(slots)
  local order, n = {}, {}
  for _, s in ipairs(slots) do
    if not s.p then if not n[s.kind] then order[#order + 1] = s.kind; n[s.kind] = 0 end n[s.kind] = n[s.kind] + 1 end
  end
  return order, n
end

-- "LFM Warsong Gulch premade 7/10, lvl 60: need 2 healers, 1 flag carrier (...)". Full groups return nil.
function G.message(bg, size, count, slots, level, note)
  if count >= size then return end
  local order, n = G.missing(slots)
  local free, parts = size - count, {}
  for _, k in ipairs(order) do
    local want = math.min(n[k], free)
    if want > 0 then parts[#parts + 1] = want .. " " .. ASK[k][want > 1 and 2 or 1]; free = free - want end
  end
  local head = string.format("LFM %s %s %d/%d%s: need ", R[bg].name, size > 5 and "premade" or "group", count, size, level and ", lvl " .. level or "")
  local tail = ". Whisper me class + spec" .. (note and note ~= "" and ". " .. note or "") .. "."
  while #parts > 1 and #head + #table.concat(parts, ", ") + #tail > 245 do table.remove(parts) end
  return head .. table.concat(parts, ", ") .. tail
end

-- what someone's message says about them
local CLASSES = { { "warlock", "WARLOCK" }, { "lock", "WARLOCK", true }, { "warr", "WARRIOR" }, { "pala", "PALADIN" }, { "pally", "PALADIN" }, { "hunter", "HUNTER" }, { "rogue", "ROGUE" },
  { "priest", "PRIEST" }, { "sham", "SHAMAN" }, { "mage", "MAGE" }, { "druid", "DRUID" }, { "dudu", "DRUID" } }
local ROLES = { { "heal", "HEALER" }, { "resto", "HEALER" }, { "holy", "HEALER" }, { "disc", "HEALER", true }, { "hpal", "HEALER" }, { "tank", "TANK" }, { "prot", "TANK" }, { "bear", "TANK" }, { "flag carr", "TANK" },
  { "dps", "DAMAGER" }, { "shadow", "DAMAGER" }, { "spriest", "DAMAGER" }, { "ret", "DAMAGER" }, { "ele", "DAMAGER" }, { "enh", "DAMAGER" }, { "feral", "DAMAGER" }, { "boom", "DAMAGER" }, { "balance", "DAMAGER" },
  { "fury", "DAMAGER" }, { "arms", "DAMAGER" } }
local BGWORD = { WSG = { "wsg", "warsong" }, AB = { "ab", "arathi" }, DI = { "di", "dsi", "darkspear" } }
-- a word starting with w; short names have to match the whole word
local function has(text, w, whole) return text:find("%f[%w]" .. w .. (whole and "%f[%W]" or "")) ~= nil end
function G.parse(text)
  local t = " " .. text:lower() .. " "
  local r = {}
  for _, c in ipairs(CLASSES) do if has(t, c[1], c[3]) then r.class = c[2] break end end
  for _, c in ipairs(ROLES) do if has(t, c[1], c[3] or #c[1] <= 3) then r.role = c[2] break end end
  if has(t, "fc", true) then r.role = "TANK" end
  for bg, words in pairs(BGWORD) do for _, w in ipairs(words) do if has(t, w, #w <= 3) then r[bg] = true end end end
  r.any = has(t, "bgs?", true) or has(t, "battleground") or has(t, "premade") or false
  r.lfm = has(t, "lfm", true) or has(t, "lf%d+m") or false
  r.lfg = not r.lfm and (has(t, "lfg", true) or has(t, "lf", true)) or false
  r.inv = has(t, "inv") or has(t, "invite")
  return r
end

-- brackets are ten levels wide, with 60 on its own
function G.bracket(level) return level >= 60 and 60 or math.floor(level / 10) * 10 end
local MIN = { WSG = 10, AB = 20, DI = 30 }
function G.warnings(bg, size, players)
  local out, low, high = {}, nil, nil
  for _, p in ipairs(players) do
    if p.level and p.level > 0 then
      local b = G.bracket(p.level)
      low, high = math.min(low or b, b), math.max(high or b, b)
      if p.level < MIN[bg] then out[#out + 1] = p.name .. " is below level " .. MIN[bg] end
    end
    if p.deserter then out[#out + 1] = p.name .. " has Deserter" end
    if p.offline then out[#out + 1] = p.name .. " is offline" end
  end
  if low and low ~= high then out[#out + 1] = "levels span more than one bracket (" .. low .. " and " .. high .. ")" end
  if #players > size then out[#out + 1] = #players .. " players, but you are building for " .. size end
  return out
end

-- ---------------------------------------------------------------- people who answer
local function wanted(p)
  local slots = G.slots or {}
  for _, s in ipairs(slots) do if not s.p and p.class and fits(p, s.kind) then return true end end
  return false
end
local function add(name, text, guid, fromWhisper)
  local r = G.parse(text)
  local bg = ns.db.group.bg
  if fromWhisper then if not (r.class or r.role or r.inv or r[bg] or r.any) then return end
  elseif not (r.lfg and (r[bg] or (r.any and not (r.WSG or r.AB or r.DI)))) then return end
  local _, class = ns.try(GetPlayerInfoByGUID, guid)
  local p
  for i, q in ipairs(G.people) do if q.name == name then p = table.remove(G.people, i) break end end
  p = p or { name = name }
  p.class, p.role, p.text, p.at, p.whisper = class or r.class or p.class, r.role or p.role, text:gsub("[%c|]", " "):sub(1, 90), GetTime(), fromWhisper or p.whisper
  table.insert(G.people, 1, p)
  while #G.people > 30 do table.remove(G.people) end
  G.update()
end
local function listening() return G.open and not ns.bg end
ns.on("CHAT_MSG_WHISPER", function(text, name, ...)
  text, name = ns.plain(text), ns.plain(name)
  if listening() and type(text) == "string" and type(name) == "string" then add(name, text, ns.plain((select(10, ...))), true) end
end)
ns.on("CHAT_MSG_CHANNEL", function(text, name, ...)
  text, name = ns.plain(text), ns.plain(name)
  if listening() and type(text) == "string" and type(name) == "string" and name ~= ns.Teams.fullName("player") then add(name, text, ns.plain((select(10, ...))), false) end
end)

local function invite(p)
  if p.role then ns.db.roles[p.name] = p.role end
  C_PartyInfo.InviteUnit(p.name) -- the sixth player: the game offers to turn the party into a raid
  p.invited = true
  G.update()
end

-- ---------------------------------------------------------------- where to post
function G.channels()
  local out = {}
  local list = { pcall(GetChannelList) }
  for i = 2, #list - 2, 3 do
    local id, name = ns.plain(list[i]), ns.plain(list[i + 1])
    if type(id) == "number" and type(name) == "string" then out[#out + 1] = { key = name, slash = "/" .. id .. " ", label = id .. ". " .. name } end
  end
  table.sort(out, function(a, b)
    local function w(c) local n = c.key:lower(); return n:find("lookingforgroup") and 1 or n:find("lfg") and 2 or n:find("world") and 3 or 4 end
    if w(a) ~= w(b) then return w(a) < w(b) end return a.slash < b.slash
  end)
  if ns.try(IsInGuild) then out[#out + 1] = { key = "guild", slash = "/g ", label = "Guild" } end
  return out
end
local function channel()
  local list = G.channels()
  for i, c in ipairs(list) do if c.key == ns.db.group.channel then return c, i, list end end
  return list[1], 1, list
end

-- ---------------------------------------------------------------- window
local NAMES = { "WSG", "AB", "DI" }
local function build()
  local f = CreateFrame("Frame", "BGCoachGroup", UIParent)
  G.frame = f
  f.secure = true
  f:SetFrameStrata("HIGH"); f:SetSize(360, 430); UI.back(f, 0.94); UI.movable(f, "group", 0, 40)
  f.title = UI.text(f, 13, 0.4, 0.88, 1); f.title:SetPoint("TOPLEFT", 10, -9); f.title:SetText("BG Coach: build a group")
  local x = UI.button(f, "x", 18, function() G.toggle() end); x:SetPoint("TOPRIGHT", -6, -6)
  f.which = UI.button(f, "", 150, function()
    local i = 1
    for k, n in ipairs(NAMES) do if n == ns.db.group.bg then i = k end end
    ns.db.group.bg = NAMES[i % #NAMES + 1]; ns.Teams.key = nil; ns.Teams.rebuild(); G.update()
  end); f.which:SetPoint("TOPLEFT", 10, -30)
  f.size = UI.button(f, "", 110, function() ns.db.group.full = not ns.db.group.full; G.update() end); f.size:SetPoint("TOPLEFT", 164, -30)
  UI.tip(f.size, function() return "Group size", "A party of five, or the whole team as a raid. Addon authors report that a full raid can queue as one; Blizzard has not published a limit." end)
  local t = UI.button(f, "Teams", 66, function() ns.Teams.toggle() end); t:SetPoint("TOPLEFT", 278, -30)

  f.need = UI.text(f, 10); f.need:SetPoint("TOPLEFT", 10, -56); f.need:SetSize(340, 122); f.need:SetJustifyV("TOP")
  f.warn = UI.text(f, 10, 1, 0.5, 0.4); f.warn:SetPoint("TOPLEFT", 10, -180); f.warn:SetSize(340, 26); f.warn:SetJustifyV("TOP")

  local p = UI.secure(f, "BGCoachPost", 340, 50)
  f.post = p
  p:SetPoint("TOPLEFT", 10, -210); p.bg:SetColorTexture(0.1, 0.3, 0.2, 1)
  p.tag = UI.text(p, 9, 0.6, 1, 0.7); p.tag:SetPoint("TOPLEFT", 6, -4)
  p.text = UI.text(p, 10); p.text:SetPoint("TOPLEFT", 6, -16); p.text:SetSize(328, 34); p.text:SetJustifyV("TOP")
  p:HookScript("PostClick", function() if p.line then G.postedAt = GetTime(); G.update() end end)
  f.chan = UI.button(f, "", 150, function() local _, i, list = channel(); if #list > 0 then ns.db.group.channel = list[i % #list + 1].key end G.update() end)
  f.chan:SetPoint("TOPLEFT", 10, -264)
  UI.tip(f.chan, function() return "Where to post", "Click for the next channel you have joined." end)
  f.copy = UI.button(f, "Copy text", 84, function() G.copy() end); f.copy:SetPoint("TOPLEFT", 164, -264)
  UI.tip(f.copy, function() return "For the Group Finder", "The game does not let addons fill in its Group Finder. List yourself under Battlegrounds there, and paste this as the comment." end)
  local rc = UI.secure(f, "BGCoachReady", 98, 18); rc:SetPoint("TOPLEFT", 252, -264)
  rc:SetAttribute("macrotext", "/readycheck"); rc.label = UI.text(rc, 10); rc.label:SetPoint("CENTER"); rc.label:SetText("Ready check")

  f.edit = CreateFrame("EditBox", nil, f); f.edit:SetSize(340, 18); f.edit:SetPoint("TOPLEFT", 10, -286)
  f.edit:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 10, ""); f.edit:SetAutoFocus(false); f.edit:Hide()
  f.edit.bg = f.edit:CreateTexture(nil, "BACKGROUND"); f.edit.bg:SetAllPoints(); f.edit.bg:SetColorTexture(0, 0, 0, 1)
  f.edit:SetScript("OnEscapePressed", function(e) e:Hide() end)

  f.ph = UI.text(f, 11, 1, 0.82, 0); f.ph:SetPoint("TOPLEFT", 10, -308)
  f.rows = {}
  for i = 1, 6 do
    local r = CreateFrame("Button", nil, f)
    f.rows[i] = r
    r:SetSize(340, 17); r:SetPoint("TOPLEFT", 10, -322 - (i - 1) * 17)
    r.text = UI.text(r, 10); r.text:SetPoint("LEFT"); r.text:SetWidth(268); r.text:SetWordWrap(false)
    r.inv = UI.button(r, "Invite", 46, function() if r.p then ns.run(invite, r.p) end end); r.inv:SetPoint("RIGHT", -20, 0)
    r.del = UI.button(r, "x", 16, function() for k, q in ipairs(G.people) do if q == r.p then table.remove(G.people, k) break end end G.update() end); r.del:SetPoint("RIGHT")
    UI.tip(r, function() return r.p and r.p.name, r.p and r.p.text end)
  end
  f:Hide()
  local acc = 0
  f:SetScript("OnUpdate", function(_, dt) acc = acc + dt; if acc > 2 then acc = 0; G.update() end end)
end

function G.toggle()
  if not ns.Panel.built then ns.print("still loading, try again after combat") return end
  if InCombatLockdown() then ns.print("the group window can't open or close in combat") return end
  if not G.frame then build() end
  G.open = not G.frame:IsShown()
  if G.open then G.frame.place() end
  G.frame:SetShown(G.open)
  if G.open then G.update() end
end

function G.copy()
  local e = G.frame.edit
  e:SetText(G.frame.post.line or ""); e:Show(); e:SetFocus(); e:HighlightText()
  ns.print("press Ctrl+C, then paste it in the Group Finder (Battlegrounds)")
end

local function roster()
  local list = ns.Teams.roster()
  for _, p in ipairs(list) do
    if p.unit then p.deserter = ns.try(C_UnitAuras and C_UnitAuras.GetUnitAuraBySpellID, p.unit, 26013) ~= nil end
  end
  return list
end

function G.update()
  local f = G.frame
  if not (f and G.open) or InCombatLockdown() then return end
  local o = ns.db.group
  local size = o.full and R[o.bg].size or 5
  local list = roster()
  local slots, left = G.seat(o.bg, o.full, list)
  G.slots = slots
  f.which.label:SetText(R[o.bg].name .. " >"); f.size.label:SetText(o.full and ("Full team of " .. size) or "Party of 5")

  local lines, seen = { string.format("|cffffd100Your group: %d of %d|r", #list, size) }, {}
  for _, s in ipairs(slots) do
    local k = s.kind
    if not seen[k] then
      seen[k] = true
      local who, open = {}, 0
      for _, q in ipairs(slots) do if q.kind == k then if q.p then who[#who + 1] = q.p.name else open = open + 1 end end end
      lines[#lines + 1] = (open == 0 and "|cff60ff70ok|r  " or "|cffff9a7a" .. open .. " short|r  ") .. ASK[k][1]:gsub("%s*%(.*", "") .. (#who > 0 and ": " .. table.concat(who, ", ") or "")
    end
  end
  if #left > 0 then
    local who = {}
    for _, p in ipairs(left) do who[#who + 1] = p.name end
    lines[#lines + 1] = "|cff8a93a0extra: " .. table.concat(who, ", ") .. "|r"
  end
  f.need:SetText(table.concat(lines, "\n"))
  f.warn:SetText(table.concat(G.warnings(o.bg, size, list), "; "))

  local c = channel()
  local msg = c and G.message(o.bg, size, #list, slots, ns.try(UnitLevel, "player"), o.note)
  UI.setLine(f.post, msg, c and msg and c.slash .. msg)
  f.post.text:SetText(msg or (#list >= size and "Group is complete. Ready check, then queue." or "Join a chat channel or a guild to post."))
  local ago = G.postedAt and GetTime() - G.postedAt
  f.post.tag:SetText(not msg and "" or ago and ago < 60 and string.format("Posted %ds ago. Give people a minute.", ago) or "POST this")
  f.post.bg:SetColorTexture(0.1, (ago and ago < 60) and 0.18 or 0.3, 0.2, 1)
  f.chan.label:SetText(c and "To: " .. c.label or "no channel")

  -- answers: the ones who fill a hole first; drop them after ten minutes, or once they are in
  local inside, show = {}, {}
  for _, p in ipairs(list) do inside[p.name] = true end
  for i = #G.people, 1, -1 do if inside[G.people[i].name] or GetTime() - G.people[i].at > 600 then table.remove(G.people, i) end end
  for _, want in ipairs({ true, false }) do for _, p in ipairs(G.people) do if wanted(p) == want then show[#show + 1] = p end end end
  f.ph:SetText("Players who answered or are looking" .. (#show == 0 and ": none yet" or " (" .. #show .. ")"))
  for i, r in ipairs(f.rows) do
    local p = show[i]
    r.p = p
    r:SetShown(p ~= nil)
    if p then
      local col = RAID_CLASS_COLORS and RAID_CLASS_COLORS[p.class or ""]
      r.text:SetText((wanted(p) and "|cff60ff70+|r " or "  ") .. (col and col.colorStr and "|c" .. col.colorStr .. p.name .. "|r" or p.name) ..
        (p.role == "HEALER" and " heal" or p.role == "TANK" and " tank" or "") .. "  |cff8a93a0" .. p.text .. "|r")
      r.inv.label:SetText(p.invited and "Again" or "Invite")
    end
  end
end
ns.on("GROUP_ROSTER_UPDATE", function() G.update() end)
