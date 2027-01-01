-- Every line BG Coach can send. This is the file to edit if you want your own wording.
-- Button text is locked by the game during combat, so each play has a fixed line that is always safe to send.
-- Keep a line under 240 characters. The order here is the button and key binding order.
local _, ns = ...
local P = {}
ns.Plays = P
local I = "Interface\\Icons\\"

P.AB = {
  { id = "open", label = "Plan", icon = I .. "INV_Misc_Map_01", text = "" }, -- filled in from the chosen plan
  { id = "hold", label = "Hold", icon = I .. "Ability_Warrior_DefensiveStance", text = "We win by HOLDING what we have. 2+ on every base, stand ON the flag, rest float between bases. Call INC + number early. Don't fight on roads." },
  { id = "retake", label = "Retake", icon = I .. "Spell_Nature_TimeStop", text = "RETAKE our base before the timer ends: one 10s click gives it straight back. Everyone close go now, hit anyone guarding the flag." },
  { id = "guard", label = "Guard", icon = I .. "INV_Shield_06", text = "Base is turning, STAY on the flag for the full minute. Any damage stops their click. Don't chase kills." },
  { id = "push", label = "Push", icon = I .. "Ability_Warrior_Charge", text = "We need ONE more base. Go as a group of 5+ to their weakest base, 2 stay on each of ours. Don't trickle in one by one." },
  { id = "fake", label = "Fake", icon = I .. "Ability_Vanish", text = "FAKE: 3 loud at one base to pull them in, main group takes the base they leave. Stealth look for empty flags." },
  { id = "regroup", label = "Group", icon = I .. "Spell_Holy_PrayerOfHealing", text = "STOP fighting in small groups. Wait for the rez wave, then everyone goes to the SAME base together. Take it, leave 2, move on." },
  { id = "tag", label = "Tag", icon = I .. "Spell_Fire_SelfDestruct", text = "They have EVERY base: 30 points a second! Spread out and click ANY flag. One 10s click already stops it." },
  { id = "last", label = "Last", icon = I .. "Spell_Holy_SealOfProtection", text = "ALL defend our last base NOW. If they get all 5 the game is over in a minute." },
  { id = "allin", label = "All in", icon = I .. "Spell_Nature_BloodLust", text = "Holding is not enough any more, we need big bases. All in: two big groups, hit two of their bases at the same time." },
  { id = "sweep", label = "5 cap", icon = I .. "INV_BannerPVP_02", text = "We have ALL bases: 30 points a second. Stay on every flag, no one leaves. Any base lost stops it." },
  { id = "close", label = "Close", icon = I .. "Spell_Holy_BorrowedTime", text = "Almost won. Nobody attacks, everyone on a flag we own. Just stop their clicks." },
}

P.DI = {
  { id = "open", label = "Plan", icon = I .. "INV_Misc_Map_01", text = "" },
  { id = "flag", label = "Flag", icon = I .. "INV_BannerPVP_01", text = "Flag decides even games: one cap is worth about a minute of base points. Win middle together, then run it to our nearest base. 1-2 stay on each base." },
  { id = "escort", label = "Escort", icon = I .. "Spell_Holy_BlessingOfProtection", text = "We have the FLAG. Heal and peel for our carrier, clear the bridge, bring it to our nearest base that is fully ours." },
  { id = "kill", label = "Kill FC", icon = I .. "Ability_Hunter_SniperShot", text = "They have the FLAG. Slow and kill the carrier, cut them off at the bridge. Every cap is 75+ points for them." },
  { id = "third", label = "3rd", icon = I .. "Ability_Warrior_Charge", text = "Take a third base: 5+ together over ONE bridge, others keep the flag busy in the middle. 1-2 stay on our bases." },
  { id = "fourth", label = "4 cap", icon = I .. "INV_BannerPVP_02", text = "All 4 bases = 25 points a second instead of 2. When their last base is thin, go take it, and keep a guard on every flag." },
  { id = "retake", label = "Retake", icon = I .. "Spell_Nature_TimeStop", text = "RETAKE our base before the timer ends: one click gives it straight back. Everyone close go now." },
  { id = "guard", label = "Guard", icon = I .. "INV_Shield_06", text = "Base is turning, STAY on the flag for the full minute. Any damage stops their click. Don't chase." },
  { id = "last", label = "Last", icon = I .. "Spell_Holy_SealOfProtection", text = "ALL defend our last base NOW, forget the flag. If they get all 4 they score 25 a second." },
  { id = "tag", label = "Tag", icon = I .. "Spell_Fire_SelfDestruct", text = "They have ALL 4: 25 points a second! Forget the flag, spread out and click ANY base. One click already stops it." },
  { id = "regroup", label = "Group", icon = I .. "Spell_Holy_PrayerOfHealing", text = "STOP trickling in. Wait for the rez wave, go to ONE base together, take it and leave 2. We can't score flags without a base." },
  { id = "close", label = "Close", icon = I .. "Spell_Holy_BorrowedTime", text = "Almost won. Everyone on our bases, and don't let them cap a flag. No risky attacks." },
}

