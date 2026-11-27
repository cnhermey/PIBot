-- PIBot: settings page in Esc > Options > AddOns > PIBot.
--
-- Every setting is a Blizzard control (UICheckButtonTemplate checkboxes,
-- MinimalSliderWithSteppers sliders, UIPanelButtonTemplate buttons, a
-- Blizzard scroll frame), and every control writes PIBotDB through
-- Options:Set. Style rules (as Queb, Familiar and Pass the Spleen): native
-- Blizzard look, short labels that say what the player sees.
local _, ns = ...

local O = { pages = {} }
ns.Options = O

local NAME = "PIBot"

-- Central setter: every control goes through here.
function O:Set(key, value)
  if not ns.db then return end
  if type(value) ~= "table" and ns.db[key] == value then return end
  ns.db[key] = value
  ns.Fire("SETTINGS_CHANGED", key)
  self:RefreshAll()
end

local function Test(fn) return function() fn() end end

---------------------------------------------------------------------------
-- Layout: columns of sections.
---------------------------------------------------------------------------
local LAYOUT = {
  {
    { header = "Power Infusion" },
    { kind = "check", key = "enabled", label = "Turn on",
      tip = "Runs on priests who know Power Infusion. Other characters stay quiet." },
    { kind = "check", key = "onlyWhenReady", label = "Only when it's ready",
      tip = "Hide glows and alerts while Power Infusion is on cooldown (3 minutes after you cast it)." },
    { kind = "slider", key = "grace", label = "Show early (seconds)", min = 0, max = 30, step = 1, suffix = " s" },
    { kind = "check", key = "skipRoles", label = "Skip tanks and healers",
      tip = "Players marked as tank or healer in the group never glow." },
    { kind = "check", key = "listedOnly", label = "Only my listed players",
      tip = "Only the names below glow and get alerts." },
    { kind = "names", key = "names", label = "Priority list (one name per line)",
      tip = "Top names first. Used for alerts, \"Only my listed players\", and whispers the game won't let the addon read." },
    { header = "Testing" },
    { kind = "button", label = "Test glow", width = 100, onClick = Test(function() ns.Demo:TestGlow() end) },
    { kind = "button", label = "Test alert", width = 100, onClick = Test(function() ns.Alerts:Test() end) },
    { kind = "button", label = "Test whisper", width = 100, onClick = Test(function() ns.Demo:TestWhisper() end) },
    { kind = "check", key = "demo", label = "Demo mode",
      tip = "Runs on any character and cycles through the glow, the Arcane Power mark, an alert and a whisper. Off after a reload." },
    { kind = "check", key = "watchSelf", label = "Watch myself",
      tip = "Your own frame glows too. Pop Berserking or a trinket to see a real glow." },
    { kind = "check", key = "debug", label = "Debug messages" },
  },
  {
    { header = "Group frame glow" },
    { kind = "check", key = "glow", label = "Glow during cooldowns",
      tip = "A gold border on a group frame while that player has a watched cooldown up. Works in combat: the game draws it." },
    { kind = "check", key = "glowPulse", label = "Pulse" },
    { kind = "check", key = "blocked", label = "Arcane Power warning",
      tip = "A red X on a mage with Arcane Power up: Power Infusion doesn't stack with it." },
    { header = "Alert" },
    { kind = "check", key = "alert", label = "Show an alert",
      tip = "When your focus uses a watched cooldown, its icon and countdown show near the middle of the screen." },
    { kind = "check", key = "alertListed", label = "Also for my listed players",
      tip = "The top 5 names on your list who are in the group." },
    { kind = "check", key = "sound", label = "Play a sound",
      tip = "Raid warning sound for your focus and for whispers. The game plays the focus sound itself, so it can play while Power Infusion is on cooldown." },
    { kind = "slider", key = "alertSize", label = "Alert size", min = 32, max = 96, step = 4 },
    { kind = "button", label = "Move alert", width = 100, onClick = Test(function() ns.Alerts:SetMoving(not ns.Alerts.moving) end) },
    { kind = "button", label = "Reset position", width = 110, onClick = Test(function() ns.Alerts:ResetPosition() end) },
    { header = "Whispers" },
    { kind = "check", key = "whispers", label = "Whispers ask for it",
      tip = "In a group, a whisper makes the sender's frame glow and shows an alert, while Power Infusion is ready." },
    { kind = "check", key = "whisperKeyword", label = "Only \"pi\" whispers",
      tip = "Only whispers that say pi or power infusion. When the game hides the text, every whisper counts." },
    { kind = "slider", key = "whisperSeconds", label = "Request lasts", min = 5, max = 30, step = 1, suffix = " s" },
    { header = "Focus" },
    { kind = "check", key = "focusRemind", label = "Remind me to set a focus",
      tip = "In dungeons and raids, when you have no friendly focus." },
  },
  {
    { header = "Cooldowns to watch" },
    { kind = "spells" },
    { header = "Seen in your group" },
    { kind = "check", key = "learnSeen", label = "Learn new cooldowns",
      tip = "Out of combat, remember short buffs (5-40 s) group members cast on themselves. Tick one below to watch it." },
    { kind = "seen" },
    { kind = "button", label = "Forget unticked", width = 120, onClick = Test(function() ns.Spells:ForgetSeen(); O:RefreshAll() end) },
  },
}

