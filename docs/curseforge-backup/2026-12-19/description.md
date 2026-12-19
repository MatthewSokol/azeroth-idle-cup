# Azeroth Idle Cup

_Automatic lap counting and stats for the Orgrimmar bank roof, and every other city circuit you run to kill time._

Waiting on a queue? Run the bank roof. Azeroth Idle Cup counts every lap for you, with no start button and no stop button. It works out which line you ran and keeps the numbers for each character and across your whole account. It stays silent until you ask for your stats.

![Running Org500 with the HUD showing the lap in progress](https://raw.githubusercontent.com/MatthewSokol/azeroth-idle-cup/main/docs/screenshots/1-running-org500.png)

## What makes Azeroth Idle Cup different

*   **Courses ready in all six capital cities:** 16 of them, from the Orgrimmar bank roof to the Stormwind fountains and the Great Forge. Nothing to set up and no coordinates to type: run, and it counts.
*   **Laps typed by how tight you run:** Inner, Middle and Outer on the ring courses, and a lap that drifts between them counts as the tightest band it held.
*   **Stats over time:** session, today, 7 and 30 days and all time, with laps per hour, for one character, a group of them or your whole account.
*   **Every course on a map:** `/aic map` shows each route with you on it, and with TomTom the pins and an arrow lead you round.
*   **Measure your own course** by walking it in game, as a ring round a centre or a loop of checkpoints.
*   **Made for WoW Forever.**

## Screenshots

The stats window (`/aic`), per lap type, with the Map button:

![The stats window for Org500](https://raw.githubusercontent.com/MatthewSokol/azeroth-idle-cup/main/docs/screenshots/2-stats-window.png)

The map window, with the route and where you are:

![The map window showing Org500](https://raw.githubusercontent.com/MatthewSokol/azeroth-idle-cup/main/docs/screenshots/3-map-window.png)

`/aic course` with TomTom: pins on the course and an arrow to the next one:

![The TomTom arrow pointing to the next Org500 pin](https://raw.githubusercontent.com/MatthewSokol/azeroth-idle-cup/main/docs/screenshots/4-course-arrow.png)

`/aic spot` lists the courses in your city, with a \[Mark path\] link for each:

![The /aic spot list for Orgrimmar](https://raw.githubusercontent.com/MatthewSokol/azeroth-idle-cup/main/docs/screenshots/5-spot-list.png)

## Features

*   **Fully automatic:** just start running. Laps are detected from your position, in either direction.
*   **Lap types:** each Org500 lap is typed Inner, Middle or Outer by the band of the roof you ran.
*   **Mixed laps:** a lap that wanders between bands counts as the tightest band it spent real time in, and the Mixed column shows how many there were.
*   **Clean counting:** stepping on the center stone or leaving the roof voids the lap in progress.
*   **Stats for every window:** Session, Today, 7 days, 30 days and All time.
*   **Laps per hour:** one rate uses all your time online, and a second only counts time on a map with a track.
*   **Every character:** view this character, all characters, a server or ruleset, a faction or any single character.
*   **16 named lap spots:** the Org500 roof plus 15 more across the major cities, including Fountain Derby and Forge 1000.
*   **A map of every spot:** see each route in game with `/aic map`, with your position on it, or in the [map gallery](https://github.com/MatthewSokol/azeroth-idle-cup/blob/main/docs/MAPS.md).
*   **Course pins:** `/aic test <id>` pins a course on the world map, and on the minimap too with TomTom, so you can follow it while you run. `/aic course` pins the course you last started and adds a TomTom arrow that leads you round it.
*   **Silent by default:** no overlay and no chat spam. The optional HUD and lap messages are one command away.
*   **Your own tracks:** calibrate any loop in the game, in a few commands.

## Supported clients

| Client      | Folder                              | Interface | Org500 preset                            |
| ----------- | ----------------------------------- | --------- | ---------------------------------------- |
| WoW Forever | <code>AzerothIdleCup-Forever</code> | 16001     | Borrowed from Classic Era as an estimate |

Classic Era isn't supported yet. It may come in a later version.

## Installation

1.  Copy the `AzerothIdleCup-Forever` folder into `World of Warcraft/_forever_/Interface/AddOns/`, so you end up with `Interface/AddOns/AzerothIdleCup-Forever/AzerothIdleCup-Forever.toc`.
2.  Restart the game, or type `/reload` if it's already running.
3.  If it shows as out of date, tick **Load out of date AddOns** on the character screen.

## Quick start

1.  Go to the Orgrimmar bank roof on a Horde character.
2.  Run laps. That's it.
3.  Type `/aic` to see your stats.

Click the buttons at the top of the stats window to pick the characters and lap spot from a dropdown.

*   **Characters:** grouped by ruleset (PvE or PvP), then by faction when a group has both. Every level has an "All … Characters" choice.
*   **Lap spots:** grouped by city.

## Lap spots

Type `/aic spot` to see the spots in the city you're in and whether each one is ready. Org500's rings were measured in game on Classic Era, and Grommash Dash, Fountain Derby and Bank Fountain on WoW Forever. The other spots run on **estimates** built from their routes, so laps may or may not count until you calibrate the spot with `/aic spot <id>`. The [map gallery](https://github.com/MatthewSokol/azeroth-idle-cup/blob/main/docs/MAPS.md) shows them all, with where each one runs and what counts as a lap there. In game, `/aic spot` describes each one, with a \[Mark path\] link you can click to pin it on the map, and `/aic map <id>` shows one.

The routes are traced from the game's own minimap tiles, the patrol paths of city guards and the positions of city NPCs, so they follow the real streets and rooms. WoW Forever gets its own copy: its Stormwind map includes the harbor, so the Stormwind routes are converted to Forever's map.

| City          | Spot                    | Id                        | Style                                 | Map                                                                                                                                    |
| ------------- | ----------------------- | ------------------------- | ------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------- |
| Orgrimmar     | <strong>Org500</strong> | <code>org-roof</code>     | Ring: Inner, Middle, Outer            | <a href="https://github.com/MatthewSokol/azeroth-idle-cup/blob/main/docs/maps/org-roof.svg" target="_blank" rel="nofollow">Map</a>     |
| Orgrimmar     | Grommash Dash           | <code>org-hold</code>     | Loop                                  | <a href="https://github.com/MatthewSokol/azeroth-idle-cup/blob/main/docs/maps/org-hold.svg" target="_blank" rel="nofollow">Map</a>     |
| Orgrimmar     | Strength Circuit        | <code>org-strength</code> | Loop                                  | <a href="https://github.com/MatthewSokol/azeroth-idle-cup/blob/main/docs/maps/org-strength.svg" target="_blank" rel="nofollow">Map</a> |
| Undercity     | Undercity Derby         | <code>uc-derby</code>     | Ring: Inner Track, Outer Track        | <a href="https://github.com/MatthewSokol/azeroth-idle-cup/blob/main/docs/maps/uc-derby.svg" target="_blank" rel="nofollow">Map</a>     |
| Undercity     | Sewer Dash              | <code>uc-sewer</code>     | Loop                                  | <a href="https://github.com/MatthewSokol/azeroth-idle-cup/blob/main/docs/maps/uc-sewer.svg" target="_blank" rel="nofollow">Map</a>     |
| Undercity     | Sludge Circuit          | <code>uc-canal</code>     | Loop                                  | <a href="https://github.com/MatthewSokol/azeroth-idle-cup/blob/main/docs/maps/uc-canal.svg" target="_blank" rel="nofollow">Map</a>     |
| Thunder Bluff | Spirit Rise Dash        | <code>tb-spirit</code>    | Loop                                  | <a href="https://github.com/MatthewSokol/azeroth-idle-cup/blob/main/docs/maps/tb-spirit.svg" target="_blank" rel="nofollow">Map</a>    |
| Thunder Bluff | Elder Rise Derby        | <code>tb-elder</code>     | Loop                                  | <a href="https://github.com/MatthewSokol/azeroth-idle-cup/blob/main/docs/maps/tb-elder.svg" target="_blank" rel="nofollow">Map</a>     |
| Stormwind     | Fountain Derby          | <code>sw-fountain</code>  | Ring: Inner, Middle, Outer (measured) | <a href="https://github.com/MatthewSokol/azeroth-idle-cup/blob/main/docs/maps/sw-fountain.svg" target="_blank" rel="nofollow">Map</a>  |
| Stormwind     | Bank Fountain           | <code>sw-bank</code>      | Ring: Close, Wide (measured)          | <a href="https://github.com/MatthewSokol/azeroth-idle-cup/blob/main/docs/maps/sw-bank.svg" target="_blank" rel="nofollow">Map</a>      |
| Ironforge     | Forge 1000              | <code>if-forge</code>     | Ring                                  | <a href="https://github.com/MatthewSokol/azeroth-idle-cup/blob/main/docs/maps/if-forge.svg" target="_blank" rel="nofollow">Map</a>     |
| Ironforge     | Tinker Dash             | <code>if-tinker</code>    | Loop                                  | <a href="https://github.com/MatthewSokol/azeroth-idle-cup/blob/main/docs/maps/if-tinker.svg" target="_blank" rel="nofollow">Map</a>    |
| Ironforge     | Military Ward Dash      | <code>if-military</code>  | Loop                                  | <a href="https://github.com/MatthewSokol/azeroth-idle-cup/blob/main/docs/maps/if-military.svg" target="_blank" rel="nofollow">Map</a>  |
| Ironforge     | Mystic Ward Circuit     | <code>if-mystic</code>    | Loop                                  | <a href="https://github.com/MatthewSokol/azeroth-idle-cup/blob/main/docs/maps/if-mystic.svg" target="_blank" rel="nofollow">Map</a>    |
| Darnassus     | Moon Temple Circuit     | <code>dar-temple</code>   | Loop                                  | <a href="https://github.com/MatthewSokol/azeroth-idle-cup/blob/main/docs/maps/dar-temple.svg" target="_blank" rel="nofollow">Map</a>   |
| Darnassus     | Temple Gardens Dash     | <code>dar-gardens</code>  | Loop                                  | <a href="https://github.com/MatthewSokol/azeroth-idle-cup/blob/main/docs/maps/dar-gardens.svg" target="_blank" rel="nofollow">Map</a>  |

*   **Ring** spots count 360 degrees of travel around a center point and type each lap by band.
*   **Loop** spots count checkpoints visited in order.
*   Spots only activate for their own faction.

## Slash commands

`/aic`, `/idlecup` and `/org500` all do the same thing.

### General

| Command                                | What it does                                                                                                                                                                                                                                                                                                                                                                         |
| -------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| <code>/aic</code>                      | Open the stats window                                                                                                                                                                                                                                                                                                                                                                |
| <code>/aic help</code>                 | List the commands in game                                                                                                                                                                                                                                                                                                                                                            |
| <code>/aic hud</code>                  | Toggle the on-screen HUD (shift-drag to move, right-click to open stats)                                                                                                                                                                                                                                                                                                             |
| <code>/aic chat</code>                 | Toggle lap-complete messages                                                                                                                                                                                                                                                                                                                                                         |
| <code>/aic minzone &lt;0-50&gt;</code> | Set the percent of a lap a band needs to count toward its type (default 10)                                                                                                                                                                                                                                                                                                          |
| <code>/aic debug</code>                | Show position info for troubleshooting                                                                                                                                                                                                                                                                                                                                               |
| <code>/aic compare</code>              | <strong>Alpha, not tested with other players yet.</strong> Your laps today, over 7 days and all time (whole account, and this character), next to your friends', party's and target's, if they run the addon too. Offline friends show what they had when you last saw them. Only lap counts are shared, and only with players who ask; <code>/aic compare share off</code> stops it |
| <code>/aic selftest</code>             | Check the addon works on this client: maps, courses, and a simulated lap of each. If something seems off, run it and include the result in a bug report                                                                                                                                                                                                                              |
| <code>/aic wipe confirm</code>         | Delete <strong>all</strong> lap history for every character (tracks are kept)                                                                                                                                                                                                                                                                                                        |

### Spots and tracks

| Command                                                   | What it does                                                                                                                                                                                             |
| --------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| <code>/aic map</code>                                     | Open the map window at the spot you're standing in, or else the last one you had open                                                                                                                    |
| <code>/aic map &lt;id&gt;</code>                          | Open one spot's map                                                                                                                                                                                      |
| <code>/aic test &lt;id&gt;</code>                         | Pin a course on the world map, numbered in lap order. With <a href="https://www.curseforge.com/wow/addons/tomtom" target="_blank" rel="nofollow">TomTom</a> installed, the pins also show on the minimap |
| <code>/aic test clear</code>                              | Remove the course pins                                                                                                                                                                                   |
| <code>/aic course</code>                                  | Pin the course you most recently started, or else the one you're standing in. With TomTom, an arrow points to the next pin and moves on as you reach each one                                            |
| <code>/aic course clear</code>                            | Remove the course pins and arrow                                                                                                                                                                         |
| <code>/aic spot</code>                                    | List the spots in the city you're in and whether each is calibrated or estimated                                                                                                                         |
| <code>/aic spot &lt;city&gt;</code>                       | List another city's spots, like <code>/aic spot stormwind</code>                                                                                                                                         |
| <code>/aic estimates [on\|off]</code>                     | Turn the guessed tracks on or off (on by default)                                                                                                                                                        |
| <code>/aic spot all</code>                                | List every city's spots                                                                                                                                                                                  |
| <code>/aic spot &lt;id&gt;</code>                         | Walk through calibrating a spot                                                                                                                                                                          |
| <code>/aic track list</code>                              | List your tracks                                                                                                                                                                                         |
| <code>/aic track radius &lt;name&gt; &lt;yards&gt;</code> | Change a checkpoint track's radius                                                                                                                                                                       |
| <code>/aic track export &lt;name&gt;</code>               | Open a copyable preset line                                                                                                                                                                              |
| <code>/aic track delete &lt;name&gt;</code>               | Delete a track                                                                                                                                                                                           |

### Calibrating your own track

| Command                                                                                        | What it does                                           |
| ---------------------------------------------------------------------------------------------- | ------------------------------------------------------ |
| <code>/aic ring new &lt;name&gt; [horde\|alliance\|both]</code>                                | Start a ring track                                     |
| <code>/aic ring center</code>                                                                  | Set the center where you're standing                   |
| <code>/aic ring mark &lt;stone\|inner\|middle\|outer&gt;</code>                                | Mark a boundary point where you're standing            |
| <code>/aic ring undo</code> \| <code>status</code> \| <code>done</code> \| <code>cancel</code> | Remove the last mark, check progress, finish or cancel |
| <code>/aic track new &lt;name&gt; [horde\|alliance\|both]</code>                               | Start a checkpoint loop                                |
| <code>/aic track add</code>                                                                    | Add a checkpoint where you're standing (at least 3)    |
| <code>/aic track undo</code> \| <code>done</code> \| <code>cancel</code>                       | Remove the last checkpoint, finish or cancel           |

## FAQ

**Why isn't anything showing on screen?** Azeroth Idle Cup is silent by default. Type `/aic` for your stats, or `/aic hud` for the overlay.

**My lap didn't count.** Stepping on the stone or leaving the roof voids the lap in progress. On a checkpoint loop, skipping a point or turning around restarts the lap, and an unfinished lap resets after 2 minutes. `/aic debug` shows where the addon thinks you are.

**What is a mixed lap?** A full lap that crossed between bands. It counts as the tightest band that made up at least 10% of the lap, and also adds one to the Mixed column. Raise `/aic minzone` if brief wobbles are marking laps as mixed.

**Why is my laps per hour so low?** **Laps/hr** counts all your time online, including questing and being AFK. **Laps/hr (zone)** only counts time on a map with a track.

**Are week and month calendar periods?** No, they're rolling 7 and 30 days. Session runs from login and survives `/reload`.

**Why doesn't a lap count on an estimated spot?** Its position is a guess. Circling the middle of the route usually works if the guess is within about 20 yards, and small routes are the least reliable. Calibrate the spot with `/aic spot <id>` and it will use your real route from then on.

**Do laps inside the bank count?** They can. The game's position data has no height, so running in circles directly under the roof looks the same as running on it.

**`/aic` opens a different addon.** Another addon is using the same command. Use `/idlecup` instead.

## Known issues

*   Most spots are estimates traced from the map, not measured. Every spot in this version counted a lap in game, but an estimate can count a lap you cut short or miss one you ran very wide. Calibrate a spot with `/aic spot <id>` to make it exact. Org500, Grommash Dash, Fountain Derby and Bank Fountain are measured.
*   On WoW Forever, Org500 uses the Classic Era measurement of the roof, which assumes the roof is the same.
*   `/aic compare` is alpha: it hasn't been tested with other players yet, so treat its numbers as a preview.
*   Without TomTom, `/aic course` and `/aic test` don't show their pins on the world map on WoW Forever. They still say which course is pinned. Install TomTom to see the pins and get the arrow.

## Source and feedback

Source code, the map gallery and the issue tracker are on GitHub: [https://github.com/MatthewSokol/azeroth-idle-cup](https://github.com/MatthewSokol/azeroth-idle-cup). Report a bug there or in the comments here.

## License

MIT License.
