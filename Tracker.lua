-- PIBot: glow group frames while a watched cooldown is up.
--
-- In combat, which buff is which is secret, so the addon can't look. The
-- game's own aura containers (Blizzard_AuraContainer, 12.1 engine) can: per
-- group frame we make a container filtered to the watched spell IDs, and the
-- game shows its one button while a matching buff is up. Our glow is drawn
-- on that button, so it appears and disappears with the buff, in combat too.
-- A second container watches Arcane Power and shows the "won't stack" mark.
--
-- Per group frame (a "cell"):
--   host   our frame, child of the group frame, same size (created out of
--          combat only: group frames refuse new children in combat)
--   auto   child of host; shown when glows are allowed for that unit
--          (Power Infusion ready, settings, role/name filters)
--   burst  aura container for the watched IDs (glow on its button)
--   block  aura container for Arcane Power (red mark on its button)
--   manual our own glow, shown for whisper requests
-- Engine rules (see ToastyBuffs Engine.lua): set the button up only inside
-- initializeFrame, anchor it ourselves, never write fields on it, and build
-- new containers when the ID set changes (buttons are never freed). Mouse is
-- off on every layer so clicks, click-casting and mouseover reach the frame.
local _, ns = ...

local T = { cells = {}, buttons = 0, builds = 0, errors = {} }
ns.Tracker = T

local cells = T.cells -- [group frame] = cell (weak: frames can go away)
setmetatable(cells, { __mode = "k" })

local function Fail(where, err)
  if not T.errors[where] then
    T.errors[where] = tostring(err)
    ns.Debug("Tracker", where, tostring(err))
  end
end

function T:Available()
  if self.available ~= nil then return self.available, self.reason end
  if C_AddOns and not C_AddOns.IsAddOnLoaded("Blizzard_AuraContainer") then
    pcall(C_AddOns.LoadAddOn, "Blizzard_AuraContainer")
  end
  local ok = pcall(function()
    local probe = CreateFrame("AuraContainer", nil, UIParent, "CustomAuraContainerTemplate")
    probe:Hide()
    assert(probe.AddAuraSlot and probe.SetUnit, "no AddAuraSlot/SetUnit")
  end)
  self.available = ok
  self.reason = not ok and "no aura containers on this client" or nil
  return self.available, self.reason
end

local function Mouseless(f)
  if f.SetMouseClickEnabled then pcall(f.SetMouseClickEnabled, f, false) end
  if f.SetMouseMotionEnabled then pcall(f.SetMouseMotionEnabled, f, false) end
  pcall(f.EnableMouse, f, false)
end

-- Set up an engine button inside its creation window.
local function InitButton(button, host, kind)
  T.buttons = T.buttons + 1
  local ok, err = pcall(function()
    button:ClearAllPoints()
    button:SetAllPoints(host)
    -- The engine wants an icon; ours is invisible (the glow is the point).
    local icon = button:CreateTexture(nil, "BACKGROUND")
    icon:SetSize(1, 1)
    icon:SetPoint("CENTER")
    icon:SetAlpha(0)
    button:SetIcon(icon)
    Mouseless(button)
    if kind == "block" then
      ns.Glow:CreateBlocked(button, host)
    else
      ns.Glow:Create(button, host)
    end
  end)
  if not ok then Fail("init " .. kind, err) end
end

local function MakeContainer(cell, kind, ids)
  if not next(ids) then return nil end
  local c
  local ok, err = pcall(function()
    c = CreateFrame("AuraContainer", nil, cell.auto, "CustomAuraContainerTemplate")
    c:SetPoint("CENTER", cell.host, "CENTER", 0, 0)
    c:SetSize(1, 1)
    c:SetFrameLevel(cell.host:GetFrameLevel() + (kind == "block" and 4 or 2))
    Mouseless(c)
    c:AddAuraSlot(kind, "HELPFUL", {
      candidateFilters = { includeSpellIDs = ids },
      initializeFrame = function(button) InitButton(button, cell.host, kind) end,
    })
    c:SetUnit(cell.unit)
    c:UpdateAllAuras()
  end)
  if not ok then
    Fail("build " .. kind, err)
    if c then pcall(c.Hide, c) end
    return nil
  end
  T.builds = T.builds + 1
  return c
end

-- Containers for the current ID sets (new ones when a set changed).
local function BuildContainers(cell)
  local wk, bk = ns.Spells:WatchKey(), ns.Spells:BlockKey()
  if cell.watchKey ~= wk then
    if cell.burst then pcall(cell.burst.Hide, cell.burst) end
    cell.burst = MakeContainer(cell, "burst", ns.Spells:WatchIDs())
    cell.watchKey = wk
  end
  if cell.blockKey ~= bk then
    if cell.block then pcall(cell.block.Hide, cell.block) end
    cell.block = MakeContainer(cell, "block", ns.Spells:BlockIDs())
    cell.blockKey = bk
  end
  if cell.block then cell.block:SetShown(ns.db.blocked and true or false) end
