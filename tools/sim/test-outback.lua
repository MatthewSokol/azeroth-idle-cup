-- Out-and-back courses (Drag Dash): a lap is pin A to pin B and back to A without stepping off the street.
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

local MAP = 1454
local function world(p)
  local e = EDGES[MAP]
  return e.left + (e.right - e.left) * p[1] / 100, e.top + (e.bottom - e.top) * p[2] / 100 end

-- Walks through world positions, a few steps per leg.
local function walk(path)
  for i = 1, #path - 1 do
    local p, q = path[i], path[i + 1]
    for s = 0, 9 do
      local t = s / 10
      cur.map, cur.x, cur.y = MAP, p[1] + (q[1] - p[1]) * t, p[2] + (q[2] - p[2]) * t
      now = now + 0.3
      tickers[1]()
    end
  end
  cur.x, cur.y = path[#path][1], path[#path][2]
  now = now + 0.3
  tickers[1]()
end

-- The route's points in world yards, each moved `side` yards to the right of the way from A to B.
local function line(points, side)
  local w = {}
  for i, p in ipairs(points) do local x, y = world(p); w[i] = { x, y } end
  local out = {}
  for i = 1, #w do
    local a, b = w[math.max(1, i - 1)], w[math.min(#w, i + 1)]
    local dx, dy = b[1] - a[1], b[2] - a[2]
    local l = math.sqrt(dx * dx + dy * dy)
    out[i] = { w[i][1] + side * dy / l, w[i][2] - side * dx / l }
  end
  return out
end
local function reversed(t) local r = {} for i = #t, 1, -1 do r[#r + 1] = t[i] end return r end
local function concat(a, b) local r = {} for _, p in ipairs(a) do r[#r + 1] = p end for i = 2, #b do r[#r + 1] = b[i] end return r end

local ns = loadAddon("forever", "Horde", true)
local route = ns.SPOT_MAPS.routes["org-drag"].points
check(ns.SPOT_MAPS.routes["org-drag"].outback, "Drag Dash is an out-and-back route")

-- 1) Out and back counts one lap, anywhere up to 35 yards either side of the line.
for _, side in ipairs({ 0, 35, -35 }) do
  ns = loadAddon("forever", "Horde", true)
  local out = line(route, side)
  walk(concat(out, reversed(out)))
  local one = lapsOn("Drag Dash")
  walk(reversed(out)) -- just B again
  walk(out)           -- and back to A: a second lap only if it went A, B, A again
  log(string.format("%d yards off the line: %d lap out and back, %d after another round trip", side, one, lapsOn("Drag Dash")))
  check(one == 1, "one lap out and back at " .. side)
  check(lapsOn("Drag Dash") == 2, "a second round trip makes a second lap at " .. side)
end

-- 2) One way through the street is no lap, and neither is going halfway and back.
ns = loadAddon("forever", "Horde", true)
local mid = line(route, 0)
walk(mid)
check(lapsOn("Drag Dash") == 0, "A to B alone is not a lap")
ns = loadAddon("forever", "Horde", true)
walk({ mid[1], mid[2], mid[1] })
check(lapsOn("Drag Dash") == 0, "halfway and back is not a lap")

-- 3) Stepping off the street on the way starts the lap over.
ns = loadAddon("forever", "Horde", true)
local off = { mid[2][1] + 90, mid[2][2] }
walk({ mid[1], mid[2], mid[3], mid[4] })     -- A to B
walk({ mid[4], mid[3], mid[2], off, mid[2], mid[1] }) -- back, with a detour off the street
log("with a detour 90 yards off the street on the way back: " .. lapsOn("Drag Dash") .. " laps")
check(lapsOn("Drag Dash") == 0, "a detour off the street cancels the lap")

-- 4) Starting at B works too.
ns = loadAddon("forever", "Horde", true)
walk(concat(reversed(mid), mid))
check(lapsOn("Drag Dash") == 1, "B to A and back is a lap")

-- 5) The HUD says where to go next.
ns = loadAddon("forever", "Horde", true)
walk({ mid[1], mid[2] })
local hud = RoofLapsDB and slash("debug")
check(hud:find("from=1 turned=false", 1, true), "debug shows the out-and-back state: " .. hud:sub(1, 200))

-- 6) The course pins are just A and B, and the lap rule says out and back.
ns = loadAddon("forever", "Horde", true)
local pinned = slash("test org-drag")
local titles = {}
for uid in pairs(tt.live) do titles[#titles + 1] = uid.title end
table.sort(titles)
log("/aic test org-drag pins: " .. table.concat(titles, ", "))
check(#titles == 2 and titles[1]:find("A$") and titles[2]:find("B$"), "two pins, A and B")
check(pinned:find("A and B, the ends of the out and back", 1, true), "pin message names A and B")
check(pinned:find("A lap is out and back", 1, true), "lap rule: " .. pinned:sub(1, 300))
check(slash("spot"):find("out and back", 1, true), "/aic spot lists it as out and back")
slash("test clear")

-- 7) The self-test counts a simulated lap on it.
local st = slash("selftest")
check(not st:find("Drag Dash[^|]*0 laps"), "self-test lap on Drag Dash")

log("fails=" .. fails)
return table.concat(out, "\n")
