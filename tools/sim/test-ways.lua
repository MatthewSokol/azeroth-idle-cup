-- Every action has at least two ways to trigger it (wow-mod-dev ui.md §4), so a broken one has a workaround.
-- Each block here is one action: the slash command and the other ways, all checked to do the same thing.
local fails = 0
local function check(cond, s) if not cond then fails = fails + 1; log("FAIL " .. s) end end
local function click(b) local fn = b and b.scripts and b.scripts.OnClick; check(fn, "button has a click handler"); if fn then fn(b) end end

-- Show/hide HUD: /aic hud, and the HUD button in the stats window.
loadAddon("forever", "Horde", true)
slash("")
local stats = rawget(_G, "AzerothIdleCupFrame")
local hudBtn = stats and rawget(stats, "hudBtn")
check(hudBtn, "the stats window has a HUD button")
log("HUD button before: " .. tostring(hudBtn and hudBtn.text))
check(hudBtn and hudBtn.text == "Show HUD", "HUD off by default, so the button says Show HUD")
click(hudBtn)
check(RoofLapsDB.settings.hud == true, "the HUD button turns the HUD on")
check(hudBtn and hudBtn.text == "Hide HUD", "then it says Hide HUD")
slash("hud")
check(RoofLapsDB.settings.hud == false and hudBtn.text == "Show HUD", "/aic hud turns it off again, and the button follows")

-- Clear pins: /aic test clear (or /aic course clear), the map window's Clear pins button, and the [Clear] chat link.
local onLink
EventRegistry = { RegisterCallback = function(_, event, fn) if event == "SetItemRef" then onLink = fn end end }
loadAddon("forever", "Horde", true)
local function pinned() return not slash("course clear"):find("No course is pinned", 1, true) end
local pinMsg = slash("test org-roof")
log("pinning: " .. pinMsg:sub(1, 220))
check(pinMsg:find("|Haddon:AzerothIdleCup:clear|h", 1, true) and pinMsg:find("[Clear]", 1, true), "pinning prints a [Clear] link")
check(pinned(), "/aic course clear removes the pins (way 1)")
slash("test org-roof")
check(onLink, "the addon listens for chat link clicks")
if onLink then onLink(nil, "addon:AzerothIdleCup:clear") end
check(not pinned(), "clicking [Clear] removes the pins (way 2)")
slash("test org-roof")
slash("map")
local mapWin = rawget(_G, "AzerothIdleCupMapFrame")
local clearBtn = mapWin and rawget(mapWin, "clearBtn")
check(clearBtn and clearBtn.text == "Clear pins", "the map window has a Clear pins button")
click(clearBtn)
check(not pinned(), "the Clear pins button removes the pins (way 3)")
RoofLapsDB.chars["Sim-Realm"].lastCourse = "Org500"
local courseMsg = slash("course")
log("/aic course: " .. courseMsg:sub(1, 160))
check(courseMsg:find("[Clear]", 1, true), "/aic course prints a [Clear] link too")
EventRegistry = nil

-- List spots: /aic spot, and the Spots button in the stats window.
loadAddon("forever", "Horde", true)
local e = EDGES[1454]; cur.map, cur.x, cur.y = 1454, (e.left + e.right) / 2, (e.top + e.bottom) / 2
local bySlash = slash("spot")
slash("")
local spotsBtn = rawget(rawget(_G, "AzerothIdleCupFrame") or {}, "spotsBtn")
check(spotsBtn and spotsBtn.text == "Spots", "the stats window has a Spots button")
prints = {}
click(spotsBtn)
local byBtn = table.concat(prints, " | ")
log("Spots button: " .. byBtn:sub(1, 120))
check(byBtn ~= "" and byBtn == bySlash, "the Spots button lists the same as /aic spot")

-- Compare (alpha): /aic compare, and the Compare button in the stats window. Alone: no friends, group or target.
C_FriendList, IsInRaid, IsInGroup = false, false, false
UnitExists = function() return false end
loadAddon("forever", "Horde", true)
local byCmp = slash("compare")
slash("")
local cmpBtn = rawget(rawget(_G, "AzerothIdleCupFrame") or {}, "compareBtn")
check(cmpBtn and cmpBtn.text == "Compare", "the stats window has a Compare button")
prints = {}
click(cmpBtn)
local byCmpBtn = table.concat(prints, " | ")
log("Compare button: " .. byCmpBtn:sub(1, 140))
check(byCmpBtn ~= "" and byCmpBtn:sub(1, 40) == byCmp:sub(1, 40), "the Compare button starts the same board as /aic compare")
UnitExists = false