local COL_W = 240
local CHECK_H, SLIDER_H, HEADER_H, BUTTON_H = 26, 44, 26, 30
local SEEN_ROWS = 10

local function CheckLabel(cb)
  local t = cb.Text or cb.text
  if not t then
    t = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    t:SetPoint("LEFT", cb, "RIGHT", 2, 1)
  else
    t:SetFontObject("GameFontHighlight")
  end
  return t
end

local function MakeCheck(page, item)
  local cb = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
  cb:SetSize(24, 24)
  CheckLabel(cb):SetText(item.label)
  if item.tip then
    cb:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(item.label, 1, 1, 1)
      GameTooltip:AddLine(item.tip, nil, nil, nil, true)
      GameTooltip:Show()
    end)
    cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  cb:SetScript("OnClick", function(self)
    local on = self:GetChecked() and true or false
    ns.UI.PlaySound(on and "IG_MAINMENU_OPTION_CHECKBOX_ON" or "IG_MAINMENU_OPTION_CHECKBOX_OFF")
    O:Set(item.key, on)
  end)
  page.refreshers[#page.refreshers + 1] = function()
    cb:SetChecked(ns.db[item.key] and true or false)
  end
  return cb, CHECK_H
end

-- Slider: Blizzard's MinimalSliderWithSteppers when available, else - / +
-- buttons (as Familiar and Pass the Spleen).
local function MakeSlider(page, item)
  local holder = CreateFrame("Frame", nil, page)
  holder:SetSize(COL_W - 8, SLIDER_H)
  local label = holder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  label:SetPoint("TOPLEFT", holder, "TOPLEFT", 4, 0)
  label:SetText(item.label)
  local valueText = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  local step = item.step or 1

  local function Show(v) valueText:SetText(v .. (item.suffix or "")) end
  local function Set(v)
    v = math.floor(v / step + 0.5) * step
    v = math.max(item.min, math.min(item.max, v))
    Show(v)
    if not page.updating then O:Set(item.key, v) end
  end

  local slider
  if MinimalSliderWithSteppersMixin and MinimalSliderWithSteppersMixin.Event then
    local ok, s = pcall(CreateFrame, "Frame", nil, holder, "MinimalSliderWithSteppersTemplate")
    if ok and s and s.Init then
      s:SetSize(150, 20)
      s:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -4)
      local steps = math.floor((item.max - item.min) / step)
      if pcall(s.Init, s, ns.db[item.key] or item.min, item.min, item.max, steps) then
        s:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged, function(_, v) Set(v) end, holder)
        slider = s
        valueText:SetPoint("LEFT", s, "RIGHT", 8, 0)
      else
        s:Hide()
      end
    end
  end
  if not slider then
    local minus = CreateFrame("Button", nil, holder, "UIPanelButtonTemplate")
    minus:SetSize(24, 20)
    minus:SetText("-")
    minus:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -4)
    valueText:SetPoint("LEFT", minus, "RIGHT", 10, 0)
    valueText:SetWidth(40)
    local plus = CreateFrame("Button", nil, holder, "UIPanelButtonTemplate")
    plus:SetSize(24, 20)
    plus:SetText("+")
    plus:SetPoint("LEFT", valueText, "RIGHT", 6, 0)
    minus:SetScript("OnClick", function() Set((ns.db[item.key] or item.min) - step) end)
    plus:SetScript("OnClick", function() Set((ns.db[item.key] or item.min) + step) end)
  end

  page.refreshers[#page.refreshers + 1] = function()
    local v = ns.db[item.key] or item.min
    Show(v)
    if slider and slider.SetValue then
      page.updating = true
      pcall(slider.SetValue, slider, v)
      page.updating = false
    end
  end
  return holder, SLIDER_H
end

local function MakeButton(page, item)
  local b = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
  b:SetSize(item.width or 100, 22)
  b:SetText(item.label)
  b:SetScript("OnClick", function()
    ns.UI.PlaySound("IG_MAINMENU_OPTION")
    item.onClick()
  end)
  return b, BUTTON_H
end

local function MakeHeader(page, item)
  local fs = page:CreateFontString(nil, "OVERLAY", "GameFontNormal") -- gold, like Blizzard's option headers
  fs:SetText(item.header)
  return fs, HEADER_H
end

local function Tip(frame, title, lines)
  frame:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(title, 1, 1, 1)
    for _, l in ipairs(type(lines) == "function" and lines() or lines) do
      GameTooltip:AddLine(l, nil, nil, nil, true)
    end
    GameTooltip:Show()
  end)
  frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- A checkbox row with a spell icon (watch list and seen list).
