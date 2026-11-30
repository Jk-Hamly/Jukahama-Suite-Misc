local addonName, ns = ...
local Jukahama = Jukahama

local L = Jukahama.L

-- A round bag button on the minimap's rim that opens and closes every bag, with the number of
-- free bag slots on it, standing in for Blizzard's bag bar (BagsBar), which it can hide.
local BagButton = {}
ns.BagButton = BagButton
-- Its frame name; the addon drawer leaves the button with this name on the rim.
BagButton.NAME = "Jukahama_BagButton"

local button
-- True while this button has Blizzard's bag bar hidden.
local isBarHidden = false

-- The bag button's settings.
local function GetSettings()
  return ns.module.db.bagButton
end

-- Returns the free and total slots of the player's general bags (the backpack and equipped
-- bags); quivers, ammo pouches and other special bags hold only their own kind, so they are left
-- out.
local function CountSlots()
  local free, total = 0, 0
  for bag = Enum.BagIndex.Backpack, NUM_BAG_SLOTS do
    local bagFree, bagFamily = C_Container.GetContainerNumFreeSlots(bag)
    if bagFamily == 0 then
      free = free + bagFree
      total = total + C_Container.GetContainerNumSlots(bag)
    end
  end
  return free, total
end

-- Colours the ring from green (empty) through yellow to red (full).
local function SetFillColor(fullness)
  local r = math.min(1, fullness * 2)
  local g = math.min(1, (1 - fullness) * 2)
  button.fill:SetSwipeColor(r, g, 0, Jukahama.Style.Minimap.BAG_FILL_ALPHA)
end

-- Shows the free slot count and how full the bags are, whichever is switched on.
local function UpdateBags()
  local settings = GetSettings()
  local free, total = CountSlots()
  if settings.showFreeSlots then
    button.countText:SetText(free)
  end
  if settings.showFillRing then
    local fullness = total > 0 and (total - free) / total or 0
    SetFillColor(fullness)
    -- A cooldown's swipe covers the part still to run, so the part run is what stays clear.
    CooldownFrame_SetDisplayAsPercentage(button.fill, 1 - fullness)
  end
end

-- Shows or hides the free slot count and the fill ring, following the bags only while either
-- shows.
local function ApplyBagDisplays()
  local settings = GetSettings()
  button.countText:SetShown(settings.showFreeSlots)
  button.fill:SetShown(settings.showFillRing)
  if settings.showFreeSlots or settings.showFillRing then
    ns.module:RegisterEvent("BAG_UPDATE_DELAYED", UpdateBags)
    UpdateBags()
  else
    ns.module:UnregisterEvent("BAG_UPDATE_DELAYED")
  end
end


-- Hides Blizzard's bag bar while the setting asks for it; otherwise shows it where Blizzard
-- would (with mouse and keyboard, not in the gamepad UI, as MainActionBar.lua does).
local function ApplyBarShown()
  if InCombatLockdown() and BagsBar:IsProtected() then
    Jukahama.Combat:Queue(ApplyBarShown)
    return
  end
  isBarHidden = GetSettings().hideBlizzardBar
  BagsBar:SetShown(not isBarHidden and not InputUtil.IsGamepadUIEnabled())
end

-- Blizzard showed its bag bar again (switching to mouse and keyboard, say): hide it once more.
local function OnBarShow()
  if GetSettings().hideBlizzardBar then
    ApplyBarShown()
  end
end

-- Opens or closes every bag, through Blizzard's own toggle so bag addons see it.
local function OnClick()
  ToggleAllBags()
end

-- Shows the button's tooltip: the free slots, and what clicking and dragging do.
local function OnEnter(self)
  GameTooltip:SetOwner(self, "ANCHOR_LEFT")
  GameTooltip_SetTitle(GameTooltip, L["Bags"])
  local free, total = CountSlots()
  GameTooltip:AddLine(L["%d of %d bag slots free"]:format(free, total))
  GameTooltip_AddInstructionLine(GameTooltip, L["Click to open or close your bags."])
  ns.RimButton:AddMoveLine(self)
  GameTooltip:Show()
end

-- Hides the button's tooltip.
local function OnLeave()
  GameTooltip:Hide()
end

-- Builds the button on the minimap's rim and applies its settings.
function BagButton:Enable()
  local Style = Jukahama.Style
  button = ns.RimButton:Create(BagButton.NAME, Style.Textures.BAG_ICON, GetSettings(),
    true)
  button:SetScript("OnClick", OnClick)
  button:SetScript("OnEnter", OnEnter)
  button:SetScript("OnLeave", OnLeave)
  ApplyBagDisplays()

  BagsBar:HookScript("OnShow", OnBarShow)
  -- Left alone unless asked to hide: Blizzard decides when it shows.
  if GetSettings().hideBlizzardBar then
    ApplyBarShown()
  end
end

-- Applies every setting of the button again (after a profile change): its place and size on the
-- rim, what it shows, and Blizzard's bag bar.
function BagButton:ApplySettings()
  ns.RimButton:ApplyScale(button)
  ApplyBagDisplays()
  -- Blizzard's bar is left to Blizzard unless this button hides it, or hid it until now.
  if GetSettings().hideBlizzardBar or isBarHidden then
    ApplyBarShown()
  end
end

-- Changes one of the button's settings (a key of db.bagButton) and applies it.
function BagButton:SetSetting(key, value)
  GetSettings()[key] = value
  if key == "showFreeSlots" or key == "showFillRing" then
    ApplyBagDisplays()
  elseif key == "scale" then
    ns.RimButton:ApplyScale(button)
  elseif key == "hideBlizzardBar" then
    ApplyBarShown()
  end
end
