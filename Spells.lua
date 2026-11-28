-- PIBot: Power Infusion and the cooldowns worth timing it with.
--
-- Forever runs classic-era Power Infusion: +20% spell damage and healing for
-- 15 seconds, 3 minute cooldown. Only spells get stronger, so the watch list
-- is caster cooldowns, caster trinkets and Berserking.
-- Arcane Power is the exception: it doesn't stack with Power Infusion (the
-- cast fails with "A more powerful spell is already active", or Arcane Power
-- replaces it), so it's never a glow trigger. With "Arcane Power warning" on,
-- frames with Arcane Power get a red "won't stack" mark instead.
--
-- Spell IDs may differ from the original game. Each entry has the original
-- IDs; out of combat the addon reads group members' buffs and learns any
-- new ID whose name matches (saved in db.learned). In combat aura names and
-- IDs are secret, so learning only happens out of combat.
--
-- Many of these may not exist on Forever at all, so nothing is trusted:
--   1. At login every listed ID is checked against the client. An entry
--      with no ID the client knows (and none learned) is "not on Forever
--      yet": it isn't used for glows and the settings say so.
--   2. Learned IDs: a group member's buff whose name matches an entry
--      teaches its ID on this client.
--   3. Seen cooldowns: short buffs (5-40 s) a group member casts on
--      themselves that aren't on the list are remembered in db.seen. The
--      settings list them under "Seen in your group" to tick and watch.
local _, ns = ...

local S = { learnedCount = 0, scans = 0 }
ns.Spells = S

S.PI_ID = 10060
S.PI_NAME = "Power Infusion"
S.PI_COOLDOWN = 180
S.PI_DURATION = 15
S.PI_ICON = "Interface\\Icons\\Spell_Holy_PowerInfusion"

