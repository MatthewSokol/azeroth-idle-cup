# Changelog

## 1.0.1 (2026-12-02)

### Fixed

- Internal: releases upload to CurseForge from a git tag (GitHub Actions), with checks on every push. Nothing changes in game.
- Internal: room for new code. The main file was at Lua's limit of 200 local names, where one more would stop the addon loading; helper functions moved onto the addon's namespace. No change in game.

### Changed

- `docs/curseforge-description.md`: the description to paste into CurseForge for the released 1.0.0, now with the differences section (images from the public GitHub repo).
- A shorter summary in the AddOns list and on CurseForge: "A lap counter for city circuits: counts every lap on the Orgrimmar bank roof, Fountain Derby and 14 more courses."
- The README (and the CurseForge page) opens with what makes Azeroth Idle Cup different from other lap and step counters.

### Added

- Track links in chat: [Your tracks] at the end of `/aic spot` lists your tracks (like `/aic track list`), and each track in the list has [Export] and [Delete] (like `/aic track export` and `delete`). [Delete] asks first.
- A Self-test button in the stats window: the same checks as `/aic selftest`.
- A Pin course button in the map window, beside Previous: the same as `/aic course`.
- `/aic help` (or `/aic ?`) lists the commands. A mistyped command now says "Unknown command ... /aic help lists them" in one line instead of printing the whole list.
- Chat logging levels: `/aic log off|basic|verbose` (and shown in `/aic settings`). Off by default, so the addon stays quiet, and your choice is kept across updates; basic adds routine lines such as the course you just started; verbose adds detail for chasing a problem. Lap messages (`/aic chat`), warnings and replies to your commands always show.
- `/aic settings` and `/aic options` list your settings (HUD, lap messages, the lap-type threshold, estimated courses, compare sharing), each with the command that changes it. They work after `/idlecup` and `/org500` too.
- A Show HUD / Hide HUD button in the stats window, beside Map: the same as `/aic hud`.
- Two more ways to remove course pins besides `/aic test clear` and `/aic course clear`: a Clear pins button in the map window, and a [Clear] link at the end of the message that pinned them.
- A Spots button in the stats window lists the spots in your city, like `/aic spot`.
- A Compare button in the stats window opens the lap board, like `/aic compare` (still alpha).
- `/aic spot` has a [Calibrate] link beside each spot's [Mark path]: it starts calibrating that spot, like `/aic spot <id>`.

## 1.0.0 (2026-11-14)

First public release, for WoW Forever.

- Counts laps automatically on 16 courses in Orgrimmar, Undercity, Thunder Bluff, Stormwind, Ironforge and Darnassus, from the Orgrimmar bank roof (Org500) to Fountain Derby. No start or stop button: it works out which line you ran from your position.
- Lap types on the ring courses: Org500 has Inner, Middle and Outer laps, Fountain Derby Inner, Middle and Outer, Bank Fountain Close and Wide. A lap that wanders between bands counts as the tightest one, and Mixed shows how many did.
- Stats per character and across your account: session, today, 7 and 30 days and all time, with laps per hour. `/aic` opens the stats window, with dropdowns for characters (by ruleset and faction) and spots (by city).
- A small HUD with today's laps and the lap you're on, shown only where there's a course.
- `/aic spot` lists the courses in your city, with a description of each and a [Mark path] link. `/aic map` shows every route with your position on it.
- `/aic test <id>` pins a course on the map, and `/aic course` pins the one you're running. With TomTom, the pins show on the minimap too and an arrow points to the next one.
- Measure a course yourself with `/aic spot <id>`: courses without a measurement run on estimates traced from the map.
- `/aic selftest` checks the addon on your client, and the optional Mechanic developer addon shows the same checks.
- Alpha: `/aic compare`, a lap board of you, your friends, your group and your target, for players who run the addon too. It hasn't been tested with other players yet.
