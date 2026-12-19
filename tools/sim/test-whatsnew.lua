-- The welcome and What's new popup (WhatsNew.lua): Welcome on a fresh install, the highlights since the version the
-- player last saw after an upgrade, nothing when there's nothing new, never in combat, and Take the tour starts it.
local fails = 0
local function check(cond, s) if not cond then fails = fails + 1; log("FAIL " .. s) end end
local VERSION
C_AddOns = { GetAddOnMetadata = function(_, k) if k == "Version" then return VERSION end end }
C_Timer.After = function(_, fn) fn() end
local combat = false
InCombatLockdown = function() return combat end

-- Logs in with saved data from `seen` (nil = an install from before the popup; "fresh" = no saved data at all).
local function login(version, seen)
  VERSION = version
  rawset(_G, "AzerothIdleCupWhatsNew", nil)
  local ns = loadAddon("forever", "Horde", true, seen == "fresh")
  if seen ~= "fresh" then RoofLapsDB.lastSeenVersion = seen end
  fire("PLAYER_ENTERING_WORLD", true, false)
  local p = rawget(_G, "AzerothIdleCupWhatsNew")
  return ns, p, p and rawget(p, "shown") and (rawget(p.heading, "text") or "") .. " | " .. (rawget(p.body, "text") or "")
end
local function close(p) p:Hide(); p.scripts.OnHide(p) end

local ns, p, said = login("1.1.0", "fresh")
check(said and said:find("Welcome", 1, true) and said:find("tour", 1, true), "a fresh install shows the welcome with the tour")
close(p)
check(RoofLapsDB.lastSeenVersion == "1.1.0", "closing it saves the version seen")

ns, p, said = login("1.1.0", nil)
log("upgrade from before the popup: " .. tostring(said):gsub("\n", " / "))
check(said and said:find("What's new in 1.1.0", 1, true) and said:find("demo tour", 1, true) and said:find("1.0.1", 1, true),
  "an install from before the popup gets every highlight")

ns, p, said = login("1.1.0", "1.0.1")
check(said and said:find("demo tour", 1, true) and not said:find("1.0.1", 1, true), "an upgrade from 1.0.1 shows only what's newer")
p.tourBtn.scripts.OnClick(p.tourBtn)
check(ns.demo == true and rawget(p, "shown") == false, "Take the tour closes the popup and starts the tour")
slash("demo off")

ns, p, said = login("1.1.0", "1.1.0")
check(not said, "no popup when the version was already seen")
ns, p, said = login("1.1.0-3-gabc1234", "1.1.0")
check(not said, "a dev build of a seen version doesn't pop up")
ns, p, said = login("1.1.1", "1.1.0")
check(not said and RoofLapsDB.lastSeenVersion == "1.1.1", "a fix-only version shows nothing and is marked seen")

combat = true
ns, p, said = login("1.1.0", "1.0.1")
check(not said, "not in combat")
combat = false
fire("PLAYER_REGEN_ENABLED")
check(p == nil and rawget(_G, "AzerothIdleCupWhatsNew") ~= nil and rawget(AzerothIdleCupWhatsNew, "shown"), "it shows once combat ends")

check(slash("whatsnew") and rawget(AzerothIdleCupWhatsNew, "shown"), "/aic whatsnew shows it again")
check(#ns.WhatsNewCheck() == 0, "the highlights table passes its check")
VERSION = "1.0.1"
check(#ns.WhatsNewCheck() == 1, "a highlight newer than the build fails the check")
local lines = ns.WhatsNewLines(nil, "9.9.9")
check(#lines <= 8, "at most eight lines")
log("fails=" .. fails)
return table.concat(out, "\n")
