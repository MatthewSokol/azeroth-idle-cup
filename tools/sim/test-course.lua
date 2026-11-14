local fails = 0
local function fail(s) fails = fails + 1; log("FAIL " .. s) end
local function check(cond, s) if not cond then fail(s) end end

-- A fake MenuUtil that records the menu a button builds.
local function recorder(label)
  local n = { label = label, kids = {} }
  function n:CreateButton(t) local c = recorder(t); table.insert(self.kids, c); return c end
  function n:CreateRadio(t, isSel, onSel, data) local c = recorder(t); c.radio, c.isSel, c.onSel, c.data = true, isSel, onSel, data; table.insert(self.kids, c); return c end
  function n:CreateDivider() table.insert(self.kids, { label = "----", kids = {} }) end
  return n
end
local lastMenu
local realMenuUtil = { CreateContextMenu = function(owner, gen) lastMenu = recorder("root"); gen(owner, lastMenu) end }
MenuUtil = realMenuUtil
MenuResponse = { Close = 3 }
local function dump(n, depth, lines)
  lines = lines or {}; depth = depth or 0
  for _, k in ipairs(n.kids) do
    local mark = k.radio and (k.isSel(k.data) and "(*) " or "( ) ") or (#k.kids > 0 and "> " or "")
    lines[#lines + 1] = string.rep("  ", depth) .. mark .. k.label
    dump(k, depth + 1, lines)
  end
  return lines
end
local function find(n, label)
  for _, k in ipairs(n.kids) do
    if k.label == label then return k end
    local r = find(k, label)
    if r then return r end
  end
end

-- 1) /aic spot shows only the current city, unless a city or "all" is given.
local ns = loadAddon("forever", "Alliance", true)
cur.map, cur.x, cur.y = 1453, 0, 0
local out1 = slash("spot")
log("spot in Stormwind: " .. out1)
check(out1:find("Stormwind City:") and not out1:find("Ironforge:") and not out1:find("Orgrimmar:"), "spot in Stormwind lists other cities")
cur.map = 1429
local out2 = slash("spot")
log("spot in Elwynn: " .. out2)
check(out2:find("not in a city"), "spot outside a city")
local out3 = slash("spot org")
check(out3:find("Orgrimmar:") and not out3:find("Stormwind City:") and out3:find("%(Horde%)"), "spot org")
log("spot org: " .. out3:sub(1, 220))
local out4 = slash("spot all")
check(out4:find("Orgrimmar:") and out4:find("Stormwind City:") and out4:find("Darnassus:") and not out4:find("Dalaran"), "spot all")
check(slash("spot thunder bluff"):find("Thunder Bluff:"), "spot thunder bluff")
check(slash("spot nowhere"):find("No spot or city"), "spot nowhere")
check(slash("spot sw-fountain"):find("Calibrating"), "spot <id> still calibrates")
slash("ring cancel")

-- 2) /aic course pins the most recently started course and leads you round it with the arrow.
ns = loadAddon("forever", "Alliance", true)
local arrowLog = {}
TomTom.SetCrazyArrow = function(self, uid, dist, title) arrowLog[#arrowLog + 1] = title; self.arrowAt = uid end
TomTom.ClearCrazyArrowPoint = function(self) self.arrowAt = nil end
check(slash("course"):find("haven't started"), "course with nothing started")
local e = EDGES[1453]
local function goTo(u, v)
  cur.map = 1453
  cur.x, cur.y = e.left + (e.right - e.left) * u, e.top + (e.bottom - e.top) * v
  now = now + 0.2
  tickers[1]()
end
-- Run half way round Fountain Derby's middle ring.
local route = ns.SPOT_MAPS.routes["sw-fountain"]
local cx, cy, r = route.center[1] / 100, route.center[2] / 100, route.radii[2] / 100
local aspect = math.abs(e.left - e.right) / math.abs(e.top - e.bottom)
for i = 0, 24 do local a = math.pi * i / 24; goTo(cx + r * math.cos(a), cy + r * aspect * math.sin(a)) end
local who = RoofLapsDB.chars["Sim-Realm"]
log("lastCourse after half a Fountain Derby lap: " .. tostring(who.lastCourse))
check(who.lastCourse == "Fountain Derby", "lastCourse not Fountain Derby")
local c1 = slash("course")
log("course: " .. c1)
check(c1:find("Pinned Fountain Derby, the course you most recently started"), "course message")
check(#arrowLog >= 1, "no arrow set")
log("arrow starts at: " .. tostring(arrowLog[#arrowLog]))
-- Follow the arrow from pin to pin and check it keeps moving on.
local seq = {}
for _ = 1, 10 do
  local uid = TomTom.arrowAt
  goTo(uid[2], uid[3])
  seq[#seq + 1] = (arrowLog[#arrowLog] or "?"):match("(%d+)$")
end
log("arrow sequence following it: " .. table.concat(seq, " "))
check(#seq == 10 and seq[1] ~= seq[2] and seq[2] ~= seq[3], "arrow did not advance")
-- Now run the other way round: the arrow should reverse.
local function pinByNumber(nn)
  for uid in pairs(tt.live) do if uid.title == "Fountain Derby " .. nn then return uid[2], uid[3] end end
end
local reached = tonumber(seq[#seq - 1])
local prev = reached - 1; if prev < 1 then prev = 8 end
goTo(pinByNumber(prev))
local prev2 = prev - 1; if prev2 < 1 then prev2 = 8 end
goTo(pinByNumber(prev2))
log(string.format("reversed: reached %d, then %d, then %d; arrow now at %s", reached, prev, prev2, tostring(arrowLog[#arrowLog])))
local want = prev2 - 1; if want < 1 then want = 8 end
check(arrowLog[#arrowLog] == "Fountain Derby " .. want, "arrow did not reverse")
check(slash("course clear"):find("cleared") and TomTom.arrowAt == nil, "course clear")

-- Standing in a course with nothing started falls back to that course.
ns = loadAddon("forever", "Horde", true)
TomTom.SetCrazyArrow = function(self, uid, dist, title) self.arrowAt = uid end
local oe = EDGES[1454]
local p1 = ns.SPOT_MAPS.routes["org-drag"].points[1]
cur.map = 1454
cur.x, cur.y = oe.left + (oe.right - oe.left) * p1[1] / 100, oe.top + (oe.bottom - oe.top) * p1[2] / 100
local c2 = slash("course")
log("course standing in Drag Dash: " .. c2)
check(c2:find("the course you're standing in"), "fallback to the course you're standing in")

-- Without TomTom there's no arrow, but the pins still go down.
ns = loadAddon("forever", "Alliance", false)
RoofLapsDB.chars["Sim-Realm"].lastCourse = "Canal Dash"
local c3 = slash("course")
log("course without TomTom: " .. c3)
check(c3:find("Pinned Canal Dash") and c3:find("Install TomTom"), "no-TomTom message")

-- 3) The character and spot dropdowns.
local function addChar(key, faction, laps, spot)
  RoofLapsDB.chars[key] = { faction = faction, session = { laps = 0, secs = 0, zsecs = 0, spots = {} },
    days = { [os.date("%Y-%m-%d")] = { laps = laps, secs = 3600, zsecs = 0, spots = { [spot] = { laps = laps } } } } }
end
ns = loadAddon("forever", "Horde", true)
addChar("Orlo-CAMWOWUS1Realm8PvP", "Horde", 3, "Org500")
addChar("Wenna-CAMWOWUS1Realm8PvP", "Alliance", 5, "Fountain Derby")
addChar("Dara-CAMWOWUS1Realm7PvE", "Horde", 7, "Drag Dash")
addChar("Grask-CAMWOWUS2Realm2PvP", "Horde", 11, "Org500")
addChar("Custom-CAMWOWUS1Realm7PvE", "Horde", 2, "My Own Loop")
slash("")
local ui = AzerothIdleCupFrame
check(ui and ui.scopeBtn, "stats window")
ui.scopeBtn.scripts.OnClick(ui.scopeBtn, "LeftButton")
log("character menu (Forever):\n" .. table.concat(dump(lastMenu), "\n"))
check(find(lastMenu, "All PvP Characters") and find(lastMenu, "All PvP Horde Characters") and find(lastMenu, "All PvE Characters"), "group entries")
check(not find(lastMenu, "All PvE Horde Characters"), "PvE has one faction, so no faction level")
local pick = find(lastMenu, "All PvP Horde Characters")
pick.onSel(pick.data)
log("picked: " .. tostring(ui.scopeBtn.text))
check(tostring(ui.scopeBtn.text):find("^All PvP Horde Characters"), "scope pick")
local todayLaps = ui.cells[2][2].text
log("today's laps for All PvP Horde Characters: " .. tostring(todayLaps) .. " (expect 14: Orlo 3 + Grask 11)")
check(tostring(todayLaps) == "14", "scope totals")
ui.spotBtn.scripts.OnClick(ui.spotBtn, "LeftButton")
log("spot menu:\n" .. table.concat(dump(lastMenu), "\n"))
check(find(lastMenu, "Orgrimmar") and find(lastMenu, "Other") and find(lastMenu, "My Own Loop"), "spot menu groups")
local org = find(lastMenu, "Org500")
org.onSel(org.data)
log("picked spot: " .. tostring(ui.spotBtn.text) .. ", today's laps " .. tostring(ui.cells[2][2].text))
check(tostring(ui.spotBtn.text):find("^Org500") and tostring(ui.cells[2][2].text) == "14", "spot pick")

-- Classic: grouped by server.
ns = loadAddon("forever", "Horde", true)
addChar("Cennan-Whitemane", "Horde", 1, "Org500")
addChar("Cedromaniel-Whitemane", "Alliance", 1, "Fountain Derby")
addChar("Dithia-Earthfury", "Alliance", 1, "Fountain Derby")
slash("")
AzerothIdleCupFrame.scopeBtn.scripts.OnClick(AzerothIdleCupFrame.scopeBtn, "LeftButton")
log("character menu (Classic):\n" .. table.concat(dump(lastMenu), "\n"))
check(find(lastMenu, "All Whitemane Characters") and find(lastMenu, "All Whitemane Alliance Characters") and find(lastMenu, "All Earthfury Characters"), "classic groups")

-- Without MenuUtil, clicking cycles through the choices.
MenuUtil = false
ns = loadAddon("forever", "Horde", true)
addChar("Cennan-Whitemane", "Horde", 1, "Org500")
slash("")
local b = AzerothIdleCupFrame.scopeBtn
local seen = {}
for _ = 1, 4 do
  b.scripts.OnClick(b, "LeftButton")
  seen[#seen + 1] = (tostring(b.text):gsub("  |c.*$", ""))
end
log("cycling without menus: " .. table.concat(seen, " / "))
check(seen[1] ~= seen[2], "cycling")
MenuUtil = realMenuUtil

-- 4) Fixes from the pre-release review.
local function walk(map, u, v)
  local e = EDGES[map]
  cur.map = map
  cur.x, cur.y = e.left + (e.right - e.left) * u, e.top + (e.bottom - e.top) * v
  now = now + 0.2
  tickers[1]()
end
-- Walk a route's points in order, a few steps per leg. Calls each(step) after every step.
local function walkRoute(map, points, legs, each)
  local n = #points
  for leg = 0, legs - 1 do
    local a, b = points[(leg % n) + 1], points[((leg + 1) % n) + 1]
    for s = 0, 9 do
      local t = s / 10
      walk(map, (a[1] + (b[1] - a[1]) * t) / 100, (a[2] + (b[2] - a[2]) * t) / 100)
      if each then each() end
    end
  end
end

-- a) A loop you gave up on doesn't take "last course" back from the one you're running now.
ns = loadAddon("forever", "Horde", true)
local horde = RoofLapsDB.chars["Sim-Realm"]
local drag = ns.SPOT_MAPS.routes["org-drag"].points
walk(1454, drag[1][1] / 100, drag[1][2] / 100)
walk(1454, drag[2][1] / 100, drag[2][2] / 100)
check(horde.lastCourse == "Drag Dash", "Drag Dash started: " .. tostring(horde.lastCourse))
walkRoute(1454, ns.SPOT_MAPS.routes["org-hold"].points, 16)
log("after two laps of Grommash Dash, last course is " .. tostring(horde.lastCourse))
check(horde.lastCourse == "Grommash Dash", "Grommash Dash should be the last course")
-- Stand still at Grommash Dash for a while: nothing flips it back.
local flips = 0
for _ = 1, 30 do
  now = now + 0.2; tickers[1]()
  if horde.lastCourse ~= "Grommash Dash" then flips = flips + 1 end
end
check(flips == 0, "last course flipped back " .. flips .. " times")

-- b) On a ring, the arrow moves on when you run the outside band, far from the pins on the middle line.
ns = loadAddon("forever", "Alliance", true)
TomTom.SetCrazyArrow = function(self, uid, dist, title) self.arrowAt = uid; self.arrowTitle = title end
RoofLapsDB.chars["Sim-Realm"].lastCourse = "Fountain Derby"
slash("course")
local fr = ns.SPOT_MAPS.routes["sw-fountain"]
local fe = EDGES[1453]
local faspect = math.abs(fe.left - fe.right) / math.abs(fe.top - fe.bottom)
local function runRing(radius, steps)
  local titles, last = {}, nil
  for i = 0, steps do
    local a = 2 * math.pi * i / 48
    walk(1453, fr.center[1] / 100 + radius * math.cos(a), fr.center[2] / 100 + radius * faspect * math.sin(a))
    if TomTom.arrowTitle ~= last then last = TomTom.arrowTitle; titles[#titles + 1] = (last or "?"):match("(%d+)$") or "?" end
  end
  return titles
end
local outer = runRing((fr.radii[3] + fr.radii[4]) / 2 / 100, 96) -- the Outer band
log("arrow on the outside band, two laps: " .. table.concat(outer, " "))
check(#outer >= 14, "arrow stalled on the outside band (" .. #outer .. " targets)")
local inner = runRing((fr.radii[1] + fr.radii[2]) / 2 / 100, 96) -- the Inner band
log("arrow on the inside band, two laps: " .. table.concat(inner, " "))
check(#inner >= 14, "arrow stalled on the inside band (" .. #inner .. " targets)")

-- c) A pin removed in TomTom comes back when the arrow needs it, and clearing leaves your own arrow alone.
local target = TomTom.arrowAt
TomTom:RemoveWaypoint(target)
check(TomTom.arrowAt == nil, "removing the target clears the fake arrow")
runRing(fr.radii[2] / 100, 24)
check(TomTom.arrowAt and tt.live[TomTom.arrowAt], "arrow points at a live waypoint after a pin was removed")
local mine = TomTom:AddWaypoint(1453, 0.5, 0.5, { title = "My own waypoint" })
TomTom:SetCrazyArrow(mine, 10, "My own waypoint")
local ours = 0
for uid in pairs(tt.live) do if uid.opts and uid.opts.from == "Azeroth Idle Cup" then ours = ours + 1 end end
slash("course clear")
local left = 0
for uid in pairs(tt.live) do if uid.opts and uid.opts.from == "Azeroth Idle Cup" then left = left + 1 end end
log(string.format("course clear: removed %d of our pins, %d left; your arrow is %s", ours - left, left, tostring(TomTom.arrowTitle)))
check(left == 0 and tt.live[mine] and TomTom.arrowAt == mine, "course clear touched your own waypoint or arrow")

-- d) With estimates off and nothing calibrated (no tracks at all), the arrow still moves on.
ns = loadAddon("forever", "Alliance", true)
TomTom.SetCrazyArrow = function(self, uid, dist, title) self.arrowAt = uid; self.arrowTitle = title end
slash("estimates off")
log("tracks with estimates off: " .. #RoofLapsDB.tracks)
RoofLapsDB.chars["Sim-Realm"].lastCourse = "Fountain Derby"
slash("course")
local none = runRing(fr.radii[2] / 100, 48)
log("arrow with no tracks, one lap: " .. table.concat(none, " "))
-- The only tracks left are the measured presets (Grommash Dash, Bank Fountain, Fountain Derby): no estimates.
local swTracks = 0
for _, t in ipairs(RoofLapsDB.tracks) do if t.mapID ~= 1454 and t.name ~= "Bank Fountain" and t.name ~= "Fountain Derby" then swTracks = swTracks + 1 end end
check(swTracks == 0 and #none >= 7, "arrow with no tracks")
-- Org500 on WoW Forever borrows the Classic Era measurement. With estimates off it still gets pins (it said
-- "Can't place Org500 on the map on this client" in the 1.0.0 test pass).
ns = loadAddon("forever", "Horde", true)
slash("estimates off")
local roofPins = slash("test org-roof")
log("/aic test org-roof with estimates off: " .. roofPins:sub(1, 160))
check(not roofPins:find("Can't place", 1, true) and roofPins:find("Pinned Org500", 1, true), "Org500 pins with estimates off")

log("fails=" .. fails)
return table.concat(out, "\n")
