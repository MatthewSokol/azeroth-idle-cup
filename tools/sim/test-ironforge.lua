-- Ironforge courses, placed from minimap screenshots taken in game with the pins showing (2026-11-14). Each walk
-- here is the line a player actually runs there, so it must count a lap.
local fails = 0
local function check(cond, s) if not cond then fails = fails + 1; log("FAIL " .. s) end end
local MAP = 1455
loadAddon("forever", "Alliance", true)
local function lapsOn(name)
  local n = 0
  for _, d in pairs(RoofLapsDB.chars["Sim-Realm"].days) do
    if d.spots and d.spots[name] then n = n + d.spots[name].laps end
  end
  return n
end
local function world(p)
  local e = EDGES[MAP]
  return e.left + (e.right - e.left) * p[1] / 100, e.top + (e.bottom - e.top) * p[2] / 100
end
-- Walks a closed line given in percent of the map, `laps` times round plus one leg, a few steps per leg.
local function walk(points, laps)
  local n = #points
  for leg = 0, laps * n do
    local px, py = world(points[leg % n + 1])
    local qx, qy = world(points[(leg + 1) % n + 1])
    for s = 0, 9 do
      local t = s / 10
      cur.map, cur.x, cur.y = MAP, px + (qx - px) * t, py + (qy - py) * t
      now = now + 0.3
      tickers[1]()
    end
  end
end
-- A circle `yards` round a point given in percent of the map.
local function circle(center, yards)
  local e = EDGES[MAP]
  local ux, uy = math.abs(e.right - e.left) / 100, math.abs(e.bottom - e.top) / 100
  local pts = {}
  for i = 0, 15 do
    local a = i / 16 * 2 * math.pi
    pts[#pts + 1] = { center[1] + yards * math.cos(a) / ux, center[2] + yards * math.sin(a) / uy }
  end
  return pts
end

local runs = {
  -- Hugging the forge platform's orange floor, in and out of the notch on its south-west side. The old circle
  -- reset the lap in that notch.
  { "Forge 1000", { {47.8,30.8},{51.8,31.5},{54.5,33},{56.2,34.9},{57,37.8},{57,44.9},{56.9,52.1},{55.4,54.8},{52.6,56},
    {47,56.2},{46.7,52.1},{46.7,47.1},{43,46.9},{39.5,46.9},{39.8,42.6},{40.1,39},{41.1,36.6},{41.9,34.7},{43,33},{44.6,31.8} } },
  -- Close round the lava pit in the Military Ward, the pool in the Mystic Ward and the middle of the Tinker Town
  -- square. The old ovals were drawn round the whole district, so these counted nothing.
  { "Military Ward Dash", circle({ 62.7, 75.7 }, 15) },
  { "Mystic Ward Circuit", circle({ 30.8, 17 }, 18) },
  { "Tinker Dash", circle({ 70.7, 48.2 }, 12) },
}
for _, r in ipairs(runs) do
  loadAddon("forever", "Alliance", true)
  walk(r[2], 1)
  local laps = lapsOn(r[1])
  log(string.format("%s: %d lap(s) along the line run in game", r[1], laps))
  check(laps >= 1, r[1] .. " counts a lap along the line run in game")
end

-- The Commons: no pin inside a wall (one sat in the wall east of the far end, at 46,73), and the spots a player
-- stood on running the outer side are each within reach of a checkpoint.
local ns = loadAddon("forever", "Alliance", true)
local route = ns.SPOT_MAPS.routes["if-commons"].points
for _, p in ipairs(route) do
  check(not (math.abs(p[1] - 46) < 0.6 and math.abs(p[2] - 73) < 0.6), "Commons pin out of the wall at 46,73")
end
local commons
for _, t in ipairs(RoofLapsDB.tracks) do if t.name == "Commons 500" then commons = t end end
for _, p in ipairs({ { 39.13, 82.97 }, { 27.40, 71.98 }, { 24.06, 64.49 } }) do
  local x, y = world(p)
  local best = 1e9
  for _, c in ipairs(commons.points) do best = math.min(best, math.sqrt((c[1] - x) ^ 2 + (c[2] - y) ^ 2)) end
  log(string.format("Commons: %.2f,%.2f is %.0f yd from a checkpoint (reach %.0f)", p[1], p[2], best, commons.radius))
  check(best <= commons.radius, "Commons outer side at " .. p[1] .. "," .. p[2] .. " is within a checkpoint's reach")
end
log("fails=" .. fails)
return table.concat(out, "\n")
