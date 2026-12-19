-- The test journal: in-game events that prove release-checklist steps, saved for tools/journal-report.js.
local fails = 0
local function fail(s) fails = fails + 1; log("FAIL " .. s) end
local function check(cond, s) if not cond then fail(s) end end

C_AddOns = { GetAddOnMetadata = function(_, key) return key == "Version" and "1.1.0" or nil end, GetAddOnInfo = false }
local function entries(ev)
  local list = {}
  for _, e in ipairs(RoofLapsDB.journal or {}) do if e.ev == ev then list[#list + 1] = e end end
  return list
end

-- Grommash Dash, the preset measured on Forever: walk its 8 checkpoints in world coordinates, back to the first.
local HOLD = { {-4163.3, 1929.1}, {-4153.4, 1938.1}, {-4140.2, 1937.2}, {-4130.7, 1927.7}, {-4132.2, 1913.3},
  {-4142.6, 1904.4}, {-4156.2, 1905.6}, {-4164.4, 1916.1} }
local function runHold()
  cur.map = 1454
  for leg = 0, #HOLD do
    local a, b = HOLD[(leg % #HOLD) + 1], HOLD[((leg + 1) % #HOLD) + 1]
    for s = 0, 9 do
      cur.x, cur.y = a[1] + (b[1] - a[1]) * s / 10, a[2] + (b[2] - a[2]) * s / 10
      now = now + 0.2
      tickers[1]()
    end
  end
end

for _, pkg in ipairs({ "forever" }) do
  local onLink
  EventRegistry = { RegisterCallback = function(_, event, fn) if event == "SetItemRef" then onLink = fn end end }
  LibStub = false
  loadAddon(pkg, "Horde", true)

  -- A real lap is journaled with its course; a calibrated course has no band and isn't estimated.
  runHold()
  local laps = entries("lap")
  log(string.format("%s: journal after a Grommash lap: %d lap entries, first %s v%s", pkg, #laps,
    laps[1] and laps[1].course or "-", laps[1] and laps[1].v or "-"))
  check(#laps == 1 and laps[1].course == "Grommash Dash" and not laps[1].estimated and laps[1].v == "1.1.0"
    and type(laps[1].t) == "number", pkg .. " lap journaled")

  -- The self-test's simulated laps are not journaled; the run itself is, with who ran it and whether Mechanic was there.
  local e = EDGES[1454]
  cur.map, cur.x, cur.y = 1454, e.left + (e.right - e.left) * 0.5, e.top + (e.bottom - e.top) * 0.5
  slash("selftest")
  local st = entries("selftest")
  check(#entries("lap") == 1, pkg .. " simulated laps stay out of the journal")
  check(#st == 1 and st[1].passed == 10 and st[1].total == 10 and st[1].via == "command" and st[1].mechanic == false,
    pkg .. " self-test journaled")
  check(not st[1] or not st[1].fresh, pkg .. " existing saved data isn't a clean install")

  -- Clicking [Mark path] and turning estimates back on are journaled.
  onLink(nil, "addon:AzerothIdleCup:mark:org-drag", "[Mark path]", "LeftButton")
  slash("test clear")
  slash("estimates off")
  slash("estimates on")
  local ml, es = entries("marklink"), entries("estimates")
  check(#ml == 1 and ml[1].spot == "org-drag", pkg .. " [Mark path] journaled")
  check(#es == 1 and es[1].on == true, pkg .. " estimates on journaled")
  EventRegistry = nil
end

-- A clean install (no saved data at all) is marked fresh, and the journal is capped.
loadAddon("forever", "Horde", true, true)
slash("selftest")
local st = entries("selftest")
check(#st == 1 and st[1].fresh == true, "clean install marked fresh")
for i = 1, 299 do RoofLapsDB.journal[#RoofLapsDB.journal + 1] = { ev = "old", n = i } end
runHold()
local j = RoofLapsDB.journal
check(#j == 300 and j[#j].ev == "lap" and j[1].ev ~= "selftest", "journal capped at 300, oldest dropped (" .. #j .. ")")

log("fails=" .. fails)
return table.concat(out, "\n")