local function SpellRow(page)
  local cb = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
  cb:SetSize(24, 24)
  local icon = cb:CreateTexture(nil, "ARTWORK")
  icon:SetSize(18, 18)
  icon:SetPoint("LEFT", cb, "RIGHT", 2, 0)
  icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  local label = CheckLabel(cb)
  label:ClearAllPoints()
  label:SetPoint("LEFT", icon, "RIGHT", 4, 0)
  label:SetWidth(COL_W - 60)
  label:SetJustifyH("LEFT")
  label:SetWordWrap(false)
  cb.rowIcon, cb.rowLabel = icon, label -- our own CheckButton: fields are fine
  return cb
end

local STATUS = {
  ok = nil,
  learned = "learned on Forever",
  missing = "not on Forever yet",
}

local function MakeSpells(page)
  local holder = CreateFrame("Frame", nil, page)
  local n = #ns.Spells.WATCH
  holder:SetSize(COL_W - 8, n * 24)
  for i, e in ipairs(ns.Spells.WATCH) do
    local cb = SpellRow(holder)
    cb:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -(i - 1) * 24)
    cb.rowIcon:SetTexture(ns.Spells:Icon(e))
    cb:SetScript("OnClick", function(self)
      local on = self:GetChecked() and true or false
      ns.UI.PlaySound(on and "IG_MAINMENU_OPTION_CHECKBOX_ON" or "IG_MAINMENU_OPTION_CHECKBOX_OFF")
      ns.Spells:SetOn(e.key, on)
      ns.Fire("SETTINGS_CHANGED", "spells")
    end)
    Tip(cb, ns.Spells.LocalName(e), function()
      local ids = {}
      for _, id in ipairs(ns.Spells:LiveIDs(e)) do ids[#ids + 1] = tostring(id) end
      local lines = { e.class .. (e.tip and (". " .. e.tip) or "") }
      if #ids > 0 then lines[#lines + 1] = "Spell IDs here: " .. table.concat(ids, ", ")
      else lines[#lines + 1] = "Not found on this client yet. It's learned by name the first time a group member's buff with this name is seen out of combat." end
      return lines
    end)
    page.refreshers[#page.refreshers + 1] = function()
      local status = ns.Spells:Status(e)
      local text = ns.Spells.LocalName(e)
      if STATUS[status] then text = text .. " " .. ns.UI.Wrap(ns.UI.GRAY, "(" .. STATUS[status] .. ")") end
      cb.rowLabel:SetText(text)
      cb:SetChecked(ns.Spells:IsOn(e))
      cb.rowIcon:SetDesaturated(status == "missing")
    end
  end
  return holder, n * 24 + 4
end

local function MakeSeen(page)
  local holder = CreateFrame("Frame", nil, page)
  holder:SetSize(COL_W - 8, SEEN_ROWS * 24 + 18)
  local empty = holder:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  empty:SetPoint("TOPLEFT", holder, "TOPLEFT", 4, -4)
  empty:SetWidth(COL_W - 16)
  empty:SetJustifyH("LEFT")
  empty:SetText("Nothing yet. Group with casters and ask them to use their cooldowns once out of combat.")
  local more = holder:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  more:SetPoint("TOPLEFT", holder, "TOPLEFT", 4, -SEEN_ROWS * 24 - 2)
  local rows = {}
  for i = 1, SEEN_ROWS do
    local cb = SpellRow(holder)
    cb:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -(i - 1) * 24)
    cb:SetScript("OnClick", function(self)
      if not self.seenID then return end
      local on = self:GetChecked() and true or false
      ns.UI.PlaySound(on and "IG_MAINMENU_OPTION_CHECKBOX_ON" or "IG_MAINMENU_OPTION_CHECKBOX_OFF")
      ns.Spells:SetSeenWatched(self.seenID, on)
      ns.Fire("SETTINGS_CHANGED", "spells")
    end)
    Tip(cb, "Seen cooldown", function()
      local v = cb.seenID and ns.db.seen[cb.seenID]
      if not v then return {} end
      return { (v.name or "?") .. " (spell " .. cb.seenID .. ")",
        (v.class and (ns.Spells:ClassName(v.class) .. ", ") or "") .. (v.dur or "?") .. " s, seen " .. (v.n or 1) .. "x" }
    end)
    rows[i] = cb
  end
  page.refreshers[#page.refreshers + 1] = function()
    local list = ns.Spells:SeenList()
    empty:SetShown(#list == 0)
    for i, cb in ipairs(rows) do
      local v = list[i]
      cb.seenID = v and v.id
      cb:SetShown(v ~= nil)
      if v then
        cb.rowIcon:SetTexture(v.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        cb.rowLabel:SetText((v.name or "?") .. " " .. ns.UI.Wrap(ns.UI.GRAY, (v.dur or "?") .. " s, " .. v.n .. "x"))
        cb:SetChecked(v.watched)
      end
    end
    more:SetText(#list > SEEN_ROWS and ((#list - SEEN_ROWS) .. " more (/pib seen)") or "")
  end
  return holder, SEEN_ROWS * 24 + 18
end

-- One name per line. Saved when the box loses focus.
local function MakeNames(page, item)
  local holder = CreateFrame("Frame", nil, page)
  local H = 96
  holder:SetSize(COL_W - 12, H + 20)
  local label = holder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  label:SetPoint("TOPLEFT", holder, "TOPLEFT", 4, 0)
  label:SetText(item.label)
  local edit
  local ok, sf = pcall(CreateFrame, "ScrollFrame", nil, holder, "InputScrollFrameTemplate")
  if ok and sf and sf.EditBox then
    sf:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 4, -8)
    sf:SetSize(COL_W - 36, H - 10)
    edit = sf.EditBox
    if sf.CharCount then sf.CharCount:Hide() end
    edit:SetWidth(COL_W - 40)
  else
    edit = CreateFrame("EditBox", nil, holder, "BackdropTemplate")
    edit:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -6)
    edit:SetSize(COL_W - 30, H - 6)
    edit:SetMultiLine(true)
    edit:SetFontObject("ChatFontNormal")
    edit:SetAutoFocus(false)
    if edit.SetBackdrop then
      edit:SetBackdrop({ bgFile = "Interface\\ChatFrame\\ChatFrameBackground", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
      edit:SetBackdropColor(0, 0, 0, 0.5)
    end
  end
  edit:SetMaxLetters(1000)
  local function Save()
    local list = {}
    for line in string.gmatch((edit:GetText() or "") .. "\n", "([^\n]*)\n") do
      line = ns.Trim(line)
      if line ~= "" then list[#list + 1] = line end
    end
    O:Set(item.key, list)
  end
  edit:SetScript("OnEditFocusLost", Save)
  edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  if item.tip then Tip(holder, item.label, { item.tip }) end
  page.refreshers[#page.refreshers + 1] = function()
    if edit:HasFocus() then return end
    edit:SetText(table.concat(ns.db[item.key] or {}, "\n"))
  end
  return holder, H + 24
end

-- Build the Settings page inside `parent`. Returns the page frame.
function O:BuildPage(parent)
  local page = CreateFrame("Frame", nil, parent)
  page.refreshers = {}
  local lowest = 0
  for col, items in ipairs(LAYOUT) do
    local x, y = 8 + (col - 1) * COL_W, -6
    for _, item in ipairs(items) do
      local widget, h
      if item.header then
        widget, h = MakeHeader(page, item)
        if y < -6 then y = y - 6 end
        widget:SetPoint("TOPLEFT", page, "TOPLEFT", x + 4, y - 6)
      elseif item.kind == "check" then
        widget, h = MakeCheck(page, item)
        widget:SetPoint("TOPLEFT", page, "TOPLEFT", x, y)
      elseif item.kind == "slider" then
        widget, h = MakeSlider(page, item)
        widget:SetPoint("TOPLEFT", page, "TOPLEFT", x, y - 2)
      elseif item.kind == "button" then
        widget, h = MakeButton(page, item)
        widget:SetPoint("TOPLEFT", page, "TOPLEFT", x + 4, y - 4)
      elseif item.kind == "names" then
        widget, h = MakeNames(page, item)
        widget:SetPoint("TOPLEFT", page, "TOPLEFT", x, y - 2)
      elseif item.kind == "spells" then
        widget, h = MakeSpells(page)
        widget:SetPoint("TOPLEFT", page, "TOPLEFT", x, y)
      elseif item.kind == "seen" then
        widget, h = MakeSeen(page)
        widget:SetPoint("TOPLEFT", page, "TOPLEFT", x, y)
      end
      y = y - h
    end
    lowest = math.min(lowest, y)
  end
  page:SetSize(8 + #LAYOUT * COL_W, -lowest + 10)
  page:SetScript("OnShow", function(self) O:RefreshPage(self) end)
  self.pages[#self.pages + 1] = page
  return page
end

function O:RefreshPage(page)
  if not ns.db then return end
  for _, fn in ipairs(page.refreshers) do fn() end
end

function O:RefreshAll()
  for _, page in ipairs(self.pages) do
    if page:IsVisible() then self:RefreshPage(page) end
  end
end

---------------------------------------------------------------------------
-- Esc > Options > AddOns > PIBot: the page on a Blizzard canvas,
-- inside a Blizzard scroll frame (three columns can run taller than the
-- window).
---------------------------------------------------------------------------
local function RegisterOptions()
  if O.canvas then return end
  local canvas = CreateFrame("Frame")
  canvas.name = NAME
  canvas:Hide()
  canvas:SetScript("OnShow", function(self)
    if self.page then O:RefreshPage(self.page); return end
    local icon = self:CreateTexture(nil, "ARTWORK")
    icon:SetSize(28, 28)
    icon:SetPoint("TOPLEFT", self, "TOPLEFT", 10, -8)
    icon:SetTexture(ns.UI.ICON)
    local title = self:CreateFontString(nil, "OVERLAY", "GameFontHighlightHuge")
    title:SetPoint("LEFT", icon, "RIGHT", 8, 0)
    title:SetText(NAME)
    local version = self:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    version:SetPoint("LEFT", title, "RIGHT", 8, -2)
    version:SetText("v" .. ns.VERSION)
    local scroll = CreateFrame("ScrollFrame", nil, self, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", self, "TOPLEFT", 4, -44)
    scroll:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", -28, 6)
    self.page = O:BuildPage(scroll)
    scroll:SetScrollChild(self.page)
    O:RefreshPage(self.page)
  end)
  if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
    local ok, cat = pcall(Settings.RegisterCanvasLayoutCategory, canvas, NAME)
    if ok and cat then
      Settings.RegisterAddOnCategory(cat)
      O.category = cat
    end
  elseif InterfaceOptions_AddCategory then
    InterfaceOptions_AddCategory(canvas)
  end
  O.canvas = canvas
end
ns.Listen("LOGIN", RegisterOptions)
ns.Listen("SEEN_CHANGED", function() O:RefreshAll() end)
ns.Listen("WATCH_CHANGED", function() O:RefreshAll() end)

-- Open Esc > Options at this page.
function O:Open()
  if self.category and Settings and Settings.OpenToCategory then
    local id = self.category.GetID and self.category:GetID() or self.category.ID
    if pcall(Settings.OpenToCategory, id) then return end
  end
  if InterfaceOptionsFrame_OpenToCategory and self.canvas then
    InterfaceOptionsFrame_OpenToCategory(self.canvas)
    return
  end
  ns.Print("Open Esc > Options > AddOns > " .. NAME .. ".")
end
