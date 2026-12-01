local addonName, ns = ...
local Jukahama = Jukahama

local math_atan2, math_deg = math.atan2, math.deg

-- Lets the player drag Blizzard's day/night indicator (the sun or moon on the minimap's rim,
-- MinimapCluster.DielFrame, which Blizzard_Minimap's Diel.lua builds) round the minimap's rim, as
-- the suite's own rim buttons are dragged (Ctrl snaps it), through the core's
-- MinimapButton:AttachToRim. Exception (approved, CLAUDE.md section 3): this moves one of
-- Blizzard's frames. It adds only the mouse and a drag (Blizzard's frame has neither) and its
-- place. Until first dragged, it keeps the angle Blizzard drew it at. Blizzard anchoring it again
-- (as the minimap's Edit Mode scale changes) is undone by a hook on its SetPoint.
local DayNightButton = {}
ns.DayNightButton = DayNightButton

-- True while this file anchors the button, so its SetPoint hook leaves that alone.
local isPlacing = false
local indicator

-- The button's settings.
local function GetSettings()
  return ns.module.db.dayNightIndicator
end

-- Returns the angle (degrees, counter-clockwise from east) of the button's middle round the
-- minimap's, or nil before either is laid out.
local function GetCurrentAngle()
  local x, y = indicator:GetCenter()
  local centerX, centerY = Minimap:GetCenter()
  if not x or not centerX then
    return nil
  end
  local scale = indicator:GetEffectiveScale() / Minimap:GetEffectiveScale()
  return math_deg(math_atan2(y * scale - centerY, x * scale - centerX))
end

-- Puts the button at its angle on the rim.
local function Place()
  isPlacing = true
  Jukahama.MinimapButton:UpdatePosition(indicator)
  isPlacing = false
end

-- Blizzard anchored the button again: back to its spot on the rim.
local function OnSetPoint()
  if not isPlacing then
    Place()
  end
end

-- Notes that the player placed the button, so its angle is theirs from now on.
local function OnDragStop()
  GetSettings().isPlaced = true
end

-- Makes Blizzard's day/night indicator draggable round the rim, at its saved angle or, until
-- first dragged, at the angle Blizzard drew it at.
function DayNightButton:Enable()
  indicator = MinimapCluster and MinimapCluster.DielFrame
  if not indicator then
    Jukahama:Debug("Misc: the minimap has no day/night indicator")
    return
  end
  indicator:EnableMouse(true)
  local settings = GetSettings()
  if not settings.isPlaced then
    settings.angle = GetCurrentAngle() or settings.angle
  end
  isPlacing = true
  Jukahama.MinimapButton:AttachToRim(indicator, settings, function()
    return settings.isLocked
  end)
  isPlacing = false
  indicator:HookScript("OnDragStop", OnDragStop)
  hooksecurefunc(indicator, "SetPoint", OnSetPoint)
end

-- Puts the indicator at the profile's angle again (after a profile change).
function DayNightButton:ApplySettings()
  if indicator then
    Place()
  end
end

-- Changes one of the indicator's settings (a key of db.dayNightIndicator).
function DayNightButton:SetSetting(key, value)
  GetSettings()[key] = value
end
