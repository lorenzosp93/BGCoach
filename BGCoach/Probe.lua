-- Part of /bgc dump: which ways to learn somebody's role does the game allow? It only writes down what it sees, in
-- ns.db.roleCheck. Nothing here changes the teams. Players are noted by class, without their names.
local _, ns = ...
local Pr = {}
ns.Probe = Pr
local KEEP, MOST, WAIT, GAP = 8, 5, 3, 1.5      -- reports kept, players to inspect, seconds to wait for one, pause between two

-- a value as text: what it is, "hidden" when the game keeps it from addons
local function show(v) if issecretvalue and issecretvalue(v) then return "hidden" end return tostring(v) end
-- the first n results of a game function as text, or why there are none
local function ask(n, fn, ...)
  if type(fn) ~= "function" then return "no such function" end
  local r = { pcall(fn, ...) }
  if not r[1] then return "error: " .. show(r[2]):sub(1, 120) end
  local out = {} for i = 1, n do out[i] = show(r[i + 1]) end
  return table.concat(out, ", ")
end
local function spec() return C_SpecializationInfo or {} end

-- "Holy=31, Protection=20, Retribution=0", or why that can't be read
local function trees(unit)
  local ok, t, why = pcall(ns.Talents.points, unit)
  if not ok then return "error: " .. show(t):sub(1, 120) end
  if not t then return why end
  local out = {} for i, x in ipairs(t) do out[i] = x[1] .. "=" .. x[2] end
  return table.concat(out, ", ") .. string.format("; healing talents=%s, damage talents=%s", show(t.heal), show(t.hurt))
end

-- what the addon makes of this player, and from what
local function verdict(u)
  local name, _, class = ns.Teams.fullName(u), ns.try(UnitClass, u)
  if not name or not class then return "?" end
  local role, from = ns.Teams.role(u, name, class)
  return tostring(role) .. "/" .. tostring(from) .. (ns.Teams.lost[name] and " whisperFailed" or "")
end

local function units()
  local out = {}
  local function add(u) if ns.try(UnitExists, u) and not ns.try(UnitIsUnit, u, "player") and ns.try(UnitIsPlayer, u) ~= false then out[#out + 1] = u end end
  if IsInRaid() then for i = 1, GetNumGroupMembers() do add("raid" .. i) end
  elseif IsInGroup() then for i = 1, 4 do add("party" .. i) end
  else add("target") end
  return out
end

-- the scoreboard: class, spec and role of everyone, and how much of that is hidden
local function board()
  local out = { count = ask(1, GetNumBattlefieldScores), rows = {} }
  local fn = C_PvP and C_PvP.GetScoreInfo
  for i = 1, 30 do
    local ok, x = pcall(fn or error, i)
    if not ok then out.rows[1] = "error: " .. show(x):sub(1, 120) break end
    if show(x) == "hidden" then out.rows[#out.rows + 1] = "hidden" break end
    if type(x) ~= "table" then break end
    out.rows[#out.rows + 1] = string.format("%s team=%s spec=%s role=%s", show(x.classToken), show(x.faction), show(x.talentSpec), show(x.roleAssigned))
  end
  return out
end

function Pr.run()
  if Pr.busy then ns.print("the role check is still running") return end
  local s = ns.bg and ns.State.read()
  local r = { bg = ns.bg or "outside", phase = s and s.phase or nil, at = ns.try(date, "%Y-%m-%d %H:%M:%S"), match = ask(1, C_PvP and C_PvP.GetActiveMatchState),
    combat = InCombatLockdown() and true or false, me = { class = show(select(2, UnitClass("player"))), role = ask(1, UnitGroupRolesAssigned, "player"), trees = trees() }, group = {}, inspected = {} }
  ns.db.roleCheck = ns.db.roleCheck or {}
  local all = ns.db.roleCheck
  all[#all + 1] = r
  while #all > KEEP do table.remove(all, 1) end

  local list = units()
  for _, u in ipairs(list) do
    r.group[#r.group + 1] = string.format("%s %s role=%s canInspect=%s identityHidden=%s addon=%s", u, show(select(2, UnitClass(u))), ask(1, UnitGroupRolesAssigned, u), ask(1, CanInspect, u), ask(1, C_Secrets and C_Secrets.ShouldUnitIdentityBeSecret, u), verdict(u))
  end
  ns.try(RequestBattlefieldScoreData)
  -- who may be inspected, the classes that could heal first
  local HEALS, todo = { PRIEST = 1, PALADIN = 1, DRUID = 1, SHAMAN = 1 }, {}
  for pass = 1, 2 do for _, u in ipairs(list) do
    local _, class = ns.try(UnitClass, u)
    if (HEALS[class or ""] ~= nil) == (pass == 1) and ns.try(CanInspect, u) and #todo < MOST then todo[#todo + 1] = u end
  end end
  if InspectFrame and InspectFrame:IsShown() then r.note = "inspect window was open"; todo = {} end

  Pr.busy, ns.Talents.pending = true, nil
  ns.print("checking talents, this takes " .. math.ceil(#todo * (WAIT + GAP) + 3) .. " seconds at most. Stay near your group, and wait for the next message before you /reload.")
  local function finish()
    r.board = board()
    Pr.busy, Pr.pending = nil, nil
    ns.print(string.format("role check saved: %d of %d players inspected, %d on the scoreboard. Now /reload to write it to the file.", Pr.got, #todo, #r.board.rows))
  end
  Pr.got = 0
  local function step(i)
    local u = todo[i]
    if not u then C_Timer.After(2, function() ns.run(finish) end) return end
    local e = { unit = u, class = show(select(2, UnitClass(u))) }
    r.inspected[#r.inspected + 1] = e
    local t0 = GetTime()
    local function done(how)
      if Pr.pending ~= done then return end
      Pr.pending = nil
      e.answer, e.seconds = how, math.floor((GetTime() - t0) * 10) / 10
      if how == "ready" then
        Pr.got = Pr.got + 1
        e.spec = ask(1, spec().GetInspectSpecialization, u); e.active = ask(1, spec().GetSpecialization, true); e.valid = ask(1, C_Traits and C_Traits.HasValidInspectData); e.trees = trees(u)
      end
      C_Timer.After(GAP, function() ns.run(step, i + 1) end)
    end
    Pr.pending, Pr.unit = done, u
    local asked = ask(0, NotifyInspect, u)
    if asked ~= "" then done(asked) return end
    C_Timer.After(WAIT, function() ns.run(done, "no answer") end)
  end
  step(1)
end
ns.on("INSPECT_READY", function(guid)
  if not Pr.pending then return end
  -- somebody else's inspection? If the game hides who it is, take it as ours and say so.
  local mine = ns.try(UnitGUID, Pr.unit)
  guid = ns.plain(guid)
  if guid and mine and guid ~= mine then return end
  Pr.pending("ready")
end)
