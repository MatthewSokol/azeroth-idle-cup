-- Unshipped spots (soon = true): the addon leaves them out completely and never mentions them, so players aren't
-- promised a course. Every other test loads with ns.withSoon, so their code stays tested; this one loads as players do.
local fails = 0
local function check(cond, s) if not cond then fails = fails + 1; log("FAIL " .. s) end end

local PULLED = { "org-drag", "tb-mesa", "tb-hunter", "sw-cathedral", "sw-canal", "sw-mage", "sw-trade", "sw-oldtown" }
local NAMES = { "Drag Dash", "Bluff 500", "Hunter Rise Circuit", "Cathedral Circuit", "Canal Dash", "Mage Quarter Derby", "Trade District Dash", "Old Town Circuit", "Commons 500", "Terrace Dash", "Enclave Derby", "Merchant's Pond" }

SIM_HIDE_SOON = true
for _, pkg in ipairs({ "forever" }) do
  local ns = loadAddon(pkg, "Horde", true)
  check(ns.SPOT_MAPS.routes["org-drag"], pkg .. " keeps the route data for when a pulled course ships")
  local all = slash("spot all") .. slash("help") .. slash("spot Orgrimmar") .. slash("spot Thunder Bluff") .. slash("spot Stormwind City")
  check(not all:lower():find("coming soon", 1, true), pkg .. " nothing says coming soon")
  for _, id in ipairs(PULLED) do check(not all:find(id, 1, true), pkg .. " " .. id .. " not listed") end
  for _, n in ipairs(NAMES) do check(not all:find(n, 1, true), pkg .. " " .. n .. " not mentioned") end
  local sw = slash("spot Stormwind City")
  check(sw:find("sw-fountain", 1, true) and sw:find("sw-bank", 1, true), pkg .. " the two fountains stay in Stormwind")
  local tb = slash("spot Thunder Bluff")
  check(tb:find("tb-spirit", 1, true) and tb:find("tb-elder", 1, true), pkg .. " the other Thunder Bluff courses stay")
  local est = false
  for _, t in ipairs(RoofLapsDB.tracks) do for _, n in ipairs(NAMES) do if t.name == n then est = true end end end
  check(not est, pkg .. " builds no track for a pulled course")
  local pin = slash("test org-drag")
  log(pkg .. " /aic test org-drag: " .. pin:sub(1, 80))
  check(not pin:find("Pinned Drag Dash", 1, true), pkg .. " /aic test doesn't pin Drag Dash")
  local st = slash("selftest")
  check(not st:find("Drag Dash", 1, true), pkg .. " self-test leaves Drag Dash out")
end
SIM_HIDE_SOON = nil

log("fails=" .. fails)
return table.concat(out, "\n")
