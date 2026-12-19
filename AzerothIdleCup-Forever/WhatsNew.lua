--[[
  Azeroth Idle Cup: the welcome and What's new popup.

  Once after a fresh install (Welcome) or an upgrade (What's new: the highlights of every version since the one the
  player last saw), a little after login and never in combat. RoofLapsDB.lastSeenVersion is saved when it closes.
  /aic whatsnew shows it again. Both offer Take the tour (/aic demo, Demo.lua).
]]

local ADDON, ns = ...

-- Highlights, newest first: at most three short lines per version, in player words, from the version's
-- ### Added / ### Changed bullets in CHANGELOG.md. A fix-only version adds none.
ns.WhatsNew = {
  { v = "1.1.0",
    "A demo tour: /aic demo shows every feature with made-up laps.",
    "This popup: after an update it says what's new (/aic whatsnew)." },
  { v = "1.0.1",
    "Self-test, Compare, Spots and Show HUD buttons in the stats window.",
    "/aic help lists the commands, /aic settings your settings.",
    "Chat logging levels: /aic log off, basic or verbose." },
}

local MAX_LINES = 8

local function Parse(v)
  local a, b, c = tostring(v or ""):match("(%d+)%.(%d+)%.(%d+)")
  if a then return { tonumber(a), tonumber(b), tonumber(c) } end