P.WSG = {
  { id = "open", label = "Plan", icon = I .. "INV_Misc_Map_01", text = "" },
  { id = "grab", label = "Grab", icon = I .. "INV_BannerPVP_01", text = "Get their flag: carrier + healer go in, everyone else wins middle and opens the way home. 2 stay in our flag room." },
  { id = "cap", label = "Bring it", icon = I .. "Spell_Holy_BlessingOfProtection", text = "We have their flag and ours is home. Escort the carrier and CAP. Defenders: do NOT let ours leave, it blocks the cap." },
  { id = "chase", label = "Chase", icon = I .. "Ability_Rogue_Sprint", text = "They have our flag. Slow the carrier, kill the healer first. One fast player grabs THEIR flag now: they can't cap without it at home." },
  { id = "stand", label = "Both out", icon = I .. "Spell_Holy_SealOfProtection", text = "Both flags are out. Our carrier hides in our base with 2-3 healers/peelers. ALL others go for their carrier together, not one by one." },
  { id = "wave", label = "Big push", icon = I .. "Spell_Nature_BloodLust", text = "BIG PUSH on their carrier: wait for the rez wave, go in together from two sides, kill healers first, then the carrier. Someone stay to click our flag." },
  { id = "return", label = "Return", icon = I .. "Spell_Nature_TimeStop", text = "Our flag is on the ground: CLICK IT to send it home!" },
  { id = "pickup", label = "Pick up", icon = I .. "INV_Misc_QuestionMark", text = "Their flag is on the ground: PICK IT UP, tankiest player first!" },
  { id = "def", label = "Defend", icon = I .. "Ability_Warrior_DefensiveStance", text = "More defence: 4 in our flag room with slows, stuns and a healer. Rest stay together in the middle and cut them off on the way out." },
  { id = "regroup", label = "Group", icon = I .. "Spell_Holy_PrayerOfHealing", text = "STOP trickling in. Wait for the rez wave at the graveyard, buff up, leave together. One won team fight gets us the flag." },
  { id = "reset", label = "Reset", icon = I .. "INV_Misc_PocketWatch_01", text = "Flags are back in about 12s. Defenders to our flag room, attackers move on their base now and grab it the moment it is up." },
  { id = "last", label = "Last cap", icon = I .. "INV_BannerPVP_02", text = "Next cap wins. Nobody fights for kills: protect our flag, protect our carrier, stop theirs." },
}

-- Opening plans. teams(n, faction) splits n players into teams of up to five, the size of a raid group.
-- A team is a list of tasks: n players, what they do, which base it concerns, how many healers it would like and
-- which kind of class suits it (see Assign.lua). Team 3 (team 2 in Warsong) does the small jobs.
local function home(f) return f == "Alliance" and "ST" or "FARM" end
local share = function(...) return ns.Rules.share(...) end
local function one(n, text, base, heal, trait) return { { n = n, text = text, base = base, heal = heal, trait = trait } } end
local function diHome(f) if f == "Alliance" then return "COVE", "Cove", "TOW", "Tower" end return "CAMP", "Camp", "RUIN", "Ruins" end
local function diAway(f) if f == "Alliance" then return "RUIN", "Ruins" end return "TOW", "Tower" end

