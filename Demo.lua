-- PIBot: tests you can run solo, and demo mode.
--
-- Test glow: our own glow over every visible group frame (or your player
-- frame when you're solo) for a few seconds. These are separate frames on
-- UIParent, so they never touch the real, game-drawn glows.
-- Demo mode (Settings > Testing, or /pib demo): runs on any character and
-- cycles glow, Arcane Power mark, alert and whisper every few seconds. Real
-- logic ignores it; it's always off after a reload.
local _, ns = ...

local D = { overlays = {} }
ns.Demo = D

local SCENE_SECONDS = 4

local function Targets()
  local list = {}
  ns.Frames:Each(function(frame) list[#list + 1] = frame end)
  if #list == 0 and PlayerFrame and PlayerFrame:IsVisible() then list[1] = PlayerFrame end
  return list
end

local function Overlay(i, kind)
  local key = kind .. i
  local o = D.overlays[key]
  if not o then
    local holder = CreateFrame("Frame", nil, UIParent)
    holder:SetFrameStrata("HIGH")
    holder:EnableMouse(false)
    if kind == "block" then ns.Glow:CreateBlocked(holder, holder) else ns.Glow:Create(holder, holder) end
    o = holder
    D.overlays[key] = o
  end
  return o
end

function D:HideOverlays()
  for _, o in pairs(self.overlays) do o:Hide() end
end

function D:ShowOverlays(kind, onlyFirst)
  self:HideOverlays()
  local targets = Targets()
  for i, frame in ipairs(targets) do
    if onlyFirst and i > 1 then break end
    local o = Overlay(i, kind)
    o:ClearAllPoints()
    o:SetAllPoints(frame)
    o:Show()
  end
  return #targets
end

function D:TestGlow(seconds)
  local n = self:ShowOverlays("glow")
  if n == 0 then ns.Print("No group frames on screen to glow.") end
  ns.Debounce("testGlow", seconds or 6, function() D:HideOverlays() end)
end

function D:TestWhisper()
  local unit = nil
  for _, name in ipairs(ns.db.names) do unit = unit or ns.Whispers:UnitByName(name) end
  if not unit and UnitExists("party1") then unit = "party1" end
  if unit then
    ns.Whispers:Request(unit, ns.Str((UnitName(unit))) or "?")
  else
    -- Solo: glow your own frame instead.
    self:ShowOverlays("glow", true)
    ns.Alerts:ShowWhisper(ns.Str((UnitName("player"))) or "You")
    if ns.db.sound then ns.UI.PlaySound("RAID_WARNING") end
    ns.Debounce("whisper", ns.db.whisperSeconds or 12, function()
      D:HideOverlays()
      ns.Alerts:HideWhisper()
    end)
  end
end

---------------------------------------------------------------------------
local SCENES = {
  { text = "a watched cooldown is up: group frames glow", run = function() D:ShowOverlays("glow") end },
  { text = "Arcane Power is up: Power Infusion won't stack", run = function() D:ShowOverlays("block") end },
  { text = "your focus used a cooldown: the alert", run = function() D:HideOverlays(); ns.Alerts:Test(SCENE_SECONDS - 0.5) end },
  { text = "a whisper asks for Power Infusion", run = function()
      D:ShowOverlays("glow", true)
      ns.Alerts:ShowWhisper(ns.Str((UnitName("player"))) or "You")
      C_Timer.After(SCENE_SECONDS - 0.5, function() ns.Alerts:HideWhisper() end)
    end },
}

local ticker, scene
function D:Start()
  if self.active then return end
  self.active = true
  scene = 0
  local function Next()
    scene = scene % #SCENES + 1
    ns.Print("Demo " .. scene .. "/" .. #SCENES .. ": " .. SCENES[scene].text .. ".")
    SCENES[scene].run()
  end
  Next()
  ticker = C_Timer.NewTicker(SCENE_SECONDS, Next)
end

function D:Stop()
  if not self.active then return end
  self.active = false
  if ticker then ticker:Cancel(); ticker = nil end
  self:HideOverlays()
  ns.Alerts:ShowTest(false)
  ns.Alerts:HideWhisper()
  ns.Print("Demo off.")
end

ns.Listen("SETTINGS_CHANGED", function(key)
  if key ~= "demo" then return end
  if ns.db.demo then D:Start() else D:Stop() end
end)
