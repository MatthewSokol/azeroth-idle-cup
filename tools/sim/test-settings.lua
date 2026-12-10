-- /aic settings and /aic options (wow-mod-dev standard: every addon answers both words, on every slash alias).
-- AIC has no settings window, so both print each setting's current value next to the command that changes it.
local fails = 0
local function check(cond, s) if not cond then fails = fails + 1; log("FAIL " .. s) end end

loadAddon("forever", "Horde", true)
check(SLASH_AZEROTHIDLECUP1 == "/aic" and SLASH_AZEROTHIDLECUP2 == "/idlecup" and SLASH_AZEROTHIDLECUP3 == "/org500",
  "the three aliases share one handler, so each answers settings and options")

local function settingsShow(word)
  local txt = slash(word)
  log("/aic " .. word .. ": " .. txt)
  check(txt:find("Settings (type the command to change one)", 1, true), word .. " prints the settings, not the help")
  return txt
end
for _, word in ipairs({ "settings", "options", "Settings", "OPTIONS" }) do
  local txt = settingsShow(word)
  check(txt:find("HUD: off  -  /aic hud", 1, true), word .. ": HUD off by default, with its command")
  check(txt:find("Lap messages in chat: off  -  /aic chat", 1, true), word .. ": lap messages off by default")
  check(txt:find("a zone needs 10% of a lap  -  /aic minzone <0-50>", 1, true), word .. ": lap-type threshold 10%")
  check(txt:find("Estimated courses: on  -  /aic estimates on|off", 1, true), word .. ": estimates on by default")
  check(txt:find("Share your lap totals (compare): on  -  /aic compare share on|off", 1, true), word .. ": sharing on by default")
end

-- Each value follows its command.
slash("hud"); slash("chat"); slash("minzone 25"); slash("estimates off"); slash("compare share off")
local txt = settingsShow("options")
check(txt:find("HUD: on", 1, true) and txt:find("Lap messages in chat: on", 1, true) and txt:find("needs 25%", 1, true)
  and txt:find("Estimated courses: off", 1, true) and txt:find("(compare): off", 1, true), "settings show the changed values")
slash("estimates on")

-- Help names settings, the word players see first.
check(slash("help"):find("/aic settings (or options) - your settings", 1, true), "help lists /aic settings")

log("fails=" .. fails)
return table.concat(out, "\n")