-- Calibrate a spot: /aic spot <id>, and the [Calibrate] link beside [Mark path] in /aic spot.
onLink = nil
EventRegistry = { RegisterCallback = function(_, event, fn) if event == "SetItemRef" then onLink = fn end end }
loadAddon("forever", "Horde", true)
local list = slash("spot org")
check(list:find("|Haddon:AzerothIdleCup:calibrate:org-hold|h|cff33ccff[Calibrate]|r|h", 1, true), "/aic spot lists a [Calibrate] link for each spot")
local bySlashCal = slash("spot org-hold")
log("/aic spot org-hold: " .. bySlashCal:sub(1, 120))
slash("track cancel"); slash("ring cancel")
prints = {}
if onLink then onLink(nil, "addon:AzerothIdleCup:calibrate:org-hold") end
local byLink = table.concat(prints, " | ")
check(byLink ~= "" and byLink == bySlashCal, "clicking [Calibrate] starts the same calibration as /aic spot <id>")
EventRegistry = nil

-- Pin the course you started: /aic course, and the map window's Pin course button.
loadAddon("forever", "Horde", true)
RoofLapsDB.chars["Sim-Realm"].lastCourse = "Org500"
local bySlashCourse = slash("course")
slash("course clear")
slash("map")
local courseBtn = rawget(rawget(_G, "AzerothIdleCupMapFrame") or {}, "courseBtn")
check(courseBtn and courseBtn.text == "Pin course", "the map window has a Pin course button")
prints = {}
click(courseBtn)
local byCourseBtn = table.concat(prints, " | ")
log("Pin course button: " .. byCourseBtn:sub(1, 120))
check(byCourseBtn ~= "" and byCourseBtn == bySlashCourse, "the Pin course button pins the same as /aic course")

-- Self-test: /aic selftest, and the Self-test button in the stats window.
loadAddon("forever", "Horde", true)
local bySlashTest = slash("selftest")
slash("")
local testBtn = rawget(rawget(_G, "AzerothIdleCupFrame") or {}, "selftestBtn")
check(testBtn and testBtn.text == "Self-test", "the stats window has a Self-test button")
prints = {}
click(testBtn)
local byTestBtn = table.concat(prints, " | ")
log("Self-test button: " .. byTestBtn:sub(1, 100))
check(byTestBtn:find("of 10 passed", 1, true) and byTestBtn:gsub("%d+:%d+:%d+", "") == bySlashTest:gsub("%d+:%d+:%d+", ""), "the Self-test button runs the same checks as /aic selftest")

-- Tracks: /aic track list|export|delete, and chat links: [Your tracks] after /aic spot, [Export] and [Delete]
-- (which asks first) after each track in the list.
onLink = nil
EventRegistry = { RegisterCallback = function(_, event, fn) if event == "SetItemRef" then onLink = fn end end }
loadAddon("forever", "Horde", true)
local function linkOf(text, label) return text:match("|H(addon:AzerothIdleCup:track:[^|]*)|h|cff33ccff%[" .. label .. "%]") end
local spotList = slash("spot")
local tracksLink = linkOf(spotList, "Your tracks")
check(tracksLink, "/aic spot ends with a [Your tracks] link")
local bySlashList = slash("track list")
prints = {}
if onLink and tracksLink then onLink(nil, tracksLink) end
check(table.concat(prints, " | ") == bySlashList and bySlashList:find("Org500", 1, true), "[Your tracks] lists the same as /aic track list")
local exportLink = linkOf(bySlashList, "Export")
check(exportLink, "each track has an [Export] link")
local exported
ns_ = select(1, loadAddon("forever", "Horde", true))
ns_.ShowExport = function(text) exported = text end
slash("track export Grommash Dash")
local bySlashExport = exported
exported = nil
local listNow = slash("track list")
local gExport = listNow:match("|H(addon:AzerothIdleCup:track:export:Grommash Dash)|h")
if onLink and gExport then onLink(nil, gExport) end
check(bySlashExport and exported == bySlashExport, "[Export] opens the same preset line as /aic track export")
local gDelete = listNow:match("|H(addon:AzerothIdleCup:track:delete:Grommash Dash)|h")
check(gDelete, "each track has a [Delete] link")
prints = {}
if onLink and gDelete then onLink(nil, gDelete) end
local ask = table.concat(prints, " | ")
log("[Delete]: " .. ask)
check(ask:find("Delete the track 'Grommash Dash'?", 1, true) and slash("track list"):find("Grommash Dash -", 1, true), "[Delete] asks first and deletes nothing yet")
local confirm = ask:match("|H(addon:AzerothIdleCup:track:confirm:Grommash Dash)|h")
prints = {}
if onLink and confirm then onLink(nil, confirm) end
check(table.concat(prints, " | "):find("Deleted track 'Grommash Dash'.", 1, true) and not slash("track list"):find("Grommash Dash -", 1, true), "[Yes, delete] deletes it, like /aic track delete")
EventRegistry = nil

log("fails=" .. fails)
return table.concat(out, "\n")
