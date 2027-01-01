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

-- "TEAM 2 (Bob, Carl + heal Eve)", or nil when the teams were never made
local function teamText(s, t)
  local team = s.teams and t and s.teams[t]
  if not team then return end
  local who = {}
  for _, task in ipairs(team) do for _, p in ipairs(task.players) do who[#who + 1] = s.short and s.short[p.name] or p.name end end
  if #who == 0 then return end
  return "TEAM " .. t .. " (" .. table.concat(who, ", ") .. ")"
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

local function label(s, k) return R[s.bg].label[k] end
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
  local t = left and (" " .. mmss(left) .. " left.") or ""
  add("retake", p, "RETAKE " .. label(s, k), "They clicked it, but it is not theirs yet. One 10 s click gives it straight back, without the minute of waiting." .. t,
    "RETAKE " .. label(s, k) .. " now!" .. t .. " One 10s click and it is ours again at once. Everyone close go.", k)
end

local function guard(s, f, add, p, extra)
  local k = f.turning[1]
  if not k then return end
  local left = s.bases[k].left
  local t = left and (" " .. mmss(left) .. " to go.") or ""
  add("guard", p, "GUARD " .. label(s, k), "It pays nothing until the timer ends, and one enemy click undoes it." .. t,
    "STAY at " .. label(s, k) .. " until it turns." .. t .. " Stand on the flag, stop every click." .. (extra or ""), k)
end

local function strikeMsg(s, k, lead, tail)
  local t = striker(s, k)
  local who = teamText(s, t)
  return lead .. (who and (": " .. who .. " go together. ") or ": 5+ go together. ") .. tail
end

-- ---------------------------------------------------------------- Arathi Basin
function S.AB(s, add)
  local r, f = R.AB, baseFacts(s)
  s.facts = f
  local first, second = f.targets[1], f.targets[2]

  if s.tb == 5 then
    local h = r.home[s.faction][1]
    add("tag", 100, "TAG ANY BASE", string.format("They score 30 a second and win in %s. The click alone stops it, you don't have to hold the base.", mmss((s.max - s.them) / 30)),
      "They have ALL 5 = 30 points a second! Spread out and click ANY flag, " .. label(s, h) .. " is closest. One 10s click already stops it.", h)
    return
  end
  if s.ob == 5 then
    add("sweep", 95, "HOLD ALL 5", string.format("30 points a second: we win in %s. Losing one base drops that to 3.", mmss((s.max - s.us) / 30)),
      string.format("ALL 5 BASES! We win in %s if nobody leaves. Stay on your flag, stop every click.", mmss((s.max - s.us) / 30)))
  end
  if s.tb + f.themPending >= 5 then
    add("last", 98, "DEFEND THE LAST BASE", "If this one turns they hold all five and score 30 a second.",
      "EVERYONE to " .. (f.lost[1] and label(s, f.lost[1]) or "our last base") .. " NOW. If they get all 5 it is over in a minute. Stop the click or click it back!", f.lost[1])
  end
  if s.elapsed and s.elapsed < 75 and s.ob + s.tb == 0 then
    add("open", 50, "FOLLOW THE PLAN", "Bases turn a minute after the click. Stay on the flag until yours does.", "Stick to the plan. Whoever clicked a base STAYS until it turns (1 min), the rest moves on.")
    guard(s, f, add, 45)
    return
  end
  retake(s, f, add, 90)

  local winning = f.winner == "us"
  if winning and f.secs < 120 and s.ob < 5 then
    add("close", 84, "CLOSE IT OUT", outlook(f), string.format("We win in %s with what we have. Nobody attacks, everyone on a base we own. Just stop their clicks.", mmss(f.secs)))
  end
  guard(s, f, add, 76, s.ob + 1 == 4 and " 4 bases doubles our points." or nil)

  if s.ob <= 1 and not winning then
    local a, b = first and label(s, first) or "one base", second and label(s, second)
    add("regroup", 74, "REGROUP, THEN " .. a, outlook(f) .. " Small groups keep dying. One big group takes a base, leaves two, moves on.",
      "STOP going in alone. Wait for the rez wave, then ALL go " .. a .. " together" .. (b and (", leave 2, then " .. b) or "") .. ". We need " .. (f.need and math.max(f.need, 2) or 3) .. "+ bases.", first)
    return
  end

  if winning then
    if s.ob >= 4 then
      add("hold", 64, "HOLD 4", outlook(f) .. " Their last base is where their whole team comes back, so don't throw players at it.",
        string.format("4 bases = double points, we win in %s. HOLD: 3 on each base, don't run into their last one. Call INC early.", mmss(f.secs)))
    else
      local spare = f.need and s.ob - f.need or 0
      add("hold", 62, "HOLD " .. s.ob, outlook(f) .. (spare > 0 and string.format(" We can even lose %d and still win.", spare) or " We can't afford to lose one."),
        string.format("We win with %d bases (%s left). HOLD them: 2+ on every flag, the rest floats. Don't fight on roads, call INC + number.", s.ob, mmss(f.secs)))
      if first then
        add("fake", 40, "POKE " .. label(s, first), "A team that only sits gets picked off one base at a time. Three players bothering another base keep their team busy.",
          "3 players poke " .. label(s, first) .. " to keep them busy, and take it if it is empty. Everyone else stays on our flags.", first)
      end
    end
    return
  end

  -- behind or level
  if not f.need then
    add("allin", 72, "ALL IN", outlook(f) .. " Even 5 bases from now on would come too late, unless they collapse. Nothing to lose.",
      "Nothing to lose: everyone attacks. Two big groups, " .. (first and label(s, first) or "one base") .. (second and (" and " .. label(s, second)) or "") .. " at the same time.", first)
  elseif f.need >= 4 then
    add("allin", 73, "WE NEED " .. f.need .. " BASES", outlook(f) .. string.format(" %d is no longer enough. Hit two bases at once, they can't defend both.", f.need - 1),
      string.format("We need %d bases now. Hit %s and %s at the SAME time, 1-2 stay on ours.", f.need, first and label(s, first) or "one base", second and label(s, second) or "another"), first)
  elseif first then
    local more = f.need - s.ob
    add("push", 70, "TAKE " .. label(s, first), outlook(f) .. string.format(" %d bases win it%s.", f.need, more > 1 and (", so " .. more .. " more") or ""),
      strikeMsg(s, first, string.format("We need %d bases. PUSH %s", f.need, label(s, first)), "2 stay on each of ours."), first)
    add("fake", 44, "FAKE " .. label(s, first), "If that base is full, make noise there and take the one they leave.",
      string.format("FAKE %s with 3 loud players%s", label(s, first), second and (", main group takes " .. label(s, second) .. " when they leave it.") or ", main group follows when they leave."), second)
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
  local dropName = drop and label(s, drop) or "our nearest base"
  f.finish, f.danger = finish, danger

  if s.tb == 4 then
    local h = r.home[s.faction][1]
    add("tag", 100, "TAG ANY BASE", string.format("They score 25 a second and win in %s. Any click stops it: with 3 they only make 2 a second.", mmss((s.max - s.them) / 25)),
      "They have ALL 4 = 25 points a second! Forget the flag, spread out and click ANY base. One 10s click already stops it.", h)
    return
  end
  if s.tb + f.themPending >= 4 then
    add("last", 99, "DEFEND THE LAST BASE", "If this turns they go from 2 to 25 points a second. Nothing else matters now.",
      "EVERYONE to " .. (f.lost[1] and label(s, f.lost[1]) or "our last base") .. " NOW, forget the flag! If they get all 4 they score 25 a second.", f.lost[1])
  end
  if s.ob == 4 then
    add("fourth", 96, "HOLD ALL 4", string.format("25 points a second: we win in %s. The flag is not worth leaving a base for.", mmss((s.max - s.us) / 25)),
      string.format("ALL 4 BASES = 25 points a second, we win in %s! Stay on your flag, ignore the middle, stop every click.", mmss((s.max - s.us) / 25)))
  end

  if s.carrier == "them" then
    if danger then add("kill", 98, "KILL THE CARRIER OR LOSE", string.format("This flag is worth %d and ends the match.", theirs), "KILL their flag carrier: this cap WINS it for them! Everyone, cut off the bridges.")
    else add("kill", 86, "KILL THEIR CARRIER", string.format("This flag is worth %d to them, and killing the carrier frees it for us.", theirs),
      string.format("They have the flag (%d points). Slow and kill the carrier, cut them off at the bridge, then grab it ourselves.", theirs)) end
  elseif s.carrier == "us" then
    if s.ob == 0 then
      add("regroup", 90, "GET A BASE TO SCORE AT", "The flag only scores at a base we own. Keep the carrier safe until one turns.",
        "We have the flag but NO base to score at. Carrier stay back with a healer, everyone else take " .. (first and label(s, first) or "a base") .. " now.", first)
    else
      add("escort", finish and 97 or 85, finish and "THIS CAP WINS" or ("ESCORT TO " .. dropName), string.format("Worth %d points%s", ours, finish and ", enough to win right now." or string.format(", as much as %s of base income.", mmss(ours / math.max(r.rate[s.ob], 1)))),
        (finish and "THIS FLAG WINS THE GAME. " or "") .. "Carrier to " .. dropName .. ", everyone heal, peel and clear the bridge.", drop)
    end
  end

  if s.elapsed and s.elapsed < 75 and s.ob + s.tb == 0 and s.carrier ~= "them" then
    add("open", 50, "FOLLOW THE PLAN", "No base turns before about 1:10, so the flag can't score yet. Don't die for it.", "Stick to the plan. Whoever clicked a base STAYS until it turns (1 min). Keep the flag away from them, we can score it after that.")
    guard(s, f, add, 45)
    return
  end
  if s.ob + #f.turning >= 4 and s.ob < 4 then
    guard(s, f, add, 92, " When it turns we have all 4 = 25 points a second!")
  else
    guard(s, f, add, 68)
  end
  retake(s, f, add, 89)

  local winning = f.winner == "us"
  if winning and f.secs < 75 and s.ob < 4 and not danger then
    add("close", 84, "CLOSE IT OUT", outlook(f), string.format("We win in %s. Everyone on our bases, and don't let them cap a flag.", mmss(f.secs)))
  end

  if s.ob <= 1 then
    add("regroup", s.tb >= 2 and 76 or 65, "REGROUP, THEN " .. (first and label(s, first) or "A BASE"), outlook(f) .. (s.tb >= 2 and " One more base lost and they are close to all four." or " Two bases is the least we need: more points, and two places to bring a flag."),
      "STOP trickling in. Wait for the rez wave, then ALL take " .. (first and label(s, first) or "one base") .. " together and leave 2. We need 2 bases before we fight for flags.", first)
  end

  if not s.carrier then
    local soon = s.flagDown and string.format(" It is back in %s.", mmss(s.flagDown)) or ""
    if finish then
      add("flag", 94, "THE NEXT FLAG WINS", string.format("One cap is %d points and we need %d.%s", ours, s.max - s.us, soon), "The NEXT FLAG WINS IT for us. Everyone middle except 1 on each base. Group up, kill, run it to " .. dropName .. ".")
    elseif danger then
      add("flag", 93, "DENY THE FLAG", string.format("One cap wins it for them (%d points).%s", theirs, soon), "Their next flag wins it for them. Everyone middle, hold the flag ourselves, never let them walk away with it.")
    elseif s.ob >= 2 then
      local n = not winning and R.flagsNeeded(s)
      add("flag", 72, "WIN THE FLAG", outlook(f) .. string.format(" One flag is %d points%s.%s", ours, n and string.format(", and about %d of them turn this around", n) or "", soon),
        "FLAG" .. (s.flagDown and " in " .. mmss(s.flagDown) or " is free") .. ": be in the middle TOGETHER. Win the fight, run it to " .. dropName .. " = " .. ours .. " points. 1-2 stay on each base.")
    end
  end

  if s.ob == 3 then
    add("fourth", 60, "WATCH FOR THE 4TH", "All four pays 25 a second instead of 2, so ten seconds of it beats two flags. But their whole team comes back at that last base: only go when they are out.",
      "3 bases + flags wins this. If their last base" .. (first and " (" .. label(s, first) .. ")" or "") .. " is empty, TAKE IT: all 4 = 25 points a second. Keep a guard on every flag.", first)
  elseif s.ob == 2 and first then
    add("third", winning and 58 or 66, "TAKE " .. label(s, first), "A third base earns more, makes each flag worth 100, and leaves them one base from disaster.",
      strikeMsg(s, first, "3RD BASE: take " .. label(s, first), "Others keep middle busy, 1-2 stay on ours."), first)
  end
end

-- ---------------------------------------------------------------- Warsong Gulch
-- s.ours / s.theirs: where our flag and their flag are: "home", "taken", "dropped"
function S.WSG(s, add)
  local last, danger = s.us == s.max - 1, s.them == s.max - 1
  local stake = last and danger and "Next cap wins it for either side. " or last and "This cap wins. " or danger and "Their next cap wins. " or ""
  local wave = s.wave and string.format(" Next rez wave in %ds.", math.ceil(s.wave)) or ""
  s.facts = { danger = danger, finish = last }

  if s.ours == "dropped" then add("return", 96, "RETURN OUR FLAG", "Anyone on our side who touches it sends it home.", "Our flag is on the GROUND. Click it now!") end
  if s.theirs == "dropped" then add("pickup", 95, "PICK UP THEIR FLAG", "If they touch it, it goes home and the run was for nothing.", "Their flag is on the GROUND. Pick it up now, tankiest player first!") end

  if s.flagDown then
    add("reset", 80, "RESET", "Both flags are away for about 12 s after a cap. Whoever is in place first gets the next one." .. wave,
      string.format("Flags back in %ds. Defenders to our flag room, %s move to their base now and grab it the moment it is up.", math.ceil(s.flagDown), teamText(s, 2) and "TEAM 2 carrier + healer" or "carrier + healer"))
    return
  end

  if s.ours == "taken" and s.theirs == "taken" then
    local long = s.bothSince and s.bothSince > 120
    local who = s.teams and "TEAM 1 kills their carrier, TEAM 2 protects ours. " or "2-3 stay with our carrier, ALL others on theirs. "
    if long then
      add("wave", 88, "ONE BIG PUSH", string.format("Both flags out for %s. Trickling in will not break it: go in right after a rez wave, from two sides.%s", mmss(s.bothSince), wave),
        stake .. "BIG PUSH on their carrier after the next rez wave. " .. who .. "Two sides at once, healers first. Someone ready to click our flag.")
    end
    add("stand", 86, "BOTH FLAGS OUT", "Nobody can cap. The side that kills the other carrier first caps next. Hide ours deep in our base, with an exit." .. wave,
      stake .. "Both flags out. " .. who .. "Our carrier hides in OUR base, not in the middle. Go in groups, kill their healers first.")
  elseif s.theirs == "taken" then
    add("cap", last and 93 or 90, last and "THIS CAP WINS" or "BRING IT HOME", "Ours is home, so we can cap at once. If they take ours on the way, we can't.",
      (last and "THIS CAP WINS. " or "") .. "We have their flag and ours is HOME: escort the carrier and cap. Defenders: stay, do NOT let ours leave.")
  elseif s.ours == "taken" then
    add("chase", danger and 94 or 88, danger and "STOP THEM OR LOSE" or "CHASE, AND GRAB THEIRS", "They can't cap while their own flag is gone. Grabbing it buys all the time you need to kill the carrier.",
      (danger and "If they cap now we LOSE. " or "") .. "Everyone slow + kill their carrier, healer first. One fast player (rogue/druid) grabs THEIR flag: they can't cap without it at home.")
  elseif s.ours == "home" and s.theirs == "home" then
    if last and danger then
      add("last", 74, "LAST CAP", "2-2. A safe run beats a fast one: win a fight first, then send the carrier." .. wave, "2-2, next cap wins. 3 defend, everyone else stays TOGETHER. Win one fight, then grab the flag and all walk it home.")
    elseif danger then
      add("def", 72, "DEFEND FIRST", "One more cap and it is over. Kill their attack in our base, then run while they are dead." .. wave,
        "We can't give up another cap. 4 in our flag room with slows and a healer. Kill their attackers FIRST, then our carrier runs while they wait to rez.")
    elseif s.us > s.them then
      add("def", 66, "AHEAD: PLAY SAFE", "A lead only needs protecting. They have to come to us now." .. wave,
        string.format("%d-%d up. 3 stay in our flag room, the rest keeps middle together. Carrier goes in when they are dead or attacking us.", s.us, s.them))
    elseif s.them > s.us then
      add("regroup", 70, "REGROUP", "Behind by " .. (s.them - s.us) .. ". One won team fight gets a cap back; running in alone gives them the next one." .. wave,
        "STOP going in one by one. Wait for the rez wave, leave the graveyard TOGETHER with healers, win middle, then take the flag. 2 stay on defence.")
    end
    if not (s.elapsed and s.elapsed < 40) then
      add("grab", 60, "GET THEIR FLAG", "Both flags are home: whoever wins the middle decides the next minute." .. wave,
        (s.teams and "TEAM 1 wins middle, TEAM 2 carrier + healer go in round the side. " or "Carrier + healer go in, everyone else wins middle. ") .. "2 stay in our flag room.")
    else
      add("open", 75, "FOLLOW THE PLAN", "First fight coming up. Stay together.", "Stick to the plan and stay together. Healers at the back, kill theirs first.")
    end
  end
end

-- ----------------------------------------------------------------
function S.advise(s)
  local out = {}
  local function add(play, p, title, why, msg, target)
    out[#out + 1] = { play = play, p = p, title = title, why = why, msg = msg, target = target }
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