-- How to do the jobs that decide matches: whispered to the player after the teams are in chat. {carrier} and {healer} become
-- names. Under 100 characters, so that two fit in one click.
local D = {
  guard = "Guard: stay ON your flag all game. Call INC + number when you SEE them, not when you die.",
  sneak = "Sneak: go unseen, click when it is empty, hide near the flag and call INC. 3+ coming? Leave.",
  poke = "Your job: keep them busy at BS. Click it when it is empty, run when they come, don't die for it.",
  flag = "Carrier: take the flag once our base has turned, with {healer} close. Cross by a bridge, water kills.",
  flagHeal = "Healer: you keep {carrier} alive. Heal them before anyone else and cross the bridge together.",
  bridge = "Bridges: slow and root them at the ends. Say which bridge their carrier takes.",
  between = "Runner: go between our two bases. Help where INC is called, click back what they touch.",
  side = "Carrier: go round the side with {healer}, not through the middle. Our flag gone? Hide in our base.",
  wait = "Carrier: stay back until the fight is won, then go in with {healer}. Our flag gone? Hide in our base.",
  home = "Carrier: wait until their attack is dead, then run at once with {healer}. Our flag gone? Hide in our base.",
  escort = "Escort: stay behind {carrier} all the way. Slow and stun whoever follows, don't stop for kills.",
  escortHeal = "Healer: stay on {carrier} all the way, heal them first. Say it in chat when they are low.",
  defend = "Defence: stay in our flag room. Slow and stun whoever takes it, call ramp, tunnel or GY.",
}

