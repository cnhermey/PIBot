-- PIBot: "PI me" whispers.
--
-- In a group, with Power Infusion ready, a whisper asks for it: the
-- sender's group frame glows (our own glow, not the game's), the alert
-- spot shows "<name> wants Power Infusion", and the raid warning sound
-- plays. It clears when you cast Power Infusion or after a few seconds.
--
-- Forever may hide whisper text and sender (secret values, mostly in
-- combat). When the sender can be read, they're matched to a group member
-- (realmless names with spaces: matched loosely, never split). When it
-- can't, the request goes to the first name on your priority list who is
-- in the group, or shows "Someone" with no glow. The keyword setting only
-- applies when the text can be read. Battle.net whispers are ignored.
local _, ns = ...

local W = { heard = 0, matched = 0, secret = 0, ignored = 0 }
ns.Whispers = W

local KEYWORDS = { "pi", "power infusion", "infusion" }

local function GroupUnits()
  local list = {}
  if IsInRaid() then
    for i = 1, 40 do list[#list + 1] = "raid" .. i end
  else
    for i = 1, 4 do list[#list + 1] = "party" .. i end
  end
  return list
end

-- The group unit with this (loosely matched) name.
function W:UnitByName(name)
  local key = ns.NameKey(name)
  if not key then return nil end
  for _, unit in ipairs(GroupUnits()) do
    if UnitExists(unit) and ns.NameKey(UnitName(unit)) == key then return unit end
  end
  return nil
end

local function FirstListed()
  for _, name in ipairs(ns.db.names) do
    local unit = W:UnitByName(name)
    if unit then return unit end
  end
  return nil
end

local function Mentions(text)
  local t = " " .. string.lower(text):gsub("[%p]", " ") .. " "
  for _, k in ipairs(KEYWORDS) do
    if t:find(" " .. k .. " ", 1, true) then return true end
  end
  return false
end

local function Allowed()
  local db = ns.db
  return db and db.whispers and ns.State.active and ns.State:Allowed()
    and IsInGroup and ns.Truthy(IsInGroup())
end

function W:Clear()
  ns.Cancel("whisper")
  self.unit = nil
  ns.Tracker:ClearManual()
  ns.Alerts:HideWhisper()
end

-- Show a request for `unit` (nil: unknown sender, no glow).
function W:Request(unit, label)
  self:Clear()
  self.unit = unit
  if unit then ns.Tracker:SetManual(unit, true) end
  ns.Alerts:ShowWhisper(label)
  if ns.db.sound then ns.UI.PlaySound("RAID_WARNING") end
  ns.Debounce("whisper", ns.db.whisperSeconds or 12, function() W:Clear() end)
end

local function Label(unit)
  local n = unit and ns.Str((UnitName(unit)))
  if not n then return "Someone" end
  local _, class = UnitClass(unit)
  class = ns.Str(class)
  local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
  return (c and c.colorStr) and ("|c" .. c.colorStr .. n .. "|r") or n
end

ns.On("CHAT_MSG_WHISPER", function(_, text, sender)
  if not Allowed() then return end
  W.heard = W.heard + 1
  local t, s = ns.Str(text), ns.Str(sender)
  if ns.IsSecret(text) or ns.IsSecret(sender) then W.secret = W.secret + 1 end
  if t and ns.db.whisperKeyword and not Mentions(t) then
    W.ignored = W.ignored + 1
    return
  end
  local unit = s and W:UnitByName(s)
  if s and not unit then
    -- A readable sender who isn't in the group: not a PI request.
    W.ignored = W.ignored + 1
    return
  end
  if not unit then unit = FirstListed() end
  if unit then W.matched = W.matched + 1 end
  W:Request(unit, Label(unit))
end)

ns.Listen("PI_CAST", function() W:Clear() end)
ns.Listen("POLICY", function()
  if not ns.State:Allowed() then W:Clear() end
end)
