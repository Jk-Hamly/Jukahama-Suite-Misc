local addonName, ns = ...
local Jukahama = Jukahama

local L = Jukahama.L

-- A round button on the minimap's rim opening Blizzard's minimap markers filter (its tracking
-- menu: what the minimap marks), the same menu Blizzard's own filter button opens, beside this
-- button: Blizzard's dropdown (MinimapCluster.Tracking.Button) builds it, and this button opens
-- what it built, leaving Blizzard's dropdown as it was. It can hide Blizzard's filter button
-- (MinimapCluster.Tracking), which it stands in for, never moving it. The addon drawer leaves it
-- on the rim.
local TrackingButton = {}
ns.TrackingButton = TrackingButton
TrackingButton.NAME = "Jukahama_TrackingButton"

local button
-- The menu this button opened, while open.
local menu
-- True while this button has Blizzard's filter button hidden.
local isBlizzardHidden = false

-- The button's settings.
local function GetSettings()
  return ns.module.db.trackingButton
end

-- Returns Blizzard's filter dropdown, which builds the menu, or nil.
local function GetBlizzardDropdown()
  local tracking = MinimapCluster and MinimapCluster.Tracking
  return tracking and tracking.Button
end

-- Hides Blizzard's filter button while the setting asks for it, or shows it again.
local function ApplyBlizzardShown()
  local tracking = MinimapCluster and MinimapCluster.Tracking
  if not tracking then
    return
  end
  isBlizzardHidden = GetSettings().hideBlizzardButton
  tracking:SetShown(not isBlizzardHidden)
end

-- Blizzard showed its filter button again: hide it once more.
local function OnBlizzardShow(tracking)
  if GetSettings().hideBlizzardButton then
    tracking:Hide()
  end
end

-- Forgets the menu as it closes.
local function OnMenuClosed()
  menu = nil
end

-- Opens Blizzard's filter menu beside the button, towards the middle of the screen, or closes it.
local function OnClick(self)
  if menu then
    menu:Close()
    menu = nil
    return
  end
  local dropdown = GetBlizzardDropdown()
  if not dropdown then
    Jukahama:Debug("Misc: the minimap has no markers filter")
    return
  end
  -- Built afresh each time, as Blizzard's own button does.
  dropdown:GenerateMenu()
  if not dropdown.menuDescription then
    Jukahama:Debug("Misc: the markers filter has no menu (tracking may be off in this game)")
    return
  end
  local x, y = self:GetCenter()
  local scale = self:GetEffectiveScale() / UIParent:GetEffectiveScale()
  local screenX, screenY = UIParent:GetCenter()
  local vertical = y * scale > screenY and "TOP" or "BOTTOM"
  local isRight = x * scale > screenX
  local anchor = AnchorUtil.CreateAnchor(vertical .. (isRight and "RIGHT" or "LEFT"), self,
    vertical .. (isRight and "LEFT" or "RIGHT"))
  menu = Menu.GetManager():OpenMenu(self, dropdown.menuDescription, anchor)
  if menu then
    menu:SetClosedCallback(OnMenuClosed)
  end
end

-- Shows the button's tooltip: what clicking and dragging do.
local function OnEnter(self)
  GameTooltip:SetOwner(self, "ANCHOR_LEFT")
  GameTooltip_SetTitle(GameTooltip, L["Minimap markers"])
  GameTooltip_AddInstructionLine(GameTooltip, L["Click to choose what the minimap marks."])
  ns.RimButton:AddMoveLine(self)
  GameTooltip:Show()
end

-- Hides the button's tooltip.
local function OnLeave()
  GameTooltip:Hide()
end

-- Builds the button on the minimap's rim and applies its settings.
function TrackingButton:Enable()
  button = ns.RimButton:Create(TrackingButton.NAME, Jukahama.Style.Textures.TRACKING_ICON,
    GetSettings())
  button:SetScript("OnClick", OnClick)
  button:SetScript("OnEnter", OnEnter)
  button:SetScript("OnLeave", OnLeave)
  local tracking = MinimapCluster and MinimapCluster.Tracking
  if tracking then
    tracking:HookScript("OnShow", OnBlizzardShow)
    -- Left alone unless asked to hide: Blizzard decides when it shows.
    if GetSettings().hideBlizzardButton then
      ApplyBlizzardShown()
    end
  end
end

-- Applies the button's settings again (after a profile change): its place and size on the rim,
-- and Blizzard's filter button.
function TrackingButton:ApplySettings()
  ns.RimButton:ApplyScale(button)
  if GetSettings().hideBlizzardButton or isBlizzardHidden then
    ApplyBlizzardShown()
  end
end

-- Changes one of the button's settings (a key of db.trackingButton) and applies it.
function TrackingButton:SetSetting(key, value)
  GetSettings()[key] = value
  if key == "scale" then
    ns.RimButton:ApplyScale(button)
  elseif key == "hideBlizzardButton" then
    ApplyBlizzardShown()
  end
end
