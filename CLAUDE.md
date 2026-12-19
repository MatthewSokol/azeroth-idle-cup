# Azeroth Idle Cup

WoW addon that counts laps around city circuits (the Orgrimmar bank roof, Fountain Derby and so on) and keeps per-character and account-wide stats. It ships for one client:

| Folder | Client | Interface |
| --- | --- | --- |
| `AzerothIdleCup-Forever/` | WoW Forever (Classic-based, Classic uiMap IDs, characters have surnames) | 16001 |

Classic Era support was dropped in 1.0.0 (BACKLOG.md says how to bring it back). The Lua still has Classic code paths; leave them unless asked.

`README.md` documents the features and slash commands; `docs/NOTES.md` has design decisions, calibration data and open items.

## Rules

- **`SpotMaps.lua` is generated.** Edit `tools/spot-maps.json` (and the spot list at the top of `AzerothIdleCup.lua`), then run `powershell -ExecutionPolicy Bypass -File tools/build-maps.ps1`. It rewrites `SpotMaps.lua`, `docs/maps/*.svg` and `docs/MAPS.md`.
- **Don't rename the addon folders or the `RoofLapsDB` saved variable.** Lap history is stored per folder and variable name; players would lose it.
- Saved data is keyed by character: `Name Surname-Realm` (`Name-Realm` without a surname). Every stat in a day is a count, so records can be merged by adding.
- TomTom is optional. Look it up when a command runs, never at load time, and handle it being absent.
- Don't publish to CurseForge until the user says the release is ready.

## Workflow after every edit (always, without being asked)

1. **Check and install:** `node tools/verify.js --install` runs every automated stage and must end GREEN:
   - **Build:** each .toc loads every file, one version everywhere (both .tocs, README badge, NOTES, CHANGELOG), the shared Lua is identical, no Lua 5.2+ syntax, and rebuilding the maps changes nothing.
   - **Test:** `tools/sim/run.js`, the simulation tests (`npm install` once in `tools/`). They load the real addon in fengari with stubbed WoW APIs (`tools/sim/stub.lua`), a fake TomTom, a fake world map and a stand-in Mechanic. Add a check to the matching `tools/sim/test-*.lua` for every fix or feature, and confirm it fails without the change.
   - **Install:** `install.ps1` into both clients, then every installed file compared with the repo. It lists old files to delete from the installed folders by hand.
   - Fengari is Lua 5.3 and the game is 5.1, so code that passes the tests can still fail in game. Don't use 5.2+ features (`goto`, `//`, bitwise operators), and use the file's `atan2` local rather than `math.atan2`, which 5.3 lacks.
2. **Commit** on a feature/fix branch (never `main`), push, and open a PR or add to the open one. Commits get neutral timestamps from a hook; never merge with GitHub's merge button (see the global instructions).
3. **Don't merge** until the user has tested in game and says it's good.
4. **End with "How to test":** `/reload`, then concrete in-game steps and what should happen. `/aic debug` prints the map, position and each course's status where you stand.

## Mechanic (optional developer tool)

[Mechanic](https://github.com/Falkicon/Mechanic) is an in-game development hub (`!Mechanic` + `Mechanic` in AddOns). It runs on WoW Forever only, not Classic Era. AIC uses it when it's there and never needs it:

- **Never a dependency, never embedded.** Players won't have it, and MechanicLib is GPL-3.0 while AIC is MIT. The .toc files only list `## OptionalDeps: !Mechanic` for load order. Reach it with `MechanicLib()` (LibStub, silent), which returns nil without it.
- At login AIC registers with Mechanic: its **Tests** tab runs the same checks as `/aic selftest`, and its **Console** shows AIC's debug log.
- **Test journal:** `Journal(ev, fields)` saves in-game events that prove checklist steps (laps, self-test runs, Mechanic runs, [Mark path] clicks) to `RoofLapsDB.journal`, with the version and time. `node tools/journal-report.js` maps them to checklist step ids (its `LAPS` table): add a mapping there when a checklist step can be proven by an event. No character names in entries.
- Log diagnostic events with `DebugLog(msg, category)` (laps, courses started, logins, self-test runs), not `Print`, which is for players. Categories are MechanicLib's: `CORE`, `LOAD`, `TRIGGER`, `VALIDATION`...
- Mechanic's desktop half (the `mech` CLI and its MCP tools) isn't installed here. Results come from saved variables instead: `node tools/release-check.js` reads them.

## Demo

`/aic demo` (`Demo.lua`) is the public demo tour (wow-mod-dev `references/demo.md`): one step per README feature, in the real windows, on made-up data. It swaps the windows' state for in-memory copies through `ns.DemoState` (RoofLapsDB itself is never replaced), pauses lap counting and time online, and `ns.DemoRefuse` in `AzerothIdleCup.lua` is the one guard: pins, compare messages, calibrating, tracks and settings changes are refused (self-test "Demo tour guard"). Every window gets a DEMO marker through `ns.DemoMark`; `/aic demo shots` hides it, on dev builds only (`DemoShots.lua` in the .toc's `#@do-not-package@` block; `release.ps1` leaves it out and `check-zip.js` fails if it ships). A loading screen or logging out ends the tour. A feature added later gets its step in `STEPS`.

