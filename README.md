# BG Coach

Battleground strategy for World of Warcraft: Forever (1.60.x): Arathi Basin, Warsong Gulch and Darkspear Islands. It reads
the match, says what to do next, and puts the line for your team on a button. It also makes the teams, whispers key players
how to do their job, and helps you find a balanced group before the queue.

**Status: 0.3.0, tested in a simulator only. It has not run in the game yet.**

## Install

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

1. Before the gates open: click the message box until it says "All sent". The plan and the teams go to chat, so everybody knows who
   goes where. Then the jobs that decide matches (carrier and healer, guards, defenders, the sneak team) get a whisper on how to do
   them. That is 3 to 8 clicks, depending on the plan. Somebody who joins later gets a whisper with their team and job.
2. During the match: the window shows the advice, why, and what comes next. A click on the message box sends it.
3. Callouts (INC 1-2, 3-4, 5+, SAFE, OPEN per base; where the enemy carrier is) are at the bottom.

The two buttons at the top right minimize and close the window. Minimized it is one button that sends the same messages, before the
gates and during the match. In combat the game freezes what it sends: if the advice changes, the button turns grey, still names what a
click sends, and shows the new advice under it. Open the window then, which also works in combat, and click the lit icon. `/bgc` in
a match switches between the two and brings back a closed window. There is a key binding for it, which works in combat too.

The dropdown changes the plan. `Teams` shows who does what: right click a player to change the role, click two players to
swap them. `Tell the team` chooses between teams in chat and then whispers, only chat, only whispers, or only the plan. `Sort raid` puts team 1 in raid
group 1 and so on (leader or assistant).

## More than one person with BG Coach

One coaches, the others keep quiet. While you form a group the copies find each other and agree by themselves: whoever
took the job, else the group leader, else the first name in the alphabet. That holds when you enter the match.

Inside a battleground the game restricts hidden addon messages, so copies that first meet there cannot find each other.
If somebody already posted a plan (it ends with `[BG Coach addon]`), click **You coach**. Your copy then stops asking you
to send. Click again to take over. Callouts are for everyone. The same raid and the same plan give the same teams on every
copy, unless somebody changed a role by hand.

## Finding a group

List yourself for one of the three battlegrounds in the Group Finder and the group builder opens beside it, set to that
battleground. In a group this only happens for the leader, and you can turn it off. `/bgc` opens it as well: choose the battleground and five players or a full raid. It shows which roles are missing,
writes the LFM line for a channel, lists people who answer, and warns about level brackets and Deserter. Addons may not
fill in the Group Finder, so `Copy text` gives you a line to paste as the comment.

## Commands

`/bgc` group builder (in a match: show or minimize the window), `group`, `config`, `teams`, `test ab|di|wsg|off`, `coach`, `note` (the addon name behind the plan), `calls`, `sound`,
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
`Plays.lua` and `Strategy.lua`; change them there.

## Not verified in the game

- whether the game lets addons read the scores, base icons and flags exactly as expected, also right after a patch
- whether `/w First Last` works for every name, and how fast you may whisper
- minimizing and opening the window in combat: written against the rules in Blizzard's own code for Forever, not tried
- how the windows look: they use the game's own templates and were only drawn outside the game, with its real textures
- whether `Sort raid` may go on after the first move
- the icon of a neutral Ruins base on Darkspear (a guess; the other icons come from working addons)
- whether hidden messages work in the minutes before the gates open (if they do, copies agree there too)

If something is off, type `/bgc dump` in the match, `/reload`, and keep `WTF/Account/<name>/SavedVariables/BGCoach.lua`.

## Tests

`lua5.1 tests/run.lua` from this folder. `tests/wow.lua` stands in for the game: it refuses addon chat, changes to secure
buttons in combat, reading hidden values, widget calls that do not exist, and macros over 255 characters. It also knows the
size of the windows, so the tests find text that does not fit and buttons that cover each other.
