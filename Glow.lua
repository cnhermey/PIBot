-- PIBot: the glow drawn over a group frame.
--
-- Native look: Blizzard's own raid-frame highlight (the border its raid
-- frames use for aggro and selection, Interface\RaidFrame\Raid-FrameHighlights),
-- tinted gold, plus a thin inner edge so it still reads on any frame skin.
-- The "won't stack" mark uses the loot window's red Pass X.
--
-- Glows live on frames we create (a child of the engine's aura button, or
-- our own host), never on Blizzard's frames. Group frames clip their
-- children, so everything stays inside the frame's edges.
local _, ns = ...

local G = {}
ns.Glow = G

local HIGHLIGHT = "Interface\\RaidFrame\\Raid-FrameHighlights"
local AGGRO_COORDS = { 0.00781250, 0.55468750, 0.00781250, 0.27343750 }

local function Color()
  local db = ns.db
  return db and db.glowR or 1, db and db.glowG or 0.82, db and db.glowB or 0
end

-- A glow frame covering `cover`, parented to `parent`. Returns the frame;
-- Show/Hide it, or let its parent's visibility drive it.
function G:Create(parent, cover)
  local f = CreateFrame("Frame", nil, parent)
  f:SetAllPoints(cover or parent)
  f:EnableMouse(false)
  local r, g, b = Color()

  local hl = f:CreateTexture(nil, "OVERLAY")
  hl:SetTexture(HIGHLIGHT)
  hl:SetTexCoord(AGGRO_COORDS[1], AGGRO_COORDS[2], AGGRO_COORDS[3], AGGRO_COORDS[4])
  hl:SetAllPoints(f)
  hl:SetBlendMode("ADD")
  hl:SetVertexColor(r, g, b, 1)

  local edges = {}
  local function Edge(p1, p2, w, h)
    local t = f:CreateTexture(nil, "OVERLAY", nil, 1)
    t:SetColorTexture(r, g, b, 0.85)
    t:SetPoint(p1, f, p1, 0, 0)
    t:SetPoint(p2, f, p2, 0, 0)
    if w then t:SetWidth(w) else t:SetHeight(h) end
    edges[#edges + 1] = t
  end
  Edge("TOPLEFT", "TOPRIGHT", nil, 2)
  Edge("BOTTOMLEFT", "BOTTOMRIGHT", nil, 2)
  Edge("TOPLEFT", "BOTTOMLEFT", 2, nil)
  Edge("TOPRIGHT", "BOTTOMRIGHT", 2, nil)

  local fill = f:CreateTexture(nil, "ARTWORK")
  fill:SetAllPoints(f)
  fill:SetColorTexture(r, g, b, 0.12)

  local pulse = f:CreateAnimationGroup()
  pulse:SetLooping("BOUNCE")
  local a = pulse:CreateAnimation("Alpha")
  a:SetFromAlpha(1)
  a:SetToAlpha(0.35)
  a:SetDuration(0.6)
  a:SetSmoothing("IN_OUT")

  G.made = (G.made or 0) + 1
  G.parts = G.parts or setmetatable({}, { __mode = "k" })
  G.parts[f] = { hl = hl, edges = edges, fill = fill, pulse = pulse }
  G:Apply(f)
  f:SetScript("OnShow", function(self) G:Apply(self) end)
  return f
end

-- Color and pulse from the settings.
function G:Apply(f)
  local p = self.parts and self.parts[f]
  if not p then return end
  local r, g, b = Color()
  p.hl:SetVertexColor(r, g, b, 1)
  for _, t in ipairs(p.edges) do t:SetColorTexture(r, g, b, 0.85) end
  p.fill:SetColorTexture(r, g, b, 0.12)
  if ns.db and ns.db.glowPulse then
    if not p.pulse:IsPlaying() then p.pulse:Play() end
  else
    p.pulse:Stop()
    f:SetAlpha(1)
  end
end

function G:ApplyAll()
  if not self.parts then return end
  for f in pairs(self.parts) do self:Apply(f) end
end

-- Red tint and a Pass X in the corner: Power Infusion won't stack here.
function G:CreateBlocked(parent, cover)
  local f = CreateFrame("Frame", nil, parent)
  f:SetAllPoints(cover or parent)
  f:EnableMouse(false)
  local tint = f:CreateTexture(nil, "ARTWORK")
  tint:SetAllPoints(f)
  local red = RED_FONT_COLOR or { r = 1, g = 0.1, b = 0.1 }
  tint:SetColorTexture(red.r, red.g, red.b, 0.18)
  local x = f:CreateTexture(nil, "OVERLAY")
  x:SetSize(16, 16)
  x:SetPoint("TOPRIGHT", f, "TOPRIGHT", -2, -2)
  x:SetTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Up")
  return f
end

ns.Listen("SETTINGS_CHANGED", function(key)
  if key == "glowPulse" or key == "glowColor" then G:ApplyAll() end
end)
