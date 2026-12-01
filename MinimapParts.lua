local addonName, ns = ...
local Jukahama = Jukahama

-- Hides parts of Blizzard's minimap the player does not want, each on its own setting: the
-- player's coordinates under the minimap (MinimapCluster.MinimapContainer.PlayerCoords, which
-- Blizzard's own setting shows), and the zone name and clock above it
-- (MinimapCluster.ZoneTextButton and TimeManagerClockButton). With the zone name hidden, the
-- minimap's box in Blizzard's HUD Edit Mode (MinimapCluster.Selection, which Blizzard itself
-- re-anchors for several systems) fits the minimap while Edit Mode is open, instead of the room
-- the hidden parts kept; it is given back the cluster's size as Edit Mode closes. (The markers
-- filter is the markers filter button's to hide, TrackingButton.lua.) A part hidden stays hidden
-- as Blizzard shows it again; one no longer hidden is left to Blizzard, which decides when it
-- shows. None of them is ever moved.
local MinimapParts = {}
ns.MinimapParts = MinimapParts

-- Each setting (a key of db.minimapParts) -> the function returning the frames it hides (nil
-- for one the game has not made yet: the clock comes with Blizzard's time manager).
local PARTS = {
  hideCoordinates = function()
    local container = MinimapCluster and MinimapCluster.MinimapContainer
    return container and container.PlayerCoords
  end,
  hideZone = function()
    return MinimapCluster and MinimapCluster.ZoneTextButton, TimeManagerClockButton
  end,
}

-- Each frame hooked already (so each is hooked once) -> the setting that hides it; kept here,
-- never written on Blizzard's frames.
local partKeys = {}
-- Settings that hid their part until now (so turning one off shows the part again).
local wasHidden = {}

-- The parts' settings.
local function GetSettings()
  return ns.module.db.minimapParts
end

-- A part Blizzard showed again: hide it once more while its setting asks for it.
local function OnPartShow(frame)
  if GetSettings()[partKeys[frame]] then
    frame:Hide()
  end
end

-- Hides one setting's frames while it asks for it, or shows them again once it stops asking.
local function ApplyPart(key)
  local isHidden = GetSettings()[key]
  if not isHidden and not wasHidden[key] then
    return
  end
  for _, frame in ipairs({ PARTS[key]() }) do
    if frame then
      if not partKeys[frame] then
        partKeys[frame] = key
        frame:HookScript("OnShow", OnPartShow)
      end
      frame:SetShown(not isHidden)
    end
  end
  wasHidden[key] = isHidden
end

-- True while Blizzard's HUD Edit Mode is open.
local isEditMode = false

-- Fits the minimap's Edit Mode box to the minimap (and its border) while Edit Mode is open and
-- the zone name is hidden, else gives it the whole cluster as Blizzard has it.
local function FitEditModeBox()
  local selection = MinimapCluster and MinimapCluster.Selection
  if not selection then
    return
  end
  selection:ClearAllPoints()
  if isEditMode and GetSettings().hideZone then
    local pad = Jukahama.Style.Minimap.EDIT_MODE_BOX_PAD
    selection:SetPoint("TOPLEFT", Minimap, "TOPLEFT", -pad, pad)
    selection:SetPoint("BOTTOMRIGHT", Minimap, "BOTTOMRIGHT", pad, -pad)
  else
    selection:SetAllPoints(MinimapCluster)
  end
end

-- Follows Blizzard's Edit Mode opening and closing.
local function OnEditModeEnter()
  isEditMode = true
  FitEditModeBox()
end

local function OnEditModeExit()
  isEditMode = false
  FitEditModeBox()
end

-- Applies every part's setting.
local function ApplyAll()
  for key in pairs(PARTS) do
    ApplyPart(key)
  end
  if isEditMode then
    FitEditModeBox()
  end
end

-- Applies the parts' settings now and as the world loads (when the clock exists).
function MinimapParts:Enable()
  ApplyAll()
  -- Its own owner on the core bus: the module's world event is the addon drawer's.
  Jukahama.Events:Register(MinimapParts, "PLAYER_ENTERING_WORLD", ApplyAll)
  EventRegistry:RegisterCallback("EditMode.Enter", OnEditModeEnter, MinimapParts)
  EventRegistry:RegisterCallback("EditMode.Exit", OnEditModeExit, MinimapParts)
end

-- Applies every part's setting again (after a profile change).
function MinimapParts:ApplySettings()
  ApplyAll()
end

-- Changes one part's setting (a key of db.minimapParts) and applies it.
function MinimapParts:SetSetting(key, value)
  GetSettings()[key] = value
  ApplyPart(key)
  if isEditMode then
    FitEditModeBox()
  end
end
