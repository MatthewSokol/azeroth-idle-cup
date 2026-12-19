local fails = 0
local function fail(s) fails = fails + 1; log("FAIL " .. s) end
local function check(cond, s) if not cond then fail(s) end end

local function lapsOn(name)
  local n = 0
  for _, d in pairs(RoofLapsDB.chars["Sim-Realm"].days) do
    if d.spots and d.spots[name] then n = n + d.spots[name].laps end
  end
  return n
end

-- Walk a route's points (percent of the map), shifted `side` yards to the right of the direction of travel
-- (negative = left), for `laps` laps, a few steps per leg.
local function runOffset(map, points, side, laps)
  local e = EDGES[map]
  local function world(p) return e.left + (e.right - e.left) * p[1] / 100, e.top + (e.bottom - e.top) * p[2] / 100 end
  local n = #points
  local w = {}
  for i, p in ipairs(points) do local x, y = world(p); w[i] = { x, y } end
  -- Each corner moves along the average of its two legs' normals.
  local shifted = {}
  for i = 1, n do
    local a, b, c = w[(i - 2) % n + 1], w[i], w[i % n + 1]
    local function normal(p, q) local dx, dy = q[1] - p[1], q[2] - p[2]; local l = math.sqrt(dx * dx + dy * dy); return dy / l, -dx / l end
    local n1x, n1y = normal(a, b)
    local n2x, n2y = normal(b, c)
    local nx, ny = n1x + n2x, n1y + n2y
    local l = math.sqrt(nx * nx + ny * ny)
    shifted[i] = { b[1] + side * nx / l, b[2] + side * ny / l }
  end
  for leg = 0, laps * n do
    local p, q = shifted[leg % n + 1], shifted[(leg + 1) % n + 1]
    for s = 0, 9 do
      local t = s / 10
      cur.map, cur.x, cur.y = map, p[1] + (q[1] - p[1]) * t, p[2] + (q[2] - p[2]) * t
      now = now + 0.3
      tickers[1]()
    end
  end
end

-- 1) Commons 500 counts laps wherever you run across the street, not just on the sketched line (Drag Dash, out
-- and back, is in test-outback.lua). The Commons runs out along one side of its hall and back along the other, so
-- toward the middle of the hall it allows 15 yards (further in, the two ways meet at the far end).
for _, c in ipairs({ { "Alliance", 1455, "if-commons", "Commons 500" } }) do
  for _, side in ipairs(c[1] == "Alliance" and { 0, 15, -35 } or { 0, 35, -35 }) do
    local ns = loadAddon("forever", c[1], true)
    local track
    for _, t in ipairs(RoofLapsDB.tracks) do if t.name == c[4] then track = t end end
    runOffset(c[2], ns.SPOT_MAPS.routes[c[3]].points, side, 2)
    local laps = lapsOn(c[4])
    log(string.format("%s, %d yards %s of the line: %d laps in 2 runs round (checkpoint reach %.0f yd)",
      c[4], math.abs(side), side < 0 and "left" or "right", laps, track and track.radius or -1))
    check(laps >= 1, c[4] .. " offset " .. side)
  end
end

-- 2) The descriptions show up where you look for a course.
local ns = loadAddon("forever", "Horde", true)
cur.map, cur.x, cur.y = 1454, EDGES[1454].left, EDGES[1454].top
local spot = slash("spot")
check(spot:find("The Drag, the street that climbs north", 1, true), "/aic spot shows descriptions")
-- Estimated courses are being tested and fixed, so the list doesn't call them out as estimated or uncalibrated.
check(not spot:find("not calibrated", 1, true) and not spot:find("estimated", 1, true), "/aic spot has no estimated status: " .. spot:sub(1, 200))
local pinned = slash("test org-drag")
log("/aic test org-drag: " .. pinned)
check(pinned:find("The Drag, the street", 1, true) and pinned:find("Anywhere up to about 35 yards either side", 1, true), "/aic test describes Drag Dash")
local roof = slash("test org-roof")
log("/aic test org-roof: " .. roof:sub(1, 400))
check(roof:find("On top of the Orgrimmar bank", 1, true) and roof:find("tightest lap zone that made up at least 10%% of it: five sections in Middle and one in Inner make an Inner lap"), "Org500 band rule: an Inner lap")
local strength = slash("test org-strength")
check(strength:find("full circle round the middle of the loop", 1, true), "one-band estimate rule")
-- Grommash Dash ships measured (a preset), so it gets the calibrated checkpoint rule.
local hold = slash("test org-hold")
check(hold:find("touching every checkpoint in order (within 6 yards)", 1, true), "Grommash Dash uses its measured track")
slash("minzone 20")
check(slash("test org-roof"):find("at least 20%% of it"), "band rule follows /aic minzone")
slash("test clear")

-- 2b) No map coordinates in the descriptions, and each one in /aic spot ends with a clickable [Mark path].
check(not spot:find("about %d+, %d+"), "descriptions have no coordinates")
check(spot:find("|Haddon:AzerothIdleCup:mark:org-drag|h|cff33ccff[Mark path]|r|h", 1, true), "Mark path link")
local onLink
EventRegistry = { RegisterCallback = function(_, event, fn) if event == "SetItemRef" then onLink = fn end end }
ns = loadAddon("forever", "Horde", true)
check(onLink, "registers for link clicks")
prints = {}
onLink(nil, "addon:AzerothIdleCup:mark:org-drag", "[Mark path]", "LeftButton")
local clicked = table.concat(prints, " | ")
log("clicking [Mark path] for Drag Dash: " .. clicked:sub(1, 120))
check(clicked:find("Pinned Drag Dash", 1, true), "clicking the link pins the course")
prints = {}
onLink(nil, "addon:SomeOtherAddon:thing", "[x]", "LeftButton")
onLink(nil, "item:1234", "[x]", "LeftButton")
check(#prints == 0, "other links are left alone")
slash("test clear")
EventRegistry = nil

-- 3) Every course has a description.
local missing = {}
for id in pairs(ns.SPOT_MAPS.routes) do
  local out = slash("test " .. id)
  if not out:find("Pinned") then missing[#missing + 1] = id .. " (not pinned)" end
end
slash("test clear")
check(#missing == 0, "courses that couldn't be pinned: " .. table.concat(missing, ", "))

log("fails=" .. fails)
return table.concat(out, "\n")
