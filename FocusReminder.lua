-- PIBot: "set a focus" reminder in dungeons and raids.
--
-- The alert and its sound follow your focus. When you're in a group inside
-- a dungeon or raid with no friendly focus, a small Blizzard-style dialog
-- asks you to set one, with a "Focus target" button. Setting a focus is a
-- protected action, so that button is a secure button (type "focus"), and
-- the dialog only opens and closes out of combat. "Not now" hides it until
-- the next /reload.
local _, ns = ...

local R = { shown = 0 }
ns.FocusReminder = R

local dialog

local function HasFriendlyFocus()
  if not UnitExists("focus") then return false end
  return ns.Truthy(ns.Try("UnitIsFriend", UnitIsFriend, "player", "focus"))
end

local function InGroupInstance()
  local inInstance, kind = IsInInstance()
  inInstance, kind = ns.Truthy(inInstance), ns.Str(kind)
  return inInstance and (kind == "party" or kind == "raid") and IsInGroup and ns.Truthy(IsInGroup())
end

local function Build()
  if dialog then return dialog end
  local ok = pcall(function()
    dialog = CreateFrame("Frame", "PIBotFocusDialog", UIParent, "BackdropTemplate")
  end)
  if not ok then dialog = CreateFrame("Frame", "PIBotFocusDialog", UIParent) end
  dialog:SetSize(320, 112)
  dialog:SetPoint("TOP", UIParent, "TOP", 0, -140)
  dialog:SetFrameStrata("DIALOG")
  if dialog.SetBackdrop then
    dialog:SetBackdrop({
      bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
      edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
      tile = true, tileSize = 32, edgeSize = 32,
      insets = { left = 11, right = 12, top = 12, bottom = 11 },
    })
  end
  local icon = dialog:CreateTexture(nil, "ARTWORK")
  icon:SetSize(32, 32)
  icon:SetPoint("TOPLEFT", dialog, "TOPLEFT", 20, -20)
  icon:SetTexture(ns.Spells.PI_ICON)
  local text = dialog:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  text:SetPoint("TOPLEFT", icon, "TOPRIGHT", 10, 0)
  text:SetPoint("RIGHT", dialog, "RIGHT", -20, 0)
  text:SetJustifyH("LEFT")
  text:SetText("No focus set. Target the player you'll give Power Infusion to, then click Focus target.")

  local focus = CreateFrame("Button", "PIBotFocusButton", dialog, "SecureActionButtonTemplate,UIPanelButtonTemplate")
  focus:SetSize(120, 22)
  focus:SetPoint("BOTTOMRIGHT", dialog, "BOTTOM", -4, 16)
  focus:SetText("Focus target")
  focus:RegisterForClicks("AnyUp", "AnyDown")
  focus:SetAttribute("type", "focus")
  focus:SetAttribute("unit", "target")

  local later = CreateFrame("Button", nil, dialog, "UIPanelButtonTemplate")
  later:SetSize(120, 22)
  later:SetPoint("BOTTOMLEFT", dialog, "BOTTOM", 4, 16)
  later:SetText("Not now")
  later:SetScript("OnClick", function()
    R.dismissed = true
    ns.UI.PlaySound("IG_MAINMENU_OPTION")
    ns.AfterCombat("focusDialog", function() dialog:Hide() end)
  end)
  dialog:Hide()
  return dialog
end

function R:Wanted()
  return ns.db.focusRemind and ns.State.active and not self.dismissed
    and InGroupInstance() and not HasFriendlyFocus()
end

function R:Refresh(force)
  ns.AfterCombat("focusDialog", function()
    local d = Build()
    local want = force or R:Wanted()
    if want and not d:IsShown() then
      R.shown = R.shown + 1
      ns.UI.PlaySound("IG_MAINMENU_OPEN")
    end
    d:SetShown(want and true or false)
  end)
end

local function Queue() ns.Coalesce("focusReminder", 1, function() R:Refresh() end) end
ns.On("PLAYER_FOCUS_CHANGED", Queue)
ns.On("ZONE_CHANGED_NEW_AREA", Queue)
ns.Listen("ROSTER", Queue)
ns.Listen("POLICY", Queue)
ns.Listen("SETTINGS_CHANGED", function(key) if key == "focusRemind" then Queue() end end)
