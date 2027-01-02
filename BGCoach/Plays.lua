-- Every line BG Coach can send. This is the file to edit if you want your own wording.
-- Button text is locked by the game during combat, so each play has a fixed line that is always safe to send.
-- How to write a line, because people read it in the middle of a fight:
--   * one order per line, \n starts a new chat line, two lines at most;
--   * say WHO first, then what to do: "Everyone else: stay at your base.";
--   * full names of places, whole sentences, no abbreviations. The tests refuse the worst ones.
-- In a premade the same lines go out in jargon: the table at the end of this file translates them.
-- The order here is the button and key binding order.
local _, ns = ...
local P = {}
ns.Plays = P
local I = "Interface\\Icons\\"

P.AB = {
  { id = "open", label = "Plan", icon = I .. "INV_Misc_Map_01", text = "" }, -- filled in from the chosen plan
  { id = "hold", label = "Hold", icon = I .. "Ability_Warrior_DefensiveStance", text = "We are winning. Stay at your base and fight next to the flag.\nDo not chase enemies on the road." },
  { id = "retake", label = "Retake", icon = I .. "Spell_Nature_TimeStop", text = "Everyone close by: recap our base!" },
  { id = "guard", label = "Guard", icon = I .. "INV_Shield_06", text = "Stay at the flag we just clicked until it is ours." },
  { id = "push", label = "Push", icon = I .. "Ability_Warrior_Charge", text = "We need one more base. Attack their weakest base together.\n2 players stay at each of our bases." },
  { id = "fake", label = "Fake", icon = I .. "Ability_Vanish", text = "3 players: attack one of their bases and keep them busy.\nEveryone else: take the base they leave." },
  { id = "regroup", label = "Group", icon = I .. "Spell_Holy_PrayerOfHealing", text = "Stop attacking alone, wait for everyone.\nThen we all attack the SAME base together." },
  { id = "tag", label = "Tag", icon = I .. "Spell_Fire_SelfDestruct", text = "They have ALL bases and win in about 1 minute!\nEveryone: go to any base and click the flag." },
  { id = "last", label = "Last", icon = I .. "Spell_Holy_SealOfProtection", text = "Everyone: defend our last base NOW!" },
  { id = "allin", label = "All in", icon = I .. "Spell_Nature_BloodLust", text = "We need more bases to win. Everyone attacks!\nMake two big groups and attack two bases at the same time." },
  { id = "sweep", label = "5 cap", icon = I .. "INV_BannerPVP_02", text = "We have ALL bases! Everyone stays at their flag and we win in about 1 minute." },
  { id = "close", label = "Close", icon = I .. "Spell_Holy_BorrowedTime", text = "We have almost won. Nobody attacks.\nEveryone: defend our bases." },
}

P.DI = {
  { id = "open", label = "Plan", icon = I .. "INV_Misc_Map_01", text = "" },
  { id = "flag", label = "Flag", icon = I .. "INV_BannerPVP_01", text = "Everyone: win the fight in the middle and take the flag to our nearest base.\n1 or 2 players stay at each of our bases." },
  { id = "escort", label = "Escort", icon = I .. "Spell_Holy_BlessingOfProtection", text = "We have the flag! Everyone close by: protect and heal our carrier.\nCarrier: bring the flag to our nearest base." },
  { id = "kill", label = "Kill FC", icon = I .. "Ability_Hunter_SniperShot", text = "They have the flag! Everyone close by: kill the enemy carrier.\nWait for them at the bridge." },
  { id = "third", label = "3rd", icon = I .. "Ability_Warrior_Charge", text = "5 players: cross one bridge together and take a third base.\n1 or 2 players stay at each of our bases." },
  { id = "fourth", label = "4 cap", icon = I .. "INV_BannerPVP_02", text = "With all 4 bases we win very fast. Take their last base if it is almost empty.\n1 player stays at each of our flags." },
  { id = "retake", label = "Retake", icon = I .. "Spell_Nature_TimeStop", text = "Everyone close by: recap our base!" },
  { id = "guard", label = "Guard", icon = I .. "INV_Shield_06", text = "Stay at the flag we just clicked until it is ours." },
  { id = "last", label = "Last", icon = I .. "Spell_Holy_SealOfProtection", text = "Everyone: defend our last base NOW! Forget the flag in the middle." },
  { id = "tag", label = "Tag", icon = I .. "Spell_Fire_SelfDestruct", text = "They have ALL bases and win very fast!\nEveryone: go to any base and click the flag." },
  { id = "regroup", label = "Group", icon = I .. "Spell_Holy_PrayerOfHealing", text = "Stop attacking alone, wait for everyone.\nThen we all attack the SAME base together." },
  { id = "close", label = "Close", icon = I .. "Spell_Holy_BorrowedTime", text = "We have almost won. Everyone: stay at our bases.\nDo not let them score with the flag." },
}

