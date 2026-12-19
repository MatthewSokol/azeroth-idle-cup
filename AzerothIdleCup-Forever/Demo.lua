--[[
  Azeroth Idle Cup: the demo tour (/aic demo).

  It walks the player through every feature in the real windows, with made-up characters and laps. While it runs:
  - lap counting and time online are paused, and the windows read an in-memory copy of the data (ns.DemoState);
    RoofLapsDB is never replaced or written, so nothing of the demo is saved;
  - ns.DemoRefuse (AzerothIdleCup.lua) refuses pins, compare messages, calibrating and settings changes;
  - every window of the addon shows a DEMO marker.
  /aic demo off, /reload, a loading screen or logging out ends it and puts the real data back.
]]

local ADDON, ns = ...

local function Print(msg) print("|cff33ccffAzeroth Idle Cup:|r " .. tostring(msg)) end

---------------------------------------------------------------------------
-- The DEMO marker: on every window of the addon while the tour runs
---------------------------------------------------------------------------

local marked = {}

-- Called by every window of the addon when it's made (and by the tour panel).
function ns.DemoMark(f)
  if not f or not f.CreateFontString then return end
  local m = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  m:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", -28, 2)
  m:SetText("|cffff3333DEMO|r")
  f.demoMarker = m
  marked[#marked + 1] = m
  if m.SetShown then m:SetShown(ns.demo and not ns.demoShots or false) end
end

function ns.DemoMarkers()
  for _, m in ipairs(marked) do
    if m.SetShown then m:SetShown(ns.demo and not ns.demoShots or false) end
  end
end

---------------------------------------------------------------------------
-- Made-up data: obviously fake characters on a made-up realm
---------------------------------------------------------------------------

local REALM = "Testrealm"
local ME = "Demo Runner-" .. REALM

-- The spot the tour shows: Org500 for the Horde, Fountain Derby for the Alliance (spots are per faction).
local function Showcase()
  if UnitFactionGroup("player") == "Alliance" then
    return { name = "Fountain Derby", id = "sw-fountain", city = "Stormwind City", other = "Org500" }
  end
  return { name = "Org500", id = "org-roof", city = "Orgrimmar", other = "Fountain Derby" }
end

local function Copy(v)
  if type(v) ~= "table" then return v end
  local t = {}
  for k, x in pairs(v) do t[k] = Copy(x) end
  return t
end

-- One made-up day at a spot: laps split over the three bands, a few mixed, and the time online.
local function Day(laps, spot, secs)
  local z1, z3 = math.floor(laps * 0.35), math.floor(laps * 0.15)
  return { laps = laps, secs = secs, zsecs = math.floor(secs * 0.7),
    spots = { [spot] = { laps = laps, z1 = z1, z2 = laps - z1 - z3, z3 = z3, mixed = math.floor(laps / 8) } } }
end

-- Thirty-odd days of laps for three characters: you, an alt of the same faction and one of the other faction.
function ns.DemoData(real)
  local show = Showcase()
  local mine = UnitFactionGroup("player") or "Horde"
  local other = mine == "Horde" and "Alliance" or "Horde"
  local chars = {
    [ME] = { faction = mine, days = {}, session = Day(14, show.name, 1500), lastCourse = show.name },
    ["Sample Rogue-" .. REALM] = { faction = mine, days = {}, session = Day(0, show.name, 0) },
    ["Testy Mage-" .. REALM] = { faction = other, days = {}, session = Day(0, show.other, 0) },
  }
  local now = time()
  for i = 0, 34 do
    local key = date("%Y-%m-%d", now - i * 86400)
    if i % 3 ~= 2 then chars[ME].days[key] = Day(20 + (i * 7) % 23, show.name, 3600 + (i * 541) % 3600) end
    if i % 4 == 1 then chars["Sample Rogue-" .. REALM].days[key] = Day(9 + i % 11, show.name, 2400) end
    if i % 5 == 0 then chars["Testy Mage-" .. REALM].days[key] = Day(12 + i % 9, show.other, 3000) end
  end
  local db = { tracks = Copy(real.db.tracks), settings = Copy(real.db.settings), chars = chars,
    noEstimate = Copy(real.db.noEstimate or {}), seeded = {} }
  db.settings.hud = true
  local track, lap
  for _, t in ipairs(db.tracks) do if t.name == show.name then track = t end end
  -- The HUD's lap in progress: 62% round, in the middle band.
  local ts = {}
  if track then ts[track.name] = { total = 0.62 * 2 * math.pi, zone = 2, count = 0, zang = { 0, 0, 0 }, started = true } end
  return { db = db, char = chars[ME], charKey = ME, trackState = ts, currentMap = track and track.mapID,
    inZone = track ~= nil, scope = { kind = "me" }, selectedSpot = nil }, show
end

---------------------------------------------------------------------------
-- The tour
---------------------------------------------------------------------------

local real, demo, show -- the real state (put back at the end), the made-up one, and the showcase spot
local demoPinned = false -- the pins step pinned a course, to remove when the tour ends
local step = 0

-- Moves the windows to a new view of the made-up data.
local function View(changes)
  for k, v in pairs(changes) do demo[k] = v end
  ns.DemoState(demo)
end

local STEPS = {
  { id = "laps", frame = "AzerothIdleCupHUD", title = "Laps count themselves", run = function()
      View({ scope = { kind = "me" }, selectedSpot = nil })
      return { "Azeroth Idle Cup counts your laps by itself: no start or stop button. Just run.",
        "The HUD at the top of the screen (/aic hud) shows today's laps and the lap you're on: 62% round " .. show.name .. ", in the Middle band." }
    end },
  { id = "types", frame = "AzerothIdleCupFrame", title = "Lap types and mixed laps", run = function()
      View({ selectedSpot = show.name })
      ns.OpenStats()
      return { "The stats window (/aic) types each " .. show.name .. " lap Inner, Middle or Outer by the band you ran.",
        "A lap that wanders between bands counts as the tightest one it held, and Mixed shows how many did." }
    end },
  { id = "stats", frame = "AzerothIdleCupFrame", title = "Stats over time", run = function()
      View({ selectedSpot = show.name })
      ns.OpenStats()
      return { "Each row is a window: Session (since login), Today, 7 days, 30 days and All time.",
        "Laps/hr counts all your time online; Laps/hr (zone) only time on a map with a course." }
    end },
  { id = "chars", frame = "AzerothIdleCupFrame", title = "Every character", run = function()
      View({ scope = { kind = "all" }, selectedSpot = nil })
      ns.OpenStats()
      return { "Now it's all your characters together. Click the character button at the top left to pick one character, a ruleset or a faction.",
        "The spot button beside it picks one course, grouped by city." }
    end },
  { id = "spots", title = "16 courses in six cities", run = function()
      ns.ShowSpots(show.city)
      return { "Above: /aic spot lists the courses in the city you're in (the Spots button in the stats window does the same).",
        "Each has a description and a [Mark path] link. There are 16 in Orgrimmar, Undercity, Thunder Bluff, Stormwind, Ironforge and Darnassus." }
    end },
  { id = "map", frame = "AzerothIdleCupMapFrame", title = "A map of every course", run = function()
      ns.OpenMap(show.id)
      return { "The map window (/aic map, or Map in the stats window) shows each route, with you on it.",
        "Previous and Next step through every course." }
    end },
  { id = "pins", frame = "AzerothIdleCupMapFrame", title = "Course pins and the arrow", run = function()
      ns.OpenMap(show.id)
      demoPinned = ns.DemoPins(show.id) ~= nil
      return { "Pin course (or /aic course) pins the course you last ran on the world map, numbered in lap order: " .. show.name .. " is pinned now (press M).",
        "With TomTom, the pins show on the minimap too and an arrow leads you round. Ending the tour removes these pins." }
    end },
  { id = "quiet", title = "Silent by default", run = function()
      Print("|cffaaaaaa(example)|r Lap complete on " .. show.name .. " - Middle  [today 31, session 15]")
      return { "Out of the tour, nothing shows until you ask: the HUD and lap messages like the example above are off.",
        "/aic hud turns the HUD on, /aic chat the lap messages, and /aic settings lists every setting." }
    end },
  { id = "tracks", title = "Measure your own course", run = function()
      return { "Most courses run on estimates traced from the map. /aic spot <id> walks you through measuring one where you stand.",
        "Or make your own: /aic ring new <name> for a ring round a centre, /aic track new <name> for a loop of checkpoints.",
        "That's the tour. To start for real, go to " .. show.name .. " and run a lap, then type /aic. /aic demo replays this tour." }
    end },
}

local panel

local function Say(lines)
  for _, l in ipairs(lines) do Print("|cffffd100Tour:|r " .. l) end
end

-- The panel sits beside the right edge of the frame the step shows and moves with it; with no frame (or one that
-- isn't shown) it sits at top centre. Once the player drags it, it stays where they put it.
local function Place(s)
  if not panel or panel.dragged then return end
  local target = s.frame and _G[s.frame]
  panel:ClearAllPoints()
  if type(target) == "table" and target.IsShown and target:IsShown() then
    panel:SetPoint("TOPLEFT", target, "TOPRIGHT", 8, 0)
  else
    panel:SetPoint("TOP", UIParent, "TOP", 0, -24)
  end
end

local function ShowStep(i)
  step = i
  local s = STEPS[i]
  local lines = s.run() or {}
  if panel then
    panel.count:SetText(string.format("Step %d/%d: |cffffffff%s|r", i, #STEPS, s.title))
    panel.body:SetText(table.concat(lines, "\n\n"))
    local h = panel.body.GetStringHeight and panel.body:GetStringHeight()
    panel:SetHeight(math.max(150, 100 + (type(h) == "number" and h or 60)))
    if panel.back.SetEnabled then panel.back:SetEnabled(i > 1) end
    panel.next:SetText(i < #STEPS and "Next" or "Finish")
    panel:Show()
    Place(s)
  end
  Say(lines)
end

-- In the addon's own window style (the stats and map windows'), with the step's lines, Back, Next and End tour.
local function CreatePanel()
  local f = ns.CreateWindow("AzerothIdleCupTour", 300, 150, "Azeroth Idle Cup tour")
  f:SetPoint("TOP", UIParent, "TOP", 0, -24)
  f:SetFrameStrata("DIALOG")
  f:SetMovable(true)
  f:EnableMouse(true)
  f:SetClampedToScreen(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() self.dragged = true end)
  -- Its X ends the tour, like End tour.
  local x = rawget(f, "CloseButton") or _G["AzerothIdleCupTourCloseButton"]
  if type(x) == "table" and x.SetScript then x:SetScript("OnClick", function() ns.DemoCommand("off") end) end
  f.count = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  f.count:SetPoint("TOPLEFT", f, "TOPLEFT", f.hasPortrait and 62 or 14, -32)
  f.count:SetPoint("RIGHT", f, "RIGHT", -12, 0)
  f.count:SetJustifyH("LEFT")
  f.body = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.body:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -62)
  f.body:SetWidth(272)
  f.body:SetJustifyH("LEFT")
  f.body:SetJustifyV("TOP")
  local function button(text, x, onClick)
    local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    b:SetSize(86, 22)
    b:SetPoint("BOTTOM", f, "BOTTOM", x, 10)
    b:SetText(text)
    b:SetScript("OnClick", onClick)
    return b
  end
  f.back = button("Back", -92, function() ns.DemoCommand("back") end)
  f.next = button("Next", 0, function() ns.DemoCommand("next") end)
  f.close = button("End tour", 92, function() ns.DemoCommand("off") end)
  f.dragged = false
  f:Hide()
  panel = f
end

local function Start()
  if ns.demo then return end
  real = ns.DemoState()
  if panel then panel.dragged = false end
  if not real.db or not real.char then Print("Log in fully first, then /aic demo.") return end
  demo, show = ns.DemoData(real)
  ns.demo = true
  ns.DemoState(demo)
  if not panel then CreatePanel() end
  ns.DemoMarkers()
  Print("Demo tour: made-up characters and laps, marked DEMO. Lap counting pauses and nothing is saved. Next, Back and End tour are on the panel (or /aic demo next | back | off).")
end

-- Ends the tour and puts the real data back. Called by /aic demo off, End tour, a loading screen and logging out.
function ns.DemoEnd()
  if not ns.demo then return end
  ns.demo, ns.demoShots = false, false
  if demoPinned then ns.DemoUnpin() demoPinned = false end
  if panel then panel:Hide() end
  ns.DemoMarkers()
  ns.DemoState(real)
  real, demo, step = nil, nil, 0
  Print("Demo tour ended: your own laps are back, and lap counting is on again.")
end

function ns.DemoCommand(args)
  local arg = (args or ""):lower():match("^%s*(.-)%s*$")
  if arg == "off" or arg == "end" or arg == "stop" then
    if ns.demo then ns.DemoEnd() else Print("The demo tour isn't running. /aic demo starts it.") end
    return
  end
  if arg == "list" then
    local names = {}
    for i, s in ipairs(STEPS) do names[#names + 1] = i .. " " .. s.id end
    Print("Tour steps: " .. table.concat(names, ", ") .. ". /aic demo <step> jumps to one.")
    return
  end
  if arg == "shots" then
    if not ns.DemoShotsAllowed then Print("Unknown demo option 'shots': /aic demo list shows the steps.") return end
    if not ns.demo then Start() end
    ns.demoShots = not ns.demoShots
    ns.DemoMarkers()
    Print("Screenshot mode " .. (ns.demoShots and "on: the DEMO marker is hidden." or "off."))
    return
  end
  local target
  if arg == "" or arg == "start" then target = ns.demo and step or 1
  elseif arg == "next" then target = step + 1
  elseif arg == "back" or arg == "prev" then target = math.max(1, step - 1)
  else
    target = tonumber(arg)
    for i, s in ipairs(STEPS) do if s.id == arg then target = i end end
    if not target or not STEPS[target] then Print("Unknown tour step '" .. arg .. "': /aic demo list shows them.") return end
  end
  if not ns.demo then Start() end
  if not ns.demo then return end
  if target > #STEPS then ns.DemoEnd() return end
  ShowStep(math.max(1, target))
end

ns.DemoSteps = STEPS
