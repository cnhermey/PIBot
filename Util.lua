-- PIBot: shared helpers.
-- Every file receives the same private namespace table `ns` from the TOC loader.
local addonName, ns = ...

ns.ADDON_NAME = addonName

do
  local getMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  ns.VERSION = (getMeta and getMeta(addonName, "Version")) or "dev"
end

---------------------------------------------------------------------------
-- Secret values (12.x engine). WoW: Forever can hand back restricted values,
-- mostly in combat. Never compare, branch on, do arithmetic with, or format
-- a secret. Widgets (StatusBar:SetValue, FontString:SetText) accept them.
---------------------------------------------------------------------------
function ns.IsSecret(v)
  return issecretvalue ~= nil and issecretvalue(v) == true
end

-- The value when it can be read, else nil.
function ns.Clean(v)
  if ns.IsSecret(v) then return nil end
  return v
end

-- A readable number, else nil.
function ns.Num(v)
  if ns.IsSecret(v) then return nil end
  if type(v) ~= "number" then return nil end
  return v
end

-- A readable, non-empty string, else nil.
function ns.Str(v)
  if ns.IsSecret(v) or type(v) ~= "string" or v == "" then return nil end
  return v
end

---------------------------------------------------------------------------
-- Calls that may not exist or may fail on this client. Each place that fails
-- is reported once (with debug on), so one changed API never breaks the rest.
---------------------------------------------------------------------------
local reported = {}
local function Pack(...) return { n = select("#", ...), ... } end
function ns.Try(where, fn, ...)
  if type(fn) ~= "function" then return nil end
  local r = Pack(pcall(fn, ...))
  if not r[1] then
    if not reported[where] then
      reported[where] = true
      ns.Debug("API error in", where, tostring(r[2]))
    end
    return nil
  end
  return unpack(r, 2, r.n)
end

---------------------------------------------------------------------------
-- Output
---------------------------------------------------------------------------
-- Native look: messages look like Blizzard system messages (system
-- chat color, short "PIBot:" prefix).
local TAG = "PIBot: "

local function ToText(v)
  if ns.IsSecret(v) then return "<secret>" end
  return tostring(v)
end

local function SystemColor()
  local info = ChatTypeInfo and ChatTypeInfo.SYSTEM
  if info and info.r then return info.r, info.g, info.b end
  return 1, 1, 0
end

function ns.PrintLine(text)
  DEFAULT_CHAT_FRAME:AddMessage(text, SystemColor())
end

function ns.Print(...)
  local parts = {}
  for i = 1, select("#", ...) do
    parts[#parts + 1] = ToText((select(i, ...)))
  end
  ns.PrintLine(TAG .. table.concat(parts, " "))
end

function ns.Debug(...)
  if ns.db and ns.db.debug then
    ns.Print("[debug]", ...)
  end
end

---------------------------------------------------------------------------
-- Timers: Coalesce runs fn once, `delay` seconds after the FIRST request in
-- a burst (never starves under constant events). Debounce restarts the timer
-- on every request (runs after things go quiet).
---------------------------------------------------------------------------
local pending = {}
function ns.Coalesce(key, delay, fn)
  if pending[key] then return end
  pending[key] = true
  C_Timer.After(delay, function()
    pending[key] = nil
    fn()
  end)
end

local timers = {}
function ns.Debounce(key, delay, fn)
  if timers[key] then timers[key]:Cancel() end
  timers[key] = C_Timer.NewTimer(delay, function()
    timers[key] = nil
    fn()
  end)
end

function ns.Cancel(key)
  if timers[key] then
    timers[key]:Cancel()
    timers[key] = nil
  end
end

---------------------------------------------------------------------------
-- Combat queue: protected frame changes (create, move, show, attributes) are
-- refused in combat. Queue them for PLAYER_REGEN_ENABLED instead.
---------------------------------------------------------------------------
local afterCombat = {}
function ns.AfterCombat(key, fn)
  if not InCombatLockdown() then
    fn()
    return
  end
  afterCombat[key] = fn
end

function ns.RunAfterCombat()
  local queued = afterCombat
  afterCombat = {}
  for _, fn in pairs(queued) do fn() end
end

---------------------------------------------------------------------------
-- Small helpers
---------------------------------------------------------------------------
-- Forever sometimes returns 1/nil instead of true/false. Secrets are never
-- truthy here: we can't branch on them.
function ns.Truthy(v)
  if ns.IsSecret(v) then return false end
  return v == true or v == 1
end

-- Trim spaces at both ends only. Names on Forever contain a space
-- ("Mira Dawnfield"), so never split on spaces.
function ns.Trim(s)
  if type(s) ~= "string" then return "" end
  return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- Lowercased name without a realm, for loose matching.
function ns.NameKey(name)
  name = ns.Str(name)
  if not name then return nil end
  name = ns.Trim(name:gsub("%-[^%-]*$", ""))
  if name == "" then return nil end
  return string.lower(name)
end

-- Seconds as "2:05" (probe and chat).
function ns.Clock(sec)
  sec = ns.Num(sec)
  if not sec then return "?" end
  if sec < 0 then sec = 0 end
  sec = math.floor(sec + 0.5)
  return string.format("%d:%02d", math.floor(sec / 60), sec % 60)
end