Every listing screenshot can be staged with `/aic demo <step>` plus `/aic demo shots` on a dev build, on any character (the arrow shot needs you in the showcase course's city to point somewhere useful).

| Step | What it shows | Screenshot |
| --- | --- | --- |
| `laps` | The HUD with today's laps and a lap 62% round, Middle band | 1-running-org500 |
| `types` | The stats window for Org500 (Fountain Derby for the Alliance): Inner, Middle, Outer, Mixed; with the tour panel beside it | 2-stats-window (End tour first, or drag the panel off), 6-demo-tour |
| `stats` | The same window: Session to All time, Laps/hr and Laps/hr (zone) | 2-stats-window |
| `chars` | All characters together (three made-up ones on Testrealm) | |
| `spots` | `/aic spot` for Orgrimmar (Stormwind for the Alliance) in chat | 5-spot-list |
| `map` | The map window at the showcase course | 3-map-window |
| `pins` | The showcase course pinned on the world map and, with TomTom, the minimap and arrow (unsaved waypoints, removed when the tour ends); the player's own Pin course stays refused | 4-course-arrow (stand in that city) |
| `quiet` | An example lap message; `/aic hud`, `/aic chat`, `/aic settings` | |
| `tracks` | Explained only: calibrating and making your own course; how to start for real | |

The What's new popup (`WhatsNew.lua`, wow-mod-dev `references/whats-new.md`): add a version's highlights to `ns.WhatsNew` when its version is made, from its `### Added`/`### Changed` bullets; a fix-only version adds none. `RoofLapsDB.lastSeenVersion` is saved when it closes.

## Release pipeline

Run it like CI/CD: each stage is a gate, a code change sends the build back through the automated stages, and nothing ships unless the gates are green on the same build. The checklist page (test plan artifact) follows the same stages.

When the user says they're ready to release:

1. **Lessons.** Apply what earlier releases of the user's mods taught: Waterboy Reimagined's `RELEASING.md` and the memory notes. Say which lessons apply and fix gaps before testing.
2. **Task list.** Update the checklist page for this release: every city and course on both clients, plus anything new. Untick steps whose behaviour changed, and put the build under test (commit) at the top.
3. **Automated stages.** `node tools/verify.js --install` is GREEN (build, test, install).
4. **In-game stages.** The wow-mod-dev skill's `wow-env.js` does the file work while the game is closed (snapshot, clean-install and no-Mechanic profiles, a watcher that runs `journal-report.js --save`, restores and reinstalls when the game exits). Then tick the steps the journal proves on the checklist page.
   WoW Forever: smoke (restart, clean install, without Mechanic, `/aic selftest`, on Forever Mechanic's `/mech tests` then **Run all**), then acceptance (every course). Then `/reload` so it's all saved.
5. **Gate.** `node tools/release-check.js` is GREEN: the installed copy is the repo's code, every client's self-test passed on it, no Lua errors from AIC in BugGrabber since it was installed, and Mechanic's tests ran and passed on it. "To check" lines are warnings to judge. Any fix goes back to step 3, and the smoke steps and the steps it touches are redone.
6. **Deploy.** Merge (fast-forward, neutral timestamps), date the CHANGELOG entry, `node tools/verify.js --release` is GREEN, lightweight tag `v<version>` (annotated tags record the real time) and push it, `release.ps1`, install from the zips once, then `docs/PUBLISHING.md` for CurseForge and any other site the user picks (Wago, WoWInterface).

## Release

1. Bump `## Version:` in both `.toc` files, the README version badge and `docs/NOTES.md`, and give the version a dated section in `CHANGELOG.md`. `verify.js` checks they agree.
2. Merge to `main`, then build from a clean checkout: `powershell -ExecutionPolicy Bypass -File ./release.ps1`. It writes `dist/AzerothIdleCup-Forever-<version>.zip`, with LICENSE included and entries dated 00:00.
3. Upload each zip to CurseForge tagged for its own client only. `docs/PUBLISHING.md` has the details.
