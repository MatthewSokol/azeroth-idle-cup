-- The HUD shows the course you're running, not one you walked part of earlier. Before the fix, two Commons 500
-- checkpoints passed on the way to the Great Forge kept "Commons 500" on the HUD whenever the Forge 1000 lap was
-- behind it, including right after a reset.
local fails = 0
local function check(cond, s) if not cond then fails = fails + 1; log("FAIL " .. s) end end

loadAddon("forever", "Alliance", true)
slash("hud")
local MAP = 1455
local commons, forge
for _, t in ipairs(RoofLapsDB.tracks) do
  if t.name == "Commons 500" then commons = t elseif t.name == "Forge 1000" then forge = t end
end
check(commons and forge, "Ironforge has Commons 500 and Forge 1000 estimates")
local function at(x, y) cur.map, cur.x, cur.y = MAP, x, y; now = now + 0.3; tickers[1]() end
local function hudText()
  local f = rawget(_G, "AzerothIdleCupHUD")
  local fs = f and rawget(f, "text")
  return (fs and rawget(fs, "text")) or ""
end
-- Walk the first three Commons checkpoints, then leave.
for i = 1, 3 do local p = commons.points[i]; at(p[1], p[2]); at(p[1] + 0.5, p[2]) end
log("HUD after part of the Commons: " .. hudText():gsub("\n", " / "))
check(hudText():find("Commons 500", 1, true), "the Commons is on the HUD while you're in it")
-- Now run part of a Forge 1000 lap, halfway between its inside and outside edges (they follow the platform's shape).
local function edge(samples, ang)
  local best, bd = samples[1].r, 99
  for _, p in ipairs(samples) do
    local d = math.abs((ang - p.ang + math.pi) % (2 * math.pi) - math.pi)
    if d < bd then best, bd = p.r, d end
  end
  return best
end
local function mid(a) return (edge(forge.bounds.stone, a) + edge(forge.bounds.outer, a)) / 2 end
local cx, cy = forge.center[1], forge.center[2]
for i = 0, 6 do local a = i / 24 * 2 * math.pi; at(cx + mid(a) * math.cos(a), cy + mid(a) * math.sin(a)) end
log("HUD a quarter round the Forge: " .. hudText():gsub("\n", " / "))
check(hudText():find("Forge 1000", 1, true), "Forge 1000 on the HUD while running it")
-- Step out of the lap area (the reset at the southwest edge), then back in: still Forge 1000, at 0.
local a6 = 6 / 24 * 2 * math.pi
local r = mid(a6)
local rOut = edge(forge.bounds.outer, a6) * 1.3
for k = 1, 8 do local rr = r + (rOut - r) * k / 8; at(cx + rr * math.cos(a6), cy + rr * math.sin(a6)) end
for k = 1, 3 do at(cx + rOut * math.cos(a6), cy + rOut * math.sin(a6)) end
log("after stepping out: " .. hudText():gsub("\n", " / "))
for k = 8, 0, -1 do local rr = r + (rOut - r) * k / 8; at(cx + rr * math.cos(a6), cy + rr * math.sin(a6)) end
log("HUD after the Forge lap reset: " .. hudText():gsub("\n", " / "))
check(hudText():find("Forge 1000", 1, true), "Forge 1000 stays on the HUD after its lap resets, not the Commons")
log("fails=" .. fails)
return table.concat(out, "\n")
