-- Who heals? In Forever the game marks nearly everybody as damage, so look at the talents: inspect the priests, paladins,
-- druids and shamans of the group, one at a time, and read the points per tree the way the game's own talent window does.
local _, ns = ...
local Ta = {}
ns.Talents = Ta
local WAIT, GAP = 3, 1.5              -- seconds to wait for an answer, pause between two players
local FRESH, KEEP = 600, 3600         -- look again after ten minutes, forget after an hour
local HOLD = 20                       -- before the gates: how long the teams wait for this, at most
local ENOUGH = 5                      -- fewer points than this say nothing
-- the healing trees: by name, and by position for clients in another language
local NAMES = { Holy = true, Discipline = true, Restoration = true }
Ta.TREES = { PRIEST = { true, true }, PALADIN = { true }, DRUID = { [3] = true }, SHAMAN = { [3] = true } }

-- The trees alone don't tell: a shockadin may have most points in Holy, a smite priest has all of them in healing trees. So
-- count the talents that only help healing against those that only help damage or tanking. What is good for both is in
-- neither list. Spell ids from the talent data of 1.60.1, with PvP builds in mind.
local HEAL, HURT = {}, {}
local function ids(into, text) for id in text:gmatch("%d+") do into[tonumber(id)] = true end end
-- paladin: Spiritual Focus, Healing Light, Reverence, Illumination, Infusion of Light, Oath of Light, Boundless Light, Holy Power, Light's Vigil
ids(HEAL, "20205 20237 1310899 20210 426065 1328548 1328550 5923 1310911")
-- Improved Seals, Holy Conduit, Divine Precision, Consecrated Ground
ids(HURT, "20224 1237268 1310904 1310905")
-- Redoubt, Improved Righteous Fury, Anticipation, Holy Shield, Reckoning, Iron Creed, Shieldsworn, Swift Judgement
ids(HURT, "20127 20468 20096 20925 20177 1311034 1328544 1310994")
-- Improved Judgement, Conviction, Sanctified Judgement, Vindication, Seal of Command, Eye for an Eye, Sacred Arbiter, Two-Handed, Vengeance, Champion of the Light, Unsealed Wrath
ids(HURT, "25956 20117 1311074 9452 20375 9799 1311087 20111 20049 1311084 1310735")
-- priest: Improved Shield, Soul Warding, Renewed Hope, Divine Aegis, Improved Renew, Inspiration, Improved Healing, Holy Binding, Litany of Light, Spirit of Redemption, Spiritual Healing, Prayer of Mending
ids(HEAL, "14748 402000 425280 431622 14908 14892 14912 1328569 1317006 20711 14898 401859")
-- Power in Light, Holy Precision, Searing Light; Shadow Focus, Blackout, Mind Blast, Pain, Reach, Mind Flay, Dark Inspiration, Vampiric Embrace, Weaving, Silence, Contagion, Early Demise, Darkness, Shadowform
ids(HURT, "1309969 1309957 14909 15260 15326 15273 15275 17322 15407 1225139 1326159 15286 15257 15487 1309950 1310076 15259 15473")
-- druid: Gift of Nature, Bloom, Tranquil Spirit, Improved Rejuvenation, Swiftmend, Living Spirit, Improved Tranquility, Improved Regrowth, Wild Growth
ids(HEAL, "17104 1328621 24968 17111 18562 1309631 17123 17074 408120")
-- Moon and Stars, Vengeance, Improved Starfire, Eclipse, Moonkin Form (not Starlight Wrath, Moonglow and Nature's Reach: healers take them on the way)
ids(HURT, "16821 16909 16850 408248 24858")
-- Ferocity, Feral Instinct, Shredding Attacks, Savage Fury, Sharpened Claws, Predatory Strikes, Lacerate, Predatory Discipline, Blood Frenzy, Leader of the Pack, Rend and Tear, Natural Reaction, Primal Bite, Shifting Power
ids(HURT, "16934 16947 16966 16998 16942 16972 1328617 1328613 16958 17007 1223246 417051 407995 1322605")
-- shaman: Improved Healing Wave, Tidal Focus, Ancestral Healing, Healing Focus, Tidal Mastery, Healing Way, Purification, Riptide
ids(HEAL, "16182 16179 16176 16181 16194 29206 16178 408521")
-- Convection, Concussion, Devastation, Alacrity, Call of Flame, Elemental Focus, Trial by Fire, Eye of the Storm, Reach, Call of Thunder, Overload, Fury, Lightning Mastery
ids(HURT, "16039 16035 30160 16578 16038 16164 16086 29062 28999 16120 408438 16089 16166")
-- Mental Dexterity, Lightning Shield, Elemental Weapons, Shamanistic Focus, Flurry, Stormstrike, Spirit Weapons, Improved Stormstrike, Maelstrom Weapon, Rage of the Farseer
ids(HURT, "415140 16261 16266 1223030 16256 17364 16268 1223031 408498 425336")
Ta.HEAL, Ta.HURT = HEAL, HURT

local function now() return ns.try(GetServerTime) or 0 end
local function inspected() return Constants and Constants.TraitConsts and Constants.TraitConsts.INSPECT_TRAIT_CONFIG_ID or -1 end
local function own()
  local S = C_SpecializationInfo or {}
  return ns.try(C_ClassTalents and C_ClassTalents.GetActiveConfigID) or ns.try(S.GetCombatConfigIDForSpecGroup, ns.try(S.GetActiveSpecGroup) or 1)
end

-- points in healing-only and in damage-only talents
local function picks(config, tree)
  local X, heal, hurt = C_Traits, 0, 0
  for _, id in ipairs(ns.try(X.GetTreeNodes, tree) or {}) do
    local node = ns.try(X.GetNodeInfo, config, id)
    local rank, entry = node and ns.plain(node.ranksPurchased), node and ns.plain(node.activeEntry)
    if rank and rank > 0 and entry then
      local e = ns.try(X.GetEntryInfo, config, entry.entryID)
      local d = e and e.definitionID and ns.try(X.GetDefinitionInfo, e.definitionID)
      local spell = d and ns.plain(d.spellID)
      if HEAL[spell or 0] then heal = heal + rank elseif HURT[spell or 0] then hurt = hurt + rank end
    end
  end
  return heal, hurt
end
-- { { name, points }, ..., heal = points in healing talents, hurt = points in damage talents } for the trees of you (no unit) or of the player who was just inspected; nil and why if unreadable
function Ta.points(unit)
  local X = C_Traits
  if not X then return nil, "no talent functions" end
  local config = unit and inspected() or own()
  local info = config and ns.try(X.GetConfigInfo, config)
  local tree = info and ns.plain(info.treeIDs) and ns.plain(info.treeIDs[1])
  if not tree then return nil, "no talents to read" end
  if unit then                        -- still the talents of somebody else?
    local spec = ns.try(C_SpecializationInfo and C_SpecializationInfo.GetInspectSpecialization, unit)
    local want = spec and spec > 0 and ns.try(C_ClassTalents and C_ClassTalents.GetTraitTreeForSpec, spec)
    if want and want ~= tree then return nil, "talents of another class" end
  end
  local shown, ids, spent, out = ns.try(X.GetGroupDisplayInfoByTreeID, tree), {}, {}, {}
  for i, d in ipairs(shown or {}) do ids[i] = d.groupID end
  if #ids == 0 then return nil, "no trees" end
  local groups = ns.try(X.GetGroupCurrencyInfo, config, ids)
  if not groups then return nil, "no points" end
  for _, g in ipairs(groups) do
    local id, c = ns.plain(g.traitNodeGroupID), g.currencyInfos and g.currencyInfos[1]
    local n = 0
    if c then n = ns.plain(c.spent) end
    if not id or not n then return nil, "hidden" end
    spent[id] = n
  end
  for i, d in ipairs(shown) do out[i] = { ns.plain(d.displayName) or "?", spent[ids[i]] or 0 } end
  out.heal, out.hurt = picks(config, tree)
  return out
end

-- do these points make a healer? nil: can't tell
function Ta.heals(class, trees)
  local heal = Ta.TREES[class or ""]
  if not heal then return false end
  local named, sum, most, other = false, 0, 0, 0
  for _, t in ipairs(trees or {}) do named = named or NAMES[t[1]] or false; sum = sum + t[2] end
  if sum < ENOUGH then return nil end
  local a, b = trees.heal or 0, trees.hurt or 0
  if a + b >= ENOUGH and a ~= b then return a > b end
  -- the talents say nothing, or as much for one as for the other: the trees
  for i, t in ipairs(trees) do
    local h
    if named then h = NAMES[t[1]] else h = heal[i] end
    if h then most = most + t[2] else other = math.max(other, t[2]) end
  end
  return most > other
end

-- what the talents said about this player: true, false or nil
function Ta.of(name)
  local e = ns.db.talents[name]
  if e and now() - e.at < KEEP then return e.heals, e.split end
end
local function note(unit, name, class)
  local trees, why = Ta.points(unit)
  local heals = Ta.heals(class, trees)
  if heals ~= nil then
    local split = {} for i, t in ipairs(trees) do split[i] = t[2] end
    ns.db.talents[name] = { heals = heals, at = now(), split = table.concat(split, "/") }
  end
  return heals ~= nil, why
end

-- ---------------------------------------------------------------- one player after the other
Ta.tries = {}                         -- [name] = how often there was no answer
function Ta.reset() Ta.tries, Ta.since, Ta.pending = {}, nil, nil end

local function mayLook()
  if ns.testing or not CanInspect or not NotifyInspect or not IsInGroup() or InCombatLockdown() or ns.Probe.busy then return false end
  if ns.try(UnitIsDeadOrGhost, "player") then return false end
  -- you are inspecting somebody: that window would suddenly show another player
  if InspectFrame and InspectFrame:IsShown() or PlayerSpellsFrame and PlayerSpellsFrame:IsShown() then return false end
  local _, kind = ns.try(GetInstanceInfo)
  return ns.bg ~= nil or kind == "none"
end
-- the next player worth a look: near enough, not known yet
local function nextOne()
  for _, p in ipairs(ns.Teams.roster()) do
    local e = ns.db.talents[p.name]
    if not p.me and Ta.TREES[p.class] and p.unit and not (e and now() - e.at < FRESH) and (Ta.tries[p.name] or 0) < 2
      and ns.try(CanInspect, p.unit) then return p end
  end
end
local function done(ok)
  local p = Ta.pending
  if not ok then Ta.tries[p.name] = (Ta.tries[p.name] or 0) + 1 end
  Ta.pending, Ta.nextAt = nil, GetTime() + GAP
end
function Ta.tick()
  if Ta.pending then
    if GetTime() - Ta.askedAt > WAIT then done(false) end
    return
  end
  if GetTime() < (Ta.nextAt or 0) or not mayLook() then return end
  Ta.nextAt = GetTime() + 1
  local me = ns.Teams.fullName("player")
  if me then pcall(note, nil, me, (select(2, ns.try(UnitClass, "player")))) end
  local p = nextOne()
  if not p then return end
  p.guid = ns.try(UnitGUID, p.unit)
  Ta.pending, Ta.askedAt = p, GetTime()
  if not p.guid or not pcall(NotifyInspect, p.unit) then done(false) end
end
ns.on("INSPECT_READY", function(guid)
  local p = Ta.pending
  if not p or ns.plain(guid) ~= p.guid then return end
  -- raid numbers move when somebody leaves or changes groups
  if ns.try(UnitGUID, p.unit) ~= p.guid then done(false) return end
  done((note(p.unit, p.name, p.class)))
end)
-- before the gates open: should the teams wait a moment for this?
function Ta.holding()
  if not ns.bg or not mayLook() or not (Ta.pending or nextOne()) then return false end
  Ta.since = Ta.since or GetTime()
  return GetTime() - Ta.since < HOLD
end

ns.on("PLAYER_LOGIN", function()
  for name, e in pairs(ns.db.talents) do if now() - e.at >= KEEP then ns.db.talents[name] = nil end end
  local acc = 0
  CreateFrame("Frame"):SetScript("OnUpdate", function(_, dt) acc = acc + dt; if acc >= 0.3 then acc = 0; ns.run(Ta.tick) end end)
end)
