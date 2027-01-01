-- Several people with BG Coach in one team: one of them coaches, the other copies keep quiet.
-- Copies find each other with hidden addon messages. Those work while you form the group; the game restricts them inside a
-- battleground. So what was agreed before the queue is kept, and the Coach button settles the rest by hand.
-- Callouts are for everyone: only the person at the base knows what is coming.
local ADDON, ns = ...
local Pe = { st = 0, seen = {} }   -- st: 0 = automatic, 1 = "I coach", 2 = "someone else does"
ns.Peers = Pe
local PREFIX, EVERY = "BGCoach", 30

-- "First Last" and "First-Last" are the same person
local function norm(n) return (n:gsub("[%s%-]", "")) end

function Pe.channel()
  if IsInGroup(LE_PARTY_CATEGORY_INSTANCE or 2) then return "INSTANCE_CHAT" end
  return IsInRaid() and "RAID" or IsInGroup() and "PARTY" or nil
end
function Pe.send(msg)
  local ch = Pe.channel()
  if ns.testing or not ch or not C_ChatInfo or ns.try(C_ChatInfo.InChatMessagingLockdown) then return false end
  return ns.try(C_ChatInfo.SendAddonMessage, PREFIX, msg, ch) == 0
end
function Pe.hello(force)
  local now = GetTime()
  if not force and Pe.at and now - Pe.at < EVERY then
    if not Pe.later then
      Pe.later = true
      C_Timer.After(EVERY, function() Pe.later = nil; ns.run(Pe.hello, true) end)
    end
    return
  end
  Pe.at = now
  Pe.send("H|" .. Pe.st)
end

-- The coach: who said so, else anyone who did not step back; the group leader first, then by name. Every copy that knows
-- the same people comes to the same answer. Returns "me", or a name, or "other" when I stepped back and know of nobody.
function Pe.coach()
  if ns.testing then return "me" end
  local best, bk
  for _, p in ipairs(ns.Teams.roster()) do
    local st = Pe.seen[norm(p.name)]
    if p.me then st = Pe.st end
    if st and st ~= 2 then
      local key = (st == 1 and "0" or "1") .. (ns.try(UnitIsGroupLeader, p.unit) and "0" or "1") .. p.name
      if not bk or key < bk then best, bk = p.me and "me" or p.name, key end
    end
  end
  return best or (Pe.st == 2 and "other" or "me")
end
function Pe.leading() return Pe.coach() == "me" end

local function claimed(by)  -- one at a time
  for n, st in pairs(Pe.seen) do if st == 1 and n ~= by then Pe.seen[n] = 0 end end
  if by then Pe.seen[by] = 1; if Pe.st == 1 then Pe.st = 0 end end
end
function Pe.toggle()
  if Pe.leading() then Pe.st = 2 else Pe.st = 1; claimed(nil) end
  Pe.send(Pe.st == 1 and "L" or "H|2")
  if ns.Panel.bg then ns.Panel.update() end
end
-- leaving a battleground ends "someone else coaches"
function Pe.reset() Pe.st = 0 end

ns.on("CHAT_MSG_ADDON", function(prefix, msg, _, sender)
  prefix, msg, sender = ns.plain(prefix), ns.plain(msg), ns.plain(sender)
  if prefix ~= PREFIX or type(msg) ~= "string" or type(sender) ~= "string" then return end
  local who, me = norm(sender), ns.Teams.fullName("player")
  if me and who == norm(me) then return end
  local new = Pe.seen[who] == nil
  local kind, a, b = msg:match("^(%u)|?([^|]*)|?([^|]*)")
  if kind == "H" then Pe.seen[who] = tonumber(a) or 0
  elseif kind == "L" then claimed(who)
  elseif kind == "P" then                                  -- the coach's plan, so that taking over does not change it
    local n = tonumber(b)
    if ns.Plays.openers[a] and ns.Plays.openers[a][n] and ns.db.plan[a] ~= n and not Pe.leading() then
      ns.db.plan[a] = n
      if ns.bg == a then ns.Teams.rebuild(); ns.Panel.restart() end
    end
  elseif kind == "S" and ns.Panel.sentAt then ns.Panel.sentAt[a] = GetTime()   -- already said, don't repeat it
  end
  if new then Pe.seen[who] = Pe.seen[who] or 0; Pe.hello(true) end
end)
ns.on("PLAYER_LOGIN", function() ns.try(C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix, PREFIX) end)
ns.on("PLAYER_ENTERING_WORLD", function() if Pe.channel() then Pe.hello() end end)
ns.on("GROUP_ROSTER_UPDATE", function()
  if Pe.channel() then Pe.hello() else Pe.seen, Pe.st = {}, 0 end
end)