P.WSG = {
  { id = "open", label = "Plan", icon = I .. "INV_Misc_Map_01", text = "" },
  { id = "grab", label = "Grab", icon = I .. "INV_BannerPVP_01", text = "Flag carrier and a healer: take their flag.\nEveryone else: win the fight in the middle. 2 players stay in our flag room." },
  { id = "cap", label = "Bring it", icon = I .. "Spell_Holy_BlessingOfProtection", text = "We have their flag! Everyone close by: protect our carrier.\nDefenders: keep our own flag safe." },
  { id = "chase", label = "Chase", icon = I .. "Ability_Rogue_Sprint", text = "They have our flag! Everyone: slow and kill the enemy carrier.\n1 fast player: take THEIR flag." },
  { id = "stand", label = "Both out", icon = I .. "Spell_Holy_SealOfProtection", text = "Both flags are taken. 2 or 3 players: protect our carrier in our base.\nEveryone else: kill the enemy carrier together." },
  { id = "wave", label = "Big push", icon = I .. "Spell_Nature_BloodLust", text = "Wait until everyone is alive again, then attack their carrier together.\n1 player: be ready to click our flag when it drops." },
  { id = "return", label = "Return", icon = I .. "Spell_Nature_TimeStop", text = "Our flag is on the ground: CLICK IT!" },
  { id = "pickup", label = "Pick up", icon = I .. "INV_Misc_QuestionMark", text = "Their flag is on the ground: PICK IT UP and bring it home!" },
  { id = "def", label = "Defend", icon = I .. "Ability_Warrior_DefensiveStance", text = "4 players with a healer: defend our flag room.\nEveryone else: stay together in the middle." },
  { id = "regroup", label = "Group", icon = I .. "Spell_Holy_PrayerOfHealing", text = "Stop attacking alone, wait for everyone.\nThen we leave the graveyard together and win the middle." },
  { id = "reset", label = "Reset", icon = I .. "INV_Misc_PocketWatch_01", text = "The flags come back in about 12 seconds.\nDefenders: go to our flag room. Attackers: go to their flag room now." },
  { id = "last", label = "Last cap", icon = I .. "INV_BannerPVP_02", text = "The next flag wins the game! Protect our flag and our carrier.\nDo not chase kills." },
}

-- Opening plans. goal is the line for the chat, why is for you. teams(n, faction) splits n players into teams of up to
-- five, the size of a raid group; Assign.lua fits them to the groups there are.
-- A team is a list of tasks: n players, what they do, which base it concerns, how many healers it would like and
-- which kind of class suits it (see Assign.lua). The last team does the small jobs.
-- text comes after "GROUP 1: " or "Anna + Bob: ", so it starts with what to do. %s is the home base.
local share = function(...) return ns.Rules.share(...) end
local function one(n, text, base, heal, trait) return { { n = n, text = text, base = base, heal = heal, trait = trait } } end
local function home(f) return f == "Alliance" and "ST" or "FARM" end
local function diHome(f) if f == "Alliance" then return "COVE", "Shipwreck Cove", "TOW", "Abandoned Tower" end return "CAMP", "Camp", "RUIN", "Ruins" end
local function diAway(f) if f == "Alliance" then return "RUIN", "Ruins" end return "TOW", "Abandoned Tower" end

