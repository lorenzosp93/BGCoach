-- What to do now. Pure functions: a match state in (see State.lua), a ranked list of advice out.
-- advice = { play = id in Plays.lua, p = urgency 0-100, title, why (only you see it), msg (what the team gets), target = base }
local _, ns = ...
local R, A = ns.Rules, ns.Assign
local S = {}
ns.Strategy = S
local mmss = R.mmss

local function playText(bg, id)
  for _, p in ipairs(ns.Plays[bg]) do if p.id == id then return p.text end end
end
S.playText = playText

-- "GROUP 2", or "TEAM 2 (Bob, Carl, Eve)" when the teams are not the raid groups; nil when the teams were never made
local function teamText(s, t)
  local team = s.teams and t and s.teams[t]
  if not team then return end
  local who = {}
  for _, task in ipairs(team) do for _, p in ipairs(task.players) do who[#who + 1] = s.short and s.short[p.name] or p.name end end
  if #who == 0 then return end
  return A.label(s.teams, t) .. (team.group and "" or " (" .. table.concat(who, ", ") .. ")")
end
-- Warsong: the team that fights and the team with the carrier
local function sides(s)
  local fight, carry
  for t, team in ipairs(s.teams or {}) do
    local has for _, task in ipairs(team) do has = has or task.carrier end
    if has then carry = A.label(s.teams, t) else fight = A.label(s.teams, t) end
  end
  if fight and carry then return fight, carry end
end
local function striker(s, target)
  if not s.teams then return end
  return A.strike(s.teams, function(k) local b = s.bases and s.bases[k]; return b and b.owner == "us" and not b.attacker end, target)
end

-- bases to go for, best first: free ones, then the faction's order; skip ours and the ones already turning to us
local function targets(s)
  local r, free, rest = R[s.bg], {}, {}
  for _, k in ipairs(r.order[s.faction]) do
    local b = s.bases[k] or {}
    if b.owner ~= "us" and b.attacker ~= "us" then
      if b.known and not b.owner and not b.attacker then free[#free + 1] = k else rest[#rest + 1] = k end
    end
  end
  for _, k in ipairs(rest) do free[#free + 1] = k end
  return free
end

-- ---------------------------------------------------------------- shared by the two base maps
local function baseFacts(s)
  local r, f = R[s.bg], {}
  f.winner, f.secs, f.fu, f.ft = R.project(s.bg, s)
  f.need = R.need(s.bg, s)
  f.targets = targets(s)
  f.lost, f.turning = {}, {}
  for _, k in ipairs(r.keys) do
    local b = s.bases[k]
    if b and b.attacker == "them" and b.was == "us" then f.lost[#f.lost + 1] = k end
    if b and b.attacker == "us" then f.turning[#f.turning + 1] = k end
  end
  local function soon(a, b) return (s.bases[a].left or 30) < (s.bases[b].left or 30) end
  table.sort(f.lost, soon); table.sort(f.turning, soon)
  f.themPending = 0
  for _, k in ipairs(r.keys) do if s.bases[k] and s.bases[k].attacker == "them" then f.themPending = f.themPending + 1 end end
  return f
end

local function label(s, k) return R[s.bg].label[k] end         -- short, for the window
local function full(s, k, other) return k and R[s.bg].full[k] or other end   -- for the team
local function outlook(f)
  if f.winner == "us" then return string.format("At this pace we win in %s, %d to %d.", mmss(f.secs), f.fu, f.ft) end
  if f.winner == "them" then return string.format("At this pace we LOSE in %s, %d to %d.", mmss(f.secs), f.fu, f.ft) end
  return "Nobody is ahead at this pace."
end

local function retake(s, f, add, p)
  local k = f.lost[1]
  if not k then return end
  local left = s.bases[k].left
  if left and left < 11 then return end -- too late for a 10 s click
  add("retake", p, "RETAKE " .. label(s, k), "Not theirs yet: one 10 s click gives it straight back." .. (left and " " .. mmss(left) .. " left." or ""),
    "Everyone close by: recap " .. full(s, k) .. "!" .. (left and " " .. mmss(left) .. " left." or ""), k)
end

local function guard(s, f, add, p, extra)
  local k = f.turning[1]
  if not k then return end
  local left = s.bases[k].left
  add("guard", p, "GUARD " .. label(s, k), "No points until the timer ends, and one enemy click undoes it." .. (left and " " .. mmss(left) .. " to go." or ""),
    "Players at " .. full(s, k) .. ": stay at the flag. It is ours in " .. (left and mmss(left) or "1 minute") .. "." .. (extra or ""), k)
end

-- who goes, and what the others do
local function strikeMsg(s, k)
  return (teamText(s, striker(s, k)) or "5 players") .. ": attack " .. full(s, k) .. " together and take it.\nEveryone else: stay at our bases."
end

-- ---------------------------------------------------------------- Arathi Basin
function S.AB(s, add)
  local r, f = R.AB, baseFacts(s)
  s.facts = f
  local first, second = f.targets[1], f.targets[2]

  if s.tb == 5 then
    local h = r.home[s.faction][1]
    add("tag", 100, "TAG ANY BASE", string.format("They win in %s. One click stops it, you don't have to hold the base.", mmss((s.max - s.them) / 30)),
      "They have ALL bases and win in " .. mmss((s.max - s.them) / 30) .. "!\nEveryone: go to any base and click the flag. " .. full(s, h) .. " is closest.", h)
    return
  end
  if s.ob == 5 then
    add("sweep", 95, "HOLD ALL 5", string.format("30 points a second: we win in %s. Losing one base stops that.", mmss((s.max - s.us) / 30)),
      string.format("We have ALL bases and win in %s!\nEveryone: stay at your flag.", mmss((s.max - s.us) / 30)))
  end
  if s.tb + f.themPending >= 5 then
    add("last", 98, "DEFEND THE LAST BASE", "If this one turns they hold all five and score 30 a second.",
      "Everyone: recap " .. full(s, f.lost[1], "our last base") .. " NOW, or we lose!", f.lost[1])
  end
  if s.elapsed and s.elapsed < 75 and s.ob + s.tb == 0 then
    add("open", 50, "FOLLOW THE PLAN", "A base turns one minute after the click.", "Did you click a flag? Stay there until the base is ours.")
    guard(s, f, add, 45)
    return
  end
  retake(s, f, add, 90)

  local winning = f.winner == "us"
  if winning and f.secs < 120 and s.ob < 5 then
    add("close", 84, "CLOSE IT OUT", outlook(f), string.format("We win in %s. Nobody attacks.\nEveryone: defend our bases.", mmss(f.secs)))
  end
  guard(s, f, add, 76, s.ob + 1 == 4 and " Then we have 4 bases and double points." or nil)

  if s.ob <= 1 and not winning then
    add("regroup", 74, "REGROUP, THEN " .. (first and label(s, first) or "one base"), outlook(f) .. " One big group takes a base, leaves two players, moves on.",
      "Stop attacking alone, wait for everyone.\nThen we ALL attack " .. full(s, first, "one base") .. " together.", first)
    return
  end

  if winning then
    if s.ob >= 4 then
      add("hold", 64, "HOLD 4", outlook(f) .. " Leave their last base alone, their whole team comes back there.",
        string.format("We have 4 bases and win in %s. Do not attack the last one.\nEveryone: stay at our bases, 3 players at each.", mmss(f.secs)))
    else
      local spare = f.need and s.ob - f.need or 0
      add("hold", 62, "HOLD " .. s.ob, outlook(f) .. (spare > 0 and string.format(" We can even lose %d and still win.", spare) or " We can't afford to lose one."),
        string.format("We win with %d bases in %s. Everyone: stay at our bases.\nIf enemies come, type in chat where and how many.", s.ob, mmss(f.secs)))
      if first then
        add("fake", 40, "POKE " .. label(s, first), "Three players bothering another base keep their team busy.",
          "3 players: attack " .. full(s, first) .. " to keep them busy. Take it if it is empty.\nEveryone else: stay at our bases.", first)
      end
    end
    return
  end

  -- behind or level
  if not f.need then
    add("allin", 72, "ALL IN", outlook(f) .. " Holding bases is too late now. Nothing to lose.",
      "We are far behind, so everyone attacks!\nMake two big groups: " .. full(s, first, "one base") .. " and " .. full(s, second, "another base") .. " at the same time.", first)
  elseif f.need >= 4 then
    add("allin", 73, "WE NEED " .. f.need .. " BASES", outlook(f) .. string.format(" %d is no longer enough. Hit two bases at once, they can't defend both.", f.need - 1),
      string.format("We need %d bases to win. Attack %s and %s at the SAME time.\n1 or 2 players stay at each of our bases.", f.need, full(s, first, "one base"), full(s, second, "another base")), first)
  elseif first then
    local more = f.need - s.ob
    add("push", 70, "TAKE " .. label(s, first), outlook(f) .. string.format(" %d bases win it%s.", f.need, more > 1 and (", so " .. more .. " more") or ""),
      strikeMsg(s, first), first)
    add("fake", 44, "FAKE " .. label(s, first), "If that base is full, make noise there and take the one they leave.",
      "3 players: attack " .. full(s, first) .. " and keep them busy.\nEveryone else: take " .. full(s, second, "the base they leave") .. " when they come to help.", second)
  end
end

-- ---------------------------------------------------------------- Darkspear Islands
-- The numbers behind it: a third base is +0.5 a second for us and -0.5 for them. A flag at two bases is 85, about a
-- minute of base income. Four bases is 25 a second: ten seconds of it beats two flags.
function S.DI(s, add)
  local r, f = R.DI, baseFacts(s)
  s.facts = f
  local first = f.targets[1]
  local ours, theirs = r.flag[s.ob] or 0, r.flag[s.tb] or 0
  local finish = s.ob > 0 and s.us + ours >= s.max            -- our next flag wins the match
  local danger = s.tb > 0 and s.them + theirs >= s.max        -- theirs does
  -- where to bring the flag: a base that is fully ours, home side first
  local drop
  for _, k in ipairs(r.home[s.faction]) do local b = s.bases[k]; if not drop and b and b.owner == "us" then drop = k end end
  for _, k in ipairs(r.keys) do local b = s.bases[k]; if not drop and b and b.owner == "us" then drop = k end end
  local dropName, dropFull = drop and label(s, drop) or "OUR BASE", full(s, drop, "our nearest base")
  f.finish, f.danger = finish, danger

  if s.tb == 4 then
    local h = r.home[s.faction][1]
    add("tag", 100, "TAG ANY BASE", string.format("They win in %s. One click stops it: with 3 bases they make 2 points a second, not 25.", mmss((s.max - s.them) / 25)),
      "They have ALL bases and win in " .. mmss((s.max - s.them) / 25) .. "!\nEveryone: go to any base and click the flag. " .. full(s, h) .. " is closest.", h)
    return
  end
  if s.tb + f.themPending >= 4 then
    add("last", 99, "DEFEND THE LAST BASE", "If this turns they go from 2 to 25 points a second. Nothing else matters now.",
      "Everyone: recap " .. full(s, f.lost[1], "our last base") .. " NOW!\nForget the flag in the middle.", f.lost[1])
  end
  if s.ob == 4 then
    add("fourth", 96, "HOLD ALL 4", string.format("25 points a second: we win in %s. The flag is not worth leaving a base for.", mmss((s.max - s.us) / 25)),
      string.format("We have ALL bases and win in %s!\nEveryone: stay at your base. Forget the flag in the middle.", mmss((s.max - s.us) / 25)))
  end

  if s.carrier == "them" then
    if danger then add("kill", 98, "KILL THE CARRIER OR LOSE", string.format("This flag is worth %d and ends the match.", theirs), "They have the flag and WIN if they bring it home!\nEveryone: kill the enemy carrier. Wait for them at the bridges.")
    else add("kill", 86, "KILL THEIR CARRIER", string.format("This flag is worth %d to them, and killing the carrier frees it for us.", theirs),
      "They have the flag! Everyone close by: kill the enemy carrier.\nWait for them at the bridge, then take the flag yourself.") end
  elseif s.carrier == "us" then
    if s.ob == 0 then
      add("regroup", 90, "GET A BASE TO SCORE AT", "The flag only scores at a base we own. Keep the carrier safe until one turns.",
        "We have the flag, but no base to bring it to.\nCarrier: stay back with a healer. Everyone else: take " .. full(s, first, "a base") .. " now.", first)
    else
      add("escort", finish and 97 or 85, finish and "THIS CAP WINS" or ("ESCORT TO " .. dropName), string.format("Worth %d points%s", ours, finish and ", enough to win right now." or string.format(", as much as %s of base income.", mmss(ours / math.max(r.rate[s.ob], 1)))),
        (finish and "This flag WINS the game! " or "We have the flag! ") .. "Carrier: bring it to " .. dropFull .. ".\nEveryone close by: protect and heal the carrier.", drop)
    end
  end

  if s.elapsed and s.elapsed < 75 and s.ob + s.tb == 0 and s.carrier ~= "them" then
    add("open", 50, "FOLLOW THE PLAN", "No base turns before about 1:10, so the flag can't score yet.", "Did you click a flag at a base? Stay there until it is ours.\nEveryone else: win the middle. We can score after that.")
    guard(s, f, add, 45)
    return
  end
  if s.ob + #f.turning >= 4 and s.ob < 4 then
    guard(s, f, add, 92, " Then we have ALL bases and win fast!")
  else
    guard(s, f, add, 68)
  end
  retake(s, f, add, 89)

  local winning = f.winner == "us"
  if winning and f.secs < 75 and s.ob < 4 and not danger then
    add("close", 84, "CLOSE IT OUT", outlook(f), string.format("We win in %s. Everyone: stay at our bases.\nDo not let them score with the flag.", mmss(f.secs)))
  end

  if s.ob <= 1 then
    add("regroup", s.tb >= 2 and 76 or 65, "REGROUP, THEN " .. (first and label(s, first) or "A BASE"), outlook(f) .. " We need two bases before flags matter.",
      "Stop attacking alone, wait for everyone.\nThen we ALL attack " .. full(s, first, "one base") .. " together. Forget the flag for now.", first)
  end

  if not s.carrier then
    local soon = s.flagDown and string.format(" It is back in %s.", mmss(s.flagDown)) or ""
    if finish then
      add("flag", 94, "THE NEXT FLAG WINS", string.format("One cap is %d points and we need %d.%s", ours, s.max - s.us, soon), "The next flag WINS the game for us! 1 player stays at each base.\nEveryone else: win the middle and bring the flag to " .. dropFull .. ".")
    elseif danger then
      add("flag", 93, "DENY THE FLAG", string.format("One cap wins it for them (%d points).%s", theirs, soon), "They win if they score the next flag!\nEveryone: go to the middle and take the flag before they do.")
    elseif s.ob >= 2 then
      local n = not winning and R.flagsNeeded(s)
      add("flag", 72, "WIN THE FLAG", outlook(f) .. string.format(" One flag is %d points%s.%s", ours, n and string.format(", and about %d of them turn this around", n) or "", soon),
        "The flag is " .. (s.flagDown and "back in " .. mmss(s.flagDown) or "free") .. ". 1 or 2 players stay at each base.\nEveryone else: win the middle together and bring the flag to " .. dropFull .. ".")
    end
  end

  if s.ob == 3 then
    add("fourth", 60, "WATCH FOR THE 4TH", "Ten seconds of all four beats two flags. But their whole team comes back there: only go when it is empty.",
      "Is " .. full(s, first, "their last base") .. " empty? Then take it: with all bases we win fast.\n1 player stays at each of our bases.", first)
  elseif s.ob == 2 and first then
    add("third", winning and 58 or 66, "TAKE " .. label(s, first), "A third base earns more and makes each flag worth 100.",
      strikeMsg(s, first), first)
  end
end

-- ---------------------------------------------------------------- Warsong Gulch
-- s.ours / s.theirs: where our flag and their flag are: "home", "taken", "dropped"
function S.WSG(s, add)
  local last, danger = s.us == s.max - 1, s.them == s.max - 1
  local stake = (last or danger) and "The next flag wins the game! " or ""
  local wave = s.wave and string.format(" Next rez wave in %ds.", math.ceil(s.wave)) or ""
  s.facts = { danger = danger, finish = last }
  local fight, carry = sides(s)

  if s.ours == "dropped" then add("return", 96, "RETURN OUR FLAG", "Anyone on our side who touches it sends it home.", "Our flag is on the ground: CLICK IT!") end
  if s.theirs == "dropped" then add("pickup", 95, "PICK UP THEIR FLAG", "If they touch it, it goes home and the run was for nothing.", "Their flag is on the ground: PICK IT UP and bring it home!") end

  if s.flagDown then
    add("reset", 80, "RESET", "Both flags are away for about 12 s after a cap. Whoever is in place first gets the next one." .. wave,
      string.format("The flags come back in %d seconds. Defenders: go to our flag room.\nFlag carrier and healer: go to their flag room now.", math.ceil(s.flagDown)))
    return
  end

  if s.ours == "taken" and s.theirs == "taken" then
    local long = s.bothSince and s.bothSince > 120
    local who = fight and fight .. ": kill their carrier.\n" .. carry .. ": hide our carrier in our base and protect them." or "2 or 3 players: protect our carrier in our base.\nEveryone else: kill their carrier together."
    if long then
      add("wave", 88, "ONE BIG PUSH", string.format("Both flags out for %s. Go in right after a rez wave.%s", mmss(s.bothSince), wave),
        stake .. "Wait until everyone is alive, then attack together.\n" .. who)
    end
    add("stand", 86, "BOTH FLAGS OUT", "Nobody can score. Whoever kills the other carrier first scores next." .. wave,
      stake .. "Both flags are taken.\n" .. who)
  elseif s.theirs == "taken" then
    add("cap", last and 93 or 90, last and "THIS CAP WINS" or "BRING IT HOME", "Ours is home, so we can cap at once. If they take ours on the way, we can't.",
      (last and "This flag WINS the game! " or "We have their flag! ") .. "Everyone close by: protect our carrier.\nDefenders: keep our own flag safe.")
  elseif s.ours == "taken" then
    add("chase", danger and 94 or 88, danger and "STOP THEM OR LOSE" or "CHASE, AND GRAB THEIRS", "They can't score while their own flag is gone, so taking it buys time.",
      (danger and "They have our flag and WIN if they score! " or "They have our flag! ") .. "Everyone: slow and kill their carrier.\n1 rogue or druid: take THEIR flag.")
  elseif s.ours == "home" and s.theirs == "home" then
    if last and danger then
      add("last", 74, "LAST CAP", "2-2. A safe run beats a fast one: win a fight first, then send the carrier." .. wave, "The next flag wins the game! 3 players: defend our flag room.\nEveryone else: stay together, win the middle, then take their flag.")
    elseif danger then
      add("def", 72, "DEFEND FIRST", "One more cap and it is over. Kill their attack in our base, then run while they are dead." .. wave,
        "They win if they score again! 4 players and a healer: defend our flag room.\nCarrier: wait until their attackers are dead, then take their flag.")
    elseif s.us > s.them then
      add("def", 66, "AHEAD: PLAY SAFE", "A lead only needs protecting. They have to come to us now." .. wave,
        "We are ahead, so we play safe. 3 players: defend our flag room.\nEveryone else: stay together in the middle.")
    elseif s.them > s.us then
      add("regroup", 70, "REGROUP", "Behind by " .. (s.them - s.us) .. ". One won team fight gets a cap back; running in alone gives them the next one." .. wave,
        "Stop attacking alone, wait for everyone.\nThen we leave the graveyard together, win the middle and take their flag.")
    end
    if not (s.elapsed and s.elapsed < 40) then
      add("grab", 60, "GET THEIR FLAG", "Both flags are home: whoever wins the middle decides the next minute." .. wave,
        fight and fight .. ": win the fight in the middle.\n" .. carry .. ": take their flag. 2 of you defend our flag room." or "Flag carrier and a healer: take their flag.\nEveryone else: win the middle. 2 players defend our flag room.")
    else
      add("open", 75, "FOLLOW THE PLAN", "First fight coming up. Stay together.", "Stay together for the first fight. Kill their healers first.")
    end
  end
end

-- ----------------------------------------------------------------
function S.advise(s)
  local out = {}
  local function add(play, p, title, why, msg, target)
    out[#out + 1] = { play = play, p = p, title = title, why = why, msg = ns.Plays.word(msg, s.premade), target = target }
  end
  if s.phase == "done" then return out end
  if s.phase == "prep" then
    add("open", 50, "SEND THE PLAN", s.plan and s.plan.why or "", s.plan and A.summary(s.plan, s.faction) or playText(s.bg, "open"))
    return out
  end
  S[s.bg](s, add)
  for i, a in ipairs(out) do a.i = i end
  table.sort(out, function(a, b) if a.p ~= b.p then return a.p > b.p end return a.i < b.i end)
  return out
end
