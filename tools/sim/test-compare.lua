-- /aic compare: asking friends, the group and the target over addon messages, answering, and the cached board.
local fails = 0
local function fail(s) fails = fails + 1; log("FAIL " .. s) end
local function check(cond, s) if not cond then fail(s) end end

local sent, later = {}, {}
C_ChatInfo = {
  RegisterAddonMessagePrefix = function(p) sent.prefix = p end,
  SendAddonMessage = function(prefix, msg, channel, target) sent[#sent + 1] = { prefix = prefix, msg = msg, channel = channel, target = target } end,
}
C_Timer.After = function(_, fn) later[#later + 1] = fn end
local function clearSent() for i = #sent, 1, -1 do sent[i] = nil end end
local function runLater() local l = later; later = {}; for _, fn in ipairs(l) do fn() end end

-- The world: a target, one party member and two friends, one of them offline.
local units = { target = "Jaina", party1 = "Thrall" }
UnitExists = function(u) return units[u] ~= nil end
UnitIsPlayer = function(u) return units[u] ~= nil end
UnitIsUnit = function() return false end
UnitIsConnected = function() return true end
GetUnitName = function(u) return units[u] end
IsInRaid = function() return false end
IsInGroup = function() return true end
GetNumGroupMembers = function() return 2 end
local friends = { { name = "Rexxar", connected = true }, { name = "Oldfriend", connected = false } }
C_FriendList = { GetNumFriends = function() return #friends end, GetFriendInfoByIndex = function(i) return friends[i] end }

local ns = loadAddon("forever", "Horde", true)
check(sent.prefix == "AIC1", "registers the addon message prefix")
-- Some laps: 3 today on this character, 10 on an alt last month.
local today = date("%Y-%m-%d")
RoofLapsDB.chars["Sim-Realm"].days[today] = { laps = 3, secs = 0, zsecs = 0, spots = {} }
RoofLapsDB.chars["Alt-Realm"] = { days = { ["2026-10-01"] = { laps = 10, secs = 0, zsecs = 0, spots = {} } } }
local function msg(text, channel, sender) fire("CHAT_MSG_ADDON", "AIC1", text, channel, sender) end

-- 1) Someone asks: we whisper back our totals (account today/7 days/all, then this character), once per 10 seconds.
msg("Q", "WHISPER", "Thrall-Realm")
log("answer to Thrall: " .. (sent[1] and (sent[1].channel .. " " .. tostring(sent[1].target) .. " " .. sent[1].msg) or "none"))
check(#sent == 1 and sent[1].channel == "WHISPER" and sent[1].target == "Thrall-Realm"
  and sent[1].msg:match("^S:[^:]*:3:3:13:3:3:3$"), "answers a question with the totals")
msg("Q", "WHISPER", "Thrall-Realm")
check(#sent == 1, "doesn't answer the same player twice in 10 seconds")
msg("Q", "PARTY", "Sim-Realm")
check(#sent == 1, "ignores its own messages")
slash("compare share off")
msg("Q", "WHISPER", "Rexxar-Realm")
check(#sent == 1, "share off stops answers")
slash("compare share on")

-- 2) An answer nobody asked for isn't cached.
msg("S:1.9.0:1:1:1:1:1:1", "WHISPER", "Stranger-Realm")
check(not (RoofLapsDB.peers and RoofLapsDB.peers["Stranger-Realm"]), "unasked answers are ignored")

-- 3) /aic compare asks the group once and whispers the target and online friends, not offline ones.
RoofLapsDB.peers = { ["Oldfriend-Realm"] = { at = time() - 3 * 86400, v = "1.9.0", acct = { 0, 4, 50 }, char = { 0, 4, 20 } } }
clearSent()
local asking = slash("compare")
local to = {}
for _, s in ipairs(sent) do to[#to + 1] = s.channel .. ":" .. tostring(s.target) end
log("compare asked: " .. table.concat(to, " ") .. " | " .. asking)
check(#sent == 3 and to[1] == "PARTY:nil" and table.concat(to, " "):find("WHISPER:Jaina-Realm", 1, true)
  and table.concat(to, " "):find("WHISPER:Rexxar-Realm", 1, true), "asks the party, the target and online friends")
msg("S:1.9.0:5:40:410:2:20:200", "WHISPER", "Thrall-Realm")
msg("S:1.9.0:0:7:900:0:7:900", "WHISPER", "Rexxar-Realm")
prints = {}
runLater()
local board = table.concat(prints, "\n")
log("board:\n" .. board)
check(board:find("Lap board (alpha)", 1, true), "the board says it is alpha")
check(slash("help"):find("/aic compare (alpha, not tested yet)", 1, true), "/aic help says compare is alpha and untested")
check(board:find("Not tested with other players yet", 1, true), "the board says it is not tested yet")
check(board:find("You|r: 3 / 3 / 13 (this character 3 / 3 / 3)", 1, true), "board shows your account and character")
local rex, thr, old = board:find("Rexxar (friend)", 1, true), board:find("Thrall (party)", 1, true), board:find("Oldfriend (friend, offline, last seen 3 days ago)", 1, true)
check(rex and thr and rex < thr, "answers are listed, most all-time laps first")
check(old, "offline friends show their cached totals")
check(board:find("No answer from Jaina", 1, true), "players who don't answer are named")

-- 4) Asking again straight away shows the board without sending anything.
clearSent()
slash("compare")
check(#sent == 0, "doesn't ask again within 15 seconds")

-- 5) No addon messages at all (an old client): the board still shows saved totals.
C_ChatInfo = false
loadAddon("forever", "Alliance", true)
local said = slash("compare")
check(said:find("saved totals only", 1, true), "works without addon messages")

C_FriendList, UnitExists, UnitIsPlayer, IsInGroup, IsInRaid = false, false, false, false, false
log("fails=" .. fails)
return table.concat(out, "\n")
