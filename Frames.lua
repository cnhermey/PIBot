-- PIBot: find the group frames on screen and the unit each one shows.
--
-- Supported: Blizzard's raid-style party and raid frames (CompactPartyFrame,
-- CompactRaidFrameContainer) and EllesmereUI Raid Frames (ERFGroupHeader1-8,
-- ERFFlatHeader, ERFPartyHeader, ERFPartySelfButton). Their frames are only
-- read, never changed: no fields written, no scripts replaced. We only
-- post-hook the functions that assign a unit to a frame, then rescan.
local _, ns = ...

local F = { sources = {}, scans = 0, count = 0 }
ns.Frames = F

local function Readable(frame)
  if not frame or type(frame) ~= "table" or not frame.GetObjectType then return false end
  if frame.IsForbidden then
    local ok, forbidden = pcall(frame.IsForbidden, frame)
    if not ok or ns.IsSecret(forbidden) or forbidden then return false end
  end
  return true
end

local function Visible(frame)
  local ok, v = pcall(frame.IsVisible, frame)
  return ok and not ns.IsSecret(v) and v and true or false
end

-- The unit a frame shows: a plain player/party/raid token, else nil.
function F:Unit(frame)
  local unit = ns.Str(rawget(frame, "unit"))
  if not unit and frame.GetAttribute then
    unit = ns.Str(ns.Try("GetAttribute", frame.GetAttribute, frame, "unit"))
  end
  if not unit then return nil end
  if unit == "player" or unit:match("^party%d$") or unit:match("^raid%d+$") then return unit end
  return nil
end

-- Blizzard keeps the party and the raid container loaded together. Skip the
-- one not in use so a glow never lands on a leftover frame.
local function DisplayedKind()
  if not GetDisplayedAllyFrames then return nil end
  return ns.Str(ns.Try("GetDisplayedAllyFrames", GetDisplayedAllyFrames))
end

local function HeaderChildren(header, add, n)
  if not header then return end
  for i = 1, n do
    local child = header.GetAttribute and ns.Try("GetAttribute", header.GetAttribute, header, "child" .. i)
    if type(child) == "table" then add(child) end
  end
  if header.GetChildren then
    local kids = { pcall(header.GetChildren, header) }
    if kids[1] then for i = 2, #kids do add(kids[i]) end end
  end
end

local COLLECTORS = {
  { name = "Blizzard", fn = function(add)
      local kind = DisplayedKind()
      if kind ~= "raid" then
        for i = 1, 5 do add(_G["CompactPartyFrameMember" .. i]) end
      end
      if kind ~= "party" then
        for i = 1, 40 do add(_G["CompactRaidFrame" .. i]) end
        for g = 1, 8 do
          for m = 1, 5 do add(_G["CompactRaidGroup" .. g .. "Member" .. m]) end
        end
      end
    end },
  { name = "EllesmereUI", fn = function(add)
      for g = 1, 8 do HeaderChildren(_G["ERFGroupHeader" .. g], add, 5) end
      HeaderChildren(_G.ERFFlatHeader, add, 40)
      HeaderChildren(_G.ERFPartyHeader, add, 5)
      add(_G.ERFPartySelfButton)
    end },
}

-- Calls fn(frame, unit, source) for every visible group frame showing a
-- player. A unit shown twice (two frame addons) gets both frames.
function F:Each(fn)
  self.scans = self.scans + 1
  local seen, count = {}, 0
  for _, c in ipairs(COLLECTORS) do
    local n = 0
    local ok, err = pcall(c.fn, function(frame)
      if seen[frame] or not Readable(frame) then return end
      seen[frame] = true
      if not Visible(frame) then return end
      local unit = F:Unit(frame)
      if not unit then return end
      n = n + 1
      fn(frame, unit, c.name)
    end)
    if not ok then ns.Debug("Frames", c.name, tostring(err)) end
    self.sources[c.name] = n
    count = count + n
  end
  self.count = count
end

-- The first visible frame for a unit (whisper glows, tests).
function F:ForUnit(unit)
  local found
  self:Each(function(frame, u)
    if not found and UnitIsUnit and ns.Truthy(ns.Try("UnitIsUnit", UnitIsUnit, u, unit)) then found = frame end
  end)
  return found
end

---------------------------------------------------------------------------
-- Rescan when a frame gets a new unit. Post-hooks only (taint safe).
---------------------------------------------------------------------------
local function Changed()
  ns.Coalesce("frames", 0.2, function() ns.Fire("FRAMES_CHANGED") end)
end
F.Changed = Changed

local hookedBlizz, hookedEUI
function F:Hook()
  if not hookedBlizz and type(CompactUnitFrame_SetUnit) == "function" then
    hookedBlizz = true
    hooksecurefunc("CompactUnitFrame_SetUnit", Changed)
  end
  if not hookedEUI then
    local mods = _G.EllesmereUI and _G.EllesmereUI._ModuleNS
    local erf = type(mods) == "table" and mods.EllesmereUIRaidFrames
    if type(erf) == "table" and type(erf.RFC_OnUnitAssigned) == "function" then
      hookedEUI = true
      hooksecurefunc(erf, "RFC_OnUnitAssigned", Changed)
    end
  end
  self.hooks = (hookedBlizz and "Blizzard " or "") .. (hookedEUI and "EllesmereUI" or "")
end

ns.Listen("LOGIN", function()
  F:Hook()
  -- Frame addons build their frames a little after login.
  for _, d in ipairs({ 1, 3, 8 }) do
    C_Timer.After(d, function() F:Hook(); Changed() end)
  end
end)
ns.Listen("ROSTER", Changed)
ns.On("PLAYER_REGEN_ENABLED", Changed)
