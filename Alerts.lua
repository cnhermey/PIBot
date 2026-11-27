-- PIBot: the on-screen alert.
--
-- A movable spot near the middle of the screen. When your focus (and, if
-- set, the top listed names in your group) uses a watched cooldown, the
-- game draws that buff's icon and countdown there (an aura container per
-- watched unit, as in Tracker.lua), with the player's name above it, a
-- small Power Infusion badge and a gold action-button border.
-- Whisper requests and tests have no aura to watch, so those use our own
-- frame in the same spot, shown by Lua.
-- The sound for your focus uses C_UnitAuras.AddAuraSound, which the game
-- plays itself when the buff lands, in combat too. It can only be set up
-- out of combat, so it may also play while Power Infusion is on cooldown.
local _, ns = ...

local A = { rows = {}, soundIDs = {}, builds = 0, errors = {} }
ns.Alerts = A

local MAX_LISTED = 5
local SOUND_FILE = "Sound\\Interface\\RaidWarning.ogg"
local SOUND_FILE_ID = 567397 -- RaidWarning.ogg

local function Fail(where, err)
  if not A.errors[where] then
    A.errors[where] = tostring(err)
    ns.Debug("Alerts", where, tostring(err))
  end
end

---------------------------------------------------------------------------
-- The anchor (movable while unlocked)
---------------------------------------------------------------------------
local anchor
local function Size() return ns.db.alertSize or 56 end

local function SavePosition()
  local point, _, relPoint, x, y = anchor:GetPoint(1)
  ns.db.alertPoint = { point, relPoint, math.floor(x + 0.5), math.floor(y + 0.5) }
end

local function Place()
  anchor:ClearAllPoints()
  local p = ns.db.alertPoint
  if p then anchor:SetPoint(p[1], UIParent, p[2], p[3], p[4])
  else anchor:SetPoint("CENTER", UIParent, "CENTER", 0, 160) end
  anchor:SetSize(Size(), Size())
end

local function Ensure()
  if anchor then return anchor end
  anchor = CreateFrame("Frame", "PIBotAlert", UIParent)
  anchor:SetFrameStrata("HIGH")
  anchor:SetClampedToScreen(true)
  anchor:SetMovable(true)
  anchor:EnableMouse(false)
  anchor:RegisterForDrag("LeftButton")
  anchor:SetScript("OnDragStart", function(self) self:StartMoving() end)
  anchor:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); SavePosition() end)
  -- Shown only while moving: Blizzard's edit-mode style blue box.
  local box = anchor:CreateTexture(nil, "BACKGROUND")
  box:SetAllPoints(anchor)
  box:SetColorTexture(0.2, 0.55, 1, 0.35)
  box:Hide()
  local boxText = anchor:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  boxText:SetPoint("TOP", anchor, "BOTTOM", 0, -4)
  boxText:SetText("Drag to move. /pib lock when done.")
  boxText:Hide()
  A.box, A.boxText = box, boxText
  Place()
  return anchor
end

function A:SetMoving(on)
  Ensure()
  self.moving = on and true or false
  anchor:EnableMouse(self.moving)
  self.box:SetShown(self.moving)
  self.boxText:SetShown(self.moving)
  if self.moving then self:ShowTest(true) else self:ShowTest(false) end
  self:Apply()
end

function A:ResetPosition()
  ns.db.alertPoint = nil
  if anchor then Place() end
end

---------------------------------------------------------------------------
-- Look shared by the engine rows and our own frame
---------------------------------------------------------------------------
local function Dress(parent, cover)
  local s = Size()
  -- Gold action-button border, as Blizzard's own buttons glow.
  local border = parent:CreateTexture(nil, "OVERLAY")
  border:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
  border:SetBlendMode("ADD")
  border:SetVertexColor(1, 0.82, 0, 1)
  border:SetPoint("CENTER", cover, "CENTER", 0, 0)
  border:SetSize(s * 1.85, s * 1.85)
  local carrier = CreateFrame("Frame", nil, parent)
  carrier:SetAllPoints(cover)
  carrier:SetFrameLevel(parent:GetFrameLevel() + 3)
  carrier:EnableMouse(false)
  local badge = carrier:CreateTexture(nil, "OVERLAY")
  badge:SetSize(math.floor(s * 0.4), math.floor(s * 0.4))
  badge:SetPoint("BOTTOMRIGHT", cover, "BOTTOMRIGHT", 4, -4)
  badge:SetTexture(ns.Spells.PI_ICON)
  local name = carrier:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  name:SetPoint("BOTTOM", cover, "TOP", 0, 6)
  local duration = carrier:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  duration:SetPoint("TOP", cover, "BOTTOM", 0, -4)
  return name, duration