P.openers = {
  AB = {
    { name = "Triangle + GM", goal = "hold %s, LM and BS, sneak GM",
      tail = "Three is enough to win, a 4th doubles our points. 2+ stay on each base, fight ON the flag, call INC + number.",
      why = "Home, LM and BS are close enough to help each other. GM is the base teams most often leave empty, and a 4th base doubles your income.",
      teams = function(n, f)
        local gm, roam = n >= 12 and 2 or n >= 7 and 1 or 0, n >= 15 and 2 or n >= 9 and 1 or 0
        local s = share(n - 1 - gm - roam, 2)
        return { one(s[1], "LM", "LM", 2), one(s[2], "BS", "BS", 2, "tank"), {
          { n = 1, text = "cap %s + STAY", base = home(f), trait = "guard", tip = D.guard },
          { n = gm, text = "sneak GM", base = "GM", trait = "fast", tip = D.sneak },
          { n = roam, text = "roam, help LM/BS", heal = 1 } } }
      end },
    { name = "Safe triangle", goal = "hold %s, LM and BS",
      tail = "Three bases close together win the game. 2+ stay on each, fight ON the flag, call INC + number.",
      why = "Everyone on the three bases that support each other. Best for a team of strangers.",
      teams = function(n, f)
        local roam = n >= 15 and 4 or n >= 12 and 3 or n >= 8 and 2 or 0
        local s = share(n - 1 - roam, 2)
        return { one(s[1], "LM", "LM", 2), one(s[2], "BS", "BS", 2, "tank"), {
          { n = 1, text = "cap %s + STAY", base = home(f), trait = "guard", tip = D.guard },
          { n = roam, text = "BS first, then go where INC is called", heal = 1 } } }
      end },
    { name = "Around BS", goal = "hold %s, LM and GM, leave BS to them",
      tail = "BS can be hit from every side, don't get stuck there. Fight ON the flag, call INC + number.",
      why = "Against a stronger team: let them have the middle and hold the three bases around it.",
      teams = function(n, f)
        local roam = n >= 15 and 3 or n >= 9 and 2 or 0
        local guard = n >= 15 and 2 or 1
        local s = share(n - guard - roam, 2)
        return { one(s[1], "LM", "LM", 2), one(s[2], "GM", "GM", 2), {
          { n = guard, text = "cap %s + STAY", base = home(f), trait = "guard", tip = D.guard },
          { n = roam, text = "roam, poke BS", heal = 1, trait = "fast", tip = D.poke, healTip = false } } }
      end },
  },
  DI = {
    { name = "3rd base + flag", goal = "our 2 bases, a 3rd one, then flags",
      tail = "Don't rush the flag: it only scores at a base that is fully ours, about 70s after the click. Use the bridges, water kills.",
      why = "Your first base only turns about 70 s after someone clicks it, so an early flag has nowhere to score. Use that minute to take a third base.",
      teams = function(n, f)
        local k1, h1, k2, h2 = diHome(f); local ak, al = diAway(f)
        local help = n >= 15 and 3 or n >= 11 and 2 or 0
        local s = share(n - 2 - help, 2)
        return { { { n = 1, text = "flag carrier, middle", trait = "carrier", carrier = true, tip = D.flag }, { n = s[1] - 1, text = "middle with them", heal = 2, healTip = D.flagHeal } },
          one(s[2], al .. " over the east bridge", ak, 2, "tank"), {
          { n = 1, text = "cap " .. h1 .. " + STAY", base = k1, trait = "guard", tip = D.guard },
          { n = 1, text = "cap " .. h2 .. " + STAY", base = k2, trait = "guard", tip = D.guard },
          { n = help, text = "middle, help where INC is called", heal = 1 } } }
      end },
    { name = "Win middle", goal = "our 2 bases, then everyone middle for the flag",
      tail = "With 2 bases each, flags decide. Win the fight together, hold the flag until our base has turned, cap, repeat.",
      why = "With two bases each, flags decide the match. Put the weight in the middle if you have healers and a tough carrier.",
      teams = function(n, f)
        local k1, h1, k2, h2 = diHome(f)
        local help = n >= 15 and 3 or n >= 11 and 2 or 0
        local s = share(n - 2 - help, 2)
        return { { { n = 1, text = "flag carrier, middle", trait = "carrier", carrier = true, tip = D.flag }, { n = s[1] - 1, text = "middle with them", heal = 2, healTip = D.flagHeal } },
          one(s[2], "middle, kill their healers", nil, 1), {
          { n = 1, text = "cap " .. h1 .. " + STAY", base = k1, trait = "guard", tip = D.guard },
          { n = 1, text = "cap " .. h2 .. " + STAY", base = k2, trait = "guard", tip = D.guard },
          { n = help, text = "hold the bridges", heal = 1, trait = "slow", tip = D.bridge, healTip = false } } }
      end },
    { name = "Safe two", goal = "never lose our 2 bases, score with flags",
      tail = "Run the flag to the nearest base, 1-2 always stay on both. Use the bridges, water kills.",
      why = "Two guards on each home base, for a team that keeps losing bases behind its back.",
      teams = function(n, f)
        local k1, h1, k2, h2 = diHome(f)
        local g = n >= 12 and 2 or 1
        local help = n >= 15 and 1 or 0
        local s = share(n - 2 * g - help, 2)
        return { { { n = 1, text = "flag carrier, middle", trait = "carrier", carrier = true, tip = D.flag }, { n = s[1] - 1, text = "middle with them", heal = 2, healTip = D.flagHeal } },
          one(s[2], "middle, kill their healers", nil, 1), {
          { n = g, text = "cap " .. h1 .. " + STAY", base = k1, trait = "guard", tip = D.guard },
          { n = g, text = "cap " .. h2 .. " + STAY", base = k2, trait = "guard", tip = D.guard },
          { n = help, text = "run between our bases", trait = "fast", tip = D.between } } }
      end },
  },
  WSG = {
    { name = "Balanced", goal = "win middle, carrier goes round the side",
      tail = "Team 1 stays TOGETHER and opens the way home. Defenders slow their carrier and say which way it goes.",
      why = "Two defenders slow a thief down, the big group wins the first fight, and the carrier slips in with a healer.",
      teams = function(n)
        local d = n >= 7 and 2 or 1
        local t1 = math.min(5, math.max(1, n - d - 2))
        return { one(t1, "middle TOGETHER", nil, 2), {
          { n = 1, text = "flag carrier", trait = "carrier", carrier = true, tip = D.side },
          { n = n - t1 - d - 1, text = "go in with the carrier", heal = 1, tip = D.escort, healTip = D.escortHeal },
          { n = d, text = "defend our flag", trait = "defend", defend = true, tip = D.defend } } }
      end },
    { name = "Win mid first", goal = "everyone wins the first fight, THEN we take the flag",
      tail = "Healers at the back, kill their healers first. Carrier waits until the fight is won.",
      why = "The first fight decides who controls the field. Nobody goes for the flag until it is won.",
      teams = function(n)
        local t1 = math.min(5, math.max(1, n - 3))
        return { one(t1, "middle, first in", nil, 2, "tank"), {
          { n = 1, text = "flag carrier, wait behind", trait = "carrier", carrier = true, tip = D.wait },
          { n = n - t1 - 2, text = "middle with team 1", heal = 1 },
          { n = 1, text = "watch our flag", trait = "defend", defend = true, tip = D.defend } } }
      end },
    { name = "Counter-attack", goal = "break their attack at our flag, then run",
      tail = "When their attackers are dead, carrier + healer go at once while they wait to rez.",
      why = "Against a stronger team: fight in your own base, then run while they are dead.",
      teams = function(n)
        local t1 = math.min(5, math.max(1, n - 3))
        return { { { n = t1, text = "defend our flag room", heal = 1, trait = "defend", defend = true } }, {
          { n = 1, text = "flag carrier", trait = "carrier", carrier = true, tip = D.home },
          { n = n - t1 - 1, text = "slow them in the middle, then go with the carrier", heal = 1, tip = D.escort, healTip = D.escortHeal } } }
      end },
  },
}

