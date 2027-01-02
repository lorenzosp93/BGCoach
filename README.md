# BG Coach

Battleground strategy for World of Warcraft: Forever (1.60.x): Arathi Basin, Warsong Gulch and Darkspear Islands. It reads
the match, says what to do next, and puts the line for your team on a button. It also makes the teams, whispers key players
how to do their job, and helps you find a balanced group before the queue.

**Status: 0.5.0. 0.3.0 was used in the first real battlegrounds; the changes since then are only tested in a simulator.**

## Install

Download `BGCoach-<version>.zip` from the [latest release](https://github.com/lorenzosp93/BGCoach/releases/latest) and unzip it. The zip contains
the `BGCoach` folder that the steps below use.

Copy the folder `BGCoach` (the one with `BGCoach.toc`) to `World of Warcraft/_forever_/Interface/AddOns/` and restart the
game. `/bgc test ab`, `/bgc test di` or `/bgc test wsg` shows the window with made-up matches. In a preview nobody else
sees the messages.

`/bgc config`, or the gear on a window, opens the settings with a short explanation. They are also in the addon list at the
minimap (right click) and under Options > AddOns.

## Why you have to click

The game blocks chat from addons in battlegrounds. Every button is therefore a macro button: your click or key sends the
line. The game also locks buttons in combat. Out of combat the message box has the full advice with names and timers. In combat the
twelve play buttons have fixed lines, and the right one lights up. Bind them under Options > Keybindings > BG Coach.

## In a match

1. Before the gates open: click the message box until it says "All sent". The plan goes to chat, then one line per raid group:
   `GROUP 1: take Lumber Mill and defend it.` Then the jobs that decide matches (carrier and healer, guards, defenders, the sneak
   team) get a whisper that explains the whole job. That is 5 to 9 clicks, depending on the plan. Somebody who joins later gets a
   whisper with their group and job.
2. During the match: the window shows the advice, why, and what comes next. A click on the message box sends it.
3. Callouts (INC 1-2, 3-4, 5+, SAFE, OPEN per base; where the enemy carrier is) are at the bottom.

The two buttons at the top right minimize and close the window. Minimized it is one button that sends the same messages, before the
gates and during the match. In combat the game freezes what it sends: if the advice changes, the button turns grey, still names what a
click sends, and shows the new advice under it. Open the window then, which also works in combat, and click the lit icon. `/bgc` in
a match switches between the two and brings back a closed window. There is a key binding for it, which works in combat too.

The dropdown changes the plan. `Teams` shows who does what: right click a player to change the role, click two players to
swap them (across raid groups only if you lead the raid). `Tell the team` chooses between teams in chat and then whispers, only chat, only whispers, or only the plan.

### Players you can't whisper

Battlegrounds mix rulesets, and whispers don't reach a player of another one ("No player named ... is currently playing"). The addon
whispers anyway. If that fails and the team lines did not already name the player, a short line with their job goes to chat. With
`only whispers`, the first failure before the gates open brings the team lines back.

### Who heals

Battlegrounds mark nearly everybody as damage, so the addon inspects the priests, paladins, druids and shamans near you, one after
the other, and counts the talents that only help healing against those that only help damage. A shockadin is not a healer, even
with most points in Holy. The team lines wait up to 20 seconds for this. `Teams` shows the split (`talents 27/0/24`), `role guessed`
when the talents could not be read, and your right click always wins. It pauses in combat and while you inspect somebody.

### Raid groups are the teams

Everybody can see their raid group number, so the orders use it instead of names. Parties stay together:
- **You don't lead the raid:** the groups stay as they are. The addon picks the job that fits each group best.
- **You lead the raid** (or are assistant) and coach: before the gates open it swaps players between groups, but only where it
  clearly helps, such as a group without a healer. You can turn that off in the settings. `Arrange raid` in the Teams window does
  it on demand, also before you queue. If the game refuses, the groups are used as they are.
- With more raid groups than the plan has teams, it falls back to teams with names in chat.

### Your own plan

`Your own plan` in the settings, `Write your own...` in every plan list, or `/bgc plan`. One per battleground. Start from a built-in
plan and change it. Each line is one job:
- the raid group, how many players (or the rest of the group), and what kind of player suits it best;
- the order for chat, sent after the group: `GROUP 1: zerg BS`. An empty line is not used;
- a whisper for each player with that job, if you want one. `{carrier}`, `{healer}` and `{base}` are filled in.

Your words go out as you typed them, also in a premade. The window shows what your team will read. If a group is short of players, the
jobs are filled from the top. Which player gets which job is changed in `Teams`, as always. During the match the normal
advice goes on. It learns from the base names in your orders which group is where.

### Premade or strangers

The addon remembers who was in your group before you entered. If you brought at least 60% of a full team, and they are at least 60% of
the players there, it is a premade and the window says so. The messages stay the same, but in jargon: `LM`, `FC`, `peel`, `recap`.
The list is at the end of `Plays.lua`. `Wording` in the settings overrides the choice.

## More than one person with BG Coach

One coaches, the others keep quiet. While you form a group the copies find each other and agree by themselves: whoever
took the job, else the group leader, else the first name in the alphabet. That holds when you enter the match.

Inside a battleground the game restricts hidden addon messages, so copies that first meet there cannot find each other.
If somebody already posted a plan (it ends with `[BG Coach addon]`), click **You coach**. Your copy then stops asking you
to send. Click again to take over. Callouts are for everyone. The same raid groups and the same plan give the same
teams on every copy, unless somebody changed a role by hand or the leader rearranged the raid.

## Finding a group

List yourself for one of the three battlegrounds in the Group Finder and the group builder opens beside it, set to that
battleground. In a group this only happens for the leader, and you can turn it off. `/bgc` opens it as well: choose the battleground and five players or a full raid. It shows which roles are missing,
writes the LFM line for a channel, lists people who answer, and warns about level brackets and Deserter. Addons may not
fill in the Group Finder, so `Copy text` gives you a line to paste as the comment.

## Commands

`/bgc` group builder (in a match: show or minimize the window), `group`, `config`, `teams`, `plan` (your own plan), `test ab|di|wsg|off`, `coach`, `note` (the addon name behind the plan), `calls`, `sound`,
`lock`, `unlock`, `scale 1.2`, `reset`, `dump` (saves what the addon sees, for bug reports).

## The strategy, and where it comes from

**Arathi Basin** (to 2000). Points a second with 1 to 5 bases: 0.83, 1.1, 1.67, 3.3, 30.
- Three bases win. Home, LM and BS are close enough to help each other; GM is the one most often left empty.
- All five ends the game in about a minute, and one 10 s click on any base stops it. That beats every other advice.
- A base that was clicked is not lost for a minute. One click back returns it at once.
- The addon works out how many bases you need from the score. If three no longer win, it says so.

**Darkspear Islands** (to 2000). Points a second with 1 to 4 bases: 1, 1.5, 2, 25. A flag: 75, 85, 100, 200.
- With two bases each, flags decide: one is worth about a minute of base income.
- Guides say "don't chase the 4th base". The numbers disagree: ten seconds of four bases beats two flags. The addon says
  to take it when it is empty and never to lose your last one.
- The first base turns about 70 s after the click, so an early flag has nowhere to score. Use that minute for a third base.

**Warsong Gulch** (to 3).
- They can't cap while their own flag is gone. If they have yours, grabbing theirs buys the time to kill the carrier.
- Both flags out: hide yours deep in your base and go in right after a rez wave, together, from two sides.
- Ahead: defend. Behind: stop trickling in and win one fight first.

The scoring comes from Capping and ForeverBG, the general play from Warcraft Wiki and older strategy guides. The choice
between situations is our own reasoning from those numbers, not something proven by match results. All lines are in
`Plays.lua` and `Strategy.lua`; change them there. The top of `Plays.lua` says how to write one, and the tests refuse slang, long
lines and more than three lines at once.

## Not verified in the game

- whether the game lets addons read the scores, base icons and flags exactly as expected, also right after a patch
- whether addons can read the "No player named" message in a battleground, and how fast you may whisper
- minimizing and opening the window in combat: written against the rules in Blizzard's own code for Forever, not tried
- how the windows look: they use the game's own templates and were only drawn outside the game, with its real textures
- whether the raid leader may move players in a battleground, and go on after the first move
- whether a premade keeps its raid groups when it enters a battleground
- whether names in the group before and inside a battleground are written the same, which premade detection needs
- the icon of a neutral Ruins base on Darkspear (a guess; the other icons come from working addons)
- whether hidden messages work in the minutes before the gates open (if they do, copies agree there too)

- whether addons may read the talents of players they inspect the way the game's own talent window does (inspecting itself works before the gates)

`/bgc dump` also inspects up to five players nearby and notes their talent points and what the addon makes of them. It notes
classes, not names, and keeps the last eight checks.

If something is off, type `/bgc dump` in the match, wait until it says "role check saved", `/reload`, and keep `WTF/Account/<name>/SavedVariables/BGCoach.lua`.

## Tests

`lua5.1 tests/run.lua` from this folder, or `sh tests/all.sh` for the same in three processes. `tests/wow.lua` stands in for the game: it refuses addon chat, changes to secure
buttons in combat, reading hidden values, widget calls that do not exist, and macros over 255 characters. It also knows the
size of the windows, so the tests find text that does not fit and buttons that cover each other.

## Licence

[MIT](LICENSE)