end

---------------------------------------------------------------------------
-- Engine rows: one container per watched unit token
---------------------------------------------------------------------------
local function ClassColored(unit, text)
  local _, class = UnitClass(unit)
  class = ns.Str(class)
  local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
  if c and c.colorStr then return "|c" .. c.colorStr .. text .. "|r" end
  return text
end

local function UnitLabel(unit)
  local n = ns.Str((UnitName(unit)))
  if not n then return unit == "focus" and "Focus" or "?" end
  return ClassColored(unit, n)
end

local function InitRow(row, button)
  A.buttons = (A.buttons or 0) + 1
  local ok, err = pcall(function()
    button:ClearAllPoints()
    button:SetAllPoints(anchor)
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints(button)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    local name, duration = Dress(button, button)
    row.name = name
    name:SetText(UnitLabel(row.unit))
    if button.SetMouseClickEnabled then pcall(button.SetMouseClickEnabled, button, false) end
    button:SetIcon(icon)
    if button.SetDurationText then pcall(button.SetDurationText, button, duration, {}) end
  end)
  if not ok then Fail("init", err) end
end

local function MakeRow(unit, ids)
  local row = { unit = unit }
  local ok, err = pcall(function()
    local c = CreateFrame("AuraContainer", nil, anchor, "CustomAuraContainerTemplate")
    c:SetPoint("CENTER", anchor, "CENTER", 0, 0)
    c:SetSize(1, 1)
    c:AddAuraSlot("alert", "HELPFUL", {
      candidateFilters = { includeSpellIDs = ids },
      initializeFrame = function(button) InitRow(row, button) end,
    })
    c:SetUnit(unit)
    c:UpdateAllAuras()
    row.c = c
  end)
  if not ok then Fail("build " .. unit, err); return nil end
  A.builds = A.builds + 1
  return row
end

