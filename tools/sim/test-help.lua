-- The bare command, /aic help and unknown words (wow-mod-dev ui.md §6). /aic already opens the stats window, so it
-- stays; help (or ?) lists the commands; an unknown word prints one line pointing to help, not the whole list.
local fails = 0
local function check(cond, s) if not cond then fails = fails + 1; log("FAIL " .. s) end end

loadAddon("forever", "Horde", true)
local bare = slash("")
local stats = rawget(_G, "AzerothIdleCupFrame")
check(stats and bare == "", "/aic opens the stats window and prints nothing")
for _, w in ipairs({ "help", "?", "HELP" }) do
  local h = slash(w)
  check(h:find("/aic - open stats window", 1, true) and h:find("/aic settings (or options)", 1, true) and h:find("/aic log off|basic|verbose", 1, true),
    "/aic " .. w .. " lists the commands, settings included")
end
local unknown = slash("frobnicate")
log("/aic frobnicate: " .. unknown)
check(unknown:find("Unknown command 'frobnicate': /aic help lists them.", 1, true), "an unknown word points to help")
check(select(2, unknown:gsub("Azeroth Idle Cup:", "")) == 1, "in one line, not the whole list")

log("fails=" .. fails)
return table.concat(out, "\n")
