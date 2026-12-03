local addonName, ns = ...
local Jukahama = Jukahama

-- Zooms the minimap back out all the way a while after the player zoomed it in (its buttons or
-- the mouse wheel, which are Blizzard's own), on its setting. Follows every zoom change with a
-- hooksecurefunc on the minimap's SetZoom; changes nothing else on the minimap.
local MinimapZoom = {}
ns.MinimapZoom = MinimapZoom

-- The reset's wait the options' slider allows, in seconds.
MinimapZoom.MIN_SECONDS = 5
MinimapZoom.MAX_SECONDS = 120

-- Blizzard's widest zoom level.
local ZOOMED_OUT = 0

local resetTimer

-- The zoom's settings.
local function GetSettings()
  return ns.module.db.minimapZoom
end

-- Zooms the minimap out all the way, and sets Blizzard's zoom buttons as its own zoom-out
-- button leaves them there (a zoom set by code does not update them).
local function ResetZoom()
  resetTimer = nil
  Minimap:SetZoom(ZOOMED_OUT)
  Minimap.ZoomIn:Enable()
  Minimap.ZoomOut:Disable()
end

-- The zoom changed: with the setting on and the minimap zoomed in, wait the setting's time from
-- now before zooming back out.
local function OnZoomSet()
  if resetTimer then
    resetTimer:Cancel()
    resetTimer = nil
  end
  local settings = GetSettings()
  if settings.autoReset and Minimap:GetZoom() ~= ZOOMED_OUT then
    resetTimer = C_Timer.NewTimer(settings.resetSeconds, ResetZoom)
  end
end

-- Starts following the minimap's zoom.
function MinimapZoom:Enable()
  hooksecurefunc(Minimap, "SetZoom", OnZoomSet)
  OnZoomSet()
end

-- Applies the settings again (after a profile change).
function MinimapZoom:ApplySettings()
  OnZoomSet()
end

-- Changes one zoom setting (a key of db.minimapZoom) and applies it.
function MinimapZoom:SetSetting(key, value)
  GetSettings()[key] = value
  OnZoomSet()
end
