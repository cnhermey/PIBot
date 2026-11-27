-- PIBot: event dispatch, internal message bus, saved settings.
--
-- Messages on the bus (ns.Listen / ns.Fire):
--   INIT                 db is ready (ADDON_LOADED)
--   LOGIN                PLAYER_LOGIN
--   SETTINGS_CHANGED key one setting changed through Options:Set
--   ROSTER               group changed (coalesced)
--   POLICY               glows allowed or not changed (ready, active, demo)
--   (ns.State has active, ready, Allowed())
--   PI_CAST unitName     you cast Power Infusion (name may be nil)
--   WATCH_CHANGED        the set of watched spell IDs changed (learned or toggled)
local addonName, ns = ...

---------------------------------------------------------------------------
-- One event frame, many handlers.
-- Events that may not exist on this client are registered with pcall.
---------------------------------------------------------------------------
local frame = CreateFrame("Frame")
local handlers = {}

frame:SetScript("OnEvent", function(_, event, ...)
  local list = handlers[event]
  if not list then return end
  for i = 1, #list do
    list[i](event, ...)
  end
end)

function ns.On(event, fn)
  if not handlers[event] then
    handlers[event] = {}
    if not pcall(frame.RegisterEvent, frame, event) then
      ns.Debug("Event not available:", event)
    end
  end
  table.insert(handlers[event], fn)
end

-- Unit-scoped events get their own frame, so party/raid payloads we don't
-- want (often secret in combat) never arrive.
function ns.OnUnit(event, unit, fn)
  local f = CreateFrame("Frame")
  local ok = f.RegisterUnitEvent and pcall(f.RegisterUnitEvent, f, event, unit)
  if not ok then
    ns.Debug("Unit event not available:", event, unit)
    return
  end
  f:SetScript("OnEvent", function(_, ev, ...) fn(ev, ...) end)
end

---------------------------------------------------------------------------
-- Internal message bus (not WoW events).
---------------------------------------------------------------------------
local listeners = {}

function ns.Listen(msg, fn)
  listeners[msg] = listeners[msg] or {}
  table.insert(listeners[msg], fn)
end

function ns.Fire(msg, ...)
  local list = listeners[msg]
  if not list then return end
  for i = 1, #list do
    list[i](...)
  end
end

---------------------------------------------------------------------------
-- Saved settings (account-wide)
---------------------------------------------------------------------------
ns.DEFAULTS = {
  enabled = true,          -- run on priests who know Power Infusion
  onlyWhenReady = true,    -- hide glows and alerts while Power Infusion is on cooldown
  grace = 0,               -- show again this many seconds before the cooldown ends
  skipRoles = true,        -- skip players marked as tank or healer
  watchSelf = false,       -- also watch yourself (handy for testing)
  listedOnly = false,      -- only glow and alert for the names in `names`
  names = {},              -- priority list: one name per entry, in order

  glow = true,             -- glow group frames while a watched cooldown is up
  glowPulse = true,        -- the glow pulses
  glowR = 1, glowG = 0.82, glowB = 0,   -- glow color (gold)
  blocked = true,          -- mark frames with Arcane Power (Power Infusion won't stack)

  alert = true,            -- on-screen icon when your focus pops a cooldown
  alertListed = true,      -- also for listed names (top 5 in the group)
  alertSize = 56,          -- alert icon size
  alertPoint = nil,        -- { point, relPoint, x, y } once moved
  sound = true,            -- play a sound with the alert (focus, where the game allows it)

  whispers = true,         -- a whisper in a group asks for Power Infusion
  whisperKeyword = false,  -- only whispers that mention "pi" or "power infusion" (when readable)
  whisperSeconds = 12,     -- how long a whisper request stays up

  focusRemind = true,      -- remind you to set a focus in dungeons and raids

  spellOff = {},           -- [key] = true for watched cooldowns turned off
  learned = {},            -- [key] = { [spellID] = true } IDs learned on this client
  learnSeen = true,        -- remember short self-buffs of group members as possible cooldowns
  seen = {},               -- [spellID] = { name, icon, dur, n, class } seen cooldowns
  watchSeen = {},          -- [spellID] = true: seen cooldowns you chose to watch
  piID = nil,              -- Power Infusion's spell ID on this client, once seen
  lockUntil = nil,         -- server time the cooldown ends (survives /reload)

  debug = false,
}

local SCHEMA = 1

ns.On("ADDON_LOADED", function(_, name)
  if name ~= addonName then return end
  PIBotDB = PIBotDB or {}
  local db = PIBotDB
  for k, v in pairs(ns.DEFAULTS) do
    if db[k] == nil then
      if type(v) == "table" then db[k] = {} else db[k] = v end
    end
  end
  db.schema = SCHEMA
  db.demo = nil -- demo always starts off after a reload
  ns.db = db
  ns.Fire("INIT")
end)

ns.On("PLAYER_LOGIN", function()
  ns.loggedIn = true
  ns.Fire("LOGIN")
end)

ns.On("PLAYER_REGEN_ENABLED", function()
  ns.RunAfterCombat()
end)

-- Roster changes come in bursts: handle them once.
local function Roster()
  ns.Coalesce("roster", 0.3, function() ns.Fire("ROSTER") end)
end
ns.On("GROUP_ROSTER_UPDATE", Roster)
ns.On("PLAYER_ENTERING_WORLD", Roster)
ns.On("PLAYER_ROLES_ASSIGNED", Roster)
