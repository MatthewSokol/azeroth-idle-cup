local fails = 0
local function fail(s) fails = fails + 1; log("FAIL " .. s) end
local function check(cond, s) if not cond then fail(s) end end

-- WoW Forever: the stats and map windows use the portrait frame, with the icon in the round portrait.
local made = {}
local realCreate
local function watchTemplates()
  realCreate = CreateFrame
  CreateFrame = function(kind, name, parent, template, ...)
    local f = realCreate(kind, name, parent, template, ...)
    if name then made[name] = { template = template, frame = f } end
    if template == "PortraitFrameTemplate" then
      f.calls = {}
      for _, m in ipairs({ "SetTitleOffsets", "SetBorder", "SetPortraitTextureSizeAndOffset", "SetPortraitTextureRaw", "SetTitle", "SetToplevel", "Raise" }) do
        rawset(f, m, function(self, ...) self.calls[m] = { ... } end)
      end
    end
    return f
  end
end

PortraitFrameMixin = {}
loadAddon("forever", "Horde", true)
watchTemplates()
slash("")
slash("map")
local stats, map = made.AzerothIdleCupFrame, made.AzerothIdleCupMapFrame
check(stats and stats.template == "PortraitFrameTemplate" and stats.frame.hasPortrait, "Forever stats window is a portrait frame")
check(map and map.template == "PortraitFrameTemplate" and map.frame.hasPortrait, "Forever map window is a portrait frame")
local raw = stats and stats.frame.calls.SetPortraitTextureRaw
log("Forever portrait texture: " .. tostring(raw and raw[1]) .. ", title: " .. tostring(stats and stats.frame.calls.SetTitle and stats.frame.calls.SetTitle[1]))
check(raw and raw[1] == [[Interface\AddOns\AzerothIdleCup-forever\Icon]], "portrait texture path")
check(stats.frame.calls.SetBorder and stats.frame.calls.SetBorder[1] == "HeldBagLayout", "bag-style border")
log("Forever character button at x=" .. tostring(stats.frame.scopeBtn.px) .. ", width " .. tostring(stats.frame.scopeBtn.sw))
check(stats.frame.scopeBtn.px == 58 and stats.frame.scopeBtn.sw == 256, "character button clears the portrait")
-- The Map button sits in the window's body, not the title bar, where the portrait frame's border covers it.
local mb = stats.frame.mapBtn
log("Forever Map button: " .. tostring(mb and mb.pp) .. " " .. tostring(mb and mb.px) .. "," .. tostring(mb and mb.py))
check(mb and mb.pp == "BOTTOMRIGHT" and mb.py > 0, "Map button below the title bar")
-- The two windows overlap: each comes to the front when clicked, and the map opens in front of the stats window.
check(stats.frame.calls.SetToplevel and stats.frame.calls.SetToplevel[1] == true, "stats window is toplevel")
check(map.frame.calls.SetToplevel and map.frame.calls.SetToplevel[1] == true, "map window is toplevel")
check(map.frame.calls.Raise, "map window raised when opened")
-- A client missing one of the portrait methods still gets its window.
loadAddon("forever", "Horde", true)
made = {}
watchTemplates()
local create2 = CreateFrame
CreateFrame = function(...)
  local f = create2(...)
  if select(4, ...) == "PortraitFrameTemplate" then rawset(f, "SetBorder", function() error("no such layout") end) end
  return f
end
slash("")
check(made.AzerothIdleCupFrame and AzerothIdleCupFrame.scopeBtn, "window still built when SetBorder fails")

PortraitFrameMixin = false

-- The map window line under an estimated course says laps count along it, not that they may not count.
loadAddon("forever", "Horde", true)
local mapWin
local create3 = CreateFrame
CreateFrame = function(kind, name, ...)
  local f = create3(kind, name, ...)
  if name == "AzerothIdleCupMapFrame" then
    mapWin = f
    rawset(f, "CreateFontString", function()
      local fs = setmetatable({}, { __index = function() return function() return stub end end })
      fs.SetText = function(self, t) self.text = t end
      return fs
    end)
  end
  return f
end
slash("map org-drag")
if mapWin and mapWin.scripts.OnShow then mapWin.scripts.OnShow(mapWin) end -- the stub never fires OnShow
local st = mapWin and rawget(mapWin, "status")
local line = (type(st) == "table" and rawget(st, "text")) or ""
log("map window status for Drag Dash: " .. line)
check(line ~= "" and not line:find("may not count", 1, true) and not line:lower():find("estimated", 1, true), "map window status for an estimated course")
CreateFrame = create3

log("fails=" .. fails)
return table.concat(out, "\n")