end
-- -1, 0 or 1, comparing the X.Y.Z part only (a dev build's "1.2.0-3-gabc" counts as 1.2.0).
function ns.CompareVersions(x, y)
  local p, q = Parse(x) or { 0, 0, 0 }, Parse(y) or { 0, 0, 0 }
  for i = 1, 3 do
    if p[i] ~= q[i] then return p[i] < q[i] and -1 or 1 end
  end
  return 0
end

local function Version()
  local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  return get and get(ADDON, "Version") or "?"
end

-- The lines to show for an upgrade from `seen` to `current`, newest first, capped at MAX_LINES.
function ns.WhatsNewLines(seen, current)
  local out, more = {}, false
  for _, e in ipairs(ns.WhatsNew) do
    if ns.CompareVersions(e.v, current) <= 0 and (not seen or ns.CompareVersions(e.v, seen) > 0) then
      for _, line in ipairs(e) do
        if #out < MAX_LINES then out[#out + 1] = { v = e.v, text = line } else more = true end
      end
    end
  end
  return out, more
end

-- The self-test of the table: versions newest first, each X.Y.Z, short lines, none newer than the .toc.
function ns.WhatsNewCheck()
  local problems = {}
  local prev
  for i, e in ipairs(ns.WhatsNew) do
    if not tostring(e.v or ""):match("^%d+%.%d+%.%d+$") then problems[#problems + 1] = "entry " .. i .. ": version " .. tostring(e.v) end
    if prev and ns.CompareVersions(e.v, prev) >= 0 then problems[#problems + 1] = e.v .. " isn't older than " .. prev end
    for _, line in ipairs(e) do
      if #line > 90 then problems[#problems + 1] = e.v .. ": a line over 90 characters" end
    end
    prev = e.v
  end
  local newest = ns.WhatsNew[1]
  if newest and Parse(Version()) and ns.CompareVersions(newest.v, Version()) > 0 then
    problems[#problems + 1] = newest.v .. " is newer than this build (" .. Version() .. ")"
  end
  return problems
end

local popup

local function CreatePopup()
  local f = ns.CreateWindow("AzerothIdleCupWhatsNew", 440, 200, "Azeroth Idle Cup")
  f:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:SetClampedToScreen(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f:SetFrameStrata("DIALOG")
  f:Hide()
  tinsert(UISpecialFrames, "AzerothIdleCupWhatsNew")
  f.heading = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  f.heading:SetPoint("TOPLEFT", f, "TOPLEFT", f.hasPortrait and 62 or 16, -34)
  f.body = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  f.body:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -66)
  f.body:SetWidth(408)
  f.body:SetJustifyH("LEFT")
  f.body:SetJustifyV("TOP")
  local tour = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  tour:SetSize(120, 24)
  tour:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -4, 12)
  tour:SetText("Take the tour")
  tour:SetScript("OnClick", function() f:Hide() ns.DemoCommand("") end)
  f.tourBtn = tour
  local close = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  close:SetSize(120, 24)
  close:SetPoint("BOTTOMLEFT", f, "BOTTOM", 4, 12)
  close:SetText(CLOSE or "Close")
  close:SetScript("OnClick", function() f:Hide() end)
  -- Seen once it closes, however it closes (a button, its X or Escape).
  f:SetScript("OnHide", function()
    if type(RoofLapsDB) == "table" then RoofLapsDB.lastSeenVersion = Version():match("%d+%.%d+%.%d+") or RoofLapsDB.lastSeenVersion end
  end)
  popup = f
end

-- welcome: the fresh-install popup. Otherwise What's new since `seen` (all of it when seen is nil).
local function Show(welcome, seen)
  if not popup then CreatePopup() end
  local v = Version()
  if welcome then
    popup.heading:SetText("Welcome to Azeroth Idle Cup")
    popup.body:SetText("A lap counter for city circuits: run the Orgrimmar bank roof, Fountain Derby or 14 more courses, and it counts every lap by itself.\n\nType /aic for your stats. New here? Take the two-minute tour.")
  else
    local lines, more = ns.WhatsNewLines(seen, v)
    local text, last = {}, nil
    for _, l in ipairs(lines) do
      if l.v ~= last then text[#text + 1] = "|cffffd100" .. l.v .. "|r" last = l.v end
      text[#text + 1] = "  - " .. l.text
    end
    if more then text[#text + 1] = "...and more: see the changelog." end
    if #text == 0 then text[1] = "Fixes only in this version: nothing new to show." end
    popup.heading:SetText("What's new in " .. (v:match("%d+%.%d+%.%d+") or v))
    popup.body:SetText(table.concat(text, "\n"))
  end
  popup:SetHeight(math.max(200, 110 + (popup.body.GetStringHeight and popup.body:GetStringHeight() or 80)))
  popup:Show()
  if popup.Raise then popup:Raise() end
end

-- /aic whatsnew: the latest highlights again (the welcome on a fresh install).
function ns.ShowWhatsNew()
  -- The newest version with highlights that this build has, so it always shows something.
  local lines = ns.WhatsNewLines(nil, Version())
  local first = lines[1] and lines[1].v
  local prior
  for _, e in ipairs(ns.WhatsNew) do if first and ns.CompareVersions(e.v, first) < 0 then prior = e.v break end end
  Show(false, prior)
end

-- Decides once per session, a few seconds after login and out of combat, whether to show the popup.
local decided, waiter = false, nil
local function Decide(fresh)
  if decided or type(RoofLapsDB) ~= "table" then return end
  if InCombatLockdown and InCombatLockdown() then
    if not waiter then
      waiter = CreateFrame("Frame")
      waiter:RegisterEvent("PLAYER_REGEN_ENABLED")
      waiter:SetScript("OnEvent", function(self, ev)
        if ev ~= "PLAYER_REGEN_ENABLED" then return end
        self:UnregisterAllEvents()
        Decide(fresh)
      end)
    end
    return
  end
  decided = true
  local v, seen = Version(), RoofLapsDB.lastSeenVersion
  if not Parse(v) then return end
  if fresh and not seen then Show(true) return end
  if seen and ns.CompareVersions(seen, v) >= 0 then return end
  if #ns.WhatsNewLines(seen, v) == 0 then RoofLapsDB.lastSeenVersion = v:match("%d+%.%d+%.%d+") return end
  Show(false, seen)
end

function ns.WhatsNewOnLogin(fresh)
  if decided then return end
  if C_Timer and C_Timer.After then C_Timer.After(4, function() Decide(fresh) end) else Decide(fresh) end
end
