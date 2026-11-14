local fails = 0
local function fail(s) fails = fails + 1; log("FAIL " .. s) end

for _, pkg in ipairs({ "forever" }) do
  for _, faction in ipairs({ "Horde", "Alliance" }) do
    local ns = loadAddon(pkg, faction, true)
    for city, c in pairs(ns.SPOT_MAPS.cities) do end
    local spots = {}
    -- Every spot the map window offers on this client.
    for id in pairs(ns.SPOT_MAPS.routes) do spots[#spots + 1] = id end
    ownFaction = {}
    local FAC = { org = "Horde", uc = "Horde", tb = "Horde", sw = "Alliance", ["if"] = "Alliance", dar = "Alliance", dal = "both" }
    for _, id in ipairs(spots) do local f = FAC[id:match("^(%a+)")]; ownFaction[id] = (f == "both" or f == faction) end
    table.sort(spots)
    for _, id in ipairs(spots) do
      local msg = slash("test " .. id)
      local n = liveCount()
      local spotName = msg:match("Pinned (.-) on ")
      if not spotName then
        log(string.format("%s %s %-13s no pins: %s", pkg, faction, id, msg))
      else
        local bad, outside = {}, 0
        local spotRec
        for uid in pairs(tt.live) do
          local m, x, y = uid[1], uid[2], uid[3]
          if x < 0 or x > 1 or y < 0 or y > 1 then bad[#bad + 1] = "range" end
          if uid.opts.persistent ~= false or uid.opts.cleardistance ~= 0 or uid.opts.crazy ~= false then bad[#bad + 1] = "opts" end
          if ownFaction[id] and not uid.title:find("middle$") then
            local ok, why = checkPin({ name = spotName }, m, x, y)
            if not ok then outside = outside + 1; bad[#bad + 1] = uid.title .. ": " .. why end
          end
        end
        log(string.format("%s %s %-13s %2d pins, %s", pkg, faction, id, n, ownFaction[id] and (outside .. " outside the counting area") or "other faction, not checked"))
        for _, b in ipairs(bad) do fail(pkg .. " " .. id .. " " .. b) end
      end
    end
    local msg = slash("test clear")
    if liveCount() ~= 0 then fail(pkg .. " clear left " .. liveCount() .. " pins") end
    log(pkg .. " " .. faction .. " clear: " .. msg)
    log(pkg .. " " .. faction .. " clear again: " .. slash("test clear"))
    log(pkg .. " " .. faction .. " bad id: " .. slash("test nowhere"))
    log(pkg .. " " .. faction .. " no arg: " .. slash("test"))
  end

  -- Switching courses replaces the old pins instead of piling them up.
  loadAddon(pkg, "Horde", true)
  slash("test org-drag"); local a = liveCount()
  slash("test tb-mesa"); local b = liveCount()
  if b ~= tt.added - a then fail(pkg .. " switching courses kept old pins") end
  log(string.format("%s switch: org-drag %d pins, then tb-mesa %d live (%d added in total)", pkg, a, b, tt.added))

  -- Without TomTom, pins go on the world map canvas and only show on the course's map.
  local ns, canvas = loadAddon(pkg, "Alliance", false)
  mapShownID = nil
  local msg = slash("test sw-fountain")
  log(pkg .. " fallback: " .. msg)
  mapShownID = ns.SPOT_MAPS.cities["Stormwind City"].map
  WorldMapFrame:OnMapChanged()
  local layer
  for _, f in ipairs(CREATED) do if f.parent == canvas then layer = f end end
  if not layer then
    fail(pkg .. " fallback made no pin layer (" .. #CREATED .. " frames created)")
    return table.concat(out, "\n")
  end
  local shownPins = 0
  for _, p in ipairs(layer and layer.pins or {}) do if p.shown then shownPins = shownPins + 1 end end
  log(string.format("%s fallback on Stormwind map: layer shown=%s pins=%d first at %.0f,%.0f size %s", pkg, tostring(layer and layer.shown), shownPins, layer.pins[1].px, layer.pins[1].py, tostring(layer.pins[1].sw)))
  if not (layer and layer.shown and shownPins == 9) then fail(pkg .. " fallback pins not shown") end
  mapShownID = 1454
  WorldMapFrame:OnMapChanged()
  if layer.shown then fail(pkg .. " fallback pins shown on the wrong map") end
  log(pkg .. " fallback on Orgrimmar map: layer shown=" .. tostring(layer.shown))
  log(pkg .. " fallback clear: " .. slash("test clear"))
  mapShownID = ns.SPOT_MAPS.cities["Stormwind City"].map
  WorldMapFrame:OnMapChanged()
  if layer.shown then fail(pkg .. " fallback pins shown after clear") end
end
log("fails=" .. fails)
return table.concat(out, "\n")
