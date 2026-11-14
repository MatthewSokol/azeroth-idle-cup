-- Ring calibration without standing in the middle (Fountain Derby: the fountain is in the way). Skip
-- /aic ring center and the middle of the stone marks is used, even when they only cover part of the way round.
local fails = 0
local function check(cond, s) if not cond then fails = fails + 1; log("FAIL " .. s) end end

local MAP = 1453
loadAddon("forever", "Alliance", true)
local e = EDGES[MAP]
local cx, cy = e.left + (e.right - e.left) * 0.435, e.top + (e.bottom - e.top) * 0.355
local function at(r, deg)
  local a = math.rad(deg)
  cur.map, cur.x, cur.y = MAP, cx + r * math.cos(a), cy + r * math.sin(a)
end

local started = slash("spot sw-fountain")
check(started:find("Can't reach it", 1, true), "the steps say the center can be skipped")
-- Stone marks over 270 degrees only: their plain average would sit well off the middle.
for deg = 0, 270, 45 do at(4, deg); slash("ring mark stone") end
local said
for deg = 0, 315, 45 do at(8, deg); said = said or slash("ring mark inner"); if deg > 0 then slash("ring mark inner") end end
check(said:find("No center set", 1, true), "a mark without a center says how the center is found")
for deg = 0, 315, 45 do at(11, deg); slash("ring mark middle") end
for deg = 0, 315, 45 do at(14, deg); slash("ring mark outer") end
local done = slash("ring done")
log("ring done without a center: " .. done:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
check(done:find("middle of your 7 'stone' marks", 1, true), "done reports the fitted center")
local t
for _, tr in ipairs(RoofLapsDB.tracks) do if tr.name == "Fountain Derby" and not tr.estimated then t = tr end end
check(t, "Fountain Derby saved as a measured track")
if t then
  local off = math.sqrt((t.center[1] - cx) ^ 2 + (t.center[2] - cy) ^ 2)
  log(string.format("fitted center is %.2f yd from the true middle", off))
  check(off < 0.5, "fitted center within half a yard")
end

-- Without a center and with too few stone marks, done refuses.
slash("spot sw-fountain")
at(4, 0); slash("ring mark stone"); at(4, 90); slash("ring mark stone")
check(slash("ring done"):find("at least 3 'stone' points", 1, true), "done needs 3 stone marks without a center")
slash("ring cancel")

-- Bank Fountain and Fountain Derby ship measured: a fresh install has both presets, and a Close lap counts.
loadAddon("forever", "Alliance", true)
local bank, derby
for _, tr in ipairs(RoofLapsDB.tracks) do
  if tr.name == "Bank Fountain" then bank = tr elseif tr.name == "Fountain Derby" then derby = tr end
end
check(bank and not bank.estimated and bank.bands == 2, "Bank Fountain installed as a measured preset")
check(derby and not derby.estimated, "Fountain Derby installed as a measured preset")
check(derby and derby.bounds.outer[1].r == 42.5 and derby.bounds.stone[1].r == 2, "Fountain Derby smoothed to circles (basin 2, outer 42.5 yd)")
check(derby and derby.bands == 3 and derby.bandNames and derby.bandNames[1] == "Inner" and derby.bandNames[2] == "Middle" and derby.bandNames[3] == "Outer", "Fountain Derby has Inner, Middle and Outer laps like Org500")
if bank then
  local bx, by = bank.center[1], bank.center[2]
  for i = 0, 50 do
    local a = i / 40 * 2 * math.pi
    cur.map, cur.x, cur.y = MAP, bx + 3.5 * math.cos(a), by + 3.5 * math.sin(a)
    now = now + 0.3; tickers[1]()
  end
  local laps = 0
  for _, d in pairs(RoofLapsDB.chars["Sim-Realm"].days) do if d.spots and d.spots["Bank Fountain"] then laps = laps + d.spots["Bank Fountain"].laps end end
  log("Bank Fountain laps after one circle 3.5 yd out: " .. laps)
  check(laps == 1, "a Close lap counts on Bank Fountain")
end

log("fails=" .. fails)
return table.concat(out, "\n")
