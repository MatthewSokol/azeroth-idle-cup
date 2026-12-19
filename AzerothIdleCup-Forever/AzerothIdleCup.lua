--[[
  Azeroth Idle Cup
  Automatic lap counter, built for the Orgrimmar bank roof.

  Two kinds of track:
  - "rings": a center point plus boundary rings around it (center stone, inner / middle / outer zones).
             A lap = 360 degrees of travel around the center without touching the stone or leaving the roof.
             Each lap is typed Inner / Middle / Outer. A lap that wanders between zones is "mixed" and is
             counted as the tightest zone that made up a meaningful part of it.
  - "polygon": a ring of checkpoints (generic loop, e.g. for another faction's spot).

  Stats are saved account-wide (RoofLapsDB, named before the addon was renamed from Org500), bucketed per character per day.
]]

local ADDON, ns = ...

local DEFAULT_RADIUS = 5      -- yards, polygon checkpoints
local DEFAULT_MINZONE = 10    -- percent of a lap a zone needs to count as "traveled"
local TICK = 0.1              -- seconds between position checks
local TIME_TICK = 5           -- seconds between logged-in-time updates
local ESTIMATE_SLACK = 20     -- yards, the least room on each side of a sketched route
local CHECKPOINT_SIDE = 35    -- yards to either side of a sketched street that its checkpoints still cover
local CHECKPOINT_STEP = 20    -- yards between the checkpoints of a sketched street
local CHECKPOINT_SKIP = 3     -- checkpoints of a sketched street you can miss in a row (60 yards), cutting a bend
local STALE_SECS = 120        -- polygon: abandon a half-finished lap after this long
local TWO_PI = 2 * math.pi
local atan2 = math.atan2 or math.atan
local ZONE_NAMES = { [1] = "Inner", [2] = "Middle", [3] = "Outer" }
local BOUNDS = { "stone", "inner", "middle", "outer" } -- each name = the OUTER edge of that thing
-- A ring track has 1, 2 or 3 lap bands. "stone" is always the inner edge of the lap area (the obstacle or
-- empty middle you run around) and "outer" its outer limit; "inner" / "middle" are the lines between bands.
local BOUND_SETS = {
  [1] = { "stone", "outer" },
  [2] = { "stone", "inner", "outer" },
  [3] = { "stone", "inner", "middle", "outer" },
}
local function BoundKeys(track) return BOUND_SETS[track.bands or 3] or BOUND_SETS[3] end
local function BandName(track, z)
  return (track.bandNames and track.bandNames[z]) or ZONE_NAMES[z] or tostring(z)
end

-- Preset tracks, installed automatically on first load.
-- To add one: calibrate in game, run "/aic track export <name>", and paste the result inside this table.
-- Each export is tied to the client it was made on (project = WOW_PROJECT_ID) and only installs there,
-- so Classic and WoW Forever presets can sit side by side.
-- Bump "rev" whenever the data changes so existing installs pick up the update.
local PRESET_TRACKS = {
  -- Orgrimmar bank roof, Classic Era (WOW_PROJECT_ID 2). World coordinates, calibrated in game.
  { name = "Org500", kind = "rings", project = 2, faction = "Horde", mapID = 1454, space = "world", rev = 1, center = {-4373.600, 1629.800}, bounds = { stone={{ang=-2.5050, r=2.86}, {ang=-1.9891, r=2.95}, {ang=-1.5351, r=2.80}, {ang=-0.7855, r=2.55}, {ang=0.0400, r=2.50}, {ang=0.8408, r=2.55}, {ang=1.6856, r=2.62}, {ang=1.7234, r=2.63}, {ang=2.2404, r=3.06}, {ang=2.9305, r=2.86}}, inner={{ang=-2.4817, r=7.34}, {ang=-1.4586, r=7.14}, {ang=-0.3971, r=6.72}, {ang=0.6494, r=6.78}, {ang=1.7005, r=6.96}, {ang=2.7611, r=7.00}}, middle={{ang=-2.5124, r=20.90}, {ang=-1.4677, r=20.41}, {ang=-0.4233, r=19.96}, {ang=0.6325, r=19.96}, {ang=1.6920, r=19.85}, {ang=2.7317, r=20.83}}, outer={{ang=-2.5005, r=24.58}, {ang=-1.4610, r=24.65}, {ang=-0.4124, r=24.45}, {ang=0.6402, r=23.94}, {ang=1.6860, r=24.36}, {ang=2.7383, r=24.46}} } },
  -- Grommash Hold, measured in game on WoW Forever (8 points round the outside). No project: Orgrimmar has the same
  -- world coordinates on both clients, so Classic Era gets it too.
  { name = "Grommash Dash", kind = "checkpoints", faction = "Horde", mapID = 1454, space = "world", rev = 1, radius = 6, points = { {-4163.3, 1929.1}, {-4153.4, 1938.1}, {-4140.2, 1937.2}, {-4130.7, 1927.7}, {-4132.2, 1913.3}, {-4142.6, 1904.4}, {-4156.2, 1905.6}, {-4164.4, 1916.1} } },
  -- The fountain outside the Stormwind bank, measured in game on WoW Forever (2026-11-13), center not stood on.
-- Smoothed to circles at the rounded average radii (the marks left gaps): fountain edge 2, Close/Wide 5.5, outer 11.5 yd.
  { name = "Bank Fountain", kind = "rings", faction = "Alliance", mapID = 1453, space = "world", rev = 2, bands = 2, bandNames = {"Close", "Wide"}, center = {649.0, -8859.6}, bounds = { stone={{ang=-2.7489, r=2}, {ang=-2.3562, r=2}, {ang=-1.9635, r=2}, {ang=-1.5708, r=2}, {ang=-1.1781, r=2}, {ang=-0.7854, r=2}, {ang=-0.3927, r=2}, {ang=0.0000, r=2}, {ang=0.3927, r=2}, {ang=0.7854, r=2}, {ang=1.1781, r=2}, {ang=1.5708, r=2}, {ang=1.9635, r=2}, {ang=2.3562, r=2}, {ang=2.7489, r=2}, {ang=3.1416, r=2}}, inner={{ang=-2.7489, r=5.5}, {ang=-2.3562, r=5.5}, {ang=-1.9635, r=5.5}, {ang=-1.5708, r=5.5}, {ang=-1.1781, r=5.5}, {ang=-0.7854, r=5.5}, {ang=-0.3927, r=5.5}, {ang=0.0000, r=5.5}, {ang=0.3927, r=5.5}, {ang=0.7854, r=5.5}, {ang=1.1781, r=5.5}, {ang=1.5708, r=5.5}, {ang=1.9635, r=5.5}, {ang=2.3562, r=5.5}, {ang=2.7489, r=5.5}, {ang=3.1416, r=5.5}}, outer={{ang=-2.7489, r=11.5}, {ang=-2.3562, r=11.5}, {ang=-1.9635, r=11.5}, {ang=-1.5708, r=11.5}, {ang=-1.1781, r=11.5}, {ang=-0.7854, r=11.5}, {ang=-0.3927, r=11.5}, {ang=0.0000, r=11.5}, {ang=0.3927, r=11.5}, {ang=0.7854, r=11.5}, {ang=1.1781, r=11.5}, {ang=1.5708, r=11.5}, {ang=1.9635, r=11.5}, {ang=2.3562, r=11.5}, {ang=2.7489, r=11.5}, {ang=3.1416, r=11.5}} } },
  -- The Cathedral Square fountain, measured in game on WoW Forever (2026-11-14) and smoothed to circles at the
  -- rounded average radii: basin 2, Inner/Middle 7.5, Middle/Outer 18.5, outer 42.5 yd.
  { name = "Fountain Derby", kind = "rings", faction = "Alliance", mapID = 1453, space = "world", rev = 1, bands = 3, bandNames = {"Inner", "Middle", "Outer"}, center = {763.6, -8636.5}, bounds = { stone={{ang=-2.7489, r=2}, {ang=-2.3562, r=2}, {ang=-1.9635, r=2}, {ang=-1.5708, r=2}, {ang=-1.1781, r=2}, {ang=-0.7854, r=2}, {ang=-0.3927, r=2}, {ang=0.0000, r=2}, {ang=0.3927, r=2}, {ang=0.7854, r=2}, {ang=1.1781, r=2}, {ang=1.5708, r=2}, {ang=1.9635, r=2}, {ang=2.3562, r=2}, {ang=2.7489, r=2}, {ang=3.1416, r=2}}, inner={{ang=-2.7489, r=7.5}, {ang=-2.3562, r=7.5}, {ang=-1.9635, r=7.5}, {ang=-1.5708, r=7.5}, {ang=-1.1781, r=7.5}, {ang=-0.7854, r=7.5}, {ang=-0.3927, r=7.5}, {ang=0.0000, r=7.5}, {ang=0.3927, r=7.5}, {ang=0.7854, r=7.5}, {ang=1.1781, r=7.5}, {ang=1.5708, r=7.5}, {ang=1.9635, r=7.5}, {ang=2.3562, r=7.5}, {ang=2.7489, r=7.5}, {ang=3.1416, r=7.5}}, middle={{ang=-2.7489, r=18.5}, {ang=-2.3562, r=18.5}, {ang=-1.9635, r=18.5}, {ang=-1.5708, r=18.5}, {ang=-1.1781, r=18.5}, {ang=-0.7854, r=18.5}, {ang=-0.3927, r=18.5}, {ang=0.0000, r=18.5}, {ang=0.3927, r=18.5}, {ang=0.7854, r=18.5}, {ang=1.1781, r=18.5}, {ang=1.5708, r=18.5}, {ang=1.9635, r=18.5}, {ang=2.3562, r=18.5}, {ang=2.7489, r=18.5}, {ang=3.1416, r=18.5}}, outer={{ang=-2.7489, r=42.5}, {ang=-2.3562, r=42.5}, {ang=-1.9635, r=42.5}, {ang=-1.5708, r=42.5}, {ang=-1.1781, r=42.5}, {ang=-0.7854, r=42.5}, {ang=-0.3927, r=42.5}, {ang=0.0000, r=42.5}, {ang=0.3927, r=42.5}, {ang=0.7854, r=42.5}, {ang=1.1781, r=42.5}, {ang=1.5708, r=42.5}, {ang=1.9635, r=42.5}, {ang=2.3562, r=42.5}, {ang=2.7489, r=42.5}, {ang=3.1416, r=42.5}} } },
}

-- Built-in lap spots for Classic Era and WoW Forever. Names, detection style and band layouts are defined
-- here, but NOT measured coordinates: those have to be calibrated in game (/aic spot <id>), then exported
-- and shipped as presets above. Until then, spots run on estimates from the map sketches.
--   kind "rings":       a center point with 1-3 lap bands around it (a lap = 360 degrees around the center)
--   kind "checkpoints": a loop of 3+ checkpoints visited in order
--   kind "outback":     out and back along a street, from pin A to pin B and back to A
--   soon = true:        not shipped yet (in 1.0.0: Drag Dash, Bluff 500, Hunter Rise Circuit, five Stormwind courses, Commons 500, Terrace Dash and Enclave Derby).
--                       Left out of the addon entirely (no laps, pins, maps, estimates or mention) until it works in game.
--   only = "forever":   only on WoW Forever (each package's SpotMaps.lua only maps the cities its client has).
--                       No spot uses it at the moment.
-- Geography notes in "hint" are best guesses; adjust to whatever is actually runnable in game.
local SPOTS = {
  -- Horde
  { id = "org-roof", name = "Org500", city = "Orgrimmar", faction = "Horde", kind = "rings", bands = 3,
    bandNames = { "Inner", "Middle", "Outer" },
    desc = "On top of the Orgrimmar bank in the Valley of Strength. Circle the round stone in the middle of the hexagonal roof. Inner runs between the stone and the red triangles, Middle out to the green stars, Outer out to the roof's corners.",
    hint = "The hexagonal bank roof. Center = the middle of the round stone. Mark the stone's edge, the 6 red-triangle spots (inner), the 6 green-star spots (middle) and the 6 hexagon corners (outer)." },
  { id = "org-hold", name = "Grommash Dash", city = "Orgrimmar", faction = "Horde", kind = "checkpoints", radius = 6,
    desc = "Round the outside of Grommash Hold, the Warchief's hall in the Valley of Wisdom on the west side of the city.",
    hint = "A loop around the outside of Grommash Hold. Pick 6 to 8 points spread around it." },
  { id = "org-drag", name = "Drag Dash", city = "Orgrimmar", faction = "Horde", kind = "outback", radius = 6, soon = true,
    desc = "The Drag, the street that climbs north out of the Valley of Strength. Run from pin A, where it leaves the valley, up the street to pin B at the top near the turn for the Valley of Honor, and back down to A, without leaving the street.",
    hint = "Out and back along The Drag. Mark A where it leaves the Valley of Strength, a few points up the middle of the street, and B at the top." },
  { id = "org-strength", name = "Strength Circuit", city = "Orgrimmar", faction = "Horde", kind = "checkpoints", radius = 6,
    desc = "Round the Valley of Strength, the square inside the main gate with the bank in the middle and the auction house on the east side.",
    hint = "A loop around the Valley of Strength, the area with the bank. Pick 6 to 8 points around it." },
  { id = "uc-derby", name = "Undercity Derby", city = "Undercity", faction = "Horde", kind = "rings", bands = 2,
    bandNames = { "Inner Track", "Outer Track" },
    desc = "The Trade Quarter, the round hall in the middle of Undercity with the bank and auction house. Inner Track hugs the central platform; Outer Track runs out by the walls.",
    hint = "Undercity's big circular hall. Center = the middle of the city; stone = the inner edge of the walkway you run; outer = the outer wall. It's huge, so mark about every 15 yards around each line." },
  { id = "uc-sewer", name = "Sewer Dash", city = "Undercity", faction = "Horde", kind = "checkpoints", radius = 6,
    desc = "The sewers off the west side of the city. The tunnel looks like a dead end, so circle the pool in the middle of it.",
    hint = "The sewer tunnel looks like a dead end, so run around the pool in the middle of it. Pick 6 points around it." },
  { id = "uc-canal", name = "Sludge Circuit", city = "Undercity", faction = "Horde", kind = "checkpoints", radius = 6,
    desc = "The ring of green sludge canals round the Trade Quarter, between it and the outer quarters (War, Magic, Rogues' and the Apothecarium). Go all the way round the city on the canal walkways.",
    hint = "A loop around the green canal ring that encircles the city. Pick 8 points around the circuit." },
  { id = "tb-mesa", name = "Bluff 500", city = "Thunder Bluff", faction = "Horde", kind = "checkpoints", radius = 6, soon = true,
    desc = "The rim of Thunder Bluff's central mesa, the main rise with the bank. Run right round its edge.",
    hint = "A loop around the edge of the central mesa. Pick 6 to 8 points around it." },
  { id = "tb-spirit", name = "Spirit Rise Dash", city = "Thunder Bluff", faction = "Horde", kind = "checkpoints", radius = 6,
    desc = "Round the edge of Spirit Rise, the rise to the north-west of the central mesa, above the Pools of Vision.",
    hint = "A loop around the edge of Spirit Rise. Pick 6 to 8 points around it." },
  { id = "tb-elder", name = "Elder Rise Derby", city = "Thunder Bluff", faction = "Horde", kind = "checkpoints", radius = 6,
    desc = "Round the edge of Elder Rise, the rise to the north-east of the central mesa.",
    hint = "A loop around Elder Rise. Pick 6 to 8 points around it." },
  { id = "tb-hunter", name = "Hunter Rise Circuit", city = "Thunder Bluff", faction = "Horde", kind = "checkpoints", radius = 6, soon = true,
    desc = "Round the edge of Hunter Rise, the rise to the south of the central mesa, where the hunter and warrior trainers are.",
    hint = "A loop around Hunter Rise. Pick 6 to 8 points around it." },
  -- Alliance
  { id = "sw-fountain", name = "Fountain Derby", city = "Stormwind City", faction = "Alliance", kind = "rings", bands = 3,
    bandNames = { "Inner", "Middle", "Outer" },
    desc = "The fountain in Cathedral Square, in front of the Cathedral of Light. Like Org500, three laps: Inner hugs the basin, Middle runs a little further out, and Outer runs wide across the square.",
    hint = "The Cathedral Square fountain. Center = the middle of the fountain (skip it if you can't stand there); stone = the basin's outer edge; inner = the line between Inner and Middle laps; middle = the line between Middle and Outer laps; outer = the farthest edge you'd run." },
  { id = "sw-bank", name = "Bank Fountain", city = "Stormwind City", faction = "Alliance", kind = "rings", bands = 2,
    bandNames = { "Close", "Wide" },
    desc = "The fountain outside the Stormwind bank in the Trade District. Close hugs the fountain; Wide runs further out round it.",
    hint = "The bank fountain. You can't stand in its middle, so skip /aic ring center; stone = the fountain's edge; inner = the line between a tight lap and a wide one; outer = the farthest edge you'd run." },
  { id = "sw-cathedral", name = "Cathedral Circuit", city = "Stormwind City", faction = "Alliance", kind = "checkpoints", radius = 6, soon = true,
    desc = "Round the outside of the Cathedral of Light, at the north end of Cathedral Square. Its back may be up against the city wall.",
    hint = "A loop around the Cathedral of Light. Pick 6 to 8 points around it." },
  { id = "sw-canal", name = "Canal Dash", city = "Stormwind City", faction = "Alliance", kind = "checkpoints", radius = 6, soon = true,
    desc = "Round the canal basin with the island in it, east of Cathedral Square, on the walkways along the water.",
    hint = "A loop along the canals. Pick 8 points around the circuit." },
  { id = "sw-mage", name = "Mage Quarter Derby", city = "Stormwind City", faction = "Alliance", kind = "rings", bands = 2, soon = true,
    bandNames = { "Close", "Wide" },
    desc = "Round the Wizard's Sanctum, the tower in the middle of the Mage Quarter in the south-west of the city. Close hugs the tower; Wide runs out across the square.",
    hint = "The Mage Quarter, around the Wizard's Sanctum. Center = the middle of the tower; stone = its outer wall; inner = the line between a tight lap and a wide one; outer = the farthest edge you'd run." },
  { id = "sw-trade", name = "Trade District Dash", city = "Stormwind City", faction = "Alliance", kind = "checkpoints", radius = 6, soon = true,
    desc = "The road round the Trade District's island of shops, the part of town with the bank and auction house.",
    hint = "A loop around the Trade District. Pick 6 to 8 points around it." },
  { id = "sw-oldtown", name = "Old Town Circuit", city = "Stormwind City", faction = "Alliance", kind = "checkpoints", radius = 6, soon = true,
    desc = "Old Town in the east of the city, near Stormwind Keep, home of SI:7 and the Pig and Whistle. Follows the city guards' patrol loop.",
    hint = "A loop around Old Town. Pick 6 to 8 points around it." },
  { id = "if-forge", name = "Forge 1000", city = "Ironforge", faction = "Alliance", kind = "rings", bands = 1,
    desc = "Round the forge platform in the Great Forge, the big round hall at the heart of Ironforge. Keep to the edge of the orange floor round the lava pits, in through the notch on its south-west side and out again.",
    hint = "Center = the middle of the forge platform; stone = a little inside the line you run (in the notch too); outer = well outside it. Mark about every 15 yards around each line." },
  { id = "if-tinker", name = "Tinker Dash", city = "Ironforge", faction = "Alliance", kind = "checkpoints", radius = 6,
    desc = "Round the middle of the square in Tinker Town, the gnomes' district on the east side, in front of the High Tinker's stage.",
    hint = "A loop round the middle of the Tinker Town square. Pick 6 to 8 points around it." },
  { id = "if-commons", name = "Commons 500", city = "Ironforge", faction = "Alliance", kind = "checkpoints", radius = 6, soon = true,
    desc = "The Commons, the long curved hall on the west side with the bank and auction house. Run its length along the outer wall from its north end to the far end, then come back along the inner side.",
    hint = "A loop around The Commons, the hall with the bank and auction house. Pick 6 to 8 points around it." },
  { id = "if-military", name = "Military Ward Dash", city = "Ironforge", faction = "Alliance", kind = "checkpoints", radius = 6,
    desc = "Round the lava pit in the middle of the Military Ward, in the south-east of Ironforge.",
    hint = "A loop round the lava pit in the Military Ward. Pick 6 to 8 points around it." },
  { id = "if-mystic", name = "Mystic Ward Circuit", city = "Ironforge", faction = "Alliance", kind = "checkpoints", radius = 6,
    desc = "Round the pool in the Mystic Ward, in the north-west of Ironforge.",
    hint = "A loop round the pool in the Mystic Ward. Pick 6 to 8 points around it." },
  { id = "dar-temple", name = "Moon Temple Circuit", city = "Darnassus", faction = "Alliance", kind = "checkpoints", radius = 6,
    desc = "Inside the Temple of the Moon in the south of the city, round the moonwell in the middle.",
    hint = "A loop around the Temple of the Moon. Pick 6 to 8 points around it." },
  { id = "dar-terrace", name = "Terrace Dash", city = "Darnassus", faction = "Alliance", kind = "checkpoints", radius = 6, soon = true,
    desc = "Round the Warrior's Terrace on the east side of the city.",
    hint = "A loop around the Warrior's Terrace. Pick 6 to 8 points around it." },
  { id = "dar-enclave", name = "Enclave Derby", city = "Darnassus", faction = "Alliance", kind = "checkpoints", radius = 6, soon = true,
    desc = "Round the Cenarion Enclave, the druids' grove in the north-west.",
    hint = "A loop around the Cenarion Enclave. Pick 6 to 8 points around it." },
  { id = "dar-gardens", name = "Temple Gardens Dash", city = "Darnassus", faction = "Alliance", kind = "checkpoints", radius = 6,
    desc = "Round the island in the Temple Gardens, west of the city centre, on the paths circling the water.",
    hint = "A loop around the Temple Gardens. Pick 6 to 8 points around it." },
  -- No Dalaran: on WoW Forever it's an instanced dungeon map, not a city you idle in, and the game hides your
  -- position inside instances. Its two spots were removed in 1.0.0.
}

-- Unshipped spots (soon = true) are dropped here, so nothing else sees them and players aren't promised them.
-- ns.withSoon keeps them in: the simulation tests set it so their code stays tested until they ship.
for i = #SPOTS, 1, -1 do
  if SPOTS[i].soon and not ns.withSoon then table.remove(SPOTS, i) end
end

local db, char, charKey
local myFaction
local pending                 -- polygon track being calibrated
local pendingRing             -- ring track being calibrated
local trackState = {}         -- per-track runtime lap state (not saved)
local currentMap
local inZone = false          -- true when the current map has an active track for this character
local lastTimeStamp
local hudClock = 0

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

local function Print(msg)
  print("|cff33ccffAzeroth Idle Cup:|r " .. tostring(msg))
end

-- The one guard for the demo tour (Demo.lua): while it runs, everything that acts outside the addon's own windows
-- (addon messages to other players, TomTom waypoints, map pins) or would change saved data (settings, tracks, wipe)
-- is refused where it starts, by asking this. Returns true when it refused.
ns.DemoRefuse = function()
  if not ns.demo then return false end
  if not ns.demoQuiet then Print("Not during the demo tour: /aic demo off ends it.") end
  return true
end

-- Mechanic (a developer's addon, github.com/Falkicon/Mechanic) is optional: when it's installed, its
-- MechanicLib is in LibStub and we report to it; otherwise none of this does anything. We never embed it.
local function MechanicLib()
  local ok, lib = pcall(function() return type(LibStub) == "table" and LibStub("MechanicLib-1.0", true) end)
  if ok and type(lib) == "table" then return lib end
end

-- What the addon did recently (laps, courses started, estimates built), newest last. /aic selftest and
-- Mechanic's Console show it; it isn't saved by us.
local debugLog = {}
local DEBUG_LOG_MAX = 100
-- Chat logging: off, basic or verbose. It limits logging only: features (lap messages, if /aic chat is on),
-- warnings and replies to typed commands always print. Routine lines are "basic", debugging detail "verbose";
-- everything still goes to the debug log and Mechanic. Off unless the player chose a level; a saved choice is never
-- changed. IsDevBuild (install.ps1 stamps X-Dev-Build) is only for the one-time upgrade at load.
ns.LOG_LEVELS = { off = 0, basic = 1, verbose = 2 }
ns.IsDevBuild = function()
  local get = (type(C_AddOns) == "table" and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  if type(get) ~= "function" then return false end
  local dev = get(ADDON, "X-Dev-Build")
  if type(dev) == "string" and dev ~= "" then return true end
  local v = get(ADDON, "Version")
  return type(v) == "string" and (v == "dev" or v:find("@project%-version@") ~= nil or v:find("%-g%x+") ~= nil or v:find("dirty", 1, true) ~= nil)
end
ns.ChatLevel = function()
  local saved = RoofLapsDB and RoofLapsDB.settings and RoofLapsDB.settings.chatLog
  if ns.LOG_LEVELS[saved] then return saved end
  return "off"
end
ns.Log = function(level, msg)
  if ns.LOG_LEVELS[ns.ChatLevel()] >= (ns.LOG_LEVELS[level] or 2) then Print(msg) end
end

local function DebugLog(msg, category, chat)
  if chat then ns.Log(chat, msg) end
  debugLog[#debugLog + 1] = date("%H:%M:%S") .. " " .. msg
  if #debugLog > DEBUG_LOG_MAX then table.remove(debugLog, 1) end
  local M = MechanicLib()
  if M and type(M.Log) == "function" then
    local cats = type(M.Categories) == "table" and M.Categories or {}
    pcall(M.Log, M, ADDON, msg, cats[category or "CORE"])
  end
end

-- Test journal: events that prove a release-checklist step (laps, self-test runs, [Mark path] clicks), saved with
-- the addon version so tools/journal-report.js can read them after a /reload. Course names and counts only, never
-- character names. Capped, so it costs players nothing.
local JOURNAL_MAX = 300
local freshInstall = false -- no saved data when this session loaded: a clean install
local function AddonVersion()
  local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  return get and get(ADDON, "Version") or "?"
end
local function Journal(ev, fields)
  if not db then return end
  db.journal = db.journal or {}
  local e = fields or {}
  e.t, e.v, e.ev = time(), AddonVersion(), ev
  db.journal[#db.journal + 1] = e
  while #db.journal > JOURNAL_MAX do table.remove(db.journal, 1) end
end

local function DeepCopy(v)
  if type(v) ~= "table" then return v end
  local t = {}
  for k, x in pairs(v) do t[k] = DeepCopy(x) end
  return t
end

-- Adds the counts in `from` into `into`, table by table (a day's laps, seconds, and per-spot counts). Returns `into`.
local function MergeCounts(into, from)
  for k, v in pairs(from) do
    local mine = into[k]
    if type(v) == "number" and type(mine) == "number" then
      into[k] = mine + v
    elseif type(v) == "table" and type(mine) == "table" then
      MergeCounts(mine, v)
    elseif mine == nil then
      into[k] = DeepCopy(v)
    end
  end
  return into
end

local function DayKey(t)
  return date("%Y-%m-%d", t or time())
end

local function FmtTime(s)
  s = math.floor((s or 0) + 0.5)
  local h = math.floor(s / 3600)
  local m = math.floor((s % 3600) / 60)
  if h > 0 then return h .. "h " .. m .. "m" end
  return m .. "m"
end

local function FmtRate(laps, secs)
  if not secs or secs < 60 then return "-" end
  return string.format("%.1f", laps / (secs / 3600))
end

local sizeCache = {}
local function MapSize(map)
  local s = sizeCache[map]
  if s == nil then
    local w, h
    if C_Map and C_Map.GetMapWorldSize then
      w, h = C_Map.GetMapWorldSize(map)
    end
    if w and h and w > 0 and h > 0 then s = { w, h } else s = false end
    sizeCache[map] = s
  end
  if s then return s[1], s[2] end
end

-- Positions are handled in yards, from one of two sources ("spaces"):
--   world: UnitPosition (true world coordinates; needs no map-size data, so the most reliable on Classic)
--   map:   map position scaled by the map's size in yards
-- A track remembers which space it was calibrated in and only runs while that space is available.
local function GetPositions()
  local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  if not map then return end

  local wx, wy
  if UnitPosition then
    local y, x = UnitPosition("player")
    if x and y then wx, wy = x, y end
  end

  local mx, my
  local pos = C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(map, "player")
  if pos then
    local x, y = pos:GetXY()
    if x and y and not (x == 0 and y == 0) then
      local w, h = MapSize(map)
      if w then mx, my = x * w, y * h end
    end
  end

  return map, wx, wy, mx, my
end

local function PosFor(space, wx, wy, mx, my)
  if space == "world" then return wx, wy end
  if space == "map" then return mx, my end
end

-- Position for calibration: world space when available, otherwise map space.
local function GetCalPos()
  local map, wx, wy, mx, my = GetPositions()
  if not map then return end
  if wx then return map, wx, wy, "world" end
  if mx then return map, mx, my, "map" end
end

local function Dist(x1, y1, x2, y2)
  local dx, dy = x1 - x2, y1 - y2
  return math.sqrt(dx * dx + dy * dy)
end

local function FactionOK(track)
  return track.faction == "both" or track.faction == myFaction
end

local function FindTrack(name)
  if not name then return end
  name = name:lower()
  for i, t in ipairs(db.tracks) do
    if t.name:lower() == name then return t, i end
  end
end

local function CapFaction(s)
  s = (s or ""):lower()
  if s == "horde" then return "Horde" end
  if s == "alliance" then return "Alliance" end
  if s == "both" then return "both" end
end

local function ParseNameFaction(rest)
  local faction = myFaction
  local name = rest
  local lastWord = rest:match("(%S+)$")
  if lastWord and CapFaction(lastWord) and rest ~= lastWord then
    faction = CapFaction(lastWord)
    name = rest:sub(1, #rest - #lastWord):match("^(.-)%s*$")
  end
  return name, faction
end

local function NewSession()
  return { laps = 0, secs = 0, zsecs = 0, spots = {} }
end

local function NormSession(s)
  s.laps = s.laps or 0
  s.secs = s.secs or 0
  s.zsecs = s.zsecs or 0
  s.spots = s.spots or {}
  return s
end

local function Bucket(c, key)
  local d = c.days[key]
  if not d then
    d = { laps = 0, secs = 0, zsecs = 0, spots = {} }
    c.days[key] = d
  end
  return d
end

---------------------------------------------------------------------------
-- Ring geometry
---------------------------------------------------------------------------

local function NormAngle(a)
  while a > math.pi do a = a - TWO_PI end
  while a <= -math.pi do a = a + TWO_PI end
  return a
end

-- samples: list of { ang = radians in (-pi, pi], r = yards }, sorted by ang.
-- Returns the boundary radius at an angle, interpolating (with wrap-around) between samples.
local function BoundaryAt(samples, ang)
  local n = #samples
  if n == 0 then return nil end
  if n == 1 then return samples[1].r end
  local first, last = samples[1], samples[n]
  if ang < first.ang or ang >= last.ang then
    local x = ang
    if x < first.ang then x = x + TWO_PI end
    local t = (x - last.ang) / ((first.ang + TWO_PI) - last.ang)
    return last.r + (first.r - last.r) * t
  end
  for i = 1, n - 1 do
    local s1, s2 = samples[i], samples[i + 1]
    if ang >= s1.ang and ang < s2.ang then
      local t = (ang - s1.ang) / (s2.ang - s1.ang)
      return s1.r + (s2.r - s1.r) * t
    end
  end
  return last.r
end

local function Polar(track, x, y)
  local dx, dy = x - track.center[1], y - track.center[2]
  return atan2(dy, dx), math.sqrt(dx * dx + dy * dy), dx, dy
end

-- Boundary marks form a polygon around the center (vertices sorted by angle). With 3+ marks the
-- test is exact polygon containment, so a square roof needs only its 4 corners; round edges need
-- about 8 marks. With 1-2 marks the boundary is treated as a circle.
local polyCache = setmetatable({}, { __mode = "k" })

local function PolyOf(samples)
  local poly = polyCache[samples]
  if not poly then
    poly = {}
    for i, s in ipairs(samples) do
      poly[i] = { s.r * math.cos(s.ang), s.r * math.sin(s.ang) }
    end
    polyCache[samples] = poly
  end
  return poly
end

local function PointInPoly(poly, x, y)
  local inside = false
  local n = #poly
  local j = n
  for i = 1, n do
    local xi, yi = poly[i][1], poly[i][2]
    local xj, yj = poly[j][1], poly[j][2]
    if ((yi > y) ~= (yj > y)) and (x < (xj - xi) * (y - yi) / (yj - yi) + xi) then
      inside = not inside
    end
    j = i
  end
  return inside
end

local function Inside(samples, dx, dy, ang, dist)
  if #samples >= 3 then
    return PointInPoly(PolyOf(samples), dx, dy)
  end
  return dist < BoundaryAt(samples, ang)
end

-- 0 = on the center stone, 1/2/3 = inner/middle/outer, nil = off the roof
local function ZoneAt(track, ang, dist, dx, dy)
  local b, keys = track.bounds, BoundKeys(track)
  if Inside(b[keys[1]], dx, dy, ang, dist) then return 0 end
  for i = 2, #keys do
    if Inside(b[keys[i]], dx, dy, ang, dist) then return i - 1 end
  end
  return nil
end

local function RingReady(track)
  if not track.center or not track.bounds then return false end
  for _, k in ipairs(BoundKeys(track)) do
    if not track.bounds[k] or #track.bounds[k] == 0 then return false end
  end
  return true
end

---------------------------------------------------------------------------
-- Lap recording and detection
---------------------------------------------------------------------------

local UpdateHUD, RefreshUI, OpenMap, UpdateCourseNav -- forward declarations

local lapSink -- set by the self-test: function(track, zone, mixed) that takes laps instead of recording them

local function RecordLap(track, zone, mixed, detail)
  if lapSink then lapSink(track, zone, mixed) return end
  Journal("lap", { course = track.name, band = zone and (track.bands or 3) > 1 and BandName(track, zone) or nil,
    mixed = mixed and true or nil, estimated = track.estimated and true or nil })
  DebugLog(string.format("Lap on %s%s%s", track.name, zone and (" - " .. BandName(track, zone)) or "",
    mixed and " (mixed)" or ""), "TRIGGER", "verbose")
  local today = Bucket(char, DayKey())
  local function add(t)
    t.laps = (t.laps or 0) + 1
    t.spots = t.spots or {}
    local sp = t.spots[track.name]
    if not sp then
      sp = { laps = 0, z1 = 0, z2 = 0, z3 = 0, mixed = 0 }
      t.spots[track.name] = sp
    end
    sp.laps = sp.laps + 1
    if zone then
      local k = "z" .. zone
      sp[k] = (sp[k] or 0) + 1
    end
    if mixed then sp.mixed = (sp.mixed or 0) + 1 end
  end
  add(today)
  add(char.session)

  if db.settings.chat then
    local what = ""
    if zone and (track.bands or 3) > 1 then
      what = " - " .. BandName(track, zone)
      if mixed then what = what .. " (mixed" .. (detail and (": " .. detail) or "") .. ")" end
    end
    Print(string.format("Lap complete on %s%s  [today %d, session %d]",
      track.name, what, today.laps, char.session.laps))
  end
  UpdateHUD()
  RefreshUI()
end

-- Ring lap finished: type it by the tightest band that was a meaningful part of the lap.
local function CompleteRingLap(track, ts)
  local nb = track.bands or 3
  local sign = (ts.total > 0) and 1 or -1
  local shares, sum = {}, 0
  for z = 1, nb do
    shares[z] = math.max(0, ts.zang[z] * sign)
    sum = sum + shares[z]
  end
  if sum <= 0 then sum = 1 end

  local minshare = (db.settings.minzone or DEFAULT_MINZONE) / 100
  local tight, count = nil, 0
  local parts = {}
  for z = 1, nb do
    local frac = shares[z] / sum
    if frac >= minshare then
      count = count + 1
      if not tight then tight = z end
      parts[#parts + 1] = string.format("%d%% %s", math.floor(frac * 100 + 0.5), BandName(track, z):lower())
    end
  end
  if not tight then
    tight = 1
    for z = 2, nb do
      if shares[z] > shares[tight] then tight = z end
    end
  end
  RecordLap(track, tight, count > 1, table.concat(parts, " / "))
end

local function RingTick(track, ts, x, y)
  local ang, dist, dx, dy = Polar(track, x, y)
  local zone = ZoneAt(track, ang, dist, dx, dy)
  ts.zone = zone

  -- On the stone or off the roof: the lap in progress is void.
  if not zone or zone == 0 then
    ts.last, ts.total, ts.zang = nil, 0, { 0, 0, 0 }
    return
  end

  if ts.last then
    local d = NormAngle(ang - ts.last)
    if math.abs(d) > 1.2 then
      -- Jumped across the center / teleported: restart.
      ts.total, ts.zang = 0, { 0, 0, 0 }
    else
      ts.total = ts.total + d
      ts.zang[zone] = ts.zang[zone] + d
      if math.abs(ts.total) >= TWO_PI then
        CompleteRingLap(track, ts)
        -- Carry the small overshoot into the next lap.
        local sign = (ts.total > 0) and 1 or -1
        local rest = ts.total - sign * TWO_PI
        ts.total = rest
        ts.zang = { 0, 0, 0 }
        ts.zang[zone] = rest
      end
    end
  end
  ts.last = ang
end

local function CompletePolygonLap(track)
  RecordLap(track, nil, false)
end

-- The distance from x, y to the nearest point on the line through pts (not closed). ky scales y first, for map
-- percent, where a map is 3:2.
local function DistToLine(pts, x, y, ky)
  ky = ky or 1
  local best
  for i = 1, #pts - 1 do
    local ax, ay, bx, by = pts[i][1], pts[i][2] * ky, pts[i + 1][1], pts[i + 1][2] * ky
    local dx, dy = bx - ax, by - ay
    local l2 = dx * dx + dy * dy
    local t = l2 > 0 and math.max(0, math.min(1, ((x - ax) * dx + (y * ky - ay) * dy) / l2)) or 0
    local d = Dist(x, y * ky, ax + dx * t, ay + dy * t)
    if not best or d < best then best = d end
  end
  return best or math.huge
end

-- An out-and-back course (track.outback): from one end pin to the other and back, within track.side yards of the
-- line through its points the whole way. Either end can be the start. Stepping off the line starts the lap over.
-- ts.count is 1 at the start pin, 2 on the way, 3 after the turn.
local function OutbackStep(track, ts, x, y)
  local pts = track.points
  local n = #pts
  local at
  if Dist(x, y, pts[1][1], pts[1][2]) <= track.radius then at = 1
  elseif Dist(x, y, pts[n][1], pts[n][2]) <= track.radius then at = n end
  if not at and DistToLine(pts, x, y) > (track.side or track.radius) then
    ts.from, ts.turned, ts.count = nil, nil, 0
    return
  end
  if not ts.from then
    if at then ts.from, ts.turned, ts.count = at, false, 1 end
    return
  end
  if not ts.turned then
    if at == ts.from then ts.count = 1
    elseif at then ts.turned, ts.count = true, 3
    else ts.count = 2 end
  elseif at == ts.from then
    CompletePolygonLap(track)
    ts.turned, ts.count = false, 1
  end
end

local function OnCheckpoint(track, ts, c)
  local n = #track.points
  local now = GetTime()

  if ts.t and (now - ts.t) > STALE_SECS then
    ts.last, ts.anchor, ts.dir, ts.count = nil, nil, nil, 0
  end
  ts.t = now

  if not ts.last then
    ts.last, ts.anchor, ts.count, ts.dir = c, c, 1, nil
    return
  end
  if c == ts.last then return end

  -- How many checkpoints ahead c is, each way round. A calibrated track wants the very next one; a sketched
  -- street (track.skip) lets you miss a few, as you do cutting the inside of a bend.
  local skip = track.skip or 0
  local fwd, back = (c - ts.last) % n, (ts.last - c) % n

  if not ts.dir then
    if fwd <= skip + 1 then
      ts.dir, ts.count = 1, 1 + fwd
    elseif back <= skip + 1 then
      ts.dir, ts.count = -1, 1 + back
    else
      ts.anchor, ts.count, ts.last = c, 1, c
      return
    end
    ts.last = c
    return
  end

  local ahead, behind = fwd, back
  if ts.dir == -1 then ahead, behind = back, fwd end
  if ahead <= skip + 1 then
    ts.last = c
    ts.count = ts.count + ahead
    if ts.count >= n + 1 then
      CompletePolygonLap(track)
      ts.count = ts.count - n
    end
  elseif skip > 0 and behind <= skip + 1 then
    -- A step back over the border between two checkpoints. Ignore it; turning round for real goes further back.
    return
  else
    ts.anchor, ts.count, ts.dir, ts.last = c, 1, nil, c
  end
end

-- Moves one course's lap state on by a position in that course's own space (world or map yards).
-- Tick feeds it the player; the self-test feeds it a simulated lap.
local function StepTrack(track, ts, x, y)
  if track.kind == "rings" then
    if RingReady(track) then RingTick(track, ts, x, y) end
  elseif track.outback then
    OutbackStep(track, ts, x, y)
  else
    local best, bestDist
    for i, p in ipairs(track.points) do
      local d = Dist(x, y, p[1], p[2])
      if d <= track.radius and (not bestDist or d < bestDist) then
        best, bestDist = i, d
      end
    end
    if best ~= ts.inside then
      ts.inside = best
      if best then OnCheckpoint(track, ts, best) end
    end
  end
end

local function NewTrackState() return { count = 0, total = 0, zang = { 0, 0, 0 } } end

local function Tick()
  if not db or not char then return end

  local map, wx, wy, mx, my = GetPositions()
  -- The course arrow works from pins alone, so it runs even with no tracks to count laps on (and in the demo tour).
  if map and UpdateCourseNav then UpdateCourseNav(map, wx, wy, mx, my) end
  if ns.demo then return end -- the demo tour pauses lap counting
  if #db.tracks == 0 then return end
  if not map then
    currentMap = nil
    return
  end

  local mapChanged = (map ~= currentMap)
  currentMap = map
  local zone = false

  for _, track in ipairs(db.tracks) do
    if track.mapID == map and track.space and FactionOK(track) then
      local x, y = PosFor(track.space, wx, wy, mx, my)
      if x then
        -- An estimated track covers a lot of the city, so it only counts as being in a zone during a lap.
        if not track.estimated then zone = true end
        local ts = trackState[track.name]
        if not ts then
          ts = NewTrackState()
          trackState[track.name] = ts
        end
        StepTrack(track, ts, x, y)
        if track.estimated and ((ts.zone and ts.zone > 0) or ts.count > 1) then zone = true end
        -- A course counts as started a quarter of the way round a ring, or two checkpoints into a loop.
        -- Only the moment it starts is recorded: a half-run loop keeps its checkpoint count until you next
        -- touch one of its checkpoints, so checking every tick would keep handing "last course" back to it.
        local started
        if track.kind == "rings" then
          started = math.abs(ts.total or 0) >= math.pi / 2
        else
          started = (ts.count or 0) >= 2
        end
        if started and not ts.started then
          char.lastCourse, char.lastCourseAt = track.name, time()
          DebugLog("Started " .. track.name, "TRIGGER", "basic")
        end
        ts.started = started
      end
    end
  end

  hudClock = hudClock + TICK
  if zone ~= inZone or mapChanged then
    inZone = zone
    hudClock = 0
    UpdateHUD()
  elseif inZone and hudClock >= 0.5 then
    hudClock = 0
    UpdateHUD()
  end
end

---------------------------------------------------------------------------
-- Logged-in time accounting
---------------------------------------------------------------------------

local function AccumTime()
  if not char then return end
  local now = GetTime()
  if ns.demo then lastTimeStamp = now return end -- time spent in the demo tour isn't counted
  if lastTimeStamp then
    local d = now - lastTimeStamp
    if d > 30 then d = 30 end
    if d < 0 then d = 0 end
    local day = Bucket(char, DayKey())
    day.secs = (day.secs or 0) + d
    char.session.secs = char.session.secs + d
    if inZone then
      day.zsecs = (day.zsecs or 0) + d
      char.session.zsecs = char.session.zsecs + d
    end
  end
  lastTimeStamp = now
end

---------------------------------------------------------------------------
-- Stats aggregation
---------------------------------------------------------------------------

-- Characters are saved as "Name-Realm". The realm never has a hyphen, so it's whatever follows the last one.
local function SplitCharKey(key)
  local name, realm = key:match("^(.*)%-([^%-]*)$")
  return name or key, realm or ""
end

-- WoW Forever's realms are named like "CAMWOWUS1Realm7PvE", so its characters are grouped by ruleset;
-- Classic Era's are grouped by server.
local function RealmRuleset(realm)
  return realm:match("(RPPvP)$") or realm:match("(PvP)$") or realm:match("(PvE)$") or realm:match("(RP)$")
end
local function RealmLabel(realm)
  local region, num = realm:match("(US%d+)Realm(%d+)")
  if region then return region .. " Realm " .. num end
  return realm
end
local function CharGroup(realm)
  if realm:find("Realm%d") then return RealmRuleset(realm) or realm end
  return realm
end

local function CharLabel(key)
  local name, realm = SplitCharKey(key)
  local label = name
  if CharGroup(realm) ~= realm then label = label .. " - " .. RealmLabel(realm) end
  if key == charKey then label = label .. " (you)" end
  return label
end

-- scope: { kind = "me" | "all" | "faction" | "group" | "char", group, faction, key }
local function ScopeMatches(scope, key, c)
  if scope.kind == "me" then return key == charKey end
  if scope.kind == "char" then return key == scope.key end
  local _, realm = SplitCharKey(key)
  if scope.group and CharGroup(realm) ~= scope.group then return false end
  if scope.faction and c.faction ~= scope.faction then return false end
  return true
end

local function CharsInScope(scope)
  local out = {}
  for k, c in pairs(db.chars) do
    if ScopeMatches(scope, k, c) then out[#out + 1] = c end
  end
  return out
end

local function ScopeLabel(scope)
  if scope.kind == "me" then return "This character" end
  if scope.kind == "char" then return CharLabel(scope.key) end
  local parts = { "All" }
  if scope.group then parts[#parts + 1] = scope.group end
  if scope.faction then parts[#parts + 1] = scope.faction end
  parts[#parts + 1] = "Characters"
  return table.concat(parts, " ")
end

local function FactionsIn(keys)
  local seen, list = {}, {}
  for _, k in ipairs(keys) do
    local f = db.chars[k].faction or "Unknown"
    if not seen[f] then seen[f] = true; list[#list + 1] = f end
  end
  table.sort(list)
  return list
end

-- The character menu: this character and all characters, then each server (Classic Era) or ruleset (WoW Forever),
-- split by faction when it has more than one. Every level starts with an "All ... Characters" choice.
function ns.ScopeMenu()
  local keys = {}
  for k in pairs(db.chars) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b) return CharLabel(a):lower() < CharLabel(b):lower() end)

  local function charNodes(list)
    local nodes = {}
    for _, k in ipairs(list) do nodes[#nodes + 1] = { label = CharLabel(k), scope = { kind = "char", key = k } } end
    return nodes
  end

  local nodes = {
    { label = "This character", scope = { kind = "me" } },
    { label = "All Characters", scope = { kind = "all" } },
  }
  local factions = FactionsIn(keys)
  if #factions > 1 then
    for _, f in ipairs(factions) do
      local s = { kind = "faction", faction = f }
      nodes[#nodes + 1] = { label = ScopeLabel(s), scope = s }
    end
  end
  nodes[#nodes + 1] = { divider = true }

  local groups, order = {}, {}
  for _, k in ipairs(keys) do
    local _, realm = SplitCharKey(k)
    local g = CharGroup(realm)
    if not groups[g] then groups[g] = {}; order[#order + 1] = g end
    table.insert(groups[g], k)
  end
  table.sort(order)
  for _, g in ipairs(order) do
    local gs = { kind = "group", group = g }
    local children = { { label = ScopeLabel(gs), scope = gs } }
    local gf = FactionsIn(groups[g])
    if #gf > 1 then
      for _, f in ipairs(gf) do
        local fs = { kind = "group", group = g, faction = f }
        local fkeys = {}
        for _, k in ipairs(groups[g]) do
          if (db.chars[k].faction or "Unknown") == f then fkeys[#fkeys + 1] = k end
        end
        local sub = { { label = ScopeLabel(fs), scope = fs } }
        for _, n in ipairs(charNodes(fkeys)) do sub[#sub + 1] = n end
        children[#children + 1] = { label = f, children = sub }
      end
    else
      for _, n in ipairs(charNodes(groups[g])) do children[#children + 1] = n end
    end
    nodes[#nodes + 1] = { label = g, children = children }
  end
  return nodes
end

local function ScopeKey(s)
  return table.concat({ s.kind, s.group or "", s.faction or "", s.key or "" }, "|")
end

local function NewAcc()
  return { laps = 0, secs = 0, zsecs = 0, z1 = 0, z2 = 0, z3 = 0, mixed = 0 }
end

-- spot: nil = all spots (lap total only), or a spot name for its per-band breakdown
local function AddTo(acc, d, spot)
  acc.secs = acc.secs + (d.secs or 0)
  acc.zsecs = acc.zsecs + (d.zsecs or 0)
  if spot then
    local sp = d.spots and d.spots[spot]
    if sp then
      acc.laps = acc.laps + (sp.laps or 0)
      acc.z1 = acc.z1 + (sp.z1 or 0)
      acc.z2 = acc.z2 + (sp.z2 or 0)
      acc.z3 = acc.z3 + (sp.z3 or 0)
      acc.mixed = acc.mixed + (sp.mixed or 0)
    end
  else
    acc.laps = acc.laps + (d.laps or 0)
  end
end

-- window: nil = all time, otherwise number of days back (1 = today)
local function Totals(chars, window, spot)
  local acc = NewAcc()
  local keys
  if window then
    keys = {}
    local now = time()
    for i = 0, window - 1 do keys[DayKey(now - i * 86400)] = true end
  end
  for _, c in ipairs(chars) do
    for k, d in pairs(c.days) do
      if not keys or keys[k] then AddTo(acc, d, spot) end
    end
  end
  return acc
end

local function SessionTotals(chars, spot)
  local acc = NewAcc()
  for _, c in ipairs(chars) do
    if c.session then AddTo(acc, c.session, spot) end
  end
  return acc
end

---------------------------------------------------------------------------
-- Stats window
---------------------------------------------------------------------------

local ui
local scope = { kind = "me" }
local selectedSpot -- a track name, or nil for all spots

-- The spot menu: "All spots", then every track that exists or has recorded laps, grouped by city.
-- Tracks that aren't built-in spots, like ones you made yourself, go under "Other".
function ns.SpotMenu()
  local names = {}
  for _, t in ipairs(db.tracks) do
    if not t.estimated or FactionOK(t) then names[t.name] = true end
  end
  for _, c in pairs(db.chars) do
    for _, d in pairs(c.days) do
      if d.spots then
        for n in pairs(d.spots) do names[n] = true end
      end
    end
  end

  local nodes = { { label = "All spots", spot = false }, { divider = true } }
  local byCity, cityOrder = {}, {}
  for _, sp in ipairs(SPOTS) do
    if names[sp.name] then
      if not byCity[sp.city] then byCity[sp.city] = {}; cityOrder[#cityOrder + 1] = sp.city end
      table.insert(byCity[sp.city], { label = sp.name, spot = sp.name })
      names[sp.name] = nil
    end
  end
  for _, city in ipairs(cityOrder) do nodes[#nodes + 1] = { label = city, children = byCity[city] } end
  local other = {}
  for n in pairs(names) do other[#other + 1] = { label = n, spot = n } end
  if #other > 0 then
    table.sort(other, function(a, b) return a.label < b.label end)
    nodes[#nodes + 1] = { label = "Other", children = other }
  end
  return nodes
end

-- Menus use the game's dropdown menus. Without them (an older client), clicking cycles through the choices.
function ns.FlattenMenu(nodes, out)
  out = out or {}
  for _, n in ipairs(nodes) do
    if n.children then ns.FlattenMenu(n.children, out) elseif not n.divider then out[#out + 1] = n end
  end
  return out
end

function ns.AddMenuNodes(parent, nodes, isSelected, onSelect)
  for _, n in ipairs(nodes) do
    if n.divider then
      parent:CreateDivider()
    elseif n.children then
      ns.AddMenuNodes(parent:CreateButton(n.label), n.children, isSelected, onSelect)
    else
      parent:CreateRadio(n.label, isSelected, function(data)
        onSelect(data)
        return MenuResponse and MenuResponse.Close
      end, n)
    end
  end
end

local function OpenMenu(owner, nodes, isSelected, onSelect, backwards)
  if MenuUtil and MenuUtil.CreateContextMenu then
    MenuUtil.CreateContextMenu(owner, function(_, root) ns.AddMenuNodes(root, nodes, isSelected, onSelect) end)
    return
  end
  local flat = ns.FlattenMenu(nodes)
  local cur = 0
  for i, n in ipairs(flat) do if isSelected(n) then cur = i end end
  local nxt = cur + (backwards and -1 or 1)
  if nxt < 1 then nxt = #flat elseif nxt > #flat then nxt = 1 end
  if flat[nxt] then onSelect(flat[nxt]) end
end

local ROWS = {
  { label = "Session",  window = "session" },
  { label = "Today",    window = 1 },
  { label = "7 days",   window = 7 },
  { label = "30 days",  window = 30 },
  { label = "All time", window = nil },
}
local COLS = {
  { title = "",               x = 14,  w = 70,  just = "LEFT" },
  { title = "Laps",           x = 88,  w = 44,  just = "RIGHT" },
  { title = "Inner",          x = 138, w = 44,  just = "RIGHT" },
  { title = "Middle",         x = 188, w = 48,  just = "RIGHT" },
  { title = "Outer",          x = 242, w = 44,  just = "RIGHT" },
  { title = "Mixed",          x = 292, w = 48,  just = "RIGHT" },
  { title = "Online",         x = 350, w = 64,  just = "RIGHT" },
  { title = "Laps/hr",        x = 422, w = 70,  just = "RIGHT" },
  { title = "Laps/hr (zone)", x = 498, w = 108, just = "RIGHT" },
}

-- Shows or hides the HUD: /aic hud, and the HUD button in the stats window.
ns.ToggleHUD = function()
  db.settings.hud = not db.settings.hud
  Print("HUD " .. (db.settings.hud and "on" or "off") .. " (shift-drag to move, right-click to open stats)")
  UpdateHUD()
  RefreshUI()
end

RefreshUI = function()
  if not ui or not ui:IsShown() or not db then return end
  ui.hudBtn:SetText(db.settings.hud and "Hide HUD" or "Show HUD")

  if scope.kind == "char" and not db.chars[scope.key] then scope = { kind = "me" } end
  local chars = CharsInScope(scope)
  ui.scopeBtn:SetText(ScopeLabel(scope) .. "  |cffaaaaaa(choose)|r")

  local spot = { label = selectedSpot or "All spots", name = selectedSpot }
  ui.spotBtn:SetText(spot.label .. "  |cffaaaaaa(choose)|r")

  -- Band columns follow the selected spot's lap types, so they only show for a single ring spot.
  local bt = spot.name and (FindTrack(spot.name))
  local nb = (bt and bt.kind == "rings") and (bt.bands or 3) or 0
  for z = 1, 3 do
    ui.headers[2 + z]:SetText((z <= nb and nb > 1) and BandName(bt, z) or "")
  end
  ui.headers[6]:SetText(nb > 1 and "Mixed" or "")

  for r, row in ipairs(ROWS) do
    local acc
    if row.window == "session" then
      acc = SessionTotals(chars, spot.name)
    else
      acc = Totals(chars, row.window, spot.name)
    end
    local cells = ui.cells[r]
    cells[1]:SetText(row.label)
    cells[2]:SetText(acc.laps)
    cells[3]:SetText((nb > 1 and 1 <= nb) and acc.z1 or "")
    cells[4]:SetText((nb > 1 and 2 <= nb) and acc.z2 or "")
    cells[5]:SetText((nb > 1 and 3 <= nb) and acc.z3 or "")
    cells[6]:SetText(nb > 1 and acc.mixed or "")
    cells[7]:SetText(FmtTime(acc.secs))
    cells[8]:SetText(FmtRate(acc.laps, acc.secs))
    cells[9]:SetText(FmtRate(acc.laps, acc.zsecs))
  end
end

---------------------------------------------------------------------------
-- Windows: the addon's icon in the corner
---------------------------------------------------------------------------

-- The icon: the worn running track round a stone. Also the AddOns-list icon (## IconTexture in the .toc).
local ICON = "Interface\\AddOns\\" .. ADDON .. "\\Icon"
-- Content left of this x would sit under the round portrait, so windows start their top row here when they have one.
local PORTRAIT_INSET = 58

-- A small icon just left of a title anchored at TOP, which moves right so the pair stays centred.
local function AddLogo(frame, title, size)
  local logo = frame:CreateTexture(nil, "OVERLAY")
  logo:SetSize(size, size)
  logo:SetTexture(ICON)
  logo:SetPoint("RIGHT", title, "LEFT", -4, 0)
  local point, rel, relPoint, x, y = title:GetPoint(1)
  if point == "TOP" then
    title:ClearAllPoints()
    title:SetPoint(point, rel, relPoint, (x or 0) + (size + 4) / 2, y or 0)
  end
  return logo
end

-- A window like BugSack's: on WoW Forever, Blizzard's portrait frame with the icon in the round portrait at the top
-- left. Classic Era doesn't have that look (BugSack doesn't use it there either), so it gets the plain dialog frame
-- with the icon beside the title. f.hasPortrait says which (not f.portrait: the template can keep its own texture
-- there). Its X just hides the window, which is safe in combat.
local function CreateWindow(name, width, height, titleText)
  local f
  if ADDON:lower():find("forever", 1, true) and PortraitFrameMixin then
    f = CreateFrame("Frame", name, UIParent, "PortraitFrameTemplate")
    f.hasPortrait = true
    -- Each step on its own, so one the client lacks doesn't stop the rest.
    local function try(method, ...) if f[method] then pcall(f[method], f, ...) end end
    try("SetTitleOffsets", 0, 0)
    try("SetBorder", "HeldBagLayout")
    try("SetPortraitTextureSizeAndOffset", 38, -5, 0)
    try("SetPortraitTextureRaw", ICON)
    try("SetTitle", titleText)
  else
    f = CreateFrame("Frame", name, UIParent, "BasicFrameTemplateWithInset")
    f.hasPortrait = false
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.title:SetPoint("TOP", f, "TOP", 0, -5)
    f.title:SetText(titleText)
    f.logo = AddLogo(f, f.title, 16)
  end
  f:SetSize(width, height)
  -- Both windows share a strata, so without this their layers interleave when they overlap. Clicking one now
  -- brings all of it to the front.
  if f.SetToplevel then f:SetToplevel(true) end
  local close = rawget(f, "CloseButton") or (name and _G[name .. "CloseButton"])
  if type(close) == "table" then
    if close.UnregisterAllEvents then close:UnregisterAllEvents() end
    close:SetScript("OnClick", function() f:Hide() end)
  end
  if ns.DemoMark then ns.DemoMark(f) end
  return f
end
ns.CreateWindow = CreateWindow -- the What's new popup (WhatsNew.lua) uses the same window

function ns.CreateUI()
  local f = CreateWindow("AzerothIdleCupFrame", 630, 280, "Azeroth Idle Cup")
  f:SetPoint("CENTER")
  f:SetMovable(true)
  f:EnableMouse(true)
  f:SetClampedToScreen(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f:SetFrameStrata("HIGH")
  f:Hide()
  tinsert(UISpecialFrames, "AzerothIdleCupFrame")

  -- The character button starts right of the round portrait, when there is one.
  local left = f.hasPortrait and PORTRAIT_INSET or 14
  local btn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  btn:SetSize(314 - left, 24)
  btn:SetPoint("TOPLEFT", f, "TOPLEFT", left, -32)
  btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  btn:SetScript("OnClick", function(self, mouse)
    OpenMenu(self, ns.ScopeMenu(),
      function(n) return ScopeKey(n.scope) == ScopeKey(scope) end,
      function(n) scope = n.scope; RefreshUI() end,
      mouse == "RightButton")
  end)
  f.scopeBtn = btn

  local sbtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  sbtn:SetSize(290, 24)
  sbtn:SetPoint("TOPLEFT", f, "TOPLEFT", 322, -32)
  sbtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  sbtn:SetScript("OnClick", function(self, mouse)
    OpenMenu(self, ns.SpotMenu(),
      function(n) return (n.spot or nil) == selectedSpot end,
      function(n) selectedSpot = n.spot or nil; RefreshUI() end,
      mouse == "RightButton")
  end)
  f.spotBtn = sbtn

  f.headers = {}
  for c, col in ipairs(COLS) do
    local fs = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fs:SetPoint("TOPLEFT", f, "TOPLEFT", col.x, -68)
    fs:SetWidth(col.w)
    fs:SetJustifyH(col.just)
    fs:SetText(col.title)
    f.headers[c] = fs
  end

  f.cells = {}
  for r = 1, #ROWS do
    f.cells[r] = {}
    for c, col in ipairs(COLS) do
      local fs = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
      fs:SetPoint("TOPLEFT", f, "TOPLEFT", col.x, -68 - r * 22)
      fs:SetWidth(col.w)
      fs:SetJustifyH(col.just)
      f.cells[r][c] = fs
    end
  end

  local note = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  note:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 14, 42)
  note:SetWidth(602)
  note:SetJustifyH("LEFT")
  note:SetText("Pick a spot to see its lap types; a mixed lap counts as its tightest band, and Mixed shows how many laps were mixed. Session = since login. 7 and 30 days are rolling. Laps/hr (zone) only counts time on a map with a track.")

  -- A row of buttons along the bottom, right to left. In the title bar (where Map was), the WoW Forever portrait
  -- frame's border hid it. Each is the window's way to do something that also has a slash command.
  local lastBtn
  local function barButton(text, width, onClick)
    local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    b:SetSize(width, 22)
    if lastBtn then b:SetPoint("BOTTOMRIGHT", lastBtn, "BOTTOMLEFT", -6, 0) else b:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -14, 12) end
    b:SetText(text)
    b:SetScript("OnClick", onClick)
    lastBtn = b
    return b
  end
  f.mapBtn = barButton("Map", 60, function() OpenMap(selectedSpot) end)
  f.hudBtn = barButton("Show HUD", 84, function() ns.ToggleHUD() end)
  f.spotsBtn = barButton("Spots", 60, function() ns.SpotCommand("") end)
  f.compareBtn = barButton("Compare", 76, function() ns.compare.command("") end)
  f.selftestBtn = barButton("Self-test", 76, function() ns.SelfTestCommand() end)

  f:SetScript("OnShow", RefreshUI)
  ui = f
end

local function ToggleUI()
  if not ui then ns.CreateUI() end
  if ui:IsShown() then ui:Hide() else ui:Show() end
end

---------------------------------------------------------------------------
-- HUD (small live readout, only shown on a map with an active track)
---------------------------------------------------------------------------

local hud

function ns.CreateHUD()
  local f = CreateFrame("Frame", "AzerothIdleCupHUD", UIParent, "BackdropTemplate")
  f:SetSize(210, 58)
  f:SetPoint("TOP", UIParent, "TOP", 0, -120)
  f:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
  })
  f:SetBackdropColor(0, 0, 0, 0.6)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:SetClampedToScreen(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self) if IsShiftKeyDown() then self:StartMoving() end end)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f:SetScript("OnMouseUp", function(_, button) if button == "RightButton" then ToggleUI() end end)

  f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.text:SetPoint("TOPLEFT", 8, -7)
  f.text:SetJustifyH("LEFT")
  f:Hide()
  if ns.DemoMark then ns.DemoMark(f) end
  hud = f
end

UpdateHUD = function()
  if not db or not char then return end
  if not db.settings.hud or not inZone then
    if hud then hud:Hide() end
    return
  end
  if not hud then ns.CreateHUD() end

  local today = Bucket(char, DayKey())
  local progress = ""
  local active
  -- Several tracks can share a map. Show a course you're on right now (inside a ring's lap area, or at a
  -- checkpoint) before one you're not, then the one furthest through a lap, then the course you last started.
  -- A loop you walked part of and left keeps its count, so after STALE_SECS without a checkpoint it counts as 0:
  -- otherwise passing through The Commons would take the HUD over from Forge 1000 every time that lap reset.
  local furthest, bestHere, bestLast = -1, false, false
  local now = GetTime()
  for _, track in ipairs(db.tracks) do
    if track.mapID == currentMap and FactionOK(track) then
      local ts = trackState[track.name]
      local share, here = 0, false
      if ts and track.kind == "rings" then
        share = math.abs(ts.total or 0) / TWO_PI
        here = (ts.zone or 0) > 0
      elseif ts and ts.count and ts.count > 0 and not (ts.t and now - ts.t > STALE_SECS) then
        share = (ts.count - 1) / (track.outback and 3 or #track.points)
        here = ts.inside ~= nil or (track.outback and ts.from ~= nil)
      end
      local last = char.lastCourse == track.name
      local better
      if here ~= bestHere then better = here
      elseif share ~= furthest then better = share > furthest
      else better = last and not bestLast end
      if not active or better then active, furthest, bestHere, bestLast = track, share, here, last end
    end
  end
  if active then
    local track = active
    local ts = trackState[track.name]
    if track.kind == "rings" then
      local pct = ts and math.floor(math.min(1, math.abs(ts.total or 0) / TWO_PI) * 100) or 0
      local z = ts and ts.zone
      local zname
      if z == 0 then zname = "in the middle (not counting)"
      elseif z then zname = BandName(track, z)
      else zname = "outside the lap area" end
      progress = string.format("%s: lap %d%% - %s", track.name, pct, zname)
    elseif track.outback then
      local where = "start at pin A or B"
      if ts and ts.from then
        where = ((ts.turned and "back to " or "on to ") .. (((ts.from == 1) == (not ts.turned)) and "B" or "A"))
      end
      progress = string.format("%s: %s", track.name, where)
    else
      local steps = (ts and ts.count and ts.count > 0) and (ts.count - 1) or 0
      progress = string.format("%s: lap %d/%d", track.name, math.min(steps, #track.points), #track.points)
    end
  end

  local detail = ""
  if active and active.kind == "rings" and (active.bands or 3) > 1 then
    local sp = today.spots and today.spots[active.name]
    local parts = {}
    for z = 1, (active.bands or 3) do
      parts[#parts + 1] = string.format("%s %d", BandName(active, z):sub(1, 1), sp and sp["z" .. z] or 0)
    end
    detail = "  (" .. table.concat(parts, " / ") .. ")"
  end

  hud.text:SetText(string.format("Today: %d%s\nSession: %d\n%s",
    today.laps or 0, detail, char.session.laps, progress))
  hud:Show()
end

---------------------------------------------------------------------------
-- Export popup (copyable text)
---------------------------------------------------------------------------

StaticPopupDialogs["AZEROTHIDLECUP_EXPORT"] = {
  text = "Azeroth Idle Cup export. Press Ctrl+C to copy, then paste it to me.",
  button1 = CLOSE,
  hasEditBox = true,
  editBoxWidth = 360,
  maxLetters = 4000,
  timeout = 0,
  whileDead = true,
  hideOnEscape = true,
  OnShow = function(self, data)
    local eb = self.EditBox or self.editBox
    if not eb then return end
    eb:SetMaxLetters(4000)
    eb:SetText(data or "")
    eb:HighlightText()
    eb:SetFocus()
  end,
  EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
}

function ns.ShowExport(text)
  local ok = pcall(StaticPopup_Show, "AZEROTHIDLECUP_EXPORT", nil, nil, text)
  if not ok then print(text) end
end

function ns.ExportText(track)
  if track.kind == "rings" then
    local parts = {}
    for _, k in ipairs(BoundKeys(track)) do
      local s = {}
      for _, p in ipairs(track.bounds[k]) do
        s[#s + 1] = string.format("{ang=%.4f, r=%.2f}", p.ang, p.r)
      end
      parts[#parts + 1] = string.format("%s={%s}", k, table.concat(s, ", "))
    end
    local extra = ""
    if track.bands and track.bands ~= 3 then
      extra = extra .. string.format("bands = %d, ", track.bands)
    end
    if track.bandNames then
      local q = {}
      for i, n in ipairs(track.bandNames) do q[i] = string.format('"%s"', n) end
      extra = extra .. "bandNames = {" .. table.concat(q, ", ") .. "}, "
    end
    return string.format('{ name = "%s", kind = "rings", project = %s, faction = "%s", mapID = %d, space = "%s", %srev = 1, center = {%.3f, %.3f}, bounds = { %s } },',
      track.name, tostring(WOW_PROJECT_ID), track.faction, track.mapID, tostring(track.space), extra,
      track.center[1], track.center[2], table.concat(parts, ", "))
  end
  local pts = {}
  for _, p in ipairs(track.points) do
    pts[#pts + 1] = string.format("{%.3f, %.3f}", p[1], p[2])
  end
  return string.format('{ name = "%s", project = %s, faction = "%s", mapID = %d, space = "%s", radius = %s, rev = 1, points = { %s } },',
    track.name, tostring(WOW_PROJECT_ID), track.faction, track.mapID, tostring(track.space), tostring(track.radius), table.concat(pts, ", "))
end

---------------------------------------------------------------------------
-- Calibration: ring tracks
---------------------------------------------------------------------------

function ns.AvgR(samples)
  local sum = 0
  for _, s in ipairs(samples) do sum = sum + s.r end
  return sum / #samples
end

function ns.RingRadiusNow(p, x, y)
  if not p.center then return 0 end
  return Dist(x, y, p.center[1], p.center[2])
end

-- The middle of a ring of marks: a least-squares circle fit (Kasa), or their average if they're in a line.
-- Used when the center can't be stood on (a fountain, a statue).
local function FitCenter(pts)
  local n, mx, my = #pts, 0, 0
  for _, q in ipairs(pts) do mx, my = mx + q[1] / n, my + q[2] / n end
  local suu, svv, suv, a, b = 0, 0, 0, 0, 0
  for _, q in ipairs(pts) do
    local u, v = q[1] - mx, q[2] - my
    suu, svv, suv = suu + u * u, svv + v * v, suv + u * v
    a, b = a + u * (u * u + v * v), b + v * (u * u + v * v)
  end
  local det = suu * svv - suv * suv
  if math.abs(det) < 1e-9 then return { mx, my } end
  -- Solve [suu suv; suv svv] [cu; cv] = [a; b] / 2 for the center offset.
  local cu = (a * svv - b * suv) / (2 * det)
  local cv = (b * suu - a * suv) / (2 * det)
  return { mx + cu, my + cv }
end

function ns.FinishRing(p)
  if not p.center then
    if #p.raw.stone < 3 then
      Print("Set the center (stand in the middle: /aic ring center), or if you can't reach it, mark at least 3 'stone' points around it.")
      return
    end
    p.center = FitCenter(p.raw.stone)
    Print(string.format("No center set, so it's the middle of your %d 'stone' marks.", #p.raw.stone))
  end
  local bounds = {}
  local keys = BOUND_SETS[p.bands or 3]
  for _, k in ipairs(keys) do
    local raw = p.raw[k]
    if #raw == 0 then
      Print("No marks for '" .. k .. "' yet. Use /aic ring mark " .. k)
      return
    end
    local list = {}
    for _, pt in ipairs(raw) do
      local dx, dy = pt[1] - p.center[1], pt[2] - p.center[2]
      list[#list + 1] = { ang = atan2(dy, dx), r = math.sqrt(dx * dx + dy * dy) }
    end
    table.sort(list, function(a, b) return a.ang < b.ang end)
    bounds[k] = list
  end

  for i = 2, #keys do
    local prev, cur = bounds[keys[i - 1]], bounds[keys[i]]
    for _, sm in ipairs(cur) do
      local x, y = sm.r * math.cos(sm.ang), sm.r * math.sin(sm.ang)
      if Inside(prev, x, y, sm.ang, sm.r) then
        Print(string.format("A '%s' mark is not outside '%s'. Use /aic ring undo and redo the marks.", keys[i], keys[i - 1]))
        return
      end
    end
    for _, sm in ipairs(prev) do
      local x, y = sm.r * math.cos(sm.ang), sm.r * math.sin(sm.ang)
      if not Inside(cur, x, y, sm.ang, sm.r) then
        Print(string.format("A '%s' mark is not inside '%s'. Use /aic ring undo and redo the marks.", keys[i - 1], keys[i]))
        return
      end
    end
  end

  local track = { name = p.name, faction = p.faction, kind = "rings", bands = p.bands, bandNames = p.bandNames, mapID = p.mapID, space = p.space, center = p.center, bounds = bounds }
  local _, idx = FindTrack(p.name)
  if idx then table.remove(db.tracks, idx) end
  db.tracks[#db.tracks + 1] = track
  trackState[p.name] = nil
  local radii = {}
  for _, k in ipairs(keys) do radii[#radii + 1] = string.format("%s %.1f", k, ns.AvgR(bounds[k])) end
  Print(string.format("Ring track '%s' saved. Average radii: %s yd. Run a lap!", p.name, table.concat(radii, ", ")))
  pendingRing = nil
end

function ns.RingCommand(args)
  if ns.DemoRefuse() then return end
  local sub, rest = args:match("^(%S*)%s*(.-)%s*$")
  sub = sub:lower()

  if sub == "new" then
    if rest == "" then
      Print("Usage: /aic ring new <name> [horde|alliance|both]")
      return
    end
    local name, faction = ParseNameFaction(rest)
    pendingRing = { name = name, faction = faction, bands = 3, raw = { stone = {}, inner = {}, middle = {}, outer = {} }, order = {} }
    Print(string.format("Calibrating ring track '%s' (%s). Step 1: stand on the center stone and type /aic ring center.", name, faction))

  elseif sub == "center" then
    if not pendingRing then Print("Start with /aic ring new <name>.") return end
    local map, x, y, space = GetCalPos()
    if not map then Print("Couldn't read your position here.") return end
    pendingRing.mapID = map
    pendingRing.space = space
    pendingRing.center = { x, y }
    Print(string.format("Center saved (map %d, %s coordinates). Next: /aic ring mark %s", map, space, table.concat(BOUND_SETS[pendingRing.bands or 3], " | ")))

  elseif sub == "mark" then
    local p = pendingRing
    if not p then Print("Start with /aic ring new <name>.") return end
    local k = rest:lower()
    if not p.raw[k] then
      Print("Usage: /aic ring mark <" .. table.concat(BOUND_SETS[p.bands or 3], "|") .. ">")
      return
    end
    local map, x, y, space = GetCalPos()
    if not map then Print("Couldn't read your position here.") return end
    if not p.mapID then p.mapID, p.space = map, space end -- no center yet: the first mark fixes the map
    if map ~= p.mapID or space ~= p.space then Print("Your position source or map differs from the center's. Not added.") return end
    p.raw[k][#p.raw[k] + 1] = { x, y }
    p.order[#p.order + 1] = k
    if p.center then
      Print(string.format("Marked '%s' (%d so far) at %.1f yd from the center.", k, #p.raw[k], ns.RingRadiusNow(p, x, y)))
    else
      Print(string.format("Marked '%s' (%d so far). No center set: /aic ring done will use the middle of the 'stone' marks.", k, #p.raw[k]))
    end

  elseif sub == "undo" then
    local p = pendingRing
    if p and #p.order > 0 then
      local k = table.remove(p.order)
      table.remove(p.raw[k])
      Print("Removed last '" .. k .. "' mark.")
    end

  elseif sub == "status" then
    local p = pendingRing
    if not p then Print("No ring track being calibrated.") return end
    local parts = {}
    for _, k in ipairs(BOUND_SETS[p.bands or 3]) do parts[#parts + 1] = string.format("%s %d", k, #p.raw[k]) end
    Print(string.format("'%s': center %s; marks: %s", p.name, p.center and "set" or "NOT set", table.concat(parts, ", ")))

  elseif sub == "done" then
    if not pendingRing then Print("Nothing being calibrated.") return end
    ns.FinishRing(pendingRing)

  elseif sub == "cancel" then
    pendingRing = nil
    Print("Ring calibration cancelled.")

  else
    Print("Ring commands: new <name> [faction], center, mark <stone|inner|middle|outer>, undo, status, done, cancel")
    Print("Each mark name is the OUTER edge of that part: stone = edge of the center stone; inner = the boundary between the inner and middle laps; middle = the boundary between the middle and outer laps; outer = the roof's edge.")
    Print("Mark each boundary all the way around: every corner for straight edges (6 for a hexagon), about 8 marks for round edges.")
  end
end

---------------------------------------------------------------------------
-- Calibration: polygon tracks
---------------------------------------------------------------------------

function ns.TrackCommand(args)
  local sub, rest = args:match("^(%S*)%s*(.-)%s*$")
  sub = sub:lower()
  if sub ~= "list" and ns.DemoRefuse() then return end

  if sub == "new" then
    if rest == "" then
      Print("Usage: /aic track new <name> [horde|alliance|both]")
      return
    end
    local name, faction = ParseNameFaction(rest)
    pending = { name = name, faction = faction, radius = DEFAULT_RADIUS, points = {} }
    Print(string.format("Calibrating track '%s' (%s). Stand on each corner/waypoint in lap order and type /aic track add. Need at least 3.",
      name, faction))

  elseif sub == "add" then
    if not pending then
      Print("Start with /aic track new <name>.")
      return
    end
    local map, x, y, space = GetCalPos()
    if not map then
      Print("Couldn't read your position here.")
      return
    end
    if #pending.points > 0 and (map ~= pending.mapID or space ~= pending.space) then
      Print("This point's map or position source differs from the first checkpoint. Not added.")
      return
    end
    pending.mapID = map
    pending.space = space
    for i, p in ipairs(pending.points) do
      if Dist(x, y, p[1], p[2]) < pending.radius * 2 then
        Print(string.format("Warning: close to checkpoint %d (less than 2x the radius). Detection may blur them together.", i))
        break
      end
    end
    pending.points[#pending.points + 1] = { x, y }
    Print(string.format("Checkpoint %d saved (map %d, %s coordinates).", #pending.points, map, space))

  elseif sub == "undo" then
    if pending and #pending.points > 0 then
      table.remove(pending.points)
      Print("Removed last checkpoint. Now at " .. #pending.points .. ".")
    end

  elseif sub == "done" then
    if not pending then
      Print("Nothing being calibrated.")
      return
    end
    if #pending.points < (pending.outback and 2 or 3) then
      Print("Need at least " .. (pending.outback and 2 or 3) .. " checkpoints (you have " .. #pending.points .. ").")
      return
    end
    local _, idx = FindTrack(pending.name)
    if idx then table.remove(db.tracks, idx) end
    db.tracks[#db.tracks + 1] = pending
    trackState[pending.name] = nil
    Print(string.format("Track '%s' saved with %d checkpoints. Run a lap!", pending.name, #pending.points))
    pending = nil

  elseif sub == "cancel" then
    pending = nil
    Print("Calibration cancelled.")

  elseif sub == "list" then
    if #db.tracks == 0 then
      Print("No tracks yet. /aic ring new <name>  or  /aic track new <name>")
    end
    for _, t in ipairs(db.tracks) do
      local label = t.name .. (t.estimated and " (estimated)" or "")
      if t.kind == "rings" then
        local radii = {}
        for _, k in ipairs(BoundKeys(t)) do
          radii[#radii + 1] = string.format("%s %.1f", k, ns.AvgR(t.bounds[k]))
        end
        Print(string.format("%s - %s - map %d - rings (%d band%s): %s yd (avg radii) %s %s",
          label, t.faction, t.mapID, t.bands or 3, (t.bands or 3) == 1 and "" or "s", table.concat(radii, " / "),
          ns.TrackLink("export", "Export", t.name), ns.TrackLink("delete", "Delete", t.name)))
      else
        Print(string.format("%s - %s - map %d - %d checkpoints - radius %s yd %s %s",
          label, t.faction, t.mapID, #t.points, tostring(t.radius), ns.TrackLink("export", "Export", t.name), ns.TrackLink("delete", "Delete", t.name)))
      end
    end

  elseif sub == "radius" then
    local name, val = rest:match("^(.-)%s+([%d%.]+)$")
    local track = FindTrack(name)
    val = tonumber(val)
    if not track or not val or val <= 0 then
      Print("Usage: /aic track radius <name> <yards>  (checkpoint tracks only)")
      return
    end
    if track.kind == "rings" then
      Print("Ring tracks don't use a radius. Redo the marks to change zone sizes.")
      return
    end
    track.radius = val
    Print(string.format("Radius for '%s' set to %s yards.", track.name, val))

  elseif sub == "export" then
    local track = FindTrack(rest)
    if not track then
      Print("Usage: /aic track export <name>  (opens a copyable preset line)")
      return
    end
    ns.ShowExport(ns.ExportText(track))

  elseif sub == "delete" then
    local _, idx = FindTrack(rest)
    if idx then
      -- Otherwise a deleted estimate would come straight back at the next login.
      if db.tracks[idx].estimated then db.noEstimate[db.tracks[idx].name] = true end
      Print("Deleted track '" .. db.tracks[idx].name .. "'.")
      trackState[db.tracks[idx].name] = nil
      table.remove(db.tracks, idx)
    else
      Print("No track by that name.")
    end

  else
    Print("Track commands: new <name> [horde|alliance|both], add, undo, done, cancel, list, radius <name> <yards>, export <name>, delete <name>")
  end
end

function ns.DebugCommand()
  local map, wx, wy, mx, my = GetPositions()
  if not map then
    Print("No position available here.")
    return
  end
  Print(string.format("client project %s  map %d  faction %s", tostring(WOW_PROJECT_ID), map, tostring(myFaction)))
  Print(string.format("world coords: %s   map coords (yd): %s",
    wx and string.format("%.2f, %.2f", wx, wy) or "unavailable",
    mx and string.format("%.2f, %.2f", mx, my) or "unavailable"))
  for _, t in ipairs(db.tracks) do
    if t.mapID == map and FactionOK(t) then
      local x, y = PosFor(t.space, wx, wy, mx, my)
      local ts = trackState[t.name] or {}
      if not t.space then
        Print(t.name .. ": made by an older version - please recalibrate it.")
      elseif not x then
        Print(t.name .. ": needs " .. t.space .. " coordinates, which aren't available right now.")
      elseif t.kind == "rings" and RingReady(t) then
        local ang, dist, dx, dy = Polar(t, x, y)
        local z = ZoneAt(t, ang, dist, dx, dy)
        local zname = (z == 0 and "middle (not counting)") or (z and BandName(t, z)) or "outside the lap area"
        Print(string.format("%s: %.1f yd from center, angle %.0f deg, zone: %s, lap progress %.0f%%",
          t.name, dist, math.deg(ang), zname, math.abs(ts.total or 0) / TWO_PI * 100))
      elseif t.kind ~= "rings" then
        local nearest, nd
        for i, p in ipairs(t.points) do
          local d = Dist(x, y, p[1], p[2])
          if not nd or d < nd then nearest, nd = i, d end
        end
        if t.outback then
          Print(string.format("%s: %.1f yd from the line (%s allowed), nearest point %d at %.1f yd. lap progress: from=%s turned=%s",
            t.name, DistToLine(t.points, x, y), tostring(t.side), nearest, nd, tostring(ts.from), tostring(ts.turned)))
        else
          Print(string.format("%s: nearest checkpoint %d at %.1f yd (radius %s). lap progress: last=%s dir=%s count=%s",
            t.name, nearest, nd, tostring(t.radius), tostring(ts.last), tostring(ts.dir), tostring(ts.count)))
        end
      end
    end
  end
end

---------------------------------------------------------------------------
-- Built-in spots: listing and guided calibration
---------------------------------------------------------------------------

local function SpotAvailable(spot)
  local city = ns.SPOT_MAPS.cities[spot.city]
  if not city or (city.map or 0) == 0 then return false end
  return true
end

-- Only a course with nothing to count laps on (estimates off) gets a status in the list; estimated and measured
-- courses both count laps, so they read the same.
local function SpotStatus(spot)
  local t = FindTrack(spot.name)
  if t and t.space then return nil end
  return "needs calibration"
end

function ns.SpotSteps(spot)
  local nb = spot.bands or 3
  local n1, n2, n3 = BandName(spot, 1), BandName(spot, 2), BandName(spot, 3)
  Print("1) Stand in the center and type /aic ring center. Can't reach it (water, a statue)? Skip this step: the middle of your stone marks is used.")
  Print("2) /aic ring mark stone - around the inner edge of the lap area (the obstacle or empty middle you run around): about 8 marks if it's round, every corner if not.")
  local step = 3
  if nb == 2 then
    Print(step .. ") /aic ring mark inner - along the line between the " .. n1 .. " and " .. n2 .. " laps.")
    step = step + 1
  elseif nb == 3 then
    Print(step .. ") /aic ring mark inner - along the line between the " .. n1 .. " and " .. n2 .. " laps.")
    Print((step + 1) .. ") /aic ring mark middle - along the line between the " .. n2 .. " and " .. n3 .. " laps.")
    step = step + 2
  end
  Print(step .. ") /aic ring mark outer - along the outer limit of the lap area.")
  Print((step + 1) .. ") /aic ring done, run a lap to test it, then /aic track export " .. spot.name)
end

-- The city whose map you're on, if it has lap spots on this client.
local function CurrentCity()
  local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  if not map then return end
  for city, data in pairs(ns.SPOT_MAPS.cities) do
    if data.map == map then return city end
  end
end

-- A city named in a command: its full name, or the start of it ("storm", "thunder").
local function MatchCity(arg)
  local found
  for city, data in pairs(ns.SPOT_MAPS.cities) do
    if (data.map or 0) > 0 then
      local lc = city:lower()
      if lc == arg then return city end
      -- Several cities can start the same way: take the first alphabetically, so the answer doesn't vary.
      if lc:sub(1, #arg) == arg and (not found or city < found) then found = city end
    end
  end
  return found
end

-- How a lap counts on a spot, in words: by the track that would count it (the spot's own calibration, or its
-- estimate), or by its route when there's neither (estimates off).
local function LapRule(spot)
  local track = FindTrack(spot.name)
  local route = (spot.id and ns.SPOT_MAPS.routes[spot.id]) or {}
  if (track and track.outback) or (not track and route.outback) then
    if track and not track.estimated then
      return string.format("A lap is out and back: from pin A to pin B and back to A (or B to A and back), touching each "
        .. "end within %s yards and staying within %s yards of the line between the pins. Stepping off it starts the lap over.",
        tostring(track.radius), tostring(track.side))
    end
    return string.format("A lap is out and back: from pin A to pin B and back to A (or B to A and back). "
      .. "Anywhere up to about %d yards either side of the line between the pins counts. Stepping off it starts the lap over.", CHECKPOINT_SIDE)
  end
  local rings
  if track then rings = track.kind == "rings" else rings = not route.checkpoints end
  if rings then
    local bands = 1
    if track then bands = track.bands or 3 elseif route.radii or route.survey then bands = spot.bands or 3 end
    if bands > 1 then
      local names = (track and track.bandNames) or spot.bandNames or ZONE_NAMES
      local pct = (db and db.settings.minzone) or DEFAULT_MINZONE
      return string.format("A lap is one full circle round the middle, either way round. It counts as the tightest lap zone "
        .. "that made up at least %d%% of it: five sections in %s and one in %s make %s %s lap.", pct, names[2], names[1],
        names[1]:find("^[AEIOUaeiou]") and "an" or "a", names[1])
    elseif track and not track.estimated then
      return "A lap is one full circle round the middle, either way round."
    end
    return string.format("A lap is one full circle round the middle of the loop, either way round, staying within about %d yards of the pins.", ESTIMATE_SLACK)
  end
  if track and not track.estimated then
    return string.format("A lap is touching every checkpoint in order (within %s yards), either way round, and getting back to the first.", tostring(track.radius))
  end
  return string.format("A lap is running past every pin in order, either way round, and back to the first one. "
    .. "Anywhere up to about %d yards either side of the line between the pins counts, so any line along the street works.", CHECKPOINT_SIDE)
end

-- A clickable [Mark path] for chat: clicking it pins the course on the map, like /aic test <id>. It's an addon
-- link (the kind BugGrabber and DBM use), so the game hands the click to our "SetItemRef" callback below.
local LINK_PREFIX = "addon:AzerothIdleCup:mark:"
local function MarkLink(spot)
  return "|H" .. LINK_PREFIX .. spot.id .. "|h|cff33ccff[Mark path]|r|h"
end
-- [Clear] after a pinning message removes the pins, like /aic test clear and the map window's Clear pins button.
ns.CLEAR_LINK = "addon:AzerothIdleCup:clear"
ns.ClearLink = function() return "|H" .. ns.CLEAR_LINK .. "|h|cff33ccff[Clear]|r|h" end
-- [Calibrate] beside [Mark path] in /aic spot starts calibrating that spot, like /aic spot <id>.
ns.CALIB_PREFIX = "addon:AzerothIdleCup:calibrate:"
ns.CalibrateLink = function(spot) return "|H" .. ns.CALIB_PREFIX .. spot.id .. "|h|cff33ccff[Calibrate]|r|h" end
-- Track links: [Your tracks] lists them (like /aic track list); after each track, [Export] and [Delete] (like
-- /aic track export|delete <name>). [Delete] asks first, with a [Yes, delete] link.
ns.TRACK_PREFIX = "addon:AzerothIdleCup:track:"
ns.TrackLink = function(verb, label, name) return "|H" .. ns.TRACK_PREFIX .. verb .. ":" .. (name or "") .. "|h|cff33ccff[" .. label .. "]|r|h" end
ns.OnTrackLink = function(rest)
  local verb, name = rest:match("^(%w+):(.*)$")
  if verb == "list" then ns.TrackCommand("list")
  elseif verb == "export" then ns.TrackCommand("export " .. name)
  elseif verb == "delete" then
    if FindTrack(name) then Print(string.format("Delete the track '%s'? %s", name, ns.TrackLink("confirm", "Yes, delete", name)))
    else Print("No track by that name.") end
  elseif verb == "confirm" then ns.TrackCommand("delete " .. name) end
end

function ns.ListSpots(city)
  local lastCity
  for _, sp in ipairs(SPOTS) do
    if SpotAvailable(sp) and (not city or sp.city == city) then
      if sp.city ~= lastCity then
        lastCity = sp.city
        Print(sp.city .. ":")
      end
      local other = (sp.faction ~= "both" and sp.faction ~= myFaction) and (" (" .. sp.faction .. ")") or ""
      local status = SpotStatus(sp)
      Print(string.format("  %s - %s%s (%s)%s", sp.id, sp.name, other,
        sp.kind == "rings" and "ring" or (sp.kind == "outback" and "out and back") or "checkpoints", status and (" - " .. status) or ""))
      if sp.desc then Print("    |cffaaaaaa" .. sp.desc .. "|r " .. MarkLink(sp) .. " " .. ns.CalibrateLink(sp)) end
    end
  end
end

function ns.SpotCommand(args)
  local arg = (args or ""):lower():match("^%s*(.-)%s*$")

  if arg == "" or arg == "list" then
    local city = CurrentCity()
    if not city then
      Print("You're not in a city with lap spots. Type /aic spot <city>, like /aic spot stormwind, or /aic spot all.")
      return
    end
    ns.ListSpots(city)
    Print("Calibrate one with /aic spot <id>. /aic spot <city> lists another city, and /aic spot all lists every city. " .. ns.TrackLink("list", "Your tracks"))
    return
  end
  if arg == "all" then
    ns.ListSpots()
    Print("Calibrate one with /aic spot <id>. " .. ns.TrackLink("list", "Your tracks"))
    return
  end

  local spot
  for _, sp in ipairs(SPOTS) do
    if sp.id == arg then spot = sp break end
  end
  if not spot then
    local city = MatchCity(arg)
    if city then
      ns.ListSpots(city)
      Print("Calibrate one with /aic spot <id>. " .. ns.TrackLink("list", "Your tracks"))
    else
      Print("No spot or city called '" .. arg .. "'. Type /aic spot all to see every spot.")
    end
    return
  end
  if not SpotAvailable(spot) then
    Print(string.format("'%s' is only available on WoW Forever.", spot.name))
    return
  end
  if spot.faction ~= "both" and spot.faction ~= myFaction then
    Print(string.format("'%s' is a %s spot. Log in on a %s character to calibrate it.", spot.name, spot.faction, spot.faction))
    return
  end

  if ns.DemoRefuse() then return end
  if spot.kind == "rings" then
    local nb = spot.bands or 3
    local raw = {}
    for _, k in ipairs(BOUND_SETS[nb]) do raw[k] = {} end
    pendingRing = { name = spot.name, faction = spot.faction, bands = nb, bandNames = spot.bandNames, raw = raw, order = {} }
    pending = nil
    Print(string.format("Calibrating '%s' (%s). %s", spot.name, spot.city, spot.hint))
    ns.SpotSteps(spot)
  else
    pending = { name = spot.name, faction = spot.faction, radius = spot.radius or DEFAULT_RADIUS, points = {} }
    if spot.kind == "outback" then pending.outback, pending.side = true, 15 end
    pendingRing = nil
    Print(string.format("Calibrating '%s' (%s). %s", spot.name, spot.city, spot.hint))
    Print("Stand on each point in running order and type /aic track add (at least 3), then /aic track done. Test a lap, then /aic track export " .. spot.name)
  end
end


---------------------------------------------------------------------------
-- Spot maps
---------------------------------------------------------------------------

local CITY_W, CITY_H = 480, 320     -- city panel, 3:2 like the game's maps
local DETAIL_W, DETAIL_H = 230, 320 -- route panel, zoomed to the route
local MAP_COLORS = {
  Horde = { 0.91, 0.38, 0.30 },
  Alliance = { 0.35, 0.64, 0.94 },
  both = { 0.71, 0.55, 0.94 },
}
local OUTLINE_COLOR = { 0.45, 0.50, 0.60 }

local mapWin
local mapIdx

local function MapSpots()
  local list = {}
  for _, sp in ipairs(SPOTS) do
    if SpotAvailable(sp) then list[#list + 1] = sp end
  end
  return list
end

local function CityMapID(city)
  local data = ns.SPOT_MAPS.cities[city]
  local id = data and data.map
  if id and id > 0 then return id end
end

-- Draws lines, dots and numbers on a panel, reusing them between redraws.
-- Coordinates are pixels from the panel's top-left corner.
local function NewCanvas(panel)
  local c = { lines = {}, dots = {}, nums = {}, nl = 0, nd = 0, nn = 0 }

  function c:Reset()
    for _, l in ipairs(self.lines) do l:Hide() end
    for _, d in ipairs(self.dots) do d:Hide() end
    for _, n in ipairs(self.nums) do n:Hide() end
    self.nl, self.nd, self.nn = 0, 0, 0
  end

  function c:Line(x1, y1, x2, y2, col, thick)
    self.nl = self.nl + 1
    local l = self.lines[self.nl]
    if not l then
      l = panel:CreateLine(nil, "ARTWORK")
      self.lines[self.nl] = l
    end
    l:SetThickness(thick or 2)
    l:SetColorTexture(col[1], col[2], col[3], 1)
    l:SetStartPoint("TOPLEFT", panel, x1, -y1)
    l:SetEndPoint("TOPLEFT", panel, x2, -y2)
    l:Show()
  end

  function c:Poly(pts, col, thick, open)
    local n = #pts
    for i = 1, open and n - 1 or n do
      local a, b = pts[i], pts[i % n + 1]
      self:Line(a[1], a[2], b[1], b[2], col, thick)
    end
  end

  function c:Circle(x, y, r, col, thick)
    local pts = {}
    for i = 1, 32 do
      local a = TWO_PI * i / 32
      pts[i] = { x + r * math.cos(a), y + r * math.sin(a) }
    end
    self:Poly(pts, col, thick)
  end

  function c:Dot(x, y, size, col)
    self.nd = self.nd + 1
    local d = self.dots[self.nd]
    if not d then
      d = panel:CreateTexture(nil, "OVERLAY")
      self.dots[self.nd] = d
    end
    d:SetColorTexture(col[1], col[2], col[3], 1)
    d:SetSize(size, size)
    d:ClearAllPoints()
    d:SetPoint("CENTER", panel, "TOPLEFT", x, -y)
    d:Show()
  end

  function c:Num(x, y, text)
    self.nn = self.nn + 1
    local n = self.nums[self.nn]
    if not n then
      n = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      n:SetTextColor(0, 0, 0)
      self.nums[self.nn] = n
    end
    n:ClearAllPoints()
    n:SetPoint("CENTER", panel, "TOPLEFT", x, -y)
    n:SetText(text)
    n:Show()
  end

  return c
end

-- The game's own city map as the backdrop. Returns false if this client can't supply it.
local function ShowCityArt(win, mapID)
  for _, t in ipairs(win.tiles) do t:Hide() end
  if not mapID or not C_Map.GetMapArtLayers or not C_Map.GetMapArtLayerTextures then return false end
  local ok, layers = pcall(C_Map.GetMapArtLayers, mapID)
  local layer = ok and layers and layers[1]
  if not layer then return false end
  local ok2, files = pcall(C_Map.GetMapArtLayerTextures, mapID, 1)
  if not ok2 or not files or #files == 0 then return false end

  local scale = CITY_W / layer.layerWidth
  local cols = math.ceil(layer.layerWidth / layer.tileWidth)
  for i, file in ipairs(files) do
    local t = win.tiles[i]
    if not t then
      t = win.city:CreateTexture(nil, "BORDER")
      t:SetVertexColor(0.8, 0.8, 0.8)
      win.tiles[i] = t
    end
    local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
    t:SetTexture(file)
    t:SetSize(layer.tileWidth * scale, layer.tileHeight * scale)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", win.city, "TOPLEFT", col * layer.tileWidth * scale, -row * layer.tileHeight * scale)
    t:Show()
  end
  return true
end

-- The world coordinates of a map's edges, or nil if this client can't supply them.
local function MapWorldEdges(mapID)
  if not C_Map.GetWorldPosFromMapPos or not CreateVector2D then return end
  local ok, _, topLeft = pcall(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(0, 0))
  local ok2, _, bottomRight = pcall(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(1, 1))
  if not ok or not ok2 or not topLeft or not bottomRight then return end
  -- A world vector is (north, west); our world positions are stored as (west, north).
  local top, left = topLeft:GetXY()
  local bottom, right = bottomRight:GetXY()
  if left == right or top == bottom then return end
  return top, left, bottom, right
end

-- A calibrated position as a 0-1 position on a city map, or nil if it can't be worked out.
local function TrackToMapPos(track, mapID, x, y)
  if track.space == "map" then
    if track.mapID ~= mapID then return end
    local w, h = MapSize(mapID)
    if w then return x / w, y / h end
    return
  end
  local top, left, bottom, right = MapWorldEdges(mapID)
  if not top then return end
  return (left - x) / (left - right), (top - y) / (top - bottom)
end

local function RingPoly(samples, sign)
  local pts = {}
  if #samples >= 3 then
    for i, s in ipairs(samples) do
      pts[i] = { sign * s.r * math.cos(s.ang), sign * s.r * math.sin(s.ang) }
    end
  else
    local r = ns.AvgR(samples)
    for i = 1, 32 do
      local a = TWO_PI * i / 32
      pts[i] = { r * math.cos(a), r * math.sin(a) }
    end
  end
  return pts
end

-- What to draw in the route panel: closed shapes in equal-scale units, and how to place the player.
-- World coordinates run west and north, so they're flipped to run right and down like the panel.
local function RouteShapes(spot, route, track)
  local shapes = {}
  if track then
    local sign = (track.space == "world") and -1 or 1
    if track.kind == "rings" then
      for _, k in ipairs(BoundKeys(track)) do shapes[#shapes + 1] = RingPoly(track.bounds[k], sign) end
      local cx, cy = track.center[1], track.center[2]
      return shapes, function(x, y) return sign * (x - cx), sign * (y - cy) end, true
    end
    local pts = {}
    for i, p in ipairs(track.points) do pts[i] = { sign * p[1], sign * p[2] } end
    shapes[1] = pts
    return shapes, function(x, y) return sign * x, sign * y end, true
  end
  if route.survey then
    for _, k in ipairs(BOUND_SETS[spot.bands or 3]) do shapes[#shapes + 1] = RingPoly(route.survey[k], -1) end
    return shapes
  end
  if route.radii then
    for _, r in ipairs(route.radii) do
      local pts = {}
      for i = 1, 32 do
        local a = TWO_PI * i / 32
        pts[i] = { 3 * r * math.cos(a), 3 * r * math.sin(a) }
      end
      shapes[#shapes + 1] = pts
    end
    return shapes
  end
  local pts = {}
  for i, p in ipairs(route.points) do pts[i] = { 3 * p[1], 2 * p[2] } end
  shapes[1] = pts
  return shapes
end

local function DrawCityRoute(win, spot, route, track, mapID, col)
  local c, pts = win.cityCanvas, nil
  if track and mapID then
    local raw = {}
    if track.kind == "rings" then
      local keys = BoundKeys(track)
      for i, s in ipairs(track.bounds[keys[#keys]]) do
        raw[i] = { track.center[1] + s.r * math.cos(s.ang), track.center[2] + s.r * math.sin(s.ang) }
      end
    else
      raw = track.points
    end
    pts = {}
    for i, p in ipairs(raw) do
      local x, y = TrackToMapPos(track, mapID, p[1], p[2])
      if not x then pts = nil break end
      pts[i] = { x * CITY_W, y * CITY_H }
    end
  end
  if not pts and route.points then
    pts = {}
    for i, p in ipairs(route.points) do pts[i] = { p[1] / 100 * CITY_W, p[2] / 100 * CITY_H } end
  end
  local open = (track and mapID and track.outback) or (not (track and mapID) and route.outback)
  if pts and #pts >= (open and 2 or 3) then
    c:Poly(pts, col, 3, open)
    -- A small route, like the Org500 roof, also gets a ring so it can be found on the map.
    local minX, maxX, sumX, sumY = pts[1][1], pts[1][1], 0, 0
    for _, p in ipairs(pts) do
      minX, maxX = math.min(minX, p[1]), math.max(maxX, p[1])
      sumX, sumY = sumX + p[1], sumY + p[2]
    end
    if maxX - minX < 16 then c:Circle(sumX / #pts, sumY / #pts, 10, col, 2) end
  elseif route.center then
    local x, y = route.center[1] / 100 * CITY_W, route.center[2] / 100 * CITY_H
    local r = route.radii and (route.radii[#route.radii] / 100 * CITY_W) or 10
    c:Circle(x, y, r, col, 3)
  end
end

local function DrawRoutePanel(win, spot, route, track, col)
  local c = win.detailCanvas
  local shapes, toUV, live = RouteShapes(spot, route, track)
  local minU, maxU, minV, maxV
  for _, shape in ipairs(shapes) do
    for _, p in ipairs(shape) do
      minU, maxU = math.min(minU or p[1], p[1]), math.max(maxU or p[1], p[1])
      minV, maxV = math.min(minV or p[2], p[2]), math.max(maxV or p[2], p[2])
    end
  end
  local spanU, spanV = math.max(maxU - minU, 1), math.max(maxV - minV, 1)
  local scale = math.min((DETAIL_W - 40) / spanU, (DETAIL_H - 40) / spanV)
  local midU, midV = (minU + maxU) / 2, (minV + maxV) / 2
  local function place(u, v)
    return DETAIL_W / 2 + (u - midU) * scale, DETAIL_H / 2 + (v - midV) * scale
  end

  for _, shape in ipairs(shapes) do
    local pts = {}
    for i, p in ipairs(shape) do
      local x, y = place(p[1], p[2])
      pts[i] = { x, y }
    end
    local open = (track and track.outback) or (not track and route.outback)
    c:Poly(pts, col, 2, open)
    if spot.kind ~= "rings" then
      for i, p in ipairs(pts) do
        if not open or i == 1 or i == #pts then
          c:Dot(p[1], p[2], 16, col)
          c:Num(p[1], p[2], open and (i == 1 and "A" or "B") or i)
        end
      end
    end
  end
  win.toUV, win.place, win.live = toUV, place, live
end

local function DrawMap()
  local win = mapWin
  local list = MapSpots()
  if #list == 0 then return end
  if not mapIdx or mapIdx > #list then mapIdx = 1 end
  local spot = list[mapIdx]
  db.settings.lastMap = spot.id
  local route = ns.SPOT_MAPS.routes[spot.id]
  local col = MAP_COLORS[spot.faction] or MAP_COLORS.both

  local track = FindTrack(spot.name)
  -- An estimate is only a wider version of the sketch, so the map keeps showing the sketch.
  local estimated = track and track.estimated
  if estimated or (track and (not track.space or (track.kind == "rings" and not RingReady(track)))) then track = nil end
  local mapID = (track and track.mapID) or CityMapID(spot.city)
  win.spot, win.track, win.mapID = spot, track, mapID

  win.name:SetText(string.format("%s - %s  (%d of %d)", spot.name, spot.city, mapIdx, #list))
  win.cityCanvas:Reset()
  win.detailCanvas:Reset()

  if not ShowCityArt(win, mapID) then
    for _, outline in ipairs(ns.SPOT_MAPS.cities[spot.city].outlines) do
      local pts = {}
      for i, p in ipairs(outline) do pts[i] = { p[1] / 100 * CITY_W, p[2] / 100 * CITY_H } end
      win.cityCanvas:Poly(pts, OUTLINE_COLOR, 1)
    end
  end
  DrawCityRoute(win, spot, route, track, mapID, col)
  DrawRoutePanel(win, spot, route, track, col)

  if track then
    win.status:SetText("Calibrated on this client. This is your saved route.")
  elseif estimated then
    win.status:SetText("Laps count anywhere close to this route. To measure it yourself: /aic spot " .. spot.id)
  elseif route.survey then
    win.status:SetText("Rings measured on Classic Era. Not calibrated on this client yet: /aic spot " .. spot.id)
  else
    win.status:SetText("Sketch, so the location is approximate. Not calibrated yet: /aic spot " .. spot.id)
  end
  win.hint:SetText((spot.desc or spot.hint) .. " " .. LapRule(spot))
end

-- Your position, updated while the window is open. The dot is hidden when you're off the map.
local function UpdateMapPlayer(win)
  local cx, cy
  if win.mapID and C_Map.GetPlayerMapPosition then
    local pos = C_Map.GetPlayerMapPosition(win.mapID, "player")
    if pos then cx, cy = pos:GetXY() end
  end
  if cx and cy and not (cx == 0 and cy == 0) and cx >= 0 and cx <= 1 and cy >= 0 and cy <= 1 then
    win.cityDot:ClearAllPoints()
    win.cityDot:SetPoint("CENTER", win.city, "TOPLEFT", cx * CITY_W, -cy * CITY_H)
    win.cityDot:Show()
  else
    win.cityDot:Hide()
  end

  local x, y
  if win.live and win.track then
    local map, wx, wy, mx, my = GetPositions()
    local px, py = PosFor(win.track.space, wx, wy, mx, my)
    if px and map == win.track.mapID then x, y = win.place(win.toUV(px, py)) end
  end
  if x and x >= 0 and x <= DETAIL_W and y >= 0 and y <= DETAIL_H then
    win.detailDot:ClearAllPoints()
    win.detailDot:SetPoint("CENTER", win.detail, "TOPLEFT", x, -y)
    win.detailDot:Show()
  else
    win.detailDot:Hide()
  end
end

function ns.CreateMapPanel(parent, w, h, x)
  local p = CreateFrame("Frame", nil, parent)
  p:SetSize(w, h)
  p:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -62)
  p:SetClipsChildren(true)
  local bg = p:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetColorTexture(0.05, 0.06, 0.08, 1)
  local dot = p:CreateTexture(nil, "OVERLAY", nil, 2)
  dot:SetSize(8, 8)
  dot:SetColorTexture(1, 1, 0.2, 1)
  dot:Hide()
  return p, dot
end

function ns.CreateMapWindow()
  local f = CreateWindow("AzerothIdleCupMapFrame", 750, 480, "Azeroth Idle Cup maps")
  f:SetPoint("CENTER")
  f:SetMovable(true)
  f:EnableMouse(true)
  f:SetClampedToScreen(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f:SetFrameStrata("HIGH")
  f:Hide()
  tinsert(UISpecialFrames, "AzerothIdleCupMapFrame")

  local function step(by)
    local n = #MapSpots()
    mapIdx = ((mapIdx or 1) - 1 + by) % n + 1
    DrawMap()
  end
  local prev = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  prev:SetSize(70, 24)
  prev:SetPoint("TOPLEFT", f, "TOPLEFT", f.hasPortrait and PORTRAIT_INSET or 14, -32)
  prev:SetText("Previous")
  prev:SetScript("OnClick", function() step(-1) end)
  -- Pins the course you most recently started, with the TomTom arrow: the same as /aic course.
  f.courseBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  f.courseBtn:SetSize(84, 24)
  f.courseBtn:SetPoint("TOPLEFT", prev, "TOPRIGHT", 6, 0)
  f.courseBtn:SetText("Pin course")
  f.courseBtn:SetScript("OnClick", function() ns.CourseCommand("") end)
  local nxt = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  nxt:SetSize(70, 24)
  nxt:SetPoint("TOPRIGHT", f, "TOPRIGHT", -14, -32)
  nxt:SetText("Next")
  nxt:SetScript("OnClick", function() step(1) end)
  f.clearBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  f.clearBtn:SetSize(84, 24)
  f.clearBtn:SetPoint("TOPRIGHT", nxt, "TOPLEFT", -6, 0)
  f.clearBtn:SetText("Clear pins")
  f.clearBtn:SetScript("OnClick", function() ns.ClearPinsCommand() end)

  f.name = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  f.name:SetPoint("TOP", f, "TOP", 0, -38)

  f.city, f.cityDot = ns.CreateMapPanel(f, CITY_W, CITY_H, 14)
  f.detail, f.detailDot = ns.CreateMapPanel(f, DETAIL_W, DETAIL_H, 506)
  f.cityCanvas = NewCanvas(f.city)
  f.detailCanvas = NewCanvas(f.detail)
  f.tiles = {}

  f.status = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  f.status:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -388)
  f.status:SetWidth(722)
  f.status:SetJustifyH("LEFT")
  f.hint = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  f.hint:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -404)
  f.hint:SetWidth(722)
  f.hint:SetJustifyH("LEFT")

  local clock = 0
  f:SetScript("OnUpdate", function(self, elapsed)
    clock = clock + elapsed
    if clock >= TICK then
      clock = 0
      UpdateMapPlayer(self)
    end
  end)
  f:SetScript("OnShow", DrawMap)
  mapWin = f
end

-- How big a real track is if you're inside its outer limit, in yards, or nil if you're not.
local function SizeIfInTrack(track, map, wx, wy, mx, my)
  if track.mapID ~= map then return end
  local x, y = PosFor(track.space, wx, wy, mx, my)
  if not x then return end
  if track.kind == "rings" then
    if not RingReady(track) then return end
    local keys = BoundKeys(track)
    local outer = track.bounds[keys[#keys]]
    local ang, dist, dx, dy = Polar(track, x, y)
    if Inside(outer, dx, dy, ang, dist) then return ns.AvgR(outer) end
    return
  end
  if track.outback then
    if DistToLine(track.points, x, y) <= (track.side or track.radius) then
      return Dist(track.points[1][1], track.points[1][2], track.points[#track.points][1], track.points[#track.points][2]) / 2
    end
    return
  end
  local cx, cy = 0, 0
  for _, p in ipairs(track.points) do cx, cy = cx + p[1] / #track.points, cy + p[2] / #track.points end
  local size, near = 0, false
  for _, p in ipairs(track.points) do
    size = size + Dist(cx, cy, p[1], p[2]) / #track.points
    if Dist(x, y, p[1], p[2]) <= track.radius then near = true end
  end
  if near or PointInPoly(track.points, x, y) then return size end
end

-- The same for a spot with no track, going by its sketch. Sizes are converted from map percent to yards.
local function SizeIfInSketch(spot, map)
  local mapID = CityMapID(spot.city)
  local route = ns.SPOT_MAPS.routes[spot.id]
  if mapID ~= map or not route or not C_Map.GetPlayerMapPosition then return end
  local pos = C_Map.GetPlayerMapPosition(map, "player")
  if not pos then return end
  local x, y = pos:GetXY()
  if not x or not y or (x == 0 and y == 0) then return end
  x, y = x * 100, y * 100

  local yards = 14
  local _, left, _, right = MapWorldEdges(map)
  if left then yards = math.abs(right - left) / 100 end
  if route.center then
    local r = route.radii and route.radii[#route.radii] or 2
    local dx, dy = x - route.center[1], (y - route.center[2]) * 2 / 3 -- a map is 3:2
    if math.sqrt(dx * dx + dy * dy) <= r then return r * yards end
    return
  end
  if route.outback then
    local p, q = route.points[1], route.points[#route.points]
    if DistToLine(route.points, x, y, 2 / 3) * yards <= CHECKPOINT_SIDE + 5 then return Dist(p[1], p[2] * 2 / 3, q[1], q[2] * 2 / 3) * yards / 2 end
    return
  end
  if PointInPoly(route.points, x, y) then
    local cx, cy, size = 0, 0, 0
    for _, p in ipairs(route.points) do cx, cy = cx + p[1] / #route.points, cy + p[2] / #route.points end
    for _, p in ipairs(route.points) do size = size + Dist(cx, cy, p[1], p[2]) / #route.points end
    return size * yards
  end
end

-- The spot you're standing in. Spots can overlap, so the smallest one wins: on the Org500 roof you're
-- also inside Strength Circuit, but the roof is what you mean.
local function SpotHere()
  local map, wx, wy, mx, my = GetPositions()
  if not map then return end
  local best, bestSize
  for _, sp in ipairs(MapSpots()) do
    local track = FindTrack(sp.name)
    local size
    if track and track.space then
      size = SizeIfInTrack(track, map, wx, wy, mx, my)
    else
      size = SizeIfInSketch(sp, map)
    end
    if size and (not bestSize or size < bestSize) then best, bestSize = sp, size end
  end
  return best
end

-- Opens the map at a spot, given by id or name. Without one it opens the spot you're standing in, or
-- else the last one you had open, or else one in your current city.
OpenMap = function(which)
  if not mapWin then ns.CreateMapWindow() end
  local list = MapSpots()
  if which then
    which = which:lower()
    for i, sp in ipairs(list) do
      if sp.id == which or sp.name:lower() == which then mapIdx = i end
    end
  else
    local here = SpotHere()
    local want = here and here.id or db.settings.lastMap
    local found = false
    for i, sp in ipairs(list) do
      if sp.id == want then mapIdx, found = i, true break end
    end
    if not found and not mapIdx then
      local map = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
      for i, sp in ipairs(list) do
        if CityMapID(sp.city) == map then mapIdx = i break end
      end
    end
  end
  if mapWin:IsShown() then DrawMap() else mapWin:Show() end
  -- In front of the stats window it was opened from.
  if mapWin.Raise then mapWin:Raise() end
end

function ns.MapCommand(args)
  local arg = (args or ""):lower():match("^%s*(.-)%s*$")
  if arg == "" then
    if mapWin and mapWin:IsShown() then mapWin:Hide() else OpenMap() end
    return
  end
  for _, sp in ipairs(MapSpots()) do
    if sp.id == arg or sp.name:lower() == arg then
      OpenMap(arg)
      return
    end
  end
  Print("No map for '" .. arg .. "' on this client. Type /aic spot all to see the ids.")
end

---------------------------------------------------------------------------
-- Course pins: /aic test <course> marks a course on the world map (and the minimap, with TomTom)
---------------------------------------------------------------------------

local RING_PINS = 8 -- pins around a ring course, plus one in the middle
local PIN_COLOR = { 1, 0.82, 0 }
local testPins -- { spot, mapID, pins = { {x, y, title}, ... }, uids = TomTom waypoints }

-- The course to run, as 0-1 positions on its city map: the laps you'd run, in order, plus the middle of a ring.
-- A calibrated track is used as measured; anything else comes from the map sketch.
local function CoursePins(spot)
  local route = ns.SPOT_MAPS.routes[spot.id]
  local track = FindTrack(spot.name)
  if track and (not track.space or (track.kind == "rings" and not RingReady(track))) then track = nil end
  -- An estimate is only a wider version of the sketch, so pin the sketch, unless the estimate is a borrowed survey.
  if track and track.estimated and not (route and route.survey) then track = nil end
  local mapID = (track and track.mapID) or CityMapID(spot.city)
  if not mapID then return end
  -- A course borrowing another client's measurement (Org500 on WoW Forever) has no sketch to fall back on when
  -- estimates are off, so pin the measurement itself.
  if not track and route and route.survey then
    for _, p in ipairs(PRESET_TRACKS) do
      if p.name == spot.name and p.mapID == mapID then track = p break end
    end
  end

  local pins = {}
  local function add(x, y, title)
    if x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1 then pins[#pins + 1] = { x, y, title } end
  end

  if track and track.kind == "rings" then
    local keys = BoundKeys(track)
    local inner, outer = track.bounds[keys[1]], track.bounds[keys[#keys]]
    local cx, cy = track.center[1], track.center[2]
    add(TrackToMapPos(track, mapID, cx, cy))
    if #pins == 0 then return end
    pins[1][3] = "middle"
    for i = 1, RING_PINS do
      local ang = -math.pi + TWO_PI * (i - 1) / RING_PINS
      local r = ((BoundaryAt(inner, ang) or 0) + (BoundaryAt(outer, ang) or 0)) / 2
      local x, y = TrackToMapPos(track, mapID, cx + r * math.cos(ang), cy + r * math.sin(ang))
      add(x, y, tostring(i))
    end
  elseif track and track.outback then
    local a, b = track.points[1], track.points[#track.points]
    local x, y = TrackToMapPos(track, mapID, a[1], a[2])
    add(x, y, "A")
    x, y = TrackToMapPos(track, mapID, b[1], b[2])
    add(x, y, "B")
  elseif track then
    for i, p in ipairs(track.points) do
      local x, y = TrackToMapPos(track, mapID, p[1], p[2])
      add(x, y, tostring(i))
    end
  elseif route and route.outback then
    local a, b = route.points[1], route.points[#route.points]
    add(a[1] / 100, a[2] / 100, "A")
    add(b[1] / 100, b[2] / 100, "B")
  elseif route and route.points then
    for i, p in ipairs(route.points) do add(p[1] / 100, p[2] / 100, tostring(i)) end
  elseif route and route.radii then
    -- Ring sizes are in percent of the map's width, so the height is scaled to keep the circle round.
    local w, h = MapSize(mapID)
    local aspect = (w and h) and (w / h) or 1.5
    local cx, cy = route.center[1] / 100, route.center[2] / 100
    local r = route.radii[math.min(2, #route.radii)] / 100
    add(cx, cy, "middle")
    for i = 1, RING_PINS do
      local ang = TWO_PI * (i - 1) / RING_PINS
      add(cx + r * math.cos(ang), cy + r * aspect * math.sin(ang), tostring(i))
    end
  end
  if #pins == 0 then return end
  return mapID, pins
end

-- Without TomTom, the pins are drawn on the world map's own canvas and follow it as it pans and zooms.
local pinLayer
local function UpdatePinLayer()
  if not pinLayer then return end
  local shown = testPins and not testPins.uids and WorldMapFrame:GetMapID() == testPins.mapID
  pinLayer:SetShown(shown and true or false)
  if not shown then return end
  local canvas = pinLayer:GetParent()
  local w, h = canvas:GetWidth(), canvas:GetHeight()
  -- Keep the pins the same size on screen however far the map is zoomed in.
  local scale = WorldMapFrame.ScrollContainer.GetCanvasScale and WorldMapFrame.ScrollContainer:GetCanvasScale() or 1
  local size = 16 / scale
  for i, p in ipairs(testPins.pins) do
    local pin = pinLayer.pins[i]
    if not pin then
      pin = CreateFrame("Frame", nil, pinLayer)
      pin.dot = pin:CreateTexture(nil, "OVERLAY")
      pin.dot:SetAllPoints()
      pin.dot:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
      pin.label = pin:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
      pin.label:SetPoint("BOTTOM", pin, "TOP", 0, 1)
      pinLayer.pins[i] = pin
    end
    pin:SetSize(size, size)
    pin.dot:SetVertexColor(PIN_COLOR[1], PIN_COLOR[2], PIN_COLOR[3], 0.9)
    pin.label:SetText(p[3])
    pin:ClearAllPoints()
    pin:SetPoint("CENTER", canvas, "TOPLEFT", p[1] * w, -p[2] * h)
    pin:Show()
  end
  for i = #testPins.pins + 1, #pinLayer.pins do pinLayer.pins[i]:Hide() end
end

local function EnsurePinLayer()
  if pinLayer then return true end
  local canvas = WorldMapFrame and WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child
  if not canvas then return false end
  pinLayer = CreateFrame("Frame", nil, canvas)
  pinLayer:SetAllPoints()
  pinLayer:SetFrameLevel(canvas:GetFrameLevel() + 2000)
  pinLayer.pins = {}
  WorldMapFrame:HookScript("OnShow", UpdatePinLayer)
  hooksecurefunc(WorldMapFrame, "OnMapChanged", UpdatePinLayer)
  if WorldMapFrame.OnCanvasScaleChanged then hooksecurefunc(WorldMapFrame, "OnCanvasScaleChanged", UpdatePinLayer) end
  return true
end

-- Whether TomTom still has this waypoint. The player can remove our pins in TomTom itself.
local function WaypointAlive(uid)
  if type(uid) ~= "table" or not TomTom then return false end
  if not TomTom.IsValidWaypoint then return true end
  local ok, valid = pcall(TomTom.IsValidWaypoint, TomTom, uid)
  return ok and valid
end

-- Plain pins: not saved, no arrival ping, and not removed when you run past them.
local function AddPinWaypoint(i)
  local p = testPins.pins[i]
  local ok, uid = pcall(TomTom.AddWaypoint, TomTom, testPins.mapID, p[1], p[2], {
    title = testPins.spot.name .. " " .. p[3], from = "Azeroth Idle Cup", persistent = false, crazy = false,
    silent = true, minimap = true, world = true, cleardistance = 0, arrivaldistance = 0,
  })
  if ok and type(uid) == "table" then
    testPins.uids[i] = uid
    return uid
  end
end

local function ClearCoursePins()
  if not testPins then return false end
  if testPins.uids and TomTom and TomTom.RemoveWaypoint then
    -- Removing a waypoint also takes TomTom's arrow off it, so an arrow you've since pointed elsewhere stays.
    for _, uid in pairs(testPins.uids) do
      if WaypointAlive(uid) then pcall(TomTom.RemoveWaypoint, TomTom, uid) end
    end
  end
  testPins = nil
  UpdatePinLayer()
  return true
end
ns.ClearPinsCommand = function()
  if ClearCoursePins() then Print("Course pins cleared.") else Print("No course is pinned.") end
end

-- Pins a course. Returns a description of where the pins went, or nil and the reason they couldn't be placed.
local function PinCourse(spot)
  if ns.DemoRefuse() then return nil, "The demo tour only explains course pins." end
  local mapID, pins = CoursePins(spot)
  if not mapID then return nil, "Can't place " .. spot.name .. " on the map on this client." end

  ClearCoursePins()
  testPins = { spot = spot, mapID = mapID, pins = pins }
  if TomTom and TomTom.AddWaypoint then
    testPins.uids = {}
    for i in ipairs(pins) do AddPinWaypoint(i) end
    if next(testPins.uids) then return "the world map and minimap (TomTom)" end
    -- TomTom wouldn't take them (this map, say): fall back to our own pins.
    testPins.uids = nil
  end
  if EnsurePinLayer() then
    UpdatePinLayer()
    return "the world map (install TomTom to see them on the minimap too)"
  end
  testPins = nil
  return nil, "This client's world map can't show pins."
end

function ns.PinOrder(pins)
  if pins[1][3] == "A" then return "A and B, the ends of the out and back" end
  return pins[1][3] == "middle" and "the middle, then 1 to " .. (#pins - 1) .. " around the ring" or "1 to " .. #pins .. " in lap order"
end

function ns.FindCourse(arg)
  for _, sp in ipairs(MapSpots()) do
    if sp.id == arg or sp.name:lower() == arg then return sp end
  end
end

function ns.TestCommand(args)
  local arg = (args or ""):lower():match("^%s*(.-)%s*$")
  if arg == "" then
    if testPins then
      Print(string.format("Pinned: %s. /aic test clear removes the pins.", testPins.spot.name))
    else
      Print("/aic test <id> pins a course on the map; /aic test clear removes the pins. Type /aic spot all to see the ids.")
    end
    return
  end
  if arg == "clear" or arg == "off" then
    if ClearCoursePins() then Print("Course pins cleared.") else Print("No course is pinned.") end
    return
  end

  local spot = ns.FindCourse(arg)
  if not spot then
    Print("No course '" .. arg .. "' on this client. Type /aic spot all to see the ids.")
    return
  end
  local where, err = PinCourse(spot)
  if not where then Print(err) return end
  Print(string.format("Pinned %s on %s: %s. /aic test clear removes them. %s", spot.name, where, ns.PinOrder(testPins.pins), ns.ClearLink()))
  if spot.desc then Print(spot.desc) end
  Print(LapRule(spot))
end

-- Clicking a [Mark path] link in chat pins that course.
if type(EventRegistry) == "table" and EventRegistry.RegisterCallback then
  EventRegistry:RegisterCallback("SetItemRef", function(_, link)
    if link == ns.CLEAR_LINK then ns.ClearPinsCommand() return end
    if type(link) == "string" and link:sub(1, #ns.TRACK_PREFIX) == ns.TRACK_PREFIX then ns.OnTrackLink(link:sub(#ns.TRACK_PREFIX + 1)) return end
    if type(link) == "string" and link:sub(1, #ns.CALIB_PREFIX) == ns.CALIB_PREFIX then
      local cid = link:sub(#ns.CALIB_PREFIX + 1)
      if cid ~= "" then ns.SpotCommand(cid) end
      return
    end
    local id = type(link) == "string" and link:sub(1, #LINK_PREFIX) == LINK_PREFIX and link:sub(#LINK_PREFIX + 1)
    if id and id ~= "" then
      Journal("marklink", { spot = id })
      ns.TestCommand(id)
    end
  end)
end

---------------------------------------------------------------------------
-- /aic course: pins the course you most recently started, with a TomTom arrow that leads you round it
---------------------------------------------------------------------------

-- How close to a pin counts as reaching it, before the arrow moves on to the next. It's a share of the gap to the
-- pin's neighbours, within these limits: sketched routes can be tens of yards off where you actually run, and on a
-- ring you may run the inside or outside, while on a small course a fixed distance would reach several pins at once.
local ARRIVE_YARDS = 10
local ARRIVE_MIN, ARRIVE_MAX, ARRIVE_SHARE = 4, 40, 0.45

-- Each pin's position in the same world or map space the player's position comes in.
local function PinWorld(p)
  local top, left, bottom, right = MapWorldEdges(testPins.mapID)
  if top then return "world", left + (right - left) * p[1], top + (bottom - top) * p[2] end
  local w, h = MapSize(testPins.mapID)
  if w then return "map", p[1] * w, p[2] * h end
end

-- The arrive distance for each pin from first to last, which run round the course in order.
local function ArriveDistances(first, last)
  local pos = {}
  for i = first, last do
    local _, px, py = PinWorld(testPins.pins[i])
    if not px then return {} end
    pos[i] = { px, py }
  end
  local count = last - first + 1
  local arrive = {}
  for i = first, last do
    local prev, nxt = first + ((i - first - 1) % count), first + ((i - first + 1) % count)
    local gap = math.min(Dist(pos[i][1], pos[i][2], pos[prev][1], pos[prev][2]),
      Dist(pos[i][1], pos[i][2], pos[nxt][1], pos[nxt][2]))
    arrive[i] = math.max(ARRIVE_MIN, math.min(ARRIVE_MAX, gap * ARRIVE_SHARE))
  end
  return arrive
end

local function PointArrow(i)
  local nav = testPins and testPins.arrow
  if not nav or not testPins.uids or not TomTom or not TomTom.SetCrazyArrow then return end
  -- The pin may have been removed in TomTom since: put it back.
  local uid = testPins.uids[i]
  if not WaypointAlive(uid) then uid = AddPinWaypoint(i) end
  if not uid then return end
  nav.target = i
  local arrive = (nav.arrive and nav.arrive[i]) or ARRIVE_YARDS
  TomTom:SetCrazyArrow(uid, arrive, testPins.spot.name .. " " .. testPins.pins[i][3])
end

-- The arrow points at the next pin round the course. Reaching a pin moves it on, in whichever direction you're running.
UpdateCourseNav = function(map, wx, wy, mx, my)
  local nav = testPins and testPins.arrow
  if not nav or map ~= testPins.mapID then return end
  local ring = testPins.pins[1][3] == "middle"
  local first, last = ring and 2 or 1, #testPins.pins
  local count = last - first + 1
  if count < 2 then return end
  nav.arrive = nav.arrive or ArriveDistances(first, last)

  -- The nearest pin, and whether you've reached it.
  local best, arrived
  if ring then
    -- A ring's bands can be wider than its pins are apart, so a pin counts as reached when you pass its bearing
    -- from the middle, on whichever band you run.
    local space, cx, cy = PinWorld(testPins.pins[1])
    local x, y = PosFor(space, wx, wy, mx, my)
    if not x then return end
    local ang, far = atan2(y - cy, x - cx), Dist(x, y, cx, cy)
    local bestA, bestR
    for i = first, last do
      local _, px, py = PinWorld(testPins.pins[i])
      local a = math.abs(NormAngle(ang - atan2(py - cy, px - cx)))
      if not bestA or a < bestA then best, bestA, bestR = i, a, Dist(px, py, cx, cy) end
    end
    -- Within a quarter of the gap between pins, and not standing in the middle, where the bearing means little.
    -- The pins sit halfway between the inside and outside edges, so on a wide ring (Fountain Derby: pins at 22 yd,
    -- Inner laps from 2 to 7.5 yd) the tightest lap runs far inside them: only the very middle is left out.
    arrived = bestA <= math.pi / count / 2 and far >= bestR * 0.1 and far <= bestR * 2.5
  else
    local bestD
    for i = first, last do
      local space, px, py = PinWorld(testPins.pins[i])
      local x, y = PosFor(space, wx, wy, mx, my)
      if x then
        local d = Dist(x, y, px, py)
        if not bestD or d < bestD then best, bestD = i, d end
      end
    end
    arrived = best and bestD <= (nav.arrive[best] or ARRIVE_YARDS)
  end
  if not best then return end

  if not nav.target then
    -- Start at the nearest pin.
    PointArrow(best)
    return
  end
  if not arrived or best == nav.reached then return end

  local function step(i, dir) return first + ((i - first + dir) % count) end
  if nav.reached then
    if best == step(nav.reached, 1) then nav.dir = 1 elseif best == step(nav.reached, -1) then nav.dir = -1 end
  end
  nav.reached = best
  PointArrow(step(best, nav.dir or 1))
end

function ns.CourseCommand(args)
  local arg = (args or ""):lower():match("^%s*(.-)%s*$")
  if arg == "clear" or arg == "off" then
    if ClearCoursePins() then Print("Course pins cleared.") else Print("No course is pinned.") end
    return
  end

  -- The course you most recently started, or else the one you're standing in.
  local spot
  local name = char and char.lastCourse
  if name then
    for _, sp in ipairs(MapSpots()) do
      if sp.name == name then spot = sp break end
    end
    -- A track you made yourself isn't a built-in spot, but it can still be pinned.
    if not spot and FindTrack(name) then spot = { name = name } end
  end
  local how = "the course you most recently started"
  if not spot then
    spot = SpotHere()
    how = "the course you're standing in"
  end
  if not spot then
    Print("You haven't started a course yet. Start a lap on one, or type /aic test <id> to pin a course by name.")
    return
  end

  local where, err = PinCourse(spot)
  if not where then Print(err) return end
  local arrow = ""
  if testPins.uids and TomTom.SetCrazyArrow then
    testPins.arrow = {}
    local map, wx, wy, mx, my = GetPositions()
    if map then UpdateCourseNav(map, wx, wy, mx, my) end
    if not testPins.arrow.target then PointArrow(testPins.pins[1][3] == "middle" and 2 or 1) end
    arrow = " The TomTom arrow points to the next pin and moves on as you reach each one."
  else
    arrow = " Install TomTom to get an arrow as well."
  end
  Print(string.format("Pinned %s, %s, on %s: %s.%s /aic course clear removes them. %s", spot.name, how, where, ns.PinOrder(testPins.pins), arrow, ns.ClearLink()))
  if spot.desc then Print(spot.desc) end
  Print(LapRule(spot))
end

---------------------------------------------------------------------------
-- Estimated tracks: uncalibrated spots made countable from their map sketches
---------------------------------------------------------------------------

-- A sketch can be off by tens of yards, so most estimates are rings: a lap is any full circle around the
-- middle of the route, between two generous limits, which doesn't need you to touch exact points. A route
-- that doesn't wrap around its own middle has to use wide checkpoints instead. Each package ships routes for
-- its own client's maps (WoW Forever lays out Stormwind differently), so both clients get estimates.

local function CircleSamples(r)
  local samples = {}
  for i = 1, 16 do
    samples[i] = { ang = -math.pi + TWO_PI * i / 16, r = r }
  end
  return samples
end

local function EstimateTrack(spot, route, mapID)
  -- A spot measured on another client, like Org500 from Classic Era on WoW Forever, borrows that measurement.
  if route.survey then
    for _, p in ipairs(PRESET_TRACKS) do
      if p.name == spot.name and p.mapID == mapID then
        local t = DeepCopy(p)
        t.rev, t.project, t.estimated = nil, nil, true
        return t
      end
    end
    return
  end
  local top, left, bottom, right = MapWorldEdges(mapID)
  if not top then return end
  local function world(p)
    return left + (right - left) * p[1] / 100, top + (bottom - top) * p[2] / 100
  end
  local track = { name = spot.name, faction = spot.faction, mapID = mapID, space = "world", estimated = true }

  if route.radii then
    local yards = math.abs(right - left) / 100
    local x, y = world(route.center)
    track.kind, track.center, track.bounds = "rings", { x, y }, {}
    track.bands, track.bandNames = spot.bands, spot.bandNames
    local keys = BOUND_SETS[spot.bands or 3]
    for i, k in ipairs(keys) do
      local r = route.radii[i] * yards
      if i == 1 then r = r * 0.7 elseif i == #keys then r = r * 1.1 end
      track.bounds[k] = CircleSamples(r)
    end
    return track
  end

  local pts = {}
  for i, p in ipairs(route.points) do pts[i] = { world(p) } end

  if route.outback then
    -- The ends count from CHECKPOINT_SIDE yards away too, so a pin sketched a little off still gets touched.
    track.kind, track.outback, track.points = "checkpoints", true, pts
    track.radius, track.side = CHECKPOINT_SIDE + 5, CHECKPOINT_SIDE + 5
    return track
  end

  if route.checkpoints then
    -- Any line along the street counts. Checkpoints go every CHECKPOINT_STEP yards along the sketched route, so the
    -- nearest one is always on the stretch you're running, even where the loop doubles back close to itself (the
    -- Commons runs out along one side of its hall and back along the other). Each one reaches halfway to the next
    -- and CHECKPOINT_SIDE yards to either side. They overlap, but the nearest one wins, so you pass them in order.
    local dense, gap = {}, 0
    for i, p in ipairs(pts) do
      local q = pts[i % #pts + 1]
      local steps = math.max(1, math.ceil(Dist(p[1], p[2], q[1], q[2]) / CHECKPOINT_STEP))
      for k = 0, steps - 1 do
        dense[#dense + 1] = { p[1] + (q[1] - p[1]) * k / steps, p[2] + (q[2] - p[2]) * k / steps }
      end
      gap = math.max(gap, Dist(p[1], p[2], q[1], q[2]) / steps)
    end
    track.points, track.skip = dense, CHECKPOINT_SKIP
    track.radius = math.sqrt((gap / 2) ^ 2 + CHECKPOINT_SIDE ^ 2)
    return track
  end

  -- Laps circle the route's middle: its own center if the sketch gives one, or else the average corner.
  local cx, cy = 0, 0
  if route.center then
    cx, cy = world(route.center)
  else
    for _, p in ipairs(pts) do cx, cy = cx + p[1] / #pts, cy + p[2] / #pts end
  end
  -- Sample the route every few yards, so the limits follow its shape between the corners too.
  local dense = {}
  for i, p in ipairs(pts) do
    local q = pts[i % #pts + 1]
    local n = math.max(1, math.ceil(Dist(p[1], p[2], q[1], q[2]) / 8))
    for k = 0, n - 1 do
      dense[#dense + 1] = { p[1] + (q[1] - p[1]) * k / n, p[2] + (q[2] - p[2]) * k / n }
    end
  end
  local inner, outer = {}, {}
  for i, p in ipairs(dense) do
    local dx, dy = p[1] - cx, p[2] - cy
    local ang, r = atan2(dy, dx), math.sqrt(dx * dx + dy * dy)
    inner[i] = { ang = ang, r = math.max(2, math.min(r * 0.65, r - ESTIMATE_SLACK)) }
    outer[i] = { ang = ang, r = math.max(r * 1.35, r + ESTIMATE_SLACK) }
  end
  local function byAngle(a, b) return a.ang < b.ang end
  table.sort(inner, byAngle)
  table.sort(outer, byAngle)
  track.kind, track.bands, track.center = "rings", 1, { cx, cy }
  track.bounds = { stone = inner, outer = outer }
  return track
end

-- Rebuilt at each login, so better sketches reach existing installs. A real track of the same name wins.
local function BuildEstimates()
  for i = #db.tracks, 1, -1 do
    if db.tracks[i].estimated then
      trackState[db.tracks[i].name] = nil
      table.remove(db.tracks, i)
    end
  end
  if db.settings.estimates == false then return end
  for _, spot in ipairs(SPOTS) do
    local route = ns.SPOT_MAPS.routes[spot.id]
    local mapID = CityMapID(spot.city)
    if route and mapID and not FindTrack(spot.name) and not db.noEstimate[spot.name] then
      local track = EstimateTrack(spot, route, mapID)
      if track then db.tracks[#db.tracks + 1] = track end
    end
  end
end

function ns.EstimateCommand(args)
  local arg = (args or ""):lower():match("^%s*(.-)%s*$")
  if arg ~= "" and ns.DemoRefuse() then return end
  if arg == "on" then
    db.settings.estimates = true
    Journal("estimates", { on = true })
    db.noEstimate = {}
  elseif arg == "off" then
    db.settings.estimates = false
  elseif arg ~= "" then
    Print("Usage: /aic estimates [on|off]")
    return
  end
  if arg ~= "" then BuildEstimates() end
  local n = 0
  for _, t in ipairs(db.tracks) do
    if t.estimated then n = n + 1 end
  end
  Print(string.format("Estimated tracks are %s (%d active). They're guesses from the map sketches: /aic estimates on or off.",
    db.settings.estimates == false and "off" or "on", n))
end

---------------------------------------------------------------------------
-- Self-test (/aic selftest), also shown in Mechanic's Tests tab when Mechanic is installed
---------------------------------------------------------------------------

-- Each check returns { passed = true/false, message = "...", details = { { label, value, status }, ... } }.
-- passed = true with a "warn" detail is a warning: worth a look, but not a failure. Results are saved in
-- RoofLapsDB.selfTest (and by Mechanic in its own saved data), so they can be read after a /reload.
local selfResults = {}

local function Detail(list, label, value, status)
  list[#list + 1] = { label = label, value = tostring(value), status = status }
end

function ns.Summarize(details, okText)
  local fails, warns = 0, 0
  for _, d in ipairs(details) do
    if d.status == "fail" then fails = fails + 1 elseif d.status == "warn" then warns = warns + 1 end
  end
  if fails > 0 then
    return { passed = false, message = string.format("%d failed%s", fails, warns > 0 and (", " .. warns .. " to check") or ""), details = details }
  end
  return { passed = true, message = warns > 0 and string.format("%s (%d to check)", okText, warns) or okText, details = details }
end

-- A simulated lap of a course, in its own space: a circle in the tightest lap zone of a ring, or every
-- checkpoint in order on a loop. Returns how many laps it counted and the zone of the first one.
function ns.SimulatedLap(track)
  local laps, zoneSeen = 0, nil
  local ts = NewTrackState()
  lapSink = function(_, zone) laps = laps + 1; zoneSeen = zoneSeen or zone end
  local ok, err = pcall(function()
    if track.kind == "rings" then
      if not RingReady(track) then return end
      local keys = BoundKeys(track)
      local steps = 96
      for i = 0, steps + 12 do
        local ang = -math.pi + TWO_PI * (i % steps) / steps
        local r1 = BoundaryAt(track.bounds[keys[1]], ang)
        local r2 = BoundaryAt(track.bounds[keys[2]], ang)
        if not r1 or not r2 then return end
        local r = (r1 + r2) / 2
        StepTrack(track, ts, track.center[1] + r * math.cos(ang), track.center[2] + r * math.sin(ang))
      end
    else
      local pts = track.points or {}
      local n = #pts
      if track.outback then
        local order = {}
        for i = 1, n do order[#order + 1] = pts[i] end
        for i = n - 1, 1, -1 do order[#order + 1] = pts[i] end
        for i = 1, #order - 1 do
          local a, b = order[i], order[i + 1]
          for s = 0, 3 do
            local t = s / 4
            StepTrack(track, ts, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)
          end
        end
        StepTrack(track, ts, pts[1][1], pts[1][2])
        return
      end
      for leg = 0, n do
        local a, b = pts[leg % n + 1], pts[(leg + 1) % n + 1]
        for s = 0, 3 do
          local t = s / 4
          StepTrack(track, ts, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)
        end
      end
    end
  end)
  lapSink = nil
  if not ok then return 0, nil, err end
  return laps, zoneSeen
end

local SELF_TESTS = {
  { id = "client", name = "Client and interface version", category = "Setup", run = function()
      local d = {}
      local version, build, _, iface = GetBuildInfo()
      Detail(d, "Addon", (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version") or "?") .. " (" .. ADDON .. ")", "pass")
      Detail(d, "Game", string.format("%s (%s), interface %s", tostring(version), tostring(build), tostring(iface)), "pass")
      local info = (C_AddOns and C_AddOns.GetAddOnInfo) or GetAddOnInfo
      local reason = info and select(5, info(ADDON))
      if reason == "INTERFACE_VERSION" then
        Detail(d, "Interface", "The .toc doesn't list this client's interface number, so the game calls the addon out of date", "fail")
      else
        Detail(d, "Interface", "Up to date for this client", "pass")
      end
      return ns.Summarize(d, "Running on " .. tostring(version))
    end },

  -- The demo tour's guard: with the tour on, pinning a course and settings commands are refused, and nothing is sent.
  { id = "demoguard", name = "Demo tour guard", category = "Setup", run = function()
      local d, was = {}, ns.demo
      ns.demo, ns.demoQuiet = true, true
      local ok, pinned = pcall(PinCourse, SPOTS[1])
      Detail(d, "Course pins", (ok and not pinned) and "refused" or "NOT refused", (ok and not pinned) and "pass" or "fail")
      Detail(d, "Settings and wipe", ns.DemoRefuse() and "refused" or "NOT refused", ns.DemoRefuse() and "pass" or "fail")
      ns.demo, ns.demoQuiet = was, nil
      Detail(d, "Outside the demo", ns.DemoRefuse() and "refused" or "allowed", ns.DemoRefuse() and "fail" or "pass")
      return ns.Summarize(d, "The demo tour can't pin, send or change saved data")
    end },

  -- The What's new highlights (WhatsNew.lua): newest first, each X.Y.Z, short lines, none newer than this build.
  { id = "whatsnew", name = "What's new highlights", category = "Setup", run = function()
      local d = {}
      local problems = ns.WhatsNewCheck and ns.WhatsNewCheck() or { "WhatsNew.lua didn't load" }
      for _, p in ipairs(problems) do Detail(d, "Highlights", p, "fail") end
      return ns.Summarize(d, string.format("%d versions with highlights", ns.WhatsNew and #ns.WhatsNew or 0))
    end },

  { id = "saved", name = "Saved data and this character", category = "Setup", run = function()
      local d = {}
      if type(RoofLapsDB) ~= "table" or not db then
        Detail(d, "RoofLapsDB", "missing", "fail")
        return ns.Summarize(d, "")
      end
      local n = 0
      for _ in pairs(db.chars) do n = n + 1 end
      Detail(d, "Characters saved", n, "pass")
      Detail(d, "This character", tostring(charKey), char and "pass" or "fail")
      local consts = type(Constants) == "table" and Constants.CharacterNameSeparatorConsts
      if type(consts) == "table" and consts.CHARACTERNAME_SURNAME_SEPARATOR then
        local first = UnitName("player")
        local plain = first and db.chars[first .. "-" .. (GetNormalizedRealmName() or GetRealmName() or "")]
        Detail(d, "Surname in the key", (charKey or ""):find(" ") and "yes" or "no surname on this character",
          (charKey or ""):find(" ") and "pass" or "warn")
        if plain then Detail(d, "Old first-name-only entry", "still there; it merges in at this character's next login", "warn") end
      end
      return ns.Summarize(d, "This character's laps are saved")
    end },

  { id = "settings", name = "Settings ready for testing", category = "Setup", run = function()
      local d = {}
      Detail(d, "Estimated courses", db.settings.estimates == false and "off: most courses won't count (/aic estimates on)" or "on",
        db.settings.estimates == false and "warn" or "pass")
      Detail(d, "Lap messages", db.settings.chat and "on" or "off (/aic chat)", db.settings.chat and "pass" or "warn")
      Detail(d, "HUD", db.settings.hud and "on" or "off (/aic hud)", "pass")
      Detail(d, "Lap zone share", string.format("%d%%", db.settings.minzone or DEFAULT_MINZONE), "pass")
      return ns.Summarize(d, "Settings look right")
    end },

  { id = "optional", name = "Optional addons and game features", category = "Setup", run = function()
      local d = {}
      local tt = type(TomTom) == "table"
      Detail(d, "TomTom", tt and "installed" or "not installed: no minimap pins or arrow", tt and "pass" or "warn")
      if tt then
        for _, m in ipairs({ "AddWaypoint", "RemoveWaypoint", "SetCrazyArrow", "IsValidWaypoint" }) do
          Detail(d, "TomTom:" .. m, type(TomTom[m]) == "function" and "yes" or "missing", type(TomTom[m]) == "function" and "pass" or "warn")
        end
      end
      local menus = type(MenuUtil) == "table" and type(MenuUtil.CreateContextMenu) == "function"
      Detail(d, "Dropdown menus", menus and "yes" or "no: the stats buttons cycle instead", menus and "pass" or "warn")
      local links = type(EventRegistry) == "table" and type(EventRegistry.RegisterCallback) == "function"
      Detail(d, "[Mark path] links", links and "yes" or "no: the links won't click", links and "pass" or "warn")
      if ADDON:lower():find("forever", 1, true) then
        Detail(d, "Window portrait", PortraitFrameMixin and "yes" or "no: plain windows", PortraitFrameMixin and "pass" or "warn")
      end
      Detail(d, "Mechanic", MechanicLib() and "connected" or "not installed (fine for players)", "pass")
      return ns.Summarize(d, "Everything the addon can use is here")
    end },

  { id = "maps", name = "City maps convert to world positions", category = "Maps", run = function()
      local d = {}
      local cities = {}
      for city, data in pairs(ns.SPOT_MAPS.cities) do
        if (data.map or 0) > 0 then cities[#cities + 1] = city end
      end
      table.sort(cities)
      for _, city in ipairs(cities) do
        local id = CityMapID(city)
        local top, left, bottom, right = MapWorldEdges(id)
        if top then
          Detail(d, city, string.format("map %d, %.0f x %.0f yards", id, math.abs(right - left), math.abs(bottom - top)), "pass")
        else
          Detail(d, city, "map " .. tostring(id) .. " has no world position: its courses can't count", "fail")
        end
      end
      return ns.Summarize(d, #cities .. " city maps work")
    end },

  { id = "position", name = "Your position is available here", category = "Maps", run = function()
      local d = {}
      local map, wx, wy, mx, my = GetPositions()
      if not map then
        Detail(d, "Map", "none (in an instance, or loading)", "warn")
        return ns.Summarize(d, "")
      end
      local info = C_Map.GetMapInfo and C_Map.GetMapInfo(map)
      Detail(d, "Map", string.format("%d %s", map, info and info.name or ""), "pass")
      Detail(d, "World position", wx and string.format("%.1f, %.1f", wx, wy) or "unavailable", wx and "pass" or "warn")
      Detail(d, "Map position", mx and string.format("%.1f, %.1f", mx, my) or "unavailable", mx and "pass" or "warn")
      return ns.Summarize(d, "Position available on map " .. map)
    end },

  { id = "courses", name = "Every course has a route, description and track", category = "Courses", run = function()
      local d = {}
      local n = 0
      for _, spot in ipairs(SPOTS) do
        if SpotAvailable(spot) then
          n = n + 1
          local route = ns.SPOT_MAPS.routes[spot.id]
          local track = FindTrack(spot.name)
          local problem
          if not route then problem = "no route in SpotMaps.lua"
          elseif not spot.desc then problem = "no description"
          elseif not track and db.settings.estimates ~= false then problem = "no track (map edges missing?)"
          end
          local how = track and (track.estimated and "estimate" or "measured") or "no track (estimates off)"
          Detail(d, spot.name, problem or how, problem and "fail" or (track and "pass" or "warn"))
        end
      end
      return ns.Summarize(d, n .. " courses ready")
    end },

  { id = "laps", name = "Every course counts a simulated lap", category = "Courses", run = function()
      local d = {}
      local n = 0
      for _, track in ipairs(db.tracks) do
        if MapWorldEdges(track.mapID) or track.space == "map" then
          n = n + 1
          local laps, zone, err = ns.SimulatedLap(track)
          if err then
            Detail(d, track.name, "error: " .. tostring(err), "fail")
          elseif laps >= 1 then
            Detail(d, track.name, zone and ("1 lap, " .. BandName(track, zone)) or "1 lap", "pass")
          else
            Detail(d, track.name, "a lap along its route didn't count", "fail")
          end
        end
      end
      if n == 0 then Detail(d, "Courses", "none to test (estimates off and nothing measured?)", "warn") end
      return ns.Summarize(d, n .. " courses each counted a lap (nothing was recorded)")
    end },
}

local SELF_TEST_CATEGORIES = { "Setup", "Maps", "Courses" }

function ns.RunSelfTest(id)
  for _, t in ipairs(SELF_TESTS) do
    if t.id == id then
      local start = debugprofilestop and debugprofilestop()
      local ok, result = pcall(t.run)
      if not ok then result = { passed = false, message = "Error: " .. tostring(result), details = {} } end
      result.name, result.category = t.name, t.category
      result.duration = start and (debugprofilestop() - start) / 1000 or nil
      selfResults[id] = result
      return result
    end
  end
end

-- Runs every check and saves the results. Returns passed, total, and the number of warnings.
function ns.RunAllSelfTests(via)
  local passed, warns = 0, 0
  for _, t in ipairs(SELF_TESTS) do
    local r = ns.RunSelfTest(t.id)
    if r.passed then passed = passed + 1 end
    for _, dl in ipairs(r.details or {}) do if dl.status == "warn" then warns = warns + 1 end end
  end
  if db then
    local version, build, _, iface = GetBuildInfo()
    db.selfTest = {
      at = time(), addon = ADDON, character = charKey,
      version = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version"),
      game = string.format("%s (%s) %s", tostring(version), tostring(build), tostring(iface)),
      passed = passed, total = #SELF_TESTS, warnings = warns,
      results = DeepCopy(selfResults),
      log = DeepCopy(debugLog),
    }
  end
  DebugLog(string.format("Self-test: %d of %d passed, %d to check", passed, #SELF_TESTS, warns), "VALIDATION")
  Journal("selftest", { passed = passed, total = #SELF_TESTS, warnings = warns, via = via or "command",
    mechanic = MechanicLib() ~= nil, fresh = freshInstall or nil })
  return passed, #SELF_TESTS, warns
end

function ns.SelfTestCommand()
  local passed, total, warns = ns.RunAllSelfTests("command")
  for _, t in ipairs(SELF_TESTS) do
    local r = selfResults[t.id]
    local mark = not r.passed and "|cffff4444FAIL|r" or "|cff44ff44ok|r"
    Print(string.format("%s %s: %s", mark, t.name, r.message or ""))
    for _, dl in ipairs(r.details or {}) do
      if dl.status == "fail" or dl.status == "warn" then
        Print(string.format("    %s %s: %s", dl.status == "fail" and "|cffff4444x|r" or "|cffffcc00!|r", dl.label, dl.value))
      end
    end
  end
  local verdict = passed == total and (warns == 0 and "|cff44ff44all green|r" or "|cff44ff44passed|r, with a few things to check") or "|cffff4444some checks failed|r"
  Print(string.format("Self-test: %d of %d passed: %s. /reload saves the results.%s", passed, total, verdict,
    MechanicLib() and " They're also in Mechanic (/mech tests)." or ""))
end

-- Tell Mechanic about us, if it's installed: its Tests tab runs the checks above, and its Console shows the debug log.
local function RegisterWithMechanic()
  local M = MechanicLib()
  if not M or type(M.Register) ~= "function" then return end
  pcall(M.Register, M, ADDON, {
    version = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version") or "?",
    getDebugBuffer = function() return debugLog end,
    clearDebugBuffer = function() wipe(debugLog) end,
    tests = {
      getAll = function()
        local list = {}
        for _, t in ipairs(SELF_TESTS) do list[#list + 1] = { id = t.id, name = t.name, category = t.category } end
        return list
      end,
      getCategories = function() return SELF_TEST_CATEGORIES end,
      run = function(id)
        local r = ns.RunSelfTest(id)
        Journal("mechanic-test", { id = id, passed = r.passed and true or false })
        return r
      end,
      runAll = function() local p, t = ns.RunAllSelfTests("mechanic") return p, t end,
      getResult = function(id) return selfResults[id] end,
    },
  })
end

---------------------------------------------------------------------------
-- /aic compare: lap totals of your friends, party and target who also run the addon (alpha)
-- It asks over the hidden addon channel and answers come back by whisper, so nothing shows in chat. Every answer is
-- cached, so friends who are offline still show what they had when you last saw them. Only lap counts and the addon
-- version are sent. /aic compare share off stops answering.
---------------------------------------------------------------------------

-- Its own function, because the main chunk is near Lua's limit of 200 locals; ns.compare is the way in.
(function()
local COMM_PREFIX = "AIC1"
local COMPARE_WAIT = 3   -- seconds to wait for answers before printing the board
local REPLY_GAP = 10     -- answer the same player at most this often
local ASK_GAP = 15       -- a new round of questions at most this often
local ANSWER_WINDOW = 60 -- answers count for this long after we asked
local PEERS_MAX = 100
local lastAsk, answeredAt = nil, {}

local function Comm()
  return type(C_ChatInfo) == "table" and type(C_ChatInfo.SendAddonMessage) == "function" and C_ChatInfo or nil
end

local function MyRealm() return GetNormalizedRealmName() or GetRealmName() or "" end
-- Names in "Name-Realm" form, the way addon messages name their sender.
local function FullName(name)
  if type(name) ~= "string" or name == "" then return nil end
  name = name:gsub("%s+", "")
  return name:find("-", 1, true) and name or (name .. "-" .. MyRealm())
end
local function ShortName(full) return (full:gsub("%-" .. MyRealm():gsub("%p", "%%%0") .. "$", "")) end

-- Today, the last 7 days and all time: for the whole account and for this character.
local function MyTotals()
  local all = {}
  for _, c in pairs(db.chars) do all[#all + 1] = c end
  local function three(list) return { Totals(list, 1).laps, Totals(list, 7).laps, Totals(list).laps } end
  return three(all), char and three({ char }) or { 0, 0, 0 }
end

local function Send(msg, channel, target)
  local comm = Comm()
  if not comm or ns.demo then return false end -- the demo tour never sends anything to other players
  return (pcall(comm.SendAddonMessage, COMM_PREFIX, msg, channel, target))
end

local function Answer()
  local a, c = MyTotals()
  return string.format("S:%s:%d:%d:%d:%d:%d:%d", AddonVersion(), a[1], a[2], a[3], c[1], c[2], c[3])
end

local function OnAddonMessage(prefix, msg, channel, sender)
  if prefix ~= COMM_PREFIX or not db or type(msg) ~= "string" or type(sender) ~= "string" then return end
  sender = FullName(sender)
  if not sender or sender == FullName(UnitName("player")) then return end
  if msg == "Q" then
    if db.settings.share == false then return end
    local now = GetTime()
    if answeredAt[sender] and now - answeredAt[sender] < REPLY_GAP then return end
    answeredAt[sender] = now
    Send(Answer(), "WHISPER", sender)
  elseif msg:sub(1, 2) == "S:" then
    -- Only answers to a question of ours, so nobody can fill the cache unasked.
    if not lastAsk or GetTime() - lastAsk > ANSWER_WINDOW then return end
    local v, at, aw, aa, ct, cw, ca = msg:match("^S:([^:]*):(%d+):(%d+):(%d+):(%d+):(%d+):(%d+)$")
    if not v then return end
    db.peers = db.peers or {}
    db.peers[sender] = { at = time(), v = v, acct = { tonumber(at), tonumber(aw), tonumber(aa) },
      char = { tonumber(ct), tonumber(cw), tonumber(ca) } }
    local n, oldest, oldestKey = 0, nil, nil
    for k, p in pairs(db.peers) do
      n = n + 1
      if not oldest or p.at < oldest then oldest, oldestKey = p.at, k end
    end
    if n > PEERS_MAX then db.peers[oldestKey] = nil end
  end
end

-- Everyone worth asking: your target, your group and your friends, each with why they're listed.
function ns.CompareList()
  local list, seen = {}, {}
  local me = FullName(UnitName("player"))
  local function add(name, why, online)
    name = FullName(name)
    if name and name ~= me and not seen[name] then
      seen[name] = true
      list[#list + 1] = { name = name, why = why, online = online }
    end
  end
  if UnitExists("target") and UnitIsPlayer("target") and not UnitIsUnit("target", "player")
    and UnitFactionGroup("target") == UnitFactionGroup("player") then -- whispers don't cross factions
    add(GetUnitName("target", true), "target", UnitIsConnected("target"))
  end
  local raid = IsInRaid and IsInRaid()
  for i = 1, (raid and 40 or 4) do
    local unit = (raid and "raid" or "party") .. i
    if UnitExists(unit) then add(GetUnitName(unit, true), raid and "raid" or "party", UnitIsConnected(unit)) end
  end
  if type(C_FriendList) == "table" and C_FriendList.GetNumFriends then
    for i = 1, C_FriendList.GetNumFriends() or 0 do
      local info = C_FriendList.GetFriendInfoByIndex(i)
      if info and info.name then add(info.name, "friend", info.connected) end
    end
  end
  return list
end

function ns.Ago(t)
  local m = math.floor((time() - t) / 60)
  if m < 60 then return m .. " min ago" end
  if m < 48 * 60 then return math.floor(m / 60) .. " h ago" end
  return math.floor(m / 1440) .. " days ago"
end

function ns.PrintBoard(list)
  local a, c = MyTotals()
  Print("Lap board (alpha), today / 7 days / all time, whole account:")
  Print("  |cffaaaaaaNot tested with other players yet, so the numbers are a preview. If one looks wrong, please report it.|r")
  Print(string.format("  |cffffd100You|r: %d / %d / %d (this character %d / %d / %d)", a[1], a[2], a[3], c[1], c[2], c[3]))
  local rows, quiet = {}, {}
  for _, p in ipairs(list) do
    local peer = db.peers and db.peers[p.name]
    if peer then rows[#rows + 1] = { p = p, peer = peer } else quiet[#quiet + 1] = p end
  end
  table.sort(rows, function(x, y) return x.peer.acct[3] > y.peer.acct[3] end)
  for _, r in ipairs(rows) do
    local fresh = lastAsk and r.peer.at >= time() - ANSWER_WINDOW
    local when = fresh and "" or (", " .. (r.p.online and "no answer now" or "offline") .. ", last seen " .. ns.Ago(r.peer.at))
    Print(string.format("  %s (%s%s): %d / %d / %d (their character %d / %d / %d)", ShortName(r.p.name), r.p.why, when,
      r.peer.acct[1], r.peer.acct[2], r.peer.acct[3], r.peer.char[1], r.peer.char[2], r.peer.char[3]))
  end
  local none = {}
  for _, p in ipairs(quiet) do
    if p.online then none[#none + 1] = ShortName(p.name) end
  end
  if #none > 0 then Print("  No answer from " .. table.concat(none, ", ") .. " (not running Azeroth Idle Cup, or another faction).") end
  if #rows == 0 and #none == 0 then Print("  Nobody to compare with yet: target a player, join a group or add friends.") end
end

function ns.CompareCommand(args)
  if ns.DemoRefuse() then return end
  local sub, val = (args or ""):lower():match("^%s*(%S*)%s*(%S*)")
  if sub == "share" then
    if val == "on" then db.settings.share = nil elseif val == "off" then db.settings.share = false end
    Print("Sharing your lap totals is " .. (db.settings.share == false and "off" or "on")
      .. ". /aic compare share on or off. Only lap counts are sent, to players who ask.")
    return
  end
  local list = ns.CompareList()
  if not Comm() then Print("This client can't send addon messages, so the board shows saved totals only.") ns.PrintBoard(list) return end
  local now = GetTime()
  if lastAsk and now - lastAsk < ASK_GAP then ns.PrintBoard(list) return end
  lastAsk = now
  local channel = (IsInRaid and IsInRaid() and "RAID") or (IsInGroup and IsInGroup() and "PARTY") or nil
  if channel then Send("Q", channel) end
  local asked = 0
  for _, p in ipairs(list) do
    if p.online and p.why ~= "party" and p.why ~= "raid" then
      if Send("Q", "WHISPER", p.name) then asked = asked + 1 end
    end
  end
  DebugLog(string.format("Compare: asked %d players%s", asked, channel and (" and the " .. channel:lower()) or ""), "CORE", "verbose")
  Print(string.format("Asking %d players%s...", asked + (channel and GetNumGroupMembers() - 1 or 0), channel and " (and your group)" or ""))
  C_Timer.After(COMPARE_WAIT, function() ns.PrintBoard(list) end)
end

local function RegisterComm()
  if Comm() and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, COMM_PREFIX) end
end
ns.compare = { command = ns.CompareCommand, onMessage = OnAddonMessage, register = RegisterComm }
end)()

-- There's no settings window: the settings are commands, so /aic settings (or options) prints each one's current
-- value next to the command that changes it.
function ns.SettingsCommand()
  local function onoff(v) return v and "on" or "off" end
  Print("Settings (type the command to change one):")
  Print("  HUD: " .. onoff(db.settings.hud) .. "  -  /aic hud")
  Print("  Lap messages in chat: " .. onoff(db.settings.chat) .. "  -  /aic chat")
  Print(string.format("  Lap type: a zone needs %d%% of a lap  -  /aic minzone <0-50>", db.settings.minzone or DEFAULT_MINZONE))
  Print("  Estimated courses: " .. onoff(db.settings.estimates ~= false) .. "  -  /aic estimates on|off")
  Print("  Share your lap totals (compare): " .. onoff(db.settings.share ~= false) .. "  -  /aic compare share on|off")
  Print("  Chat logging: " .. ns.ChatLevel() .. (db.settings.chatLog and "" or " (the default)") .. "  -  /aic log off|basic|verbose")
end

function ns.HelpText()
  Print("/aic - open stats window")
  Print("/aic settings (or options) - your settings and the commands that change them")
  Print("/aic log off|basic|verbose - how much the addon logs to chat (lap messages, warnings and replies always show)")
  Print("/aic map - open the map of every lap spot; /aic map <id> opens one spot's map")
  Print("/aic test <id> - pin a course on the world map (and minimap, with TomTom); /aic test clear, [Clear] in chat or Clear pins in the map window removes them")
  Print("/aic estimates [on|off] - use guessed tracks for spots that aren't calibrated (on by default)")
  Print("/aic spot (or the Spots button in the stats window) - list the lap spots in this city; /aic spot <city> or /aic spot all lists others; /aic spot <id> walks you through calibrating one")
  Print("/aic course (or Pin course in the map window) - pin the course you most recently started, with a TomTom arrow that leads you round it; /aic course clear removes it")
  Print("/aic ring new <name> [faction] - calibrate a center-stone-and-rings track (see /aic ring)")
  Print("/aic track new <name> [faction] - calibrate a simple checkpoint loop (see /aic track)")
  Print("/aic track list | export <name> | delete <name>  (or the [Your tracks], [Export] and [Delete] links in chat)")
  Print("/aic hud (or the HUD button in the stats window) - toggle the on-screen HUD (off by default)   /aic chat - toggle lap messages (off by default)   /aic debug - position info")
  Print("/aic minzone <percent> - share of a lap a zone needs to count toward its type (default 10)")
  Print("/aic compare (alpha, not tested yet) - your laps next to your friends', party's and target's, if they run the addon (share on|off). The Compare button in the stats window does the same")
  Print("/aic selftest (or the Self-test button in the stats window) - check the addon works on this client: maps, courses, a simulated lap of each")
  Print("/aic wipe confirm - delete ALL saved lap data (tracks are kept)")
  Print("/aic demo - a two-minute tour of every feature, with made-up laps (demo next | back | off | list)   /aic whatsnew - what's new in this version")
end

-- The demo tour (Demo.lua) shows made-up data in the real windows. It reads the state below, swaps in in-memory
-- copies, and puts the real ones back when it ends. RoofLapsDB itself is never replaced, so nothing it shows is saved.
ns.DemoState = function(new)
  local old = { db = db, char = char, charKey = charKey, trackState = trackState, currentMap = currentMap,
    inZone = inZone, scope = scope, selectedSpot = selectedSpot, myFaction = myFaction }
  if new then
    db, char, charKey, trackState = new.db, new.char, new.charKey, new.trackState
    currentMap, inZone, scope, selectedSpot = new.currentMap, new.inZone, new.scope, new.selectedSpot
    UpdateHUD()
    RefreshUI()
  end
  return old
end
ns.OpenStats = function() if not ui then ns.CreateUI() end ui:Show() if ui.Raise then ui:Raise() end end
ns.OpenMap = function(which) OpenMap(which) end
ns.ShowSpots = function(city) ns.ListSpots(city) end
-- The tour's own pins (its pins step stages them for the course-arrow screenshot). TomTom doesn't save them
-- (persistent = false), and the tour removes them when it ends. Players' Pin course stays refused by the guard.
ns.DemoPins = function(id)
  local spot = ns.FindCourse(id)
  if not spot then return end
  local was = ns.demo
  ns.demo = false
  local where = PinCourse(spot)
  ns.demo = was
  return where
end
ns.DemoUnpin = function() return ClearCoursePins() end

SLASH_AZEROTHIDLECUP1 = "/aic"
SLASH_AZEROTHIDLECUP2 = "/idlecup"
SLASH_AZEROTHIDLECUP3 = "/org500"
SlashCmdList["AZEROTHIDLECUP"] = function(msg)
  if not db then return end
  local cmd, rest = (msg or ""):match("^(%S*)%s*(.-)%s*$")
  cmd = cmd:lower()
  -- Changing a setting or wiping laps changes saved data: not during the demo tour.
  if (cmd == "chat" or cmd == "wipe" or ((cmd == "log" or cmd == "minzone") and rest ~= "")) and ns.DemoRefuse() then return end

  if cmd == "" or cmd == "show" or cmd == "stats" then
    ToggleUI()
  elseif cmd == "demo" and ns.DemoCommand then
    ns.DemoCommand(rest)
  elseif (cmd == "whatsnew" or cmd == "new") and ns.ShowWhatsNew then
    ns.ShowWhatsNew(true)
  elseif cmd == "settings" or cmd == "options" then
    ns.SettingsCommand()
  elseif cmd == "log" then
    local want = rest:lower()
    if ns.LOG_LEVELS[want] then
      db.settings.chatLog = want
      Print("Chat logging: " .. want .. ".")
    elseif want == "" then
      Print("Chat logging: " .. ns.ChatLevel() .. (db.settings.chatLog and "" or " (the default)") .. ". Change it with /aic log off|basic|verbose.")
    else
      Print("Usage: /aic log off|basic|verbose")
    end
  elseif cmd == "spot" or cmd == "spots" then
    ns.SpotCommand(cmd == "spots" and "" or rest)
  elseif cmd == "map" or cmd == "maps" then
    ns.MapCommand(rest)
  elseif cmd == "course" then
    ns.CourseCommand(rest)
  elseif cmd == "test" then
    ns.TestCommand(rest)
  elseif cmd == "estimates" then
    ns.EstimateCommand(rest)
  elseif cmd == "ring" then
    ns.RingCommand(rest)
  elseif cmd == "track" then
    ns.TrackCommand(rest)
  elseif cmd == "hud" then
    ns.ToggleHUD()
  elseif cmd == "chat" then
    db.settings.chat = not db.settings.chat
    Print("Lap messages " .. (db.settings.chat and "on" or "off"))
  elseif cmd == "minzone" then
    local v = tonumber(rest)
    if v and v >= 0 and v <= 50 then
      db.settings.minzone = v
      Print(string.format("A zone must make up at least %d%% of a lap to count toward its type.", v))
    else
      Print(string.format("Currently %d%%. Usage: /aic minzone <0-50>", db.settings.minzone or DEFAULT_MINZONE))
    end
  elseif cmd == "compare" then
    ns.compare.command(rest)
  elseif cmd == "selftest" then
    ns.SelfTestCommand()
  elseif cmd == "debug" then
    ns.DebugCommand()
  elseif cmd == "wipe" then
    if rest:lower() == "confirm" then
      for _, c in pairs(db.chars) do
        c.days = {}
        c.session = NewSession()
      end
      Print("All lap data wiped.")
      UpdateHUD()
      RefreshUI()
    else
      Print("This deletes every character's lap history. Type /aic wipe confirm to proceed.")
    end
  elseif cmd == "help" or cmd == "?" then
    ns.HelpText()
  else
    Print(string.format("Unknown command '%s': /aic help lists them.", cmd))
  end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("PLAYER_LOGOUT")
f:RegisterEvent("CHAT_MSG_ADDON")

local tickersStarted = false

f:SetScript("OnEvent", function(_, event, arg1, arg2, arg3, arg4)
  if event == "CHAT_MSG_ADDON" then ns.compare.onMessage(arg1, arg2, arg3, arg4) return end
  if event == "ADDON_LOADED" and arg1 == ADDON then
    freshInstall = not RoofLapsDB
    RoofLapsDB = RoofLapsDB or {}
    db = RoofLapsDB
    db.tracks = db.tracks or {}
    db.chars = db.chars or {}
    db.settings = db.settings or {}
    db.noEstimate = db.noEstimate or {}
    -- Silent by default: no chat messages and no HUD unless the player turns them on
    -- (/aic chat, /aic hud). Older saved settings are reset to this default once.
    if (db.settings.version or 0) < 2 then
      db.settings.chat = false
      db.settings.hud = false
      db.settings.version = 2
    end
    if db.settings.minzone == nil then db.settings.minzone = DEFAULT_MINZONE end
    -- Chat logging is off by default on every build. Once: a dev install that already had saved data (a developer's
    -- game, which ran at basic before the default changed) gets basic saved, so an update never quiets it.
    if not db.settings.chatLogUpgraded then
      if db.settings.chatLog == nil and not freshInstall and ns.IsDevBuild() then db.settings.chatLog = "basic" end
      db.settings.chatLogUpgraded = true
    end

    -- One-time migration: laps used to be stored as plain totals; they are now kept per spot.
    -- Older data was all recorded on the Orgrimmar roof, so file it under that spot.
    if (db.dataVersion or 0) < 3 then
      local function mig(t)
        if t and not t.spots and (t.laps or 0) > 0 then
          t.spots = { Org500 = { laps = t.laps, z1 = t.z1 or 0, z2 = t.z2 or 0, z3 = t.z3 or 0, mixed = t.mixed or 0 } }
        end
      end
      for _, c in pairs(db.chars) do
        for _, d in pairs(c.days or {}) do mig(d) end
        mig(c.session)
      end
      db.dataVersion = 3
    end

    -- Install preset tracks (once per revision, so deleting one sticks until its rev is bumped).
    db.seeded = db.seeded or {}
    for _, p in ipairs(PRESET_TRACKS) do
      local key = p.name:lower()
      -- Presets are tied to the client flavor they were calibrated on (WOW_PROJECT_ID).
      if (p.project == nil or p.project == WOW_PROJECT_ID) and db.seeded[key] ~= p.rev then
        db.seeded[key] = p.rev
        local copy = DeepCopy(p)
        copy.rev = nil
        if copy.kind ~= "rings" then copy.radius = copy.radius or DEFAULT_RADIUS end
        local _, idx = FindTrack(p.name)
        if idx then db.tracks[idx] = copy else db.tracks[#db.tracks + 1] = copy end
      end
    end

  elseif event == "PLAYER_LOGIN" then
    if not db then return end
    myFaction = UnitFactionGroup("player")
    local realm = GetNormalizedRealmName() or GetRealmName()
    local name, surname = UnitName("player")
    local oldKey = name .. "-" .. realm
    charKey = oldKey
    -- WoW Forever characters have a surname, which UnitName returns second; elsewhere that's the realm.
    -- The game says which by defining the surname separator. A space keeps the "Name-Realm" format intact.
    local consts = type(Constants) == "table" and Constants.CharacterNameSeparatorConsts
    local sep = type(consts) == "table" and consts.CHARACTERNAME_SURNAME_SEPARATOR
    if type(sep) == "string" and sep ~= "" and type(surname) == "string" and surname ~= "" then
      charKey = name .. " " .. surname .. "-" .. realm
      -- Earlier versions saved characters under their first name only. Move that history to the full name.
      -- Two characters with the same first name shared it, so the first of them to log in gets it all.
      local old = db.chars[oldKey]
      if type(old) == "table" then
        local new = db.chars[charKey]
        if not new then
          db.chars[charKey] = old
        else
          -- Both exist (a login where the game hadn't given the surname yet, say): add the old days to this
          -- character's. Every stat in a day is a count, so they add up.
          new.days = new.days or {}
          for day, stats in pairs(old.days or {}) do
            new.days[day] = new.days[day] and MergeCounts(new.days[day], stats) or stats
          end
        end
        db.chars[oldKey] = nil
      end
    end
    char = db.chars[charKey]
    if not char then
      char = { days = {}, session = NewSession() }
      db.chars[charKey] = char
    end
    char.days = char.days or {}
    char.session = NormSession(char.session or NewSession())
    char.faction = myFaction
    BuildEstimates()
    local estimated = 0
    for _, t in ipairs(db.tracks) do if t.estimated then estimated = estimated + 1 end end
    DebugLog(string.format("Logged in as %s on %s; %d courses (%d estimated)", tostring(charKey), ADDON, #db.tracks, estimated), "LOAD", "basic")
    RegisterWithMechanic()
    ns.compare.register()

    if not tickersStarted then
      tickersStarted = true
      C_Timer.NewTicker(TICK, Tick)
      C_Timer.NewTicker(TIME_TICK, function()
        AccumTime()
        UpdateHUD()
        RefreshUI()
      end)
    end

    -- Intentionally silent on login (/aic debug reports inactive tracks).

  elseif event == "PLAYER_ENTERING_WORLD" then
    -- A loading screen ends the demo tour: its made-up data goes, and lap counting comes back.
    if ns.demo and ns.DemoEnd then ns.DemoEnd() end
    if ns.WhatsNewOnLogin then ns.WhatsNewOnLogin(freshInstall) end
    if not char then return end
    -- arg1 = isInitialLogin. A fresh login starts a new session; /reload keeps it.
    if arg1 then char.session = NewSession() end
    trackState = {}
    lastTimeStamp = GetTime()
    currentMap = nil
    inZone = false
    UpdateHUD()

  elseif event == "PLAYER_LOGOUT" then
    if ns.demo and ns.DemoEnd then ns.DemoEnd() end
    AccumTime()
  end
end)
