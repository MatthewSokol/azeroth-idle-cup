# Project notes

Summarized from the Claude chat where the addon was built (2026-10-30 to 2026-11-01).

## Status

- The current version is 1.1.0. 1.0.0 was the first public release, tested in game on WoW Forever.
- Only Org500 on Classic Era is calibrated and shipped as a preset. It was calibrated in game, but the 1.3.x spot code has not been run in WoW.
- Every other spot runs on an estimate built from its route.
- On WoW Forever, Org500 borrows the Classic Era measurement as an estimate until it is calibrated there.

## Decisions

- **Build, don't fork.** The closest existing addon was Lapper, but it has no time-window stats or laps per hour, and nothing listed Forever support. Nothing in the search covered the Orgrimmar roof setup either.
- **What counts as a lap.** One full 360 degrees around the center, in either direction. Stepping on the stone or leaving the roof voids the lap in progress.
- **Lap types on the roof.** The roof is a hexagon. Stone to the red triangles is Inner, red triangles to the green stars is Middle, and green stars to the hexagon edge is Outer.
- **Mixed laps.** A lap counts as the tightest zone that made up at least 10% of it, and it is also flagged as mixed if more than one zone passed that bar. `/aic minzone` changes the threshold.
- **Silent by default.** There is no HUD and there are no chat messages unless turned on with `/aic hud` or `/aic chat`. Replies to typed commands still print.
- **Time windows.** Week and month are rolling 7 and 30 days, not calendar periods. Session survives `/reload`.
- **Laps per hour.** There is an "online" figure and an "in zone" figure. "In zone" only counts time on a map with a track, so questing and AFK time dilute it less.
- **Client scope.** WoW Forever only. Classic Era support was dropped in 1.0.0 (2026-11-13) to ship one tested client; the shared Lua still has its code paths, and the `AzerothIdleCup-Classic` folder is in git history up to 6eb46fa. See BACKLOG.md. Silvermoon, Exodar and Shattrath were removed. Dalaran was removed in 1.0.0: on Forever it's an instanced dungeon map, not a city you idle in, and the game hides your position inside instances.
- **Maps.** One data file, `tools/spot-maps.json`, feeds the repo SVGs and the in-game window through `tools/build-maps.ps1`. The repo maps use simplified outlines because Blizzard's art shouldn't be redistributed; in game the addon asks the client for its own map art instead.
- **Estimated tracks.** Added on request as a stopgap until spots are calibrated. They're built at login from the map sketches, using the client's own map edges to get world coordinates, and any real track of the same name wins. Most are one-band rings, because circling a point survives position errors far better than touching exact checkpoints. Commons 500 doesn't wrap around its own middle, so it uses 20-yard checkpoints. Drag Dash is out and back: from pin A to pin B and back to A, within about 40 yards of the line between them. As a loop, its two sides were close enough that one trip up the street touched every checkpoint. It didn't work in game either (1.0.0 test pass), so it's marked `soon = true` and left out.
- **What Org500 tells us about the guesses.** It confirmed the map-to-world conversion: its world center lands at 49.4, 68.9 on the map, next to the bank. On that map 1% of the width is about 14 yards, so a 1-2% error by eye is 14-28 yards, which is why the limits are so wide.
- **Checking routes against NPCs.** In 1.6.1 every route was checked against NPC spawn positions from pfQuest's database (shagu/pfQuest, `db/units.lua`), which uses the same map coordinates. Trainers and vendors show where buildings and rooms are, and guards show walkable ground. That moved Mage Quarter Derby about 3% onto the Wizard's Sanctum, and widened Bluff 500 to the real edge of the mesa.
- **Addon name.** Org500 is now just the roof circuit that inspired the addon, and "Laps" was already taken, so it became Azeroth Idle Cup. A scan on 2026-11-01 found no addon with that name on CurseForge or WoWInterface, though Wago couldn't be searched.
- **Commands.** `/aic` is the main command. The only collision found was Avoid Ignore Confusion, a WoWInterface addon discontinued in 2010. `/idlecup` is the backup, and `/org500` stays for existing muscle memory. `/laps` and `/rooflaps` were dropped so we don't take over the Laps addon's command.
- **Saved data.** `RoofLapsDB` keeps its old name so that a renamed saved-data file loads as is. The game finds that file by addon folder name, so the upgrade steps in the README still have to rename it.
- **Route sources (1.7.0).** Each route was checked against three things, all in the same map coordinates:
  - The game's minimap tiles, which are top-down renders of the real geometry at about 2 yards per pixel (1 on Forever). They're downloaded from wago.tools and decoded locally. Undercity and Ironforge are indoors, so they have no minimap tiles.
  - City guard patrol paths from the cMaNGOS Classic database (`creature_movement_template`), which trace walkable streets. The database's world coordinates are converted to map percent with a per-city fit against pfQuest's NPC positions, accurate to about 0.05% of the map.
  - NPC spawn positions from pfQuest (shagu/pfQuest, `db/units.lua`).
  YouTube and TikTok were searched too, but ground-level clips couldn't settle questions like whether you can run behind the Cathedral, so those are left for in-game checks.
- **WoW Forever maps.** Wowhead's Forever data shows Forever uses the Classic Era map IDs (1453 to 1458). Its city maps match Classic except Stormwind, which now includes the harbor. Twelve NPCs that appear on both clients give a fit of x' = 0.777x + 19.4, y' = 0.773y + 24.7, good to 0.4%. Forever's Dalaran (dropped in 1.0.0) had its own rotated fit onto the Alterac Mountains map, but the city itself turned out to be an instanced map. `foreverTransform` in `spot-maps.json` holds the Stormwind fit, and `build-maps.ps1` writes a separate `SpotMaps.lua` for each client.
- **Spot names.** These follow the "x Derby", "x Dash", "x Circuit" and "x NNN" pattern.

