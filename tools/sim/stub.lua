-- Shared setup for the simulation tests: stubbed WoW APIs, a fake TomTom and world map, and helpers that load
-- the real addon. tools/sim/run.js puts the addon sources in SRC, then runs this file followed by one test.
local stub
stub = setmetatable({}, {
  __call = function() return stub end,
  __index = function() return stub end,
  __newindex = function() end,
  __concat = function(a, b) return tostring(type(a) == "table" and "stub" or a) .. tostring(type(b) == "table" and "stub" or b) end,
  __add = function() return 0 end, __sub = function() return 0 end, __mul = function() return 0 end, __div = function() return 0 end,
  __lt = function() return false end, __le = function() return false end, __unm = function() return 0 end,
  __tostring = function() return "stub" end, __len = function() return 0 end,
})
setmetatable(_G, { __index = function() return stub end })

-- Map edges {left, right, top, bottom} in world coordinates, from each client's UiMapAssignment table.
local EDGE = {
  [1454] = { -3680.60, -5083.21, 2273.88, 1338.46 }, [1455] = { -713.59, -1504.22, -4569.24, -5096.85 },
  [1456] = { 516.67, -527.08, -850.0, -1545.83 }, [1457] = { 2938.36, 1880.03, 10238.32, 9532.59 },
  [1458] = { 873.19, -86.18, 1877.95, 1237.84 }, [1416] = { 783.33, -2016.67, 1500, -366.67 },
}
local SW = { classic = { 1380.97, 36.70, -8278.85, -9175.21 }, forever = { 1722.92, -14.58, -7995.83, -9154.17 } }

