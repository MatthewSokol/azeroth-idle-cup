# Changelog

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
