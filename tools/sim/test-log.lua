-- Chat logging levels (wow-mod-dev ui.md §5): off in a release build, basic in a dev build, verbose on request.
-- They limit logging only: replies to typed commands and warnings always print.
local fails = 0
local function check(cond, s) if not cond then fails = fails + 1; log("FAIL " .. s) end end
local function build(meta) C_AddOns = { GetAddOnMetadata = function(_, key) return meta[key] end, GetAddOnInfo = false } end

-- Org500's middle band, one step at a time, so "Started Org500" and the lap line can be seen.
local function runRoofLap()
  local e = EDGES[1454]
  local cx, cy = -4373.6, 1629.8
  local before = #prints
  for i = 0, 26 do
    local a = i / 24 * 2 * math.pi
    cur.map, cur.x, cur.y = 1454, cx + 12 * math.cos(a), cy + 12 * math.sin(a)
    now = now + 0.4
    tickers[1]()
  end
  local t = {}
  for i = before + 1, #prints do t[#t + 1] = prints[i] end
  return table.concat(t, " | ")
end

-- 1) A release build (no X-Dev-Build line, a plain version): off, nothing routine in chat, nothing saved.
build({ Version = "1.0.0" })
loadAddon("forever", "Horde", true)
local login = table.concat(prints, " | ")
check(not login:find("Logged in as", 1, true), "release build: no login line in chat")
check(slash("log"):find("Chat logging: off (the default)", 1, true), "release build: off")
local run = runRoofLap()
log("release build, a lap: " .. (run == "" and "(nothing in chat)" or run))
check(not run:find("Started Org500", 1, true) and not run:find("Lap on Org500", 1, true), "off: no routine lines")
check(RoofLapsDB.settings.chatLog == nil, "the default isn't saved")

-- 2) A fresh install from the repo (X-Dev-Build stamped, no saved data): also off.
build({ Version = "1.0.0", ["X-Dev-Build"] = "v1.0.0-8-gb7b2945" })
loadAddon("forever", "Horde", true, true)
check(slash("log"):find("Chat logging: off (the default)", 1, true), "fresh dev install: off")
check(RoofLapsDB.settings.chatLog == nil and RoofLapsDB.settings.chatLogUpgraded, "nothing saved, and the upgrade won't run later")

-- 2b) The one-time upgrade: a dev install that already had data and no saved level gets basic saved, once.
for _, v in ipairs({ "@project-version@", "v1.0.0-3-gabc1234", "v1.0.0-dirty", "dev" }) do
  build({ Version = v })
  loadAddon("forever", "Horde", true)
  check(slash("log"):find("Chat logging: basic.", 1, true) and RoofLapsDB.settings.chatLog == "basic", "version " .. v .. ": an existing dev install keeps basic")
end
build({ Version = "1.0.0", ["X-Dev-Build"] = "v1.0.0-8-gb7b2945" })
loadAddon("forever", "Horde", true)
check(table.concat(prints, " | "):find("Logged in as", 1, true), "basic: the login line shows")
run = runRoofLap()
log("existing dev install, a lap: " .. run)
check(run:find("Started Org500", 1, true), "basic: the routine 'Started' line shows")
check(not run:find("Lap on Org500", 1, true), "basic: the lap detail line waits for verbose")
-- A saved choice is never reset by an update, with or without the upgrade flag: the addon loads again onto the
-- saved data (the next session after updating the files).
for _, saved in ipairs({ { chatLog = "off" }, { chatLog = "verbose" }, { chatLog = "basic", chatLogUpgraded = true }, { chatLog = "off", chatLogUpgraded = true } }) do
  RoofLapsDB = { settings = saved }
  fire("ADDON_LOADED", "AzerothIdleCup-forever")
  check(RoofLapsDB.settings.chatLog == saved.chatLog, "saved " .. saved.chatLog .. (saved.chatLogUpgraded and " (after the upgrade)" or "") .. " stays " .. saved.chatLog)
end
loadAddon("forever", "Horde", true) -- a full load again for the rest (the existing dev install: basic)

-- 3) Verbose shows debugging detail; an explicit choice is saved and wins over the build's default.
check(slash("log verbose"):find("Chat logging: verbose.", 1, true), "/aic log verbose")
check(RoofLapsDB.settings.chatLog == "verbose", "the choice is saved")
run = runRoofLap()
check(run:find("Lap on Org500", 1, true), "verbose: the lap detail line shows")
slash("log off")
run = runRoofLap()
check(not run:find("Started", 1, true) and not run:find("Lap on", 1, true), "off on a dev build: the player's choice wins")
check(slash("log loud"):find("Usage: /aic log off|basic|verbose", 1, true), "a wrong level prints the usage")

-- 4) Replies to typed commands still print at off, and the level shows in /aic settings and help.
check(slash("spot"):find("Org500", 1, true), "off: /aic spot still replies")
check(slash("settings"):find("Chat logging: off  -  /aic log off|basic|verbose", 1, true), "/aic settings shows the level")
check(slash("help"):find("/aic log off|basic|verbose", 1, true), "help lists /aic log")
C_AddOns = nil

log("fails=" .. fails)
return table.concat(out, "\n")