local out = {}
local function log(s) out[#out + 1] = s end
local prints = {}
local now = 1000
local cur = { map = nil, x = 0, y = 0 }
local handlers, tickers = {}, {}
local function frame()
  local f = setmetatable({ scripts = {} }, { __index = function() return function() return stub end end })
  f.SetScript = function(self, k, fn) self.scripts[k] = fn; if k == "OnEvent" then handlers[#handlers + 1] = { self, fn } end end
  f.GetScript = function(self, k) return self.scripts[k] end
  return f
end
CreateFrame = function(_, name) local f = frame(); if name then rawset(_G, name, f) end; return f end
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) prints[#prints + 1] = m end }
print = function(...) prints[#prints + 1] = table.concat({ ... }, " ") end
tinsert = table.insert; tremove = table.remove; wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
floor = math.floor; ceil = math.ceil; abs = math.abs; min = math.min; max = math.max; format = string.format; sqrt = math.sqrt
math.atan2 = function(y, x) return math.atan(y, x) end
time = os.time; date = function(...) return os.date(...) end
GetTime = function() return now end
UnitName = function() return "Sim" end; GetRealmName = function() return "Realm" end; GetNormalizedRealmName = function() return "Realm" end
UISpecialFrames = {}; StaticPopupDialogs = {}; SlashCmdList = {}
hooksecurefunc = function(t, k, fn) local old = t[k]; t[k] = function(...) local r = old(...); fn(...); return r end end
C_Timer = { NewTicker = function(_, fn) tickers[#tickers + 1] = fn; return {} end, After = function() end }
UnitPosition = function() if cur.map then return cur.y, cur.x, 0, 1 end end
local function vec(a, b) return { GetXY = function() return a, b end } end
CreateVector2D = function(a, b) return vec(a, b) end
local EDGES = {}
C_Map = {
  GetBestMapForUnit = function() return cur.map end,
  GetMapWorldSize = function(map) local e = EDGES[map]; if e then return math.abs(e.left - e.right), math.abs(e.top - e.bottom) end end,
  GetPlayerMapPosition = function(map)
    local e = EDGES[map]; if not e or map ~= cur.map then return nil end
    return vec((cur.x - e.left) / (e.right - e.left), (cur.y - e.top) / (e.bottom - e.top))
  end,
  GetWorldPosFromMapPos = function(map, v)
    local e = EDGES[map]; if not e then return nil end
    local u, w = v:GetXY()
    return 0, vec(e.top + (e.bottom - e.top) * w, e.left + (e.right - e.left) * u)
  end,
}
local function fire(ev, ...) for _, h in ipairs(handlers) do h[2](h[1], ev, ...) end end

-- A fake TomTom that records waypoints.
local tt = { live = {}, added = 0 }
local function newTomTom()
  tt = { live = {}, added = 0 }
  return {
    AddWaypoint = function(self, m, x, y, opts)
      local uid = { m, x, y, title = opts.title, opts = opts }
      tt.live[uid] = true; tt.added = tt.added + 1
      return uid
    end,
    -- Like TomTom: removing the waypoint the arrow points at clears the arrow.
    RemoveWaypoint = function(self, uid) tt.live[uid] = nil; if self.arrowAt == uid then self.arrowAt = nil end end,
    IsValidWaypoint = function(self, uid) return tt.live[uid] == true end,
  }
end
local function liveCount() local n = 0 for _ in pairs(tt.live) do n = n + 1 end return n end

-- A fake world map canvas for the no-TomTom fallback.
local function fakeRegion()
  local r = { shown = true, w = 1000, h = 667 }
  function r:SetShown(v) self.shown = v end
  function r:Show() self.shown = true end
  function r:Hide() self.shown = false end
  function r:IsShown() return self.shown end
  function r:SetSize(w, h) self.sw, self.sh = w, h end
  function r:SetPoint(p, rel, _, x, y) self.pp, self.px, self.py = p, x, y end
  function r:ClearAllPoints() end
  function r:SetAllPoints() end
  function r:SetFrameLevel() end
  function r:GetFrameLevel() return 1 end
  function r:GetWidth() return self.w end
  function r:GetHeight() return self.h end
  function r:SetTexture() end
  function r:SetVertexColor() end
  function r:SetText(t) self.text = t end
  function r:GetParent() return self.parent end
  function r:CreateTexture() local t = fakeRegion(); t.parent = self; return t end
  function r:CreateFontString() local t = fakeRegion(); t.parent = self; return t end
  function r:HookScript(k, fn) self["hook_" .. k] = fn end
  r.scripts = {}
  function r:SetScript(k, fn) self.scripts[k] = fn end
  function r:GetScript(k) return self.scripts[k] end
  return setmetatable(r, { __index = function() return function() return stub end end })
end
local mapShownID
CREATED = {}
local function newWorldMap()
  local canvas = fakeRegion()
  local wm = fakeRegion()
  wm.ScrollContainer = { Child = canvas, GetCanvasScale = function() return 2 end }
  wm.GetMapID = function() return mapShownID end
  wm.OnMapChanged = function() end
  return wm, canvas
end

-- fresh = true loads with no saved data at all, like a clean install.
local function loadAddon(pkg, faction, withTomTom, fresh)
  CREATED = {}
  handlers, tickers, prints = {}, {}, {}
  RoofLapsDB = not fresh and {} or false -- false, not nil: a missing global is a truthy stub here
  WOW_PROJECT_ID = pkg == "classic" and 2 or 99
  UnitFactionGroup = function() return faction end
  rawset(_G, "TomTom", withTomTom and newTomTom() or false)
  local canvas
  WorldMapFrame, canvas = newWorldMap()
  CreateFrame = function(_, name, parent)
    if parent then local f = fakeRegion(); f.parent = parent; CREATED[#CREATED + 1] = f; if name then rawset(_G, name, f) end; return f end
    local f = frame(); if name then rawset(_G, name, f) end; return f
  end
  for k, e in pairs(EDGE) do EDGES[k] = { left = e[1], right = e[2], top = e[3], bottom = e[4] } end
  local s = SW[pkg]; EDGES[1453] = { left = s[1], right = s[2], top = s[3], bottom = s[4] }
  local ns = { withSoon = rawget(_G, "SIM_HIDE_SOON") ~= true } -- coming-soon spots stay testable
  assert(load(SRC["maps_" .. pkg], "=maps_" .. pkg))("AzerothIdleCup-" .. pkg, ns)
  assert(load(SRC["main_" .. pkg], "=main_" .. pkg))("AzerothIdleCup-" .. pkg, ns)
  for _, k in ipairs({ "whatsnew_", "demo_", "shots_" }) do
    if SRC[k .. pkg] and not (k == "shots_" and rawget(_G, "SIM_PACKAGED")) then assert(load(SRC[k .. pkg], "=" .. k .. pkg))("AzerothIdleCup-" .. pkg, ns) end
  end
  fire("ADDON_LOADED", "AzerothIdleCup-" .. pkg)
  fire("PLAYER_LOGIN")
  return ns, canvas
end

local function slash(s) prints = {}; SlashCmdList.AZEROTHIDLECUP(s); return table.concat(prints, " | ") end

-- Stand on a pin and ask /aic debug whether that spot would count you there.
local function checkPin(spot, mapID, x, y)
  local e = EDGES[mapID]
  cur.map = mapID
  cur.x, cur.y = e.left + (e.right - e.left) * x, e.top + (e.bottom - e.top) * y
  local d = slash("debug")
  local name = spot.name:gsub("%p", "%%%0")
  local line = d:match(name .. ": ([^|]*)")
  if not line then return false, "not listed in debug" end
  local zone = line:match("zone: ([^,]*)")
  if zone then
    if zone == "outside the lap area" or zone:find("middle %(not counting%)") then return false, "zone=" .. zone end
    return true
  end
  local off, side = line:match("([%d.]+) yd from the line %(([%d.]+) allowed%)")
  if off then
    if tonumber(off) > tonumber(side) then return false, "line " .. off .. " > " .. side end
    return true
  end
  local dist, radius = line:match("at ([%d.]+) yd %(radius ([%d.]+)%)")
  if dist then
    if tonumber(dist) > tonumber(radius) then return false, "checkpoint " .. dist .. " > " .. radius end
    return true
  end
  return false, line
end