-- key: saved setting key. ids: original game IDs (or Forever's own).
-- icon: icon file ID when the game might not return one. on: watched by default.
S.WATCH = {
  -- Class abilities first (Combustion and Elemental Mastery on top),
  -- then racials, then trinkets and other buffs.
  { key = "combustion",  name = "Combustion",         class = "Mage",    ids = { 11129, 28682 }, on = true },
  { key = "elemastery",  name = "Elemental Mastery",  class = "Shaman",  ids = { 16166 }, on = true },
  { key = "pom",         name = "Presence of Mind",   class = "Mage",    ids = { 12043 }, on = false,
    tip = "Lasts until the next cast, so it's often gone before Power Infusion lands." },
  { key = "innerfocus",  name = "Inner Focus",        class = "Priest",  ids = { 14751 }, on = false },
  { key = "berserking",  name = "Berserking",         class = "Troll",   ids = { 20554, 26296, 26297 }, on = true },
  { key = "ephemeral",   name = "Ephemeral Power",    class = "Trinket", ids = { 23271 }, on = true,
    tip = "Talisman of Ephemeral Power." },
  { key = "unstable",    name = "Unstable Power",     class = "Trinket", ids = { 24658 }, on = true,
    tip = "Zandalarian Hero Charm." },
  { key = "quickening",  name = "Mind Quickening",    class = "Trinket", ids = { 23723 }, on = true,
    tip = "Mind Quickening Gem." },
  { key = "obsidian",    name = "Obsidian Insight",   class = "Trinket", ids = { 26166 }, on = true,
    tip = "Eye of Moam." },
  { key = "sapphiron",   name = "Essence of Sapphiron", class = "Trinket", ids = { 28779 }, on = true,
    tip = "The Restrained Essence of Sapphiron." },
  { key = "farseer",     name = "Rage of the Farseer", class = "Forever", ids = { 425336 }, icon = 136012, on = false,
    tip = "A Forever buff. Off unless you tick it." },
}

-- Won't stack with Power Infusion.
S.BLOCK = { key = "arcanepower", name = "Arcane Power", ids = { 12042 } }

S.SEEN_MIN, S.SEEN_MAX, S.SEEN_CAP = 5, 40, 40

local byKey = {}
for _, e in ipairs(S.WATCH) do byKey[e.key] = e end
byKey[S.BLOCK.key] = S.BLOCK

-- The spell's name in the client's language, else the English one.
local function LocalName(e)
  if e.localName then return e.localName end
  for _, id in ipairs(e.ids) do
    local n = (C_Spell and C_Spell.GetSpellName and ns.Str(ns.Try("GetSpellName", C_Spell.GetSpellName, id)))
      or (GetSpellInfo and ns.Str((ns.Try("GetSpellInfo", GetSpellInfo, id))))
    if n then e.localName = n; return n end
  end
  return e.name
end
S.LocalName = LocalName

function S:Get(key) return byKey[key] end

-- Does the client know this spell ID at all?
local function IDExists(id)
  if C_Spell and C_Spell.DoesSpellExist then
    local v = ns.Try("DoesSpellExist", C_Spell.DoesSpellExist, id)
    if v ~= nil and not ns.IsSecret(v) then return ns.Truthy(v) end
  end
  if C_Spell and C_Spell.GetSpellName then
    return ns.Str(ns.Try("GetSpellName", C_Spell.GetSpellName, id)) ~= nil
  end
  if GetSpellInfo then return ns.Str((ns.Try("GetSpellInfo", GetSpellInfo, id))) ~= nil end
  return true -- can't tell: keep it
end
S.IDExists = IDExists

-- The IDs of an entry that exist here: listed ones the client knows, plus
-- learned ones (seen on a real buff, so they exist).
function S:LiveIDs(e)
  local list = {}
  e.exists = e.exists or {}
  for _, id in ipairs(e.ids) do
    if e.exists[id] == nil then e.exists[id] = IDExists(id) end
    if e.exists[id] then list[#list + 1] = id end
  end
  local learned = ns.db.learned[e.key]
  if learned then for id in pairs(learned) do list[#list + 1] = id end end
  return list
end

-- "ok", "learned" (only learned IDs), or "missing" (nothing on this client).
function S:Status(e)
  local listed = false
  for _, id in ipairs(e.ids) do
    e.exists = e.exists or {}
    if e.exists[id] == nil then e.exists[id] = IDExists(id) end
    if e.exists[id] then listed = true end
  end
  if listed then return "ok" end
  if ns.db.learned[e.key] and next(ns.db.learned[e.key]) then return "learned" end
  return "missing"
end

function S:IsOn(e)
  local off = ns.db.spellOff[e.key]
  if off == nil then return e.on end
  return not off
end

function S:SetOn(key, on)
  local e = byKey[key]
  if not e then return end
  ns.db.spellOff[key] = not on
  ns.Fire("WATCH_CHANGED")
end

local function AddIDs(set, e)
  for _, id in ipairs(S:LiveIDs(e)) do set[id] = true end
end

-- All spell IDs to glow for: watched entries that exist here, plus the
-- seen cooldowns you ticked.
function S:WatchIDs()
  local set = {}
  for _, e in ipairs(self.WATCH) do
    if self:IsOn(e) then AddIDs(set, e) end
  end
  for id in pairs(ns.db.watchSeen) do
    if ns.db.seen[id] then set[id] = true end
  end
  return set
end

-- Seen cooldowns, most seen first: { id, name, icon, dur, n, class, watched }.
function S:SeenList()
  local list = {}
  for id, v in pairs(ns.db.seen) do
    list[#list + 1] = { id = id, name = v.name, icon = v.icon, dur = v.dur, n = v.n or 1,
      class = v.class, watched = ns.db.watchSeen[id] and true or false }
  end
  table.sort(list, function(a, b)
    if a.n ~= b.n then return a.n > b.n end
    return (a.name or "") < (b.name or "")
  end)
  return list
end

-- "MAGE" -> "Mage" (the client's own name when it has one).
function S:ClassName(class)
  if not class then return "?" end
  local loc = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class]
  return loc or (class:sub(1, 1) .. class:sub(2):lower())
end

function S:SetSeenWatched(id, on)
  ns.db.watchSeen[id] = on and true or nil
  ns.Fire("WATCH_CHANGED")
end

function S:ForgetSeen()
  for id in pairs(ns.db.seen) do
    if not ns.db.watchSeen[id] then ns.db.seen[id] = nil end
  end
  ns.Fire("SEEN_CHANGED")
end

function S:BlockIDs()
  local set = {}
  AddIDs(set, self.BLOCK)
  return set
end

-- A short text that changes whenever the ID sets change, so containers are
-- only rebuilt when they have to be (engine buttons are never freed).
local function SetKey(set)
  local list = {}
  for id in pairs(set) do list[#list + 1] = id end
  table.sort(list)
  return table.concat(list, ",")
end
function S:WatchKey() return SetKey(self:WatchIDs()) end
function S:BlockKey() return SetKey(self:BlockIDs()) end

function S:Icon(e)
  if e.icon then return e.icon end
  local id = e.ids[1]
  local icon = C_Spell and C_Spell.GetSpellTexture and ns.Clean(ns.Try("GetSpellTexture", C_Spell.GetSpellTexture, id))
  if not icon and GetSpellTexture then icon = ns.Clean(ns.Try("GetSpellTexture", GetSpellTexture, id)) end
  return icon or "Interface\\Icons\\INV_Misc_QuestionMark"
end

---------------------------------------------------------------------------
-- Power Infusion itself
---------------------------------------------------------------------------
function S:PIName()
  if not self.piName then
    self.piName = (C_Spell and C_Spell.GetSpellName and ns.Str(ns.Try("GetSpellName", C_Spell.GetSpellName, self.PI_ID)))
      or (GetSpellInfo and ns.Str((ns.Try("GetSpellInfo", GetSpellInfo, self.PI_ID))))
      or self.PI_NAME
  end
  return self.piName
end

-- True if this spell ID is Power Infusion (by ID, learned ID, or name).
function S:IsPI(spellID)
  spellID = ns.Num(spellID)
  if not spellID then return false end
  if spellID == self.PI_ID or spellID == ns.db.piID then return true end
  local n = C_Spell and C_Spell.GetSpellName and ns.Str(ns.Try("GetSpellName", C_Spell.GetSpellName, spellID))
  if n and n == self:PIName() then
    ns.db.piID = spellID
    return true
  end
  return false
end

-- The ID to ask the cooldown API about.
function S:PISpellID()
  return ns.db.piID or self.PI_ID
end

-- Does this character know Power Infusion? Checked by ID, then by name in
-- the spellbook (Forever may use another ID).
function S:KnowsPI()
  for _, id in pairs({ ns.db.piID or false, self.PI_ID }) do
    if id then
      if IsPlayerSpell and ns.Truthy(ns.Try("IsPlayerSpell", IsPlayerSpell, id)) then return true, id end
      if IsSpellKnown and ns.Truthy(ns.Try("IsSpellKnown", IsSpellKnown, id)) then return true, id end
    end
  end
  if C_Spell and C_Spell.GetSpellInfo then
    local info = ns.Try("GetSpellInfo(name)", C_Spell.GetSpellInfo, self:PIName())
    local id = type(info) == "table" and ns.Num(info.spellID)
    if id then
      if IsPlayerSpell and ns.Truthy(ns.Try("IsPlayerSpell", IsPlayerSpell, id)) then
        ns.db.piID = id
        return true, id
      end
    end
  end
  return false
end

---------------------------------------------------------------------------
-- Learning IDs from group members' buffs (out of combat only).
---------------------------------------------------------------------------
local names -- localized lowercase name -> entry
local function Names()
  if names then return names end
  names = {}
  for _, e in ipairs(S.WATCH) do names[string.lower(LocalName(e))] = e end
  names[string.lower(LocalName(S.BLOCK))] = S.BLOCK
  return names
end

local function Known(e, id)
  for _, v in ipairs(e.ids) do if v == id then return true end end
  local learned = ns.db.learned[e.key]
  return learned and learned[id]
end

-- Any listed or learned ID (so a seen candidate isn't a known cooldown).
local function OnList(id)
  for _, e in ipairs(S.WATCH) do if Known(e, id) then return true end end
  return Known(S.BLOCK, id) and true or false
end

-- Short buffs a player put on themselves look like cooldowns.
local function Candidate(unit, aura, id, name)
  if id == S.PI_ID or id == ns.db.piID or name == S:PIName() then return false end
  local dur = ns.Num(aura.duration)
  if not dur or dur < S.SEEN_MIN or dur > S.SEEN_MAX then return false end
  local src = ns.Str(aura.sourceUnit)
  if not src or not UnitIsUnit then return false end
  if not ns.Truthy(ns.Try("UnitIsUnit", UnitIsUnit, src, unit)) then return false end
  return true, dur
end

local function Remember(unit, aura, id, name, dur)
  local seen = ns.db.seen
  local v = seen[id]
  if not v then
    -- Keep the list short: drop the least seen unwatched one.
    local count, worst, worstN = 0, nil, math.huge
    for k, w in pairs(seen) do
      count = count + 1
      if not ns.db.watchSeen[k] and (w.n or 1) < worstN then worst, worstN = k, (w.n or 1) end
    end
    if count >= S.SEEN_CAP and worst then seen[worst] = nil end
    local _, class = UnitClass(unit)
    v = { name = name, icon = ns.Clean(aura.icon), dur = math.floor(dur + 0.5), n = 0, class = ns.Str(class) }
    seen[id] = v
    ns.Debug("Seen new cooldown", name, id, v.dur .. "s")
    ns.Fire("SEEN_CHANGED")
  end
  -- Count each cast once: a new cast has a new expiration time.
  local exp = ns.Num(aura.expirationTime)
  if exp and exp ~= v.lastExp then
    v.lastExp = exp
    v.n = (v.n or 0) + 1
  end
end

function S:ScanUnit(unit)
  if InCombatLockdown() or not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return end
  self.scans = self.scans + 1
  local changed = false
  for i = 1, 40 do
    local aura = ns.Try("GetAuraDataByIndex", C_UnitAuras.GetAuraDataByIndex, unit, i, "HELPFUL")
    if type(aura) ~= "table" then break end
    local name, id = ns.Str(aura.name), ns.Num(aura.spellId)
    local e = name and id and Names()[string.lower(name)]
    if e and not Known(e, id) then
      ns.db.learned[e.key] = ns.db.learned[e.key] or {}
      ns.db.learned[e.key][id] = true
      self.learnedCount = self.learnedCount + 1
      changed = true
      ns.Debug("Learned", name, "=", id)
    elseif not e and name and id and ns.db.learnSeen and not OnList(id) then
      local ok, dur = Candidate(unit, aura, id, name)
      if ok then Remember(unit, aura, id, name, dur) end
    end
  end
  if changed then ns.Fire("WATCH_CHANGED") end
end

local function GroupUnit(unit)
  unit = ns.Str(unit)
  if not unit then return nil end
  if unit == "player" or unit:match("^party%d$") or unit:match("^raid%d+$") then return unit end
  return nil
end

-- Cooldowns are mostly used in combat, when buffs can't be read. Units
-- whose buffs changed in combat are scanned right after combat, while
-- 15-20 s buffs are often still up. Asking casters to use a cooldown once
-- out of combat teaches it for sure.
local pending, dirty = {}, {}
ns.On("UNIT_AURA", function(_, unit)
  if not ns.db or not ns.State.active then return end
  unit = GroupUnit(unit)
  if not unit then return end
  if InCombatLockdown() then dirty[unit] = true; return end
  if pending[unit] then return end
  pending[unit] = true
  C_Timer.After(1, function()
    pending[unit] = nil
    S:ScanUnit(unit)
  end)
end)

ns.On("PLAYER_REGEN_ENABLED", function()
  local list = dirty
  dirty = {}
  C_Timer.After(0.5, function()
    for unit in pairs(list) do S:ScanUnit(unit) end
  end)
end)