-- How to do the jobs that decide matches: whispered to the player after the teams are in chat. A whisper takes no room in
-- the chat of the others, so these explain everything: where, what, and what to do when it goes wrong. {carrier} and
-- {healer} become names, {base} the place. Around 200 characters is the limit; the tests check it with long names.
local D = {
  guard = "Your job: guard {base}. Go there at the start, click the flag and stay next to it all game. If enemies come, type in chat how many. Do not leave, even when it is quiet.",
  sneak = "Your job: take {base} without being seen. Wait until nobody is there, then click the flag. Stay near it and hide. If 3 or more enemies come, leave and come back later.",
  poke = "Your job: keep enemies busy at Blacksmith. Click the flag when nobody is there and run away when they come. You do not have to win fights.",
  flag = "Your job: carry the flag. Win the middle with {healer}. Wait until our first base is ours, then pick up the flag and bring it there. Use the bridge, the water kills you.",
  flagHeal = "Your job: keep {carrier} alive, who carries the flag. Stay close and heal {carrier} before anyone else. Cross the bridge together, the water kills you.",
  bridge = "Your job: guard the bridges in the middle. Slow everyone who crosses. If an enemy has the flag, type in chat which bridge they take.",
  between = "Your job: help both of our bases. Ride to the one that is attacked. If an enemy clicked our flag, click it again and it stays ours.",
  side = "Your job: carry their flag. Run along the side of the map with {healer}, take the flag and bring it to our flag room. If our own flag is gone, hide in our base until it is back.",
  wait = "Your job: carry their flag. Stay back until we win the fight in the middle. Then take the flag with {healer} and bring it to our flag room. If our own flag is gone, hide in our base.",
  home = "Your job: carry their flag. Wait in our base until their attackers are dead. Then run with {healer}, take the flag and bring it back. If our own flag is gone, hide in our base.",
  escort = "Your job: protect {carrier}, who carries the flag. Stay close all the way there and back. Slow and stun enemies who follow. Do not stop to fight.",
  escortHeal = "Your job: keep {carrier} alive, who carries the flag. Stay close all the way there and back, and heal {carrier} before anyone else.",
  defend = "Your job: defend our flag room all game. Slow and stun everyone who takes our flag. If they get away, type in chat where they go: ramp, tunnel or graveyard.",
}
local STAY = " and stay there to defend it"
local function guards(n, base, name) return { n = n, text = "take " .. name .. STAY, base = base, trait = "guard", tip = D.guard } end
local function flagTeam(n)
  return { { n = 1, text = "go to the middle and carry the flag", trait = "carrier", carrier = true, tip = D.flag },
    { n = n - 1, text = "go to the middle and protect the flag carrier", heal = 2, healTip = D.flagHeal } }
end