-- Units to watch: focus, then up to 5 listed names found in the group.
local function WantedUnits()
  local list = { "focus" }
  if not ns.db.alertListed then return list end
  local found = {}
  local function Try(unit)
    if not UnitExists(unit) then return end
    local rank = ns.Tracker:ListedRank(unit)
    if rank and rank <= MAX_LISTED and not found[rank] then found[rank] = unit end
  end
  if IsInRaid() then
    for i = 1, 40 do Try("raid" .. i) end
  else
    for i = 1, 4 do Try("party" .. i) end
  end
  for i = 1, MAX_LISTED do if found[i] then list[#list + 1] = found[i] end end
  return list
end

-- Rows for the wanted units; containers are reused per token and rebuilt
-- only when the watched IDs change (out of combat).
function A:Sync()
  if not ns.db then return end
  Ensure()
  if InCombatLockdown() then
    ns.AfterCombat("alerts", function() A:Sync() end)
    self:Apply()
    return
  end
  local key = ns.Spells:WatchKey()
  if key ~= self.key then
    for _, row in pairs(self.rows) do if row.c then row.c:Hide() end end
    self.rows = {}
    self.key = key
  end
  local wanted = {}
  if ns.State.active and ns.Tracker:Available() and key ~= "" then
    local ids = ns.Spells:WatchIDs()
    for _, unit in ipairs(WantedUnits()) do
      wanted[unit] = true
      if not self.rows[unit] then self.rows[unit] = MakeRow(unit, ids) end
    end
  end
  for unit, row in pairs(self.rows) do
    if row.c then
      row.c:SetShown(wanted[unit] and true or false)
      if wanted[unit] then pcall(row.c.UpdateAllAuras, row.c) end
    end
    if row.name then row.name:SetText(UnitLabel(unit)) end
  end
  self:Apply()
  self:RegisterSound()
end

-- Show the alert spot only while alerts may show (cheap, combat safe).
function A:Apply()
  if not anchor then return end
  local on = self.moving or self.testOn or self.whisperOn
    or (ns.db.alert and ns.State:Allowed())
  anchor:SetShown(on and true or false)
  for _, row in pairs(self.rows) do
    if row.c then row.c:SetAlpha((self.testOn or self.whisperOn) and 0 or 1) end
  end
end

---------------------------------------------------------------------------
-- Our own frame: whisper requests and tests
---------------------------------------------------------------------------
local own
local function EnsureOwn()
  if own then return own end
  Ensure()
  own = CreateFrame("Frame", nil, anchor)
  own:SetAllPoints(anchor)
  own:SetFrameLevel(anchor:GetFrameLevel() + 20)
  local icon = own:CreateTexture(nil, "ARTWORK")
  icon:SetAllPoints(own)
  icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  own.icon = icon
  own.name, own.sub = Dress(own, own)
  own:Hide()
  return own
end

function A:ShowOwn(icon, title, sub)
  local f = EnsureOwn()
  f.icon:SetTexture(icon)
  f.name:SetText(title)
  f.sub:SetText(sub or "")
  f:Show()
end

function A:HideOwn()
  if own then own:Hide() end
end

function A:ShowWhisper(label)
  self.whisperOn = true
  self:ShowOwn(ns.Spells.PI_ICON, label, "wants Power Infusion")
  self:Apply()
end

function A:HideWhisper()
  self.whisperOn = false
  if not self.testOn then self:HideOwn() end
  self:Apply()
end

function A:ShowTest(on)
  self.testOn = on and true or false
  if on then
    local e = ns.Spells:Get("combustion")
    local me = ClassColored("player", ns.Str((UnitName("player"))) or "You")
    self:ShowOwn(ns.Spells:Icon(e), me, "Test: 15 s")
  elseif not self.whisperOn then
    self:HideOwn()
  end
  self:Apply()
end

function A:Test(seconds)
  self:ShowTest(true)
  ns.Debounce("alertTest", seconds or 8, function()
    if not A.moving then A:ShowTest(false) end
  end)
end

---------------------------------------------------------------------------
-- Sound for your focus (the game plays it; set up out of combat)
---------------------------------------------------------------------------
local function ClearSounds()
  if C_UnitAuras and C_UnitAuras.RemoveAuraSound then
    for _, id in ipairs(A.soundIDs) do pcall(C_UnitAuras.RemoveAuraSound, id) end
  end
  A.soundIDs = {}
end

function A:RegisterSound()
  if InCombatLockdown() then return end
  if not (C_UnitAuras and C_UnitAuras.AddAuraSound) then self.soundReason = "no AddAuraSound"; return end
  local want = ns.db.sound and ns.db.alert and ns.State.active
  local ids = want and ns.Spells:WatchIDs() or {}
  local key = want and ns.Spells:WatchKey() or ""
  if key == self.soundKey then return end
  local trigger = (Enum and Enum.UnitAuraSoundTrigger and Enum.UnitAuraSoundTrigger.Added) or 0
  local added = {}
  for id in pairs(ids) do
    local info = { spellID = id, unitToken = "focus", outputChannel = "Master", soundFileName = SOUND_FILE }
    local ok, sid = pcall(C_UnitAuras.AddAuraSound, trigger, info)
    if not (ok and type(sid) == "number") then
      info.soundFileName, info.soundFileID = nil, SOUND_FILE_ID
      ok, sid = pcall(C_UnitAuras.AddAuraSound, trigger, info)
    end
    if ok and type(sid) == "number" then added[#added + 1] = sid
    else Fail("sound", sid) end
  end
  if next(ids) and #added == 0 then self.soundReason = "AddAuraSound refused"; return end
  ClearSounds()
  self.soundIDs = added
  self.soundKey = key
  self.soundReason = nil
end

---------------------------------------------------------------------------
local function Queue() ns.Coalesce("alerts", 0.2, function() A:Sync() end) end
ns.Listen("LOGIN", function() C_Timer.After(1.5, Queue) end)
ns.Listen("ROSTER", Queue)
ns.Listen("POLICY", function() A:Apply(); Queue() end)
ns.Listen("WATCH_CHANGED", Queue)
ns.On("PLAYER_FOCUS_CHANGED", function()
  for unit, row in pairs(A.rows) do
    if unit == "focus" and row.c then
      pcall(row.c.SetUnit, row.c, "focus")
      pcall(row.c.UpdateAllAuras, row.c)
      if row.name then row.name:SetText(UnitLabel("focus")) end
    end
  end
end)
ns.Listen("SETTINGS_CHANGED", function(key)
  if key == "alertSize" then
    -- The look is set when rows are built: build them again.
    if anchor then Place() end
    A.key = nil
    if own then own:Hide(); own = nil end
    Queue()
  elseif key == "alert" or key == "alertListed" or key == "names" or key == "sound" then
    A.soundKey = nil
    Queue()
  end
end)
