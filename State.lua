-- PIBot: is the addon on, and is Power Infusion ready?
--
-- On: the setting is on and this character knows Power Infusion (any class
-- in demo mode).
-- Ready: in combat the cooldown API can return secret values, so the
-- addon times the cooldown itself: your own UNIT_SPELLCAST_SUCCEEDED for
-- Power Infusion is readable (registered for "player" only, so party/raid
-- payloads never arrive), and starts a 3 minute lock. Out of combat the real
-- cooldown is read when it isn't secret, which corrects the lock (a reset,
-- a /reload, a different cooldown on Forever). The lock end is saved as
-- server time so a /reload keeps it.
local _, ns = ...

local St = { active = false, ready = true, casts = 0, cdReads = 0 }
ns.State = St

local function Now() return GetServerTime and GetServerTime() or time() end

-- Seconds until Power Infusion is ready (0 when ready). The grace setting
-- makes it count as ready a little early.
function St:Remaining()
  local untilT = ns.db and ns.db.lockUntil
  if not untilT then return 0 end
  local left = untilT - Now()
  if left <= 0 then return 0 end
  return left
end

-- Glows and alerts may show now.
function St:Allowed()
  if not self.active then return false end
  if ns.db.demo then return true end
  if ns.db.onlyWhenReady and not self.ready then return false end
  return true
end

local lastAllowed
local function Policy()
  local a = St:Allowed()
  if a ~= lastAllowed then
    lastAllowed = a
    ns.Fire("POLICY")
  end
end
St.Policy = Policy

local function UpdateReady()
  local left = St:Remaining()
  local grace = ns.db.grace or 0
  local ready = left <= grace
  if not ready then
    -- Check again the moment it's due.
    ns.Debounce("ready", math.max(0.2, left - grace + 0.05), UpdateReady)
  elseif ns.db.lockUntil and left <= 0 then
    ns.db.lockUntil = nil
  end
  if ready ~= St.ready then
    St.ready = ready
    ns.Debug(ready and "Power Infusion ready" or "Power Infusion on cooldown")
  end
  Policy()
end
St.UpdateReady = UpdateReady

-- Out of combat, read the real cooldown when the game lets us.
function St:ReadCooldown()
  -- Only trust a read for a spell this character really has: asking about
  -- an ID Forever doesn't use answers "no cooldown" and would clear the lock.
  if InCombatLockdown() or not self.knows then return end
  local id = ns.Spells:PISpellID()
  local start, duration
  if C_Spell and C_Spell.GetSpellCooldown then
    local info = ns.Try("GetSpellCooldown", C_Spell.GetSpellCooldown, id)
    if type(info) == "table" then start, duration = ns.Num(info.startTime), ns.Num(info.duration) end
  elseif GetSpellCooldown then
    local s, d = ns.Try("GetSpellCooldown", GetSpellCooldown, id)
    start, duration = ns.Num(s), ns.Num(d)
  end
  if not (start and duration) then return end
  self.cdReads = self.cdReads + 1
  if duration > 2 then -- not the global cooldown
    local left = start + duration - GetTime()
    if left > 0 then ns.db.lockUntil = Now() + left end
  elseif duration == 0 and start == 0 then
    ns.db.lockUntil = nil
  end
  UpdateReady()
end

function St:Refresh()
  local knows = ns.Spells:KnowsPI()
  self.knows = knows
  local on = ns.db.enabled and (knows or ns.db.demo) and true or false
  if on ~= self.active then
    self.active = on
    ns.Debug(on and "On" or "Off", knows and "(knows Power Infusion)" or "(doesn't know Power Infusion)")
  end
  UpdateReady()
end

---------------------------------------------------------------------------
-- Your own casts
---------------------------------------------------------------------------
local sentTarget -- name from UNIT_SPELLCAST_SENT, when readable

ns.Listen("INIT", function()
  ns.OnUnit("UNIT_SPELLCAST_SENT", "player", function(_, _, target, _, spellID)
    if ns.Spells:IsPI(spellID) then sentTarget = ns.Str(target) end
  end)
  ns.OnUnit("UNIT_SPELLCAST_SUCCEEDED", "player", function(_, _, _, spellID)
    if not ns.Spells:IsPI(spellID) then return end
    St.casts = St.casts + 1
    ns.db.lockUntil = Now() + ns.Spells.PI_COOLDOWN
    local target = sentTarget
    sentTarget = nil
    St.lastTarget = target
    ns.Debug("Cast Power Infusion on", target or "?")
    UpdateReady()
    ns.Fire("PI_CAST", target)
    -- Correct the lock with the real cooldown once it's readable.
    C_Timer.After(1, function() St:ReadCooldown() end)
  end)
end)

ns.Listen("LOGIN", function()
  St:Refresh()
  C_Timer.After(2, function() St:Refresh(); St:ReadCooldown() end)
end)

local function Recheck() ns.Coalesce("state", 0.5, function() St:Refresh() end) end
ns.On("SPELLS_CHANGED", Recheck)
ns.On("PLAYER_TALENT_UPDATE", Recheck)
ns.On("CHARACTER_POINTS_CHANGED", Recheck)
ns.On("PLAYER_REGEN_ENABLED", function() St:ReadCooldown() end)
ns.On("SPELL_UPDATE_COOLDOWN", function()
  if not InCombatLockdown() and St.active then
    ns.Coalesce("cd", 0.3, function() St:ReadCooldown() end)
  end
end)

ns.Listen("SETTINGS_CHANGED", function(key)
  if key == "enabled" or key == "demo" then St:Refresh()
  elseif key == "onlyWhenReady" or key == "grace" then UpdateReady() end
end)
