local addonName, ns = ...
local Jukahama = Jukahama

local L = Jukahama.L

-- The round buttons Misc puts on the minimap's rim (the bag button, the addon drawer): each sized
-- from its settings' scale, dragged round the rim unless its settings lock it, with a number over
-- its icon. Their settings tables hold angle, scale (percent) and isLocked.
local RimButton = {}
ns.RimButton = RimButton

-- Button -> its settings.
local settingsByButton = {}

-- Creates a rim button (Style:CreateMinimapRingButton) with an icon (file ID or atlas), placed
-- and sized from settings; hasFill gives it button.fill, a band inside its ring. Its number is
-- button.countText, which the feature fills and shows.
function RimButton:Create(name, icon, settings, hasFill)
  local Style = Jukahama.Style
  local button = Style:CreateMinimapRingButton(name, icon, hasFill)
  button:RegisterForClicks("LeftButtonUp")
  settingsByButton[button] = settings
  Jukahama.MinimapButton:AttachToRim(button, settings, function()
    return settings.isLocked
  end)
  local countText = button.art:CreateFontString(nil, "OVERLAY", Style.Fonts.COUNT)
  countText:SetPoint("CENTER", 0, Style.Minimap.FREE_SLOTS_OFFSET_Y)
  button.countText = countText
  self:ApplyScale(button)
  return button
end

-- Sizes a rim button from its settings, keeping it on the rim.
function RimButton:ApplyScale(button)
  button:SetScale(settingsByButton[button].scale / 100)
  Jukahama.MinimapButton:UpdatePosition(button)
end

-- Adds the tooltip's last line: how to move the button, unless it is locked.
function RimButton:AddMoveLine(button)
  if not settingsByButton[button].isLocked then
    GameTooltip_AddInstructionLine(GameTooltip, L["Drag to move this button (Ctrl snaps it)."])
  end
end