-- Callouts: one row per kind of call, one column per place.
local function grid(places, rows)
  local out = {}
  for r, row in ipairs(rows) do
    out[r] = { head = row[1], color = row[2] }
    for c, p in ipairs(places) do out[r][c] = { label = p[1], text = string.format(row[3], p[2]) } end
  end
  return out
end
local RED, GOLD, GREEN, CYAN = "|cffff6050", "|cffffd100", "|cff40ff40", "|cff71d5ff"
local baseRows = {
  { "INC 1-2", GOLD, "INC %s: 1-2" },
  { "INC 3-4", RED, "INC %s: 3-4, send help" },
  { "INC 5+", RED, "BIG INC %s: 5 or more! Help, or hit what they left empty" },
  { "Safe", GREEN, "%s is SAFE" },
  { "Open", CYAN, "%s is OPEN, hardly anyone there. Go take it!" },
}
P.calls = {
  AB = grid({ { "ST", "Stables" }, { "LM", "Lumber Mill" }, { "BS", "Blacksmith" }, { "GM", "Gold Mine" }, { "Farm", "Farm" } }, baseRows),
  DI = grid({ { "Cove", "Shipwreck Cove" }, { "Tower", "Abandoned Tower" }, { "Camp", "Camp" }, { "Ruins", "Ruins" } }, baseRows),
  WSG = grid({ { "Flag", "flag room" }, { "Roof", "roof" }, { "Tunnel", "tunnel" }, { "Ramp", "ramp" }, { "GY", "graveyard" } },
    { { "In theirs", RED, "Enemy carrier: THEIR %s" }, { "In ours", GOLD, "Enemy carrier: still in OUR base, %s" } }),
}
table.insert(P.calls.WSG, {
  { label = "EFC mid", text = "Enemy carrier: MIDDLE, cut them off" },
  { label = "EFC low", text = "Enemy carrier is LOW, finish it!" },
  { label = "Heal FC", text = "Our carrier needs HEALS and peels now" },
  { label = "INC 1-3", text = "INC our flag room: 1-3" },
  { label = "INC 4+", text = "INC our flag room: 4 or more, get back and help" },
})
