-- The demo tour (/aic demo): every step runs in the real windows on made-up data, the DEMO marker shows, the one
-- guard refuses pins, messages, calibrating and settings changes, lap counting pauses, and the real saved data is
-- exactly as it was when the tour ends.
local fails = 0
local function check(cond, s) if not cond then fails = fails + 1; log("FAIL " .. s) end end
local function ser(v)
  if type(v) ~= "table" then return tostring(v) end
  local keys = {}
  for k in pairs(v) do keys[#keys + 1] = tostring(k) end
  table.sort(keys)
  local parts = {}
  for _, k in ipairs(keys) do parts[#parts + 1] = k .. "=" .. ser(v[k] ~= nil and v[k] or v[tonumber(k)]) end
  return "{" .. table.concat(parts, ",") .. "}"
end
local function shown(f) return f and rawget(f, "demoMarker") and rawget(f.demoMarker, "shown") end

local ns = loadAddon("forever", "Horde", true)
slash("log basic")
-- One real lap on today's date, so there is real data to protect.
local me = next(RoofLapsDB.chars)
RoofLapsDB.chars[me].days[os.date("%Y-%m-%d")] = { laps = 3, secs = 100, zsecs = 50, spots = { Org500 = { laps = 3, z1 = 1, z2 = 1, z3 = 1, mixed = 0 } } }
slash("")                                 -- the stats window exists before the tour
local before = ser(RoofLapsDB)

local said = slash("demo")
check(ns.demo == true, "/aic demo starts the tour")
check(said:find("Tour:", 1, true) and said:find("HUD", 1, true), "step 1 explains the HUD in chat: " .. said:sub(1, 120))
check(ns.DemoState().charKey == "Demo Runner-Testrealm", "the windows read the made-up character")
check(rawget(_G, "AzerothIdleCupTour") and rawget(AzerothIdleCupTour, "shown") ~= false, "the tour panel shows")
check(shown(rawget(_G, "AzerothIdleCupFrame")) == true, "the stats window shows DEMO")
check(shown(rawget(_G, "AzerothIdleCupHUD")) == true, "the HUD shows DEMO")
local hud = rawget(_G, "AzerothIdleCupHUD")
check(hud and rawget(hud.text, "text") and hud.text.text:find("lap 62%%"), "the HUD shows the staged lap in progress")

-- Every step runs, and the last one says how to start for real.
local steps = { said }
for i = 2, #ns.DemoSteps do steps[i] = slash("demo next") end
for i, s in ipairs(steps) do check(s:find("Tour:", 1, true), "step " .. i .. " prints its lines") end
check(steps[#steps]:find("/aic demo replays", 1, true), "the last step says how to replay the tour")
check(shown(rawget(_G, "AzerothIdleCupMapFrame")) == true, "the map window shows DEMO")
-- The panel: the step's lines in it, beside the frame the step shows, at top centre with none, and where it's dragged.
local tour = rawget(_G, "AzerothIdleCupTour")
check(slash("demo types") and rawget(tour, "pp") == "TOPLEFT", "with the stats window, the panel sits beside it")
check(tour.body.text and tour.body.text:find("Inner, Middle or Outer", 1, true), "the panel shows the step's lines")
check(tour.count.text and tour.count.text:find("2/9", 1, true), "the panel shows the step count")
check(slash("demo quiet") and rawget(tour, "pp") == "TOP", "with no frame, the panel sits at top centre")
tour.scripts.OnDragStop(tour)
slash("demo types")
check(rawget(tour, "pp") == "TOP", "once dragged, the panel stays where the player put it")
check(slash("demo back"):find("Tour:", 1, true), "/aic demo back works")
check(slash("demo stats"):find("Laps/hr", 1, true), "/aic demo <step> jumps to a step")
check(slash("demo list"):find("1 laps", 1, true), "/aic demo list names the steps")
check(slash("demo nonsense"):find("Unknown tour step", 1, true), "an unknown step says so")

local pinsBefore = liveCount()
-- The guard: nothing that acts outside the addon's windows or changes saved data.
for _, cmd in ipairs({ "chat", "log off", "minzone 20", "wipe confirm", "course", "test org-roof", "compare",
    "compare share off", "ring new Demo", "track new Demo", "track delete Org500", "spot org-roof", "estimates off" }) do
  check(slash(cmd):find("Not during the demo tour", 1, true), "/aic " .. cmd .. " is refused during the tour")
end
check(liveCount() == pinsBefore, "the refused commands placed no TomTom waypoints")
-- The pins step stages the course pins (for the arrow screenshot), unsaved by TomTom; ending the tour removes them.
slash("demo pins")
local staged, persistent = liveCount(), false
for uid in pairs(tt.live) do if uid.opts.persistent ~= false then persistent = true end end
check(staged > 0 and not persistent, "the pins step pins the course in TomTom, unsaved (" .. staged .. " pins)")
check(slash("course"):find("Not during the demo tour", 1, true), "Pin course is still refused after the pins step")
-- Lap counting pauses: a whole lap round the roof records nothing.
local t
for _, x in ipairs(RoofLapsDB.tracks) do if x.name == "Org500" then t = x end end
if t and t.center then
  for i = 0, 40 do
    local a = i / 20 * 2 * math.pi
    cur.map, cur.x, cur.y = t.mapID, t.center[1] + 15 * math.cos(a), t.center[2] + 15 * math.sin(a)
    now = now + 0.3; tickers[1]()
  end
end
check(slash("demo off"):find("Demo tour ended", 1, true), "/aic demo off ends the tour")
check(liveCount() == 0, "ending the tour removes its pins")
check(ns.demo == false and ns.DemoState().charKey ~= "Demo Runner-Testrealm", "the real data is back")
check(shown(rawget(_G, "AzerothIdleCupFrame")) == false, "DEMO is gone from the stats window")
check(ser(RoofLapsDB) == before, "the saved data is exactly as before the tour")
check(slash("chat"):find("Lap messages", 1, true), "settings work again after the tour")
slash("chat")

-- A loading screen ends it too; logging out as well.
slash("demo")
fire("PLAYER_ENTERING_WORLD", false, true)
check(ns.demo == false, "a loading screen ends the tour")

-- Screenshot mode: dev builds only (DemoShots.lua isn't packaged).
slash("demo")
check(slash("demo shots"):find("Screenshot mode on", 1, true) and shown(rawget(_G, "AzerothIdleCupFrame")) == false,
  "dev build: /aic demo shots hides the marker")
slash("demo off")
SIM_PACKAGED = true
ns = loadAddon("forever", "Alliance", true)
SIM_PACKAGED = nil
local s1 = slash("demo")
check(s1:find("Fountain Derby", 1, true), "the Alliance tour shows Fountain Derby")
check(slash("demo shots"):find("Unknown demo option", 1, true), "packaged build: no screenshot mode")
slash("demo off")
log("fails=" .. fails)
return table.concat(out, "\n")