P.openers = {
  AB = {
    { name = "Triangle + GM", goal = "We hold %s, Lumber Mill and Blacksmith. Three bases win the game.",
      why = "Three bases close together. Two players sneak to GM, which is often empty: a 4th base doubles your points.",
      teams = function(n, f)
        local gm, roam = n >= 12 and 2 or n >= 7 and 1 or 0, n >= 15 and 2 or n >= 9 and 1 or 0
        local s = share(n - 1 - gm - roam, 2)
        return { one(s[1], "take Lumber Mill and defend it", "LM", 2), one(s[2], "take Blacksmith and defend it", "BS", 2, "tank"), {
          guards(1, home(f), "%s"),
          { n = gm, text = "sneak to Gold Mine and take it", base = "GM", trait = "fast", tip = D.sneak },
          { n = roam, text = "help the base that is attacked", heal = 1 } } }
      end },
    { name = "Safe triangle", goal = "We hold %s, Lumber Mill and Blacksmith. Three bases win the game.",
      why = "Everyone on three bases that are close together. Best for a team of strangers.",
      teams = function(n, f)
        local roam = n >= 15 and 4 or n >= 12 and 3 or n >= 8 and 2 or 0
        local s = share(n - 1 - roam, 2)
        return { one(s[1], "take Lumber Mill and defend it", "LM", 2), one(s[2], "take Blacksmith and defend it", "BS", 2, "tank"), {
          guards(1, home(f), "%s"),
          { n = roam, text = "fight at Blacksmith first, then help the base that is attacked", heal = 1 } } }
      end },
    { name = "Around BS", goal = "We hold %s, Lumber Mill and Gold Mine. We do not fight for Blacksmith.",
      why = "Against a stronger team: let them have the middle and hold the three bases around it.",
      teams = function(n, f)
        local roam = n >= 15 and 3 or n >= 9 and 2 or 0
        local guard = n >= 15 and 2 or 1
        local s = share(n - guard - roam, 2)
        return { one(s[1], "take Lumber Mill and defend it", "LM", 2), one(s[2], "take Gold Mine and defend it", "GM", 2), {
          guards(guard, home(f), "%s"),
          { n = roam, text = "keep enemies busy at Blacksmith, but do not die there", heal = 1, trait = "fast", tip = D.poke, healTip = false } } }
      end },
  },
  DI = {
    { name = "3rd base + flag", goal = "First we take 3 bases, then the flag. The flag only scores at a base we own.",
      why = "Your first base turns about 70 s after the click, so an early flag can't score. Use that minute for a third base.",
      teams = function(n, f)
        local k1, h1, k2, h2 = diHome(f); local ak, al = diAway(f)
        local help = n >= 15 and 3 or n >= 11 and 2 or 0
        local s = share(n - 2 - help, 2)
        return { flagTeam(s[1]), one(s[2], "take " .. al .. " together, go over the east bridge", ak, 2, "tank"), {
          guards(1, k1, h1), guards(1, k2, h2),
          { n = help, text = "fight in the middle, then help the base that is attacked", heal = 1 } } }
      end },
    { name = "Win middle", goal = "We hold our 2 bases. Everyone else wins the middle and takes the flag.",
      why = "With two bases each, flags decide the match. Good with healers and a tough carrier.",
      teams = function(n, f)
        local k1, h1, k2, h2 = diHome(f)
        local help = n >= 15 and 3 or n >= 11 and 2 or 0
        local s = share(n - 2 - help, 2)
        return { flagTeam(s[1]), one(s[2], "go to the middle and kill their healers first", nil, 1), {
          guards(1, k1, h1), guards(1, k2, h2),
          { n = help, text = "guard the bridges and slow enemies who cross", heal = 1, trait = "slow", tip = D.bridge, healTip = false } } }
      end },
    { name = "Safe two", goal = "We never leave our 2 bases empty. We score with the flag.",
      why = "Two guards on each home base, for a team that keeps losing bases behind its back.",
      teams = function(n, f)
        local k1, h1, k2, h2 = diHome(f)
        local g = n >= 12 and 2 or 1
        local help = n >= 15 and 1 or 0
        local s = share(n - 2 * g - help, 2)
        return { flagTeam(s[1]), one(s[2], "go to the middle and kill their healers first", nil, 1), {
          guards(g, k1, h1), guards(g, k2, h2),
          { n = help, text = "help the base that is attacked", trait = "fast", tip = D.between } } }
      end },
  },
  WSG = {
    { name = "Balanced", goal = "We win the fight in the middle while our carrier takes their flag.",
      why = "The big group wins the first fight, the carrier slips in with a healer, two defenders slow a thief down.",
      teams = function(n)
        local d = n >= 7 and 2 or 1
        local t1 = math.min(5, math.max(1, n - d - 2))
        return { one(t1, "fight in the middle and stay together", nil, 2), {
          { n = 1, text = "carry their flag", trait = "carrier", carrier = true, tip = D.side },
          { n = n - t1 - d - 1, text = "stay with our carrier and protect them", heal = 1, tip = D.escort, healTip = D.escortHeal },
          { n = d, text = "defend our flag room", trait = "defend", defend = true, tip = D.defend } } }
      end },
    { name = "Win mid first", goal = "First we all win the fight in the middle. Only then we take their flag.",
      why = "The first fight decides who controls the field. Nobody goes for the flag until it is won.",
      teams = function(n)
        local t1 = math.min(5, math.max(1, n - 3))
        return { one(t1, "fight in the middle and stay together", nil, 2, "tank"), {
          { n = 1, text = "wait until we win the middle, then take their flag", trait = "carrier", carrier = true, tip = D.wait },
          { n = n - t1 - 2, text = "fight in the middle with the others", heal = 1 },
          { n = 1, text = "defend our flag room", trait = "defend", defend = true, tip = D.defend } } }
      end },
    { name = "Counter-attack", goal = "First we all defend our flag. When they are dead, we take theirs.",
      why = "Against a stronger team: fight in your own base, then run while they are dead.",
      teams = function(n)
        local t1 = math.min(5, math.max(1, n - 3))
        return { { { n = t1, text = "defend our flag room together", heal = 1, trait = "defend", defend = true } }, {
          { n = 1, text = "wait until their attackers are dead, then take their flag", trait = "carrier", carrier = true, tip = D.home },
          { n = n - t1 - 1, text = "defend with the others, then go with our carrier", heal = 1, tip = D.escort, healTip = D.escortHeal } } }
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
  { "INC 1-2", GOLD, "INC %s: 1-2 enemies" },
  { "INC 3-4", RED, "INC %s: 3-4 enemies, send help" },
  { "INC 5+", RED, "INC %s: 5 or more enemies, we need a lot of help!" },
  { "Safe", GREEN, "%s is SAFE" },
  { "Open", CYAN, "%s is almost EMPTY. Go and take it!" },
}
P.calls = {
  AB = grid({ { "ST", "Stables" }, { "LM", "Lumber Mill" }, { "BS", "Blacksmith" }, { "GM", "Gold Mine" }, { "Farm", "Farm" } }, baseRows),
  DI = grid({ { "Cove", "Shipwreck Cove" }, { "Tower", "Abandoned Tower" }, { "Camp", "Camp" }, { "Ruins", "Ruins" } }, baseRows),
  WSG = grid({ { "Flag", "flag room" }, { "Roof", "roof" }, { "Tunnel", "tunnel" }, { "Ramp", "ramp" }, { "GY", "graveyard" } },
    { { "In theirs", RED, "Enemy carrier is in THEIR base: %s" }, { "In ours", GOLD, "Enemy carrier is still in OUR base: %s" } }),
}
table.insert(P.calls.WSG, {
  { label = "EFC mid", text = "Enemy carrier is in the MIDDLE, stop them!" },
  { label = "EFC low", text = "Enemy carrier is almost dead, kill them!" },
  { label = "Heal FC", text = "Our carrier is dying! Heal and protect them!" },
  { label = "INC 1-3", text = "INC our flag room: 1-3 enemies" },
  { label = "INC 4+", text = "INC our flag room: 4 or more enemies, come back and help!" },
})

-- ---------------------------------------------------------------- the same messages for a premade
-- People there know the slang and the basics. The message stays the same, only the words change: the finished text goes
-- through this list from top to bottom, so long phrases come before the short ones inside them. { Lua pattern, replacement }. The tests check that every entry is used, and that
-- groups, names, times and the number of lines survive.
P.JARGON = {
  -- whispers
  { "Your job: guard ([%a ]-)%. Go there at the start, click the flag and stay next to it all game%. If enemies come, type in chat how many%. Do not leave, even when it is quiet%.", "Your job: D %1. Cap at the start and stay on the flag all game. INC + number when they come. Don't leave, even when it's quiet." },
  { "Your job: take ([%a ]-) without being seen%. Wait until nobody is there, then click the flag%. Stay near it and hide%. If 3 or more enemies come, leave and come back later%.", "Your job: ninja %1. Cap when it's empty, then hide near the flag. 3+ INC: leave and come back later." },
  { "Your job: keep enemies busy at Blacksmith%. Click the flag when nobody is there and run away when they come%. You do not have to win fights%.", "Your job: poke BS. Tag it when it's empty, run when they come. No need to win fights." },
  { "Your job: carry the flag%. Win the middle with (.-)%. Wait until our first base is ours, then pick up the flag and bring it there%. Use the bridge, the water kills you%.", "Your job: FC. Win mid with %1. Pick up once our first base has turned and cap there. Use the bridge, water kills." },
  { "Your job: keep (.-) alive, who carries the flag%. Stay close and heal .- before anyone else%. Cross the bridge together, the water kills you%.", "Your job: pocket heal %1 (FC). Cross the bridge together, water kills." },
  { "Your job: guard the bridges in the middle%. Slow everyone who crosses%. If an enemy has the flag, type in chat which bridge they take%.", "Your job: bridges. Slow whoever crosses. Call which bridge the EFC takes." },
  { "Your job: help both of our bases%. Ride to the one that is attacked%. If an enemy clicked our flag, click it again and it stays ours%.", "Your job: float between our bases. Go where INC is called, recap what they tag." },
  { "Your job: carry their flag%. Run along the side of the map with (.-), take the flag and bring it to our flag room%. If our own flag is gone, hide in our base until it is back%.", "Your job: FC. Go in round the side with %1, grab and cap. If our flag is out, hide in our base until it's back." },
  { "Your job: carry their flag%. Stay back until we win the fight in the middle%. Then take the flag with (.-) and bring it to our flag room%. If our own flag is gone, hide in our base%.", "Your job: FC. Stay back until mid is won, then grab with %1 and cap. If our flag is out, hide in our base." },
  { "Your job: carry their flag%. Wait in our base until their attackers are dead%. Then run with (.-), take the flag and bring it back%. If our own flag is gone, hide in our base%.", "Your job: FC. Wait in our base until their offence is dead, then grab with %1 and cap. If our flag is out, hide in our base." },
  { "Your job: protect (.-), who carries the flag%. Stay close all the way there and back%. Slow and stun enemies who follow%. Do not stop to fight%.", "Your job: escort %1 (FC) there and back. Peel: slow and stun whoever follows. Don't stop to fight." },
  { "Your job: keep (.-) alive, who carries the flag%. Stay close all the way there and back, and heal .- before anyone else%.", "Your job: pocket heal %1 (FC), there and back." },
  { "Your job: defend our flag room all game%. Slow and stun everyone who takes our flag%. If they get away, type in chat where they go: ramp, tunnel or graveyard%.", "Your job: FR defence all game. Slow and stun the EFC. Call ramp, tunnel or GY if they get out." },
  { "You are a healer: stay behind the others and keep them alive%.", "You heal." },
  { "You do this with", "With" },
  -- jobs
  { "Carrier: wait until their attackers are dead, then take their flag%.", "FC: go in once their offence is dead." },
  { "take ([%a ]-) and stay there to defend it", "cap %1 and stay on D" },
  { "take ([%a ]-) and defend it", "cap %1 and hold" },
  { "sneak to ([%a ]-) and take it", "ninja %1" },
  { "then help the base that is attacked", "then float" },
  { "help the base that is attacked", "float, help on INC" },
  { "fight at Blacksmith first", "BS first" },
  { "keep enemies busy at Blacksmith, but do not die there", "poke BS, don't die there" },
  { "go to the middle and carry the flag", "FC, go mid" },
  { "go to the middle and protect the flag carrier", "mid, peel for FC" },
  { "take ([%a ]-) together, go over the east bridge", "cap %1 together via east bridge" },
  { "go to the middle and kill their healers first", "mid, healers first" },
  { "guard the bridges and slow enemies who cross", "bridges, slow whoever crosses" },
  { "fight in the middle and stay together", "mid, stay grouped" },
  { "fight in the middle with the others", "mid with the rest" },
  { "fight in the middle,", "mid," },
  { "stay with our carrier and protect them", "escort FC" },
  { "wait until we win the middle, then take their flag", "FC, go in once mid is won" },
  { "wait until their attackers are dead, then take their flag", "FC, go once their offence is dead" },
  { "defend with the others, then go with our carrier", "D first, then escort FC" },
  { ": carry their flag%.", ": FC." },
  -- plans
  { "We hold (.-)%. Three bases win the game%.", "hold %1. 3 cap wins." },
  { "We do not fight for Blacksmith%.", "Skip BS." },
  { "First we take 3 bases, then the flag%. The flag only scores at a base we own%.", "3 cap first, then flag. It only caps at a base we own." },
  { "We hold our 2 bases%. Everyone else wins the middle and takes the flag%.", "hold our 2 bases. Rest wins mid and takes the flag." },
  { "We never leave our 2 bases empty%. We score with the flag%.", "never leave our 2 bases empty. Score with the flag." },
  { "We win the fight in the middle while our carrier takes their flag%.", "win mid while our FC goes in." },
  { "First we all win the fight in the middle%. Only then we take their flag%.", "all win mid first. Only then FC goes in." },
  { "First we all defend our flag%. When they are dead, we take theirs%.", "all D first. When they're dead, FC goes in." },
  { "We hold", "hold" },
  -- bases
  { "Stop attacking alone, wait for everyone%.", "Stop trickling, wait for rez." },
  { "Then we A?a?L?l?L?l? attack the SAME base together%.", "Then all zerg the SAME base." },
  { "Then we ALL attack ([%a ]-) together%.", "Then ALL zerg %1." },
  { "Then we leave the graveyard together", "Then leave GY together" },
  { "win the middle and take their flag", "win mid and grab flag" },
  { "Stay at the flag we just clicked until it is ours%.", "Stay on the flag we just tagged until it turns." },
  { "Players at ([%a ]-): stay at the flag%. It is ours in", "%1: stay on the flag. Turns in" },
  { "Did you click a flag%? Stay there until the base is ours%.", "Tagged a flag? Stay until it turns." },
  { "Did you click a flag at a base%? Stay there until it is ours%.", "Tagged a base? Stay until it turns." },
  { "We are winning%. Stay at your base and fight next to the flag%.", "We're winning. Hold your base, fight on the flag." },
  { "Do not chase enemies on the road%.", "No road fights." },
  { "If enemies come, type in chat where and how many%.", "Call INC + number." },
  { "Everyone: defend our bases%.", "Everyone: D our bases." },
  { "Everyone: stay at your flag%.", "Everyone: stay on your flag." },
  { "Everyone: stay at our bases", "Everyone: D our bases" },
  { "We have almost won%.", "Almost won." },
  { "Nobody attacks%.", "No offence." },
  { "We need one more base%. Attack their weakest base together%.", "Need one more base. Push their weakest together." },
  { "attack ([%a ]-) together and take it", "push %1 together and cap" },
  { "attack one of their bases and keep them busy", "fake one of their bases" },
  { "attack ([%a ]-) and keep them busy%.", "fake %1." },
  { "attack ([%a ]-) to keep them busy%. Take it if it is empty%.", "poke %1. Cap if it's empty." },
  { "when they come to help%.", "when they respond." },
  { "Everyone: go to any base and click the flag%.", "Everyone: tag ANY base." },
  { "Everyone: defend our last base NOW!", "Everyone: D our last base NOW!" },
  { "Everyone attacks!", "All in!" },
  { "We are far behind, so everyone attacks!", "We're far behind, all in!" },
  { "Make two big groups and attack two bases at the same time%.", "Two big groups, hit two bases at the same time." },
  { "We need (%d) bases to win%. Attack", "Need %1 bases to win. Hit" },
  { "Do not attack the last one%.", "Don't hit the last one." },
  { "Then we have 4 bases and double points%.", "4 cap = double points." },
  { "([12o]r? ?2?) players stay at each of our bases%.", "%1 stay on each of ours." },
  { "1 player stays at each of our flags%.", "1 stays on each flag." },
  { "1 player stays at each of our bases%.", "1 stays on each of ours." },
  { "1 or 2 players stay at each base%.", "1 or 2 stay on each base." },
  -- flags
  { "Everyone: win the fight in the middle and take the flag to our nearest base%.", "Everyone: win mid and cap at our nearest base." },
  { "We have the flag, but no base to bring it to%.", "We have the flag, but no base to cap at." },
  { "Everyone close by: protect and heal our carrier%.", "Everyone close: peel and heal FC." },
  { "Everyone close by: protect and heal the carrier%.", "Everyone close: peel and heal FC." },
  { "Everyone close by: protect our carrier%.", "Everyone close: peel for FC." },
  { "Everyone close by: kill the enemy carrier%.", "Everyone close: kill EFC." },
  { "Everyone: kill the enemy carrier%.", "Everyone: kill EFC." },
  { "Everyone: slow and kill the enemy carrier%.", "Everyone: slow and kill EFC." },
  { "Everyone: slow and kill their carrier%.", "Everyone: slow and kill EFC." },
  { "Carrier: bring the flag to our nearest base%.", "FC: cap at our nearest base." },
  { "Carrier: bring it to", "FC: cap at" },
  { "Wait for them at the bridge", "Cut them off at the bridge" },
  { "They have the flag and WIN if they bring it home!", "They have the flag, this cap WINS it for them!" },
  { "They have our flag and WIN if they score!", "They have our flag, this cap WINS it for them!" },
  { "keep our own flag safe%.", "keep our flag home." },
  { "Do not let them score with the flag%.", "Don't let them cap a flag." },
  { "5 players: cross one bridge together and take a third base%.", "5 players: one bridge together, cap a 3rd base." },
  { "With all 4 bases we win very fast%.", "4 cap wins very fast." },
  { "win the middle together and bring the flag to", "win mid together and cap at" },
  { "win the middle and bring the flag to", "win mid and cap at" },
  { "win the middle%. We can score after that%.", "win mid. We can cap after that." },
  { "The next flag WINS the game for us!", "Next cap WINS it for us!" },
  { "The next flag wins the game!", "Next cap wins!" },
  { "This flag WINS the game!", "This cap WINS it!" },
  { "They win if they score the next flag!", "Their next cap wins!" },
  { "They win if they score again!", "Their next cap wins!" },
  { "go to the middle and take the flag before they do%.", "mid, get the flag before they do." },
  { "Flag carrier and a healer: take their flag%.", "FC + healer: go in." },
  { "Flag carrier and healer: go to their flag room now%.", "FC + healer: to their FR now." },
  { "Defenders: go to our flag room%. Attackers: go to their flag room now%.", "D: to our FR. Offence: to their FR now." },
  { "Defenders: go to our flag room%.", "D: to our FR." },
  { "Defenders:", "D:" },
  { "protect our carrier in our base", "peel for FC in our base" },
  { "hide our carrier in our base and protect them%.", "hide FC in our base and peel." },
  { "kill the enemy carrier together%.", "kill EFC together." },
  { "kill their carrier together%.", "kill EFC together." },
  { "kill their carrier%.", "kill EFC." },
  { "Wait until everyone is alive again, then attack their carrier together%.", "Wait for rez, then all on EFC together." },
  { "Wait until everyone is alive, then attack together%.", "Wait for rez, then go in together." },
  { "be ready to click our flag when it drops%.", "ready to return our flag." },
  { "Our flag is on the ground: CLICK IT!", "Our flag is down: RETURN IT!" },
  { "Their flag is on the ground: PICK IT UP and bring it home!", "Their flag is down: PICK IT UP and cap!" },
  { "Carrier: stay back with a healer%.", "FC: stay back with a healer." },
  { "stay together, win the middle, then take their flag%.", "stay grouped, win mid, then grab flag." },
  { "stay together in the middle%.", "stay grouped mid." },
  { "win the fight in the middle%.", "win mid." },
  { "win the middle", "win mid" },
  { "Protect our flag and our carrier%.", "Protect our flag and FC." },
  { "Do not chase kills%.", "No kill chasing." },
  { "We are ahead, so we play safe%.", "We're ahead, play safe." },
  { "Stay together for the first fight%. Kill their healers first%.", "Stay grouped for the first fight. Healers first." },
  { "The flags come back in", "Flags up in" },
  -- callouts
  { "(INC .-: %d%-%d) enemies, send help", "%1, need help" },
  { "(INC .-: %d%-%d) enemies", "%1" },
  { "(INC .-:) 5 or more enemies, we need a lot of help!", "%1 5+, need a lot of help!" },
  { "(INC .-:) 4 or more enemies, come back and help!", "%1 4+, come back and help!" },
  { "is almost EMPTY%. Go and take it!", "is almost EMPTY. Go cap it!" },
  { "Enemy carrier is almost dead, kill them!", "EFC is low, kill!" },
  { "Enemy carrier is in the MIDDLE", "EFC MID" },
  { "Enemy carrier is", "EFC" },
  { "Our carrier is dying! Heal and protect them!", "FC is low! Heal and peel!" },
  -- what is left
  { "Everyone close by:", "Everyone close:" },
  { "defend our flag room", "D our FR" },
  { "our flag room", "our FR" },
  { "stay at our bases", "D our bases" },
  { "graveyard", "GY" },
  { "Stables", "ST" }, { "Lumber Mill", "LM" }, { "Blacksmith", "BS" }, { "Gold Mine", "GM" },
  { "Shipwreck Cove", "Cove" }, { "Abandoned Tower", "Tower" },
}
-- the plan in use: a number from the list, or "custom" for your own
function P.plan(bg)
  local list, i = P.openers[bg], ns.db.plan[bg]
  return i == "custom" and ns.Custom.plan(bg) or list[i] or list[1]
end
function P.word(text, premade)
  if not premade or not text then return text end
  for _, x in ipairs(P.JARGON) do text = text:gsub(x[1], x[2]) end
  return text
end