- **The 200-local limit.** `AzerothIdleCup.lua` is one chunk, and Lua (5.1 in the game, 5.3 in the tests) allows 200 locals in a chunk; it was at the limit until the command, menu, window and self-test helpers moved onto `ns` (168 of 200 after that). Put new functions on the `ns` table (`ns.ToggleHUD = function ...`) instead of new top-level `local`s. `node tools/locals-headroom.js` reports the count, and `verify.js` fails the build below 20 to spare; past 200 the game would refuse to load the file.

- **Chat logging levels (wow-mod-dev ui.md §5).** `ns.Log(level, msg)`; only an explicit `/aic log` choice is saved (`settings.chatLog`). Off by default on every build, and a saved choice is never changed. `install.ps1` stamps `## X-Dev-Build: <git describe>` into the installed .toc (`verify.js` ignores that line); a one-time upgrade (`settings.chatLogUpgraded`) saves basic for a dev install that already had data, so the developer's game keeps the level it ran at. Classification: the lap message stays a feature behind its own `/aic chat` switch (an opt-in a player chose, not a log line); "Started <course>" and the login summary are basic; the per-lap detail line and compare queries are verbose. `/aic debug` stays the one-shot position report the checklist uses, not a verbose toggle.

## Org500 calibration (Classic Era)

Map 1454, world coordinates, center at (-4373.600, 1629.800). The preset is in the list at the top of `AzerothIdleCup.lua` and only installs on the client it was calibrated on (project 2).

| Boundary | Marks | Radius (yards) |
| --- | --- | --- |
| Stone | 10 | 2.5 to 3.1 |
| Inner | 6 | 6.7 to 7.3 |
| Middle | 6 | 19.9 to 20.9 |
| Outer | 6 | 23.9 to 24.7 |

To calibrate, stand in the middle of the stone, then:

1. `/aic ring new Org500`, then `/aic ring center`
2. `/aic ring mark stone`, about 8 times around the edge of the stone
3. `/aic ring mark inner`, on each of the 6 red triangles
4. `/aic ring mark middle`, on each of the 6 green stars
5. `/aic ring mark outer`, on each of the 6 hexagon corners
6. `/aic ring done`

## Adding a preset

1. Calibrate in game, then run a few laps to confirm the types come out right.
2. Run `/aic track export <name>` and copy the line it gives you.
3. Add the line to the preset list in both copies of `AzerothIdleCup.lua`.
4. If you are replacing an existing preset, raise its `rev` so existing installs pick up the change. That overwrites any local changes to that track.

Exports are tagged by client, so Classic and Forever presets can sit in the same list.

## Spots

The full list is in the [README](../README.md#lap-spots). The geography is a best guess, apart from Org500. Sewer Dash, the Thunder Bluff rises and the Darnassus spots are the least certain, so drop any that turn out not to be runnable.

## Potential courses

Not promised to players: nothing user-facing (README, CHANGELOG, MAPS.md, the addon's own text) names them. A spot marked `soon = true` in `AzerothIdleCup.lua` keeps its route and tests but is dropped at load and gets no public map. BACKLOG.md has what each one needs.

- **Pulled from 1.0.0 (2026-11-13/14):** Drag Dash (Orgrimmar, out and back), Bluff 500 and Hunter Rise Circuit (Thunder Bluff), Cathedral Circuit, Canal Dash, Mage Quarter Derby, Trade District Dash and Old Town Circuit (Stormwind), Commons 500 (Ironforge), Terrace Dash and Enclave Derby (Darnassus).
- **Forge figure 8** (Ironforge, 2026-11-14). The Great Forge's platform has a second way round: a figure 8, one loop round the north pits and one round the south-east pit, crossing in the middle. Sketched by the player on a minimap screenshot (Forge 1000 is the plain loop). Not added: the two loops run side by side through the middle of the platform, so a route traced from a screenshot can't tell them apart reliably. It needs checkpoints marked in game.
- **Ideas with no route yet:** Merchant's Pond, round the pond near the Thunder Bluff bank and auction house (placeholder name); a log-hopping run outside the Hunter Rise main building.

## Open items

- Check the map window in game on both clients: the map art, the player dot and the route overlay.
- Grommash Dash, Cathedral Circuit and Sewer Dash may not be runnable all the way round. No reference data covers the back of Grommash Hold, the Cathedral's back or the Undercity sewers.

- Test in game on both clients. The Forever interface number (16001) matches the other addons installed on Forever, but the map APIs are unconfirmed.
- Calibrate Org500 on Forever and add its preset. Until then it borrows the Classic Era one.
- Calibrate the other spots and ship them as presets, which replaces their estimates.
- Check the estimates in game: run each spot and note which ones count. In the 1.6.1 simulation every spot still counts laps with its route 15 yards off in any of 7 directions, and no run counts a lap for another spot.
- The map API has no height, so running in circles inside the bank, directly under the roof, would count as laps. There is no guard for this.
- Two spots covering the same area would both count the same lap. Strength Circuit surrounds the Org500 roof and Commons 500 runs right beside Forge 1000, so it could overlap if Forge's outer edge is marked out at the wall. Check those first.
- Forever's new zones may add hubs worth a circuit. None are included because nothing confirms them yet.
