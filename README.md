<div align="center">

<img src="docs/logo.png" alt="Azeroth Idle Cup logo: a worn running track round a stone" width="128">

# Azeroth Idle Cup

*Automatic lap counting and stats for the Orgrimmar bank roof, and every other city circuit you run to kill time.*

![Version](https://img.shields.io/badge/version-1.1.0-blue) ![WoW Forever](https://img.shields.io/badge/WoW%20Forever-16001-8788ee)

</div>

Waiting on a queue? Run the bank roof. Azeroth Idle Cup is a lap counter: it counts every lap for you, with no start button and no stop button. It works out which line you ran and keeps the numbers for each character and across your whole account. It stays silent until you ask for your stats.

![Running Org500 with the HUD showing the lap in progress](docs/screenshots/1-running-org500.png)

## What makes Azeroth Idle Cup different

- **Courses ready in all six capital cities:** 16 of them, from the Orgrimmar bank roof to the Stormwind fountains and the Great Forge. Nothing to set up and no coordinates to type: run, and it counts.
- **Laps typed by how tight you run:** Inner, Middle and Outer on the ring courses, and a lap that drifts between them counts as the tightest band it held.
- **Stats over time:** session, today, 7 and 30 days and all time, with laps per hour, for one character, a group of them or your whole account.
- **Every course on a map:** `/aic map` shows each route with you on it, and with TomTom the pins and an arrow lead you round.
- **Measure your own course** by walking it in game, as a ring round a centre or a loop of checkpoints.
- **Made for WoW Forever.**

## Screenshots

The stats window (`/aic`), per lap type, with the Map button:

![The stats window for Org500](docs/screenshots/2-stats-window.png)

The map window, with the route and where you are:

![The map window showing Org500](docs/screenshots/3-map-window.png)

`/aic course` with TomTom: pins on the course and an arrow to the next one:

![The TomTom arrow pointing to the next Org500 pin](docs/screenshots/4-course-arrow.png)

`/aic spot` lists the courses in your city, each with [Mark path] and [Calibrate] links:

![The /aic spot list for Orgrimmar](docs/screenshots/5-spot-list.png)

`/aic demo` walks you through every feature on made-up laps, here the lap types in the stats window:

![The demo tour at step 2 of 9, beside the stats window](docs/screenshots/6-demo-tour.png)

## Features

- **Fully automatic:** just start running. Laps are detected from your position, in either direction.
- **Lap types:** each Org500 lap is typed Inner, Middle or Outer by the band of the roof you ran.
- **Mixed laps:** a lap that wanders between bands counts as the tightest band it spent real time in, and the Mixed column shows how many there were.
- **Clean counting:** stepping on the center stone or leaving the roof voids the lap in progress.
- **Stats for every window:** Session, Today, 7 days, 30 days and All time.
- **Laps per hour:** one rate uses all your time online, and a second only counts time on a map with a track.
- **Every character:** view this character, all characters, a server or ruleset, a faction or any single character.
- **16 named lap spots:** the Org500 roof plus 15 more across the major cities, including Fountain Derby and Forge 1000.
- **A map of every spot:** see each route in game with `/aic map`, with your position on it, or in the [map gallery](docs/MAPS.md).
- **Course pins:** `/aic test <id>` pins a course on the world map, and on the minimap too with TomTom, so you can follow it while you run. `/aic course` pins the course you last started and adds a TomTom arrow that leads you round it.
- **Silent by default:** no overlay and no chat spam. The optional HUD and lap messages are one command away.
- **Your own tracks:** calibrate any loop in the game, in a few commands.
- **A demo tour:** `/aic demo` shows every feature in the real windows, with made-up laps marked DEMO. Nothing is saved or sent while it runs.
- **What's new:** after an update, a small popup shows what changed; `/aic whatsnew` shows it again.

## Supported clients

| Client | Folder | Interface | Org500 preset |
| --- | --- | --- | --- |
| WoW Forever | `AzerothIdleCup-Forever` | 16001 | Borrowed from Classic Era as an estimate |

Classic Era isn't supported yet. It may come in a later version.

## Installation

1. Copy the `AzerothIdleCup-Forever` folder into `World of Warcraft/_forever_/Interface/AddOns/`, so you end up with `Interface/AddOns/AzerothIdleCup-Forever/AzerothIdleCup-Forever.toc`.
2. Restart the game, or type `/reload` if it's already running.
3. If it shows as out of date, tick **Load out of date AddOns** on the character screen.

## Quick start

1. Go to the Orgrimmar bank roof on a Horde character.
2. Run laps. That's it.
3. Type `/aic` to see your stats.

New here? Type `/aic demo` for a two-minute tour of every feature, with made-up laps.

Click the buttons at the top of the stats window to pick the characters and lap spot from a dropdown.
- **Characters:** grouped by ruleset (PvE or PvP), then by faction when a group has both. Every level has an "All ... Characters" choice.
- **Lap spots:** grouped by city.

## Lap spots

Type `/aic spot` to see the spots in the city you're in and whether each one is ready. Org500's rings were measured in game on Classic Era, and Grommash Dash, Fountain Derby and Bank Fountain on WoW Forever. The other spots run on **estimates** built from their routes, so laps may or may not count until you calibrate the spot with `/aic spot <id>`. The [map gallery](docs/MAPS.md) shows them all, with where each one runs and what counts as a lap there. In game, `/aic spot` describes each one, with a [Mark path] link you can click to pin it on the map, and `/aic map <id>` shows one.

The routes are traced from the game's own minimap tiles, the patrol paths of city guards and the positions of city NPCs, so they follow the real streets and rooms. WoW Forever gets its own copy: its Stormwind map includes the harbor, so the Stormwind routes are converted to Forever's map.

| City | Spot | Id | Style | Map |
| --- | --- | --- | --- | --- |
| Orgrimmar | **Org500** | `org-roof` | Ring: Inner, Middle, Outer | [Map](docs/maps/org-roof.svg) |
| Orgrimmar | Grommash Dash | `org-hold` | Loop | [Map](docs/maps/org-hold.svg) |
| Orgrimmar | Strength Circuit | `org-strength` | Loop | [Map](docs/maps/org-strength.svg) |
| Undercity | Undercity Derby | `uc-derby` | Ring: Inner Track, Outer Track | [Map](docs/maps/uc-derby.svg) |
| Undercity | Sewer Dash | `uc-sewer` | Loop | [Map](docs/maps/uc-sewer.svg) |
| Undercity | Sludge Circuit | `uc-canal` | Loop | [Map](docs/maps/uc-canal.svg) |
| Thunder Bluff | Spirit Rise Dash | `tb-spirit` | Loop | [Map](docs/maps/tb-spirit.svg) |
| Thunder Bluff | Elder Rise Derby | `tb-elder` | Loop | [Map](docs/maps/tb-elder.svg) |
| Stormwind | Fountain Derby | `sw-fountain` | Ring: Inner, Middle, Outer (measured) | [Map](docs/maps/sw-fountain.svg) |
| Stormwind | Bank Fountain | `sw-bank` | Ring: Close, Wide (measured) | [Map](docs/maps/sw-bank.svg) |
| Ironforge | Forge 1000 | `if-forge` | Ring | [Map](docs/maps/if-forge.svg) |
| Ironforge | Tinker Dash | `if-tinker` | Loop | [Map](docs/maps/if-tinker.svg) |
| Ironforge | Military Ward Dash | `if-military` | Loop | [Map](docs/maps/if-military.svg) |
| Ironforge | Mystic Ward Circuit | `if-mystic` | Loop | [Map](docs/maps/if-mystic.svg) |
| Darnassus | Moon Temple Circuit | `dar-temple` | Loop | [Map](docs/maps/dar-temple.svg) |
| Darnassus | Temple Gardens Dash | `dar-gardens` | Loop | [Map](docs/maps/dar-gardens.svg) |

- **Ring** spots count 360 degrees of travel around a center point and type each lap by band.
- **Loop** spots count checkpoints visited in order.
- Spots only activate for their own faction.

## Slash commands

`/aic`, `/idlecup` and `/org500` all do the same thing.

### General

| Command | What it does |
| --- | --- |
| `/aic` | Open the stats window |
| `/aic settings` (or `/aic options`) | List your settings, each with the command that changes it |
| `/aic log off|basic|verbose` | How much the addon logs to chat. Off by default (your choice is kept across updates); basic adds routine lines (a course started, the login summary); verbose adds detail for chasing a problem. Lap messages (`/aic chat`), warnings and replies to your commands always show |
| `/aic demo` | A two-minute tour of every feature, with made-up characters and laps marked DEMO. `/aic demo next`, `back`, `off` and `list`, or the buttons on the tour panel. Lap counting pauses and nothing is saved during it |
| `/aic whatsnew` | Show what's new in this version again |
| `/aic help` (or `/aic ?`) | List the commands in game. A mistyped command says so in one line and points here |
| `/aic hud` | Toggle the on-screen HUD (shift-drag to move, right-click to open stats). The Show HUD / Hide HUD button in the stats window does the same |
| `/aic chat` | Toggle lap-complete messages |
| `/aic minzone <0-50>` | Set the percent of a lap a band needs to count toward its type (default 10) |
| `/aic debug` | Show position info for troubleshooting |
| `/aic compare` | **Alpha, not tested with other players yet.** Your laps today, over 7 days and all time (whole account, and this character), next to your friends', party's and target's, if they run the addon too. Offline friends show what they had when you last saw them. Only lap counts are shared, and only with players who ask; `/aic compare share off` stops it. The Compare button in the stats window does the same |
| `/aic selftest` | Check the addon works on this client: maps, courses, and a simulated lap of each. If something seems off, run it and include the result in a bug report. The Self-test button in the stats window does the same |
| `/aic wipe confirm` | Delete **all** lap history for every character (tracks are kept) |

### Spots and tracks

| Command | What it does |
| --- | --- |
| `/aic map` | Open the map window at the spot you're standing in, or else the last one you had open |
| `/aic map <id>` | Open one spot's map |
| `/aic test <id>` | Pin a course on the world map, numbered in lap order. With [TomTom](https://www.curseforge.com/wow/addons/tomtom) installed, the pins also show on the minimap |
| `/aic test clear` | Remove the course pins. The Clear pins button in the map window and the [Clear] link after the pinning message do the same |
| `/aic course` | Pin the course you most recently started, or else the one you're standing in. With TomTom, an arrow points to the next pin and moves on as you reach each one. The Pin course button in the map window does the same |
| `/aic course clear` | Remove the course pins and arrow (or click Clear pins in the map window, or [Clear] in chat) |
| `/aic spot` | List the spots in the city you're in and whether each is calibrated or estimated. The Spots button in the stats window does the same |
| `/aic spot <city>` | List another city's spots, like `/aic spot stormwind` |
| `/aic estimates [on\|off]` | Turn the guessed tracks on or off (on by default) |
| `/aic spot all` | List every city's spots |
| `/aic spot <id>` | Walk through calibrating a spot. The [Calibrate] link beside each spot in `/aic spot` does the same |
| `/aic track list` | List your tracks. The [Your tracks] link at the end of `/aic spot` does the same |
| `/aic track radius <name> <yards>` | Change a checkpoint track's radius |
| `/aic track export <name>` | Open a copyable preset line. The [Export] link after each track in the list does the same |
| `/aic track delete <name>` | Delete a track. The [Delete] link after each track in the list asks first, then [Yes, delete] deletes it |

### Calibrating your own track

| Command | What it does |
| --- | --- |
| `/aic ring new <name> [horde\|alliance\|both]` | Start a ring track |
| `/aic ring center` | Set the center where you're standing |
| `/aic ring mark <stone\|inner\|middle\|outer>` | Mark a boundary point where you're standing |
| `/aic ring undo` \| `status` \| `done` \| `cancel` | Remove the last mark, check progress, finish or cancel |
| `/aic track new <name> [horde\|alliance\|both]` | Start a checkpoint loop |
| `/aic track add` | Add a checkpoint where you're standing (at least 3) |
| `/aic track undo` \| `done` \| `cancel` | Remove the last checkpoint, finish or cancel |

## FAQ

**Why isn't anything showing on screen?**
Azeroth Idle Cup is silent by default. Type `/aic` for your stats, or `/aic hud` for the overlay.

**My lap didn't count.**
Stepping on the stone or leaving the roof voids the lap in progress. On a checkpoint loop, skipping a point or turning around restarts the lap, and an unfinished lap resets after 2 minutes. `/aic debug` shows where the addon thinks you are.

**What is a mixed lap?**
A full lap that crossed between bands. It counts as the tightest band that made up at least 10% of the lap, and also adds one to the Mixed column. Raise `/aic minzone` if brief wobbles are marking laps as mixed.

**Why is my laps per hour so low?**
**Laps/hr** counts all your time online, including questing and being AFK. **Laps/hr (zone)** only counts time on a map with a track.

**Are week and month calendar periods?**
No, they're rolling 7 and 30 days. Session runs from login and survives `/reload`.

**Why doesn't a lap count on an estimated spot?**
Its position is a guess. Circling the middle of the route usually works if the guess is within about 20 yards, and small routes are the least reliable. Calibrate the spot with `/aic spot <id>` and it will use your real route from then on.

**Do laps inside the bank count?**
They can. The game's position data has no height, so running in circles directly under the roof looks the same as running on it.

**`/aic` opens a different addon.**
Another addon is using the same command. Use `/idlecup` instead.

## Known issues

- Most spots are estimates traced from the map, not measured. Every spot in this version counted a lap in game, but an estimate can count a lap you cut short or miss one you ran very wide. Calibrate a spot with `/aic spot <id>` to make it exact. Org500, Grommash Dash, Fountain Derby and Bank Fountain are measured.
- On WoW Forever, Org500 uses the Classic Era measurement of the roof, which assumes the roof is the same.
- `/aic compare` is alpha: it hasn't been tested with other players yet, so treat its numbers as a preview.
- Without TomTom, `/aic course` and `/aic test` don't show their pins on the world map on WoW Forever. They still say which course is pinned. Install TomTom to see the pins and get the arrow.

<!-- feature-status:start -->
## Feature status

### Released

- **Track links in chat:** [Your tracks] at the end of `/aic spot` lists your tracks (like `/aic track list`), and each track in the list has [Export] and [Delete] (like `/aic track export` and `delete`). [Delete] asks first.
- **Self-test button** in the stats window: the same checks as `/aic selftest`.
- **Pin course button** in the map window, beside Previous: the same as `/aic course`.
- **Help:** `/aic help` (or `/aic ?`) lists the commands. A mistyped command now says "Unknown command ... /aic help lists them" in one line instead of printing the whole list.
- **Chat logging levels:** `/aic log off|basic|verbose` (and shown in `/aic settings`). Off by default, so the addon stays quiet, and your choice is kept across updates; basic adds routine lines such as the course you just started; verbose adds detail for chasing a problem. Lap messages (`/aic chat`), warnings and replies to your commands always show.
- **Settings list:** `/aic settings` and `/aic options` list your settings (HUD, lap messages, the lap-type threshold, estimated courses, compare sharing), each with the command that changes it. They work after `/idlecup` and `/org500` too.
- **Show HUD button** in the stats window, beside Map (Hide HUD while it's shown): the same as `/aic hud`.
- **Clear pins button and link:** two more ways to remove course pins besides `/aic test clear` and `/aic course clear`: a Clear pins button in the map window, and a [Clear] link at the end of the message that pinned them.
- **Spots button** in the stats window lists the spots in your city, like `/aic spot`.
- **Compare button** in the stats window opens the lap board, like `/aic compare` (still alpha).
- **Calibrate link:** `/aic spot` has a [Calibrate] link beside each spot's [Mark path]: it starts calibrating that spot, like `/aic spot <id>`.
- **Automatic lap counting** on 16 courses in Orgrimmar, Undercity, Thunder Bluff, Stormwind, Ironforge and Darnassus, from the Orgrimmar bank roof (Org500) to Fountain Derby. No start or stop button: it works out which line you ran from your position.
- **Lap types** on the ring courses: Org500 has Inner, Middle and Outer laps, Fountain Derby Inner, Middle and Outer, Bank Fountain Close and Wide. A lap that wanders between bands counts as the tightest one, and Mixed shows how many did.
- **Stats** per character and across your account: session, today, 7 and 30 days and all time, with laps per hour. `/aic` opens the stats window, with dropdowns for characters (by ruleset and faction) and spots (by city).
- **HUD:** a small display of today's laps and the lap you're on, shown only where there's a course.
- **Spot list and map:** `/aic spot` lists the courses in your city, with a description of each and a [Mark path] link. `/aic map` shows every route with your position on it.
- **Course pins:** `/aic test <id>` pins a course on the map, and `/aic course` pins the one you're running. With TomTom, the pins show on the minimap too and an arrow points to the next one.
- **Measure your own course** with `/aic spot <id>`: courses without a measurement run on estimates traced from the map.
- **Self-test:** `/aic selftest` checks the addon on your client, and the optional Mechanic developer addon shows the same checks.
- **Compare (alpha):** `/aic compare`, a lap board of you, your friends, your group and your target, for players who run the addon too. It hasn't been tested with other players yet.

<!-- feature-status:end -->

## More

- [Map gallery](docs/MAPS.md)
- [Changelog](CHANGELOG.md)
- [Project notes](docs/NOTES.md): design decisions, calibration data, how to add a preset, and open items
- [Publishing to CurseForge](docs/PUBLISHING.md)

### Repository layout

| Path | Contents |
| --- | --- |
| `AzerothIdleCup-Forever/` | WoW Forever addon |
| `docs/MAPS.md`, `docs/maps/` | Map gallery and one SVG per spot (generated) |
| `docs/NOTES.md` | Project notes |
| `LICENSE` | MIT license. `release.ps1` adds it to each zip |
| `install.ps1` | Installs the addon into WoW Forever |
| `release.ps1` | Builds the CurseForge zip in `dist/` |
| `docs/PUBLISHING.md` | How to publish a release to CurseForge |
| `tools/` | Map data (`spot-maps.json`) and the generator (`build-maps.ps1`) |
| `tools/verify.js` | The automated checks in one command: build checks, simulation tests, and with `--install` the install |
| `tools/sim/` | Simulation tests: the real addon in a Lua VM with stubbed game APIs |
| `tools/journal-report.js` | Reads the test journal both clients saved and lists the checklist steps it proves |
| `tools/release-check.js` | Reads `/aic selftest` (and Mechanic) results saved by both clients and says whether a build is green |

The two copies of `AzerothIdleCup.lua` are identical, so a code change needs to go in both. To change a map, edit `tools/spot-maps.json` and run `tools/build-maps.ps1`, which rewrites the SVGs, the gallery and both copies of `SpotMaps.lua`.

To run the simulation tests, install Node.js, run `npm install` once in `tools/`, then `node tools/verify.js` (or just the tests: `node tools/sim/run.js`, where each test ends with `fails=0`).

## License

Azeroth Idle Cup is released under the [MIT License](LICENSE).
