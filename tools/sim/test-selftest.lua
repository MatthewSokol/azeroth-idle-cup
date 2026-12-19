local fails = 0
local function fail(s) fails = fails + 1; log("FAIL " .. s) end
local function check(cond, s) if not cond then fail(s) end end

local function totalLaps()
  local n = 0
  for _, c in pairs(RoofLapsDB.chars) do
    for _, d in pairs(c.days or {}) do n = n + (d.laps or 0) end
  end
  return n
end

-- A stand-in for Mechanic's MechanicLib, reached through LibStub the way the real one is.
local registered, logs
local fakeLib = {
  Categories = { CORE = "[Core]", LOAD = "[Load]", TRIGGER = "[Trigger]", VALIDATION = "[Validation]" },
  Register = function(self, name, caps) registered[name] = caps end,
  Log = function(self, name, msg, cat) logs[#logs + 1] = name .. " " .. tostring(cat) .. " " .. msg end,
}
local function withMechanic(on)
  registered, logs = {}, {}
  LibStub = on and setmetatable({}, { __call = function(_, lib) if lib == "MechanicLib-1.0" then return fakeLib end end }) or false
end

-- 1) On both clients, with nothing wrong, every check passes and no lap is recorded.
for _, pkg in ipairs({ "forever" }) do
  withMechanic(true)
  Constants = false
  local ns = loadAddon(pkg, "Horde", true)
  local e = EDGES[1454]
  cur.map, cur.x, cur.y = 1454, e.left + (e.right - e.left) * 0.5, e.top + (e.bottom - e.top) * 0.5
  local before = totalLaps()
  local said = slash("selftest")
  local st = RoofLapsDB.selfTest
  log(string.format("%s: %s", pkg, said:match("Self%-test: [^|]*") or said:sub(1, 200)))
  check(st and st.passed == st.total and st.total == 10, pkg .. " all checks pass")
  check(totalLaps() == before, pkg .. " records no laps")
  local lapDetails = st and st.results.laps and st.results.laps.details or {}
  log(string.format("%s: simulated laps on %d courses, first: %s = %s", pkg, #lapDetails,
    lapDetails[1] and lapDetails[1].label or "?", lapDetails[1] and lapDetails[1].value or "?"))
  check(#lapDetails == #RoofLapsDB.tracks and #lapDetails >= 20, pkg .. " every course simulated")
  for _, d in ipairs(lapDetails) do check(d.status == "pass", pkg .. " lap on " .. d.label .. ": " .. d.value) end

  -- Mechanic: registered under the folder name, with tests it can list, run and read back, and the log.
  local caps = registered["AzerothIdleCup-" .. pkg]
  check(caps and caps.tests, pkg .. " registered with Mechanic")
  if caps then
    local p, t = caps.tests.runAll()
    check(p == 10 and t == 10, pkg .. " Mechanic runAll")
    check(#caps.tests.getAll() == 10 and #caps.tests.getCategories() == 3, pkg .. " Mechanic test list")
    check(caps.tests.getResult("maps") and caps.tests.getResult("maps").passed, pkg .. " Mechanic getResult")
    local buf = table.concat(caps.getDebugBuffer(), "\n")
    check(buf:find("Logged in as", 1, true) and buf:find("Self-test:", 1, true), pkg .. " debug buffer")
  end
  check(table.concat(logs, "\n"):find("[Load] Logged in as", 1, true), pkg .. " logs reach Mechanic's console")
end

-- 2) Without Mechanic nothing breaks, and the self-test still runs and saves.
withMechanic(false)
loadAddon("forever", "Alliance", true)
local said2 = slash("selftest")
check(RoofLapsDB.selfTest and RoofLapsDB.selfTest.passed == 10, "self-test without Mechanic")
check(not said2:find("/mech tests", 1, true), "no Mechanic hint when it isn't installed")

-- 3) It catches real problems: a city map with no world position, and a course that can't count a lap.
withMechanic(false)
loadAddon("forever", "Alliance", true)
local saved = EDGES[1457]
EDGES[1457] = nil
slash("selftest")
EDGES[1457] = saved
local st = RoofLapsDB.selfTest
check(not st.results.maps.passed, "a broken city map fails the maps check")
log("broken Darnassus map: " .. st.results.maps.message)
loadAddon("forever", "Alliance", true)
for _, t in ipairs(RoofLapsDB.tracks) do
  if t.name == "Canal Dash" then t.bounds.outer = { { ang = 0, r = 0.01 } } end
end
slash("selftest")
st = RoofLapsDB.selfTest
check(not st.results.laps.passed, "a course that can't count fails the laps check")
log("broken Canal Dash: " .. st.results.laps.message)

LibStub = false
log("fails=" .. fails)
return table.concat(out, "\n")