end

local function NewCell(frame, unit)
  local host = CreateFrame("Frame", nil, frame)
  host:SetAllPoints(frame)
  host:SetFrameLevel(frame:GetFrameLevel() + 10)
  Mouseless(host)
  local auto = CreateFrame("Frame", nil, host)
  auto:SetAllPoints(host)
  Mouseless(auto)
  local manual = ns.Glow:Create(host, host)
  manual:SetFrameLevel(host:GetFrameLevel() + 6)
  manual:Hide()
  local cell = { host = host, auto = auto, manual = manual, unit = unit, frame = frame }
  cells[frame] = cell
  return cell
end

---------------------------------------------------------------------------
-- Who gets a glow
---------------------------------------------------------------------------
local function IsMe(unit)
  return unit == "player" or (UnitIsUnit and ns.Truthy(ns.Try("UnitIsUnit", UnitIsUnit, unit, "player")))
end

function T:ListedRank(unit)
  local key = ns.NameKey(UnitName(unit))
  if not key then return nil end
  for i, name in ipairs(ns.db.names) do
    if ns.NameKey(name) == key then return i end
  end
  return nil
end

function T:Wanted(unit)
  local db = ns.db
  if IsMe(unit) then return db.watchSelf end
  if db.skipRoles and UnitGroupRolesAssigned then
    local role = ns.Str(ns.Try("UnitGroupRolesAssigned", UnitGroupRolesAssigned, unit))
    if role == "TANK" or role == "HEALER" then return false end
  end
  if db.listedOnly then return self:ListedRank(unit) ~= nil end
  return true
end

local function ApplyCell(cell)
  local on = ns.db.glow and ns.State:Allowed() and T:Wanted(cell.unit)
  cell.auto:SetShown(on and true or false)
end

---------------------------------------------------------------------------
-- Sync: one pass over the visible group frames.
---------------------------------------------------------------------------
function T:Sync()
  if not ns.db then return end
  if not ns.State.active then
    for _, cell in pairs(cells) do cell.host:Hide() end
    return
  end
  if not self:Available() then return end
  local inCombat = InCombatLockdown()
  local seen = {}
  local needsLater = false
  ns.Frames:Each(function(frame, unit)
    local cell = cells[frame]
    if not cell then
      if inCombat then needsLater = true; return end
      cell = NewCell(frame, unit)
    end
    seen[frame] = true
    cell.host:Show()
    if cell.unit ~= unit then
      cell.unit = unit
      local ok = true
      for _, c in ipairs({ cell.burst, cell.block }) do
        if c and not pcall(function() c:SetUnit(unit); c:UpdateAllAuras() end) then ok = false end
      end
      if not ok then needsLater = true end
    end
    if not inCombat then BuildContainers(cell) end
    ApplyCell(cell)
  end)
  for frame, cell in pairs(cells) do
    if not seen[frame] then cell.host:Hide() end
  end
  if needsLater or inCombat then
    ns.AfterCombat("tracker", function() T:Sync() end)
  end
  ns.Fire("TRACKER_SYNCED")
end

-- Only show/hide (cheap, safe in combat).
function T:ApplyAll()
  for _, cell in pairs(cells) do
    if cell.host:IsShown() then ApplyCell(cell) end
  end
end

-- Whisper glow on every frame showing this unit.
function T:SetManual(unit, on)
  for _, cell in pairs(cells) do
    if cell.host:IsShown() and (not unit or (UnitIsUnit and ns.Truthy(ns.Try("UnitIsUnit", UnitIsUnit, cell.unit, unit)))) then
      cell.manual:SetShown(on and true or false)
    elseif not unit then
      cell.manual:Hide()
    end
  end
end

function T:ClearManual()
  for _, cell in pairs(cells) do cell.manual:Hide() end
end

function T:CellCount()
  local n, shown = 0, 0
  for _, cell in pairs(cells) do
    n = n + 1
    if cell.host:IsShown() then shown = shown + 1 end
  end
  return n, shown
end

local function Queue() ns.Coalesce("tracker", 0.1, function() T:Sync() end) end
ns.Listen("FRAMES_CHANGED", Queue)
ns.Listen("POLICY", function() T:ApplyAll(); Queue() end)
ns.Listen("WATCH_CHANGED", function() ns.AfterCombat("tracker", function() T:Sync() end) end)
ns.Listen("LOGIN", function() C_Timer.After(1.5, Queue) end)
ns.Listen("SETTINGS_CHANGED", function(key)
  if key == "glow" or key == "skipRoles" or key == "watchSelf" or key == "listedOnly"
    or key == "names" or key == "blocked" then
    Queue()
  end
end)
