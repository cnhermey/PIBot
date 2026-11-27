-- PIBot: /pib. Style rules: Blizzard system-message look
-- (ns.Print / ns.PrintLine) and short phrases.
local _, ns = ...
local P = function(text) ns.PrintLine(text) end

local function Yes(v) return ns.UI.Wrap(ns.UI.GREEN, v) end
local function No(v) return ns.UI.Wrap(ns.UI.RED, v) end
local function Gray(v) return ns.UI.Wrap(ns.UI.GRAY, v) end

local function Has(path)
  local v = _G
  for part in string.gmatch(path, "[^%.]+") do
    if type(v) ~= "table" then return false end
    v = v[part]
  end
  return v ~= nil
end

local function Errors(label, t)
  for where, err in pairs(t) do P("  " .. No(label .. " " .. where) .. ": " .. err) end
end

-- Developer report: what this client offers, and what the addon has seen.
local function Probe()
  local build, _, _, iface = GetBuildInfo()
  ns.Print("Probe: build", build, "interface", iface, "version", ns.VERSION)
  local apis = {
    "issecretvalue", "C_AddOns.LoadAddOn", "CustomAuraContainerMixin", "C_UnitAuras.GetAuraDataByIndex",
    "C_UnitAuras.AddAuraSound", "C_Spell.DoesSpellExist", "C_Spell.GetSpellName", "C_Spell.GetSpellCooldown",
    "GetSpellCooldown", "IsPlayerSpell", "IsSpellKnown", "UnitGroupRolesAssigned",
    "GetDisplayedAllyFrames", "CompactUnitFrame_SetUnit", "Settings.RegisterCanvasLayoutCategory", "MinimalSliderWithSteppersMixin",
  }
  local line = {}
  for _, name in ipairs(apis) do
    line[#line + 1] = Has(name) and Yes(name) or No(name)
    if #line == 4 then P("  " .. table.concat(line, "  ")); line = {} end
  end
  if #line > 0 then P("  " .. table.concat(line, "  ")) end

  local St, S, T, F, A, W = ns.State, ns.Spells, ns.Tracker, ns.Frames, ns.Alerts, ns.Whispers
  local knows, knownID = S:KnowsPI()
  P("  Power Infusion: knows " .. tostring(knows) .. " (ID " .. tostring(knownID or ns.db.piID or "?") .. ", name " .. S:PIName() .. ")"
    .. " · on " .. tostring(St.active) .. " · ready " .. tostring(St.ready) .. " (" .. ns.Clock(St:Remaining()) .. " left)"
    .. " · allowed " .. tostring(St:Allowed()))
  P("  Casts seen " .. St.casts .. " · last target " .. tostring(St.lastTarget or "?") .. " · cooldown reads " .. St.cdReads)

  local okC, why = T:Available()
  local cellsN, shown = T:CellCount()
  P("  Aura containers: " .. (okC and Yes("yes") or No("no: " .. tostring(why)))
    .. " · cells " .. cellsN .. " (" .. shown .. " shown) · engine buttons " .. T.buttons .. " · builds " .. T.builds)
  local src = {}
  for name, n in pairs(F.sources) do src[#src + 1] = name .. " " .. n end
  P("  Group frames: " .. (#src > 0 and table.concat(src, ", ") or "none yet") .. " · hooks " .. ((F.hooks and F.hooks ~= "" and F.hooks) or "none")
    .. " · displayed " .. tostring(GetDisplayedAllyFrames and ns.Clean(GetDisplayedAllyFrames()) or "?"))

  local ok, learned, missing = {}, {}, {}
  for _, e in ipairs(S.WATCH) do
    local status = S:Status(e)
    local ids = {}
    for _, id in ipairs(S:LiveIDs(e)) do ids[#ids + 1] = id end
    local text = S.LocalName(e) .. (#ids > 0 and (" " .. table.concat(ids, "/")) or "")
    if not S:IsOn(e) then text = Gray(text) end
    if status == "ok" then ok[#ok + 1] = text
    elseif status == "learned" then learned[#learned + 1] = text
    else missing[#missing + 1] = text end
  end
  P("  On Forever: " .. (#ok > 0 and table.concat(ok, ", ") or "none"))
  if #learned > 0 then P("  Learned: " .. table.concat(learned, ", ")) end
  if #missing > 0 then P("  " .. No("Not found") .. ": " .. table.concat(missing, ", ")) end
  P("  Arcane Power: " .. S:Status(S.BLOCK) .. " · buff scans " .. S.scans .. " · IDs learned this session " .. S.learnedCount
    .. " · seen cooldowns " .. #S:SeenList())

  local rows = 0
  for _ in pairs(A.rows) do rows = rows + 1 end
  P("  Alert rows " .. rows .. " · aura sounds " .. #A.soundIDs .. (A.soundReason and (" (" .. A.soundReason .. ")") or "")
    .. " · focus reminders " .. ns.FocusReminder.shown)
  P("  Whispers: heard " .. W.heard .. " · secret " .. W.secret .. " · matched " .. W.matched .. " · ignored " .. W.ignored)
  Errors("tracker", T.errors)
  Errors("alerts", A.errors)
end

local function Seen()
  local list = ns.Spells:SeenList()
  if #list == 0 then ns.Print("No new cooldowns seen yet."); return end
  ns.Print("Seen in your group (tick them in the settings to watch):")
  for _, v in ipairs(list) do
    P("  " .. (v.watched and Yes("[x] ") or "[ ] ") .. (v.name or "?") .. " " .. Gray("spell " .. v.id .. ", " .. (v.dur or "?") .. " s, "
      .. ns.Spells:ClassName(v.class) .. ", seen " .. v.n .. "x"))
  end
end

local function Help()
  ns.Print("commands:")
  P("  /pib: open the settings")
  P("  /pib test: test glow and alert")
  P("  /pib whisper: test a whisper request")
  P("  /pib demo: demo mode on or off")
  P("  /pib move | lock: move the alert, then lock it")
  P("  /pib focus: show the focus reminder")
  P("  /pib seen: new cooldowns seen in your group")
  P("  /pib on | off: turn it on or off")
  P("  /pib probe: developer report")
end

SLASH_PIBOT1 = "/pib"
SLASH_PIBOT2 = "/pibot"
SlashCmdList.PIBOT = function(msg)
  if not ns.db then return end
  local cmd = string.lower(string.match(msg or "", "^%s*(%S*)") or "")
  if cmd == "" or cmd == "settings" or cmd == "options" or cmd == "config" then
    ns.Options:Open()
  elseif cmd == "test" then
    ns.Demo:TestGlow()
    ns.Alerts:Test()
  elseif cmd == "whisper" then
    ns.Demo:TestWhisper()
  elseif cmd == "demo" then
    ns.Options:Set("demo", not ns.db.demo)
  elseif cmd == "move" or cmd == "unlock" then
    ns.Alerts:SetMoving(true)
  elseif cmd == "lock" then
    ns.Alerts:SetMoving(false)
  elseif cmd == "focus" then
    ns.FocusReminder:Refresh(true)
  elseif cmd == "seen" then
    Seen()
  elseif cmd == "on" or cmd == "off" then
    ns.Options:Set("enabled", cmd == "on")
    ns.Print(cmd == "on" and "On." or "Off.")
  elseif cmd == "probe" then
    Probe()
  else
    Help()
  end
end

ns.Listen("LOGIN", function()
  ns.Debug("v" .. ns.VERSION .. " loaded. /pib for the settings.")
end)
