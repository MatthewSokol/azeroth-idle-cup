local fails = 0
local function fail(s) fails = fails + 1; log("FAIL " .. s) end
local function check(cond, s) if not cond then fail(s) end end
local function keys() local k = {} for n in pairs(RoofLapsDB.chars) do k[#k + 1] = n end table.sort(k) return table.concat(k, ", ") end

-- Log in with a saved database already in place, as the given name and second UnitName return.
local function login(pkg, db, first, second, withSep)
  handlers, tickers, prints = {}, {}, {}
  RoofLapsDB = db
  WOW_PROJECT_ID = pkg == "classic" and 2 or 99
  UnitFactionGroup = function() return "Horde" end
  UnitName = function() return first, second end
  GetNormalizedRealmName = function() return "CAMWOWUS1Realm7PvE" end
  Constants = withSep and { CharacterNameSeparatorConsts = { CHARACTERNAME_SURNAME_SEPARATOR = " " } } or false
  rawset(_G, "TomTom", false)
  WorldMapFrame = newWorldMap()
  for k, e in pairs(EDGE) do EDGES[k] = { left = e[1], right = e[2], top = e[3], bottom = e[4] } end
  local ns = {}
  assert(load(SRC["maps_" .. pkg], "=maps_" .. pkg))("AzerothIdleCup-" .. pkg, ns)
  assert(load(SRC["main_" .. pkg], "=main_" .. pkg))("AzerothIdleCup-" .. pkg, ns)
  fire("ADDON_LOADED", "AzerothIdleCup-" .. pkg)
  fire("PLAYER_LOGIN")
end

local function saved(laps)
  return { faction = "Horde", lastCourse = "Org500", session = { laps = 0, secs = 0, zsecs = 0, spots = {} },
    days = { ["2026-11-05"] = { laps = laps, secs = 60, zsecs = 0, spots = { Org500 = { laps = laps } } } } }
end

-- Forever: the first-name-only entry moves to the first Brin who logs in; the second Brin starts fresh.
local db = { chars = { ["Brin-CAMWOWUS1Realm7PvE"] = saved(9), ["Dara-CAMWOWUS1Realm7PvE"] = saved(4) } }
login("forever", db, "Brin", "Coalbeard", true)
log("after Brin Coalbeard logs in: " .. keys())
check(db.chars["Brin Coalbeard-CAMWOWUS1Realm7PvE"] and db.chars["Brin Coalbeard-CAMWOWUS1Realm7PvE"].days["2026-11-05"].laps == 9, "history moved to Brin Coalbeard")
check(not db.chars["Brin-CAMWOWUS1Realm7PvE"], "old entry removed")
check(db.chars["Brin Coalbeard-CAMWOWUS1Realm7PvE"].lastCourse == "Org500", "last course kept")
login("forever", db, "Brin", "Coalbird", true)
log("after Brin Coalbird logs in: " .. keys())
local coalbird = db.chars["Brin Coalbird-CAMWOWUS1Realm7PvE"]
check(coalbird and not next(coalbird.days), "Brin Coalbird starts fresh")
check(db.chars["Brin Coalbeard-CAMWOWUS1Realm7PvE"].days["2026-11-05"].laps == 9, "Brin Coalbeard kept the history")
-- Logging in again doesn't move anything twice.
login("forever", db, "Brin", "Coalbeard", true)
check(db.chars["Brin Coalbeard-CAMWOWUS1Realm7PvE"].days["2026-11-05"].laps == 9, "second login")
check(db.chars["Dara-CAMWOWUS1Realm7PvE"], "other characters untouched")
-- The character menu shows the full name.
MenuUtil = { CreateContextMenu = function(owner, gen)
  local labels = {}
  local function node() local n = {} function n:CreateButton(t) labels[#labels + 1] = t return node() end function n:CreateRadio(t) labels[#labels + 1] = t end function n:CreateDivider() end return n end
  gen(owner, node()); LASTLABELS = labels
end }
SlashCmdList.AZEROTHIDLECUP("")
AzerothIdleCupFrame.scopeBtn.scripts.OnClick(AzerothIdleCupFrame.scopeBtn, "LeftButton")
log("character menu: " .. table.concat(LASTLABELS, " | "))
check(table.concat(LASTLABELS, "|"):find("Brin Coalbeard %- US1 Realm 7 %(you%)") and table.concat(LASTLABELS, "|"):find("Brin Coalbird %- US1 Realm 7"), "menu labels")

-- Forever character with no surname keeps the plain key.
db = { chars = {} }
login("forever", db, "Solo", nil, true)
check(db.chars["Solo-CAMWOWUS1Realm7PvE"], "no surname")
log("Forever with no surname: " .. keys())

-- If both the old first-name key and the full name exist, the old days are added in, not lost.
db = { chars = { ["Brin-CAMWOWUS1Realm7PvE"] = saved(9), ["Brin Coalbeard-CAMWOWUS1Realm7PvE"] = saved(2) } }
db.chars["Brin-CAMWOWUS1Realm7PvE"].days["2026-11-04"] = { laps = 1, secs = 30, zsecs = 0, spots = { ["Drag Dash"] = { laps = 1 } } }
login("forever", db, "Brin", "Coalbeard", true)
local merged = db.chars["Brin Coalbeard-CAMWOWUS1Realm7PvE"]
log(string.format("merged: 11-05 laps %s (Org500 %s, secs %s), 11-04 laps %s; old key %s",
  tostring(merged.days["2026-11-05"].laps), tostring(merged.days["2026-11-05"].spots.Org500.laps),
  tostring(merged.days["2026-11-05"].secs), tostring(merged.days["2026-11-04"] and merged.days["2026-11-04"].laps),
  db.chars["Brin-CAMWOWUS1Realm7PvE"] and "still there" or "removed"))
check(merged.days["2026-11-05"].laps == 11 and merged.days["2026-11-05"].spots.Org500.laps == 11
  and merged.days["2026-11-05"].secs == 120 and merged.days["2026-11-04"].laps == 1
  and not db.chars["Brin-CAMWOWUS1Realm7PvE"], "merge both keys")

log("fails=" .. fails)
return table.concat(out, "\n")
