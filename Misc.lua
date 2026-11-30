local addonName, ns = ...
local Jukahama = Jukahama

local Style = Jukahama.Style

-- Small changes that fit no other module (CLAUDE.md section 3 exception), each with its own
-- settings table and switched on this module's options page.
local Module = Jukahama:RegisterModule("Misc", {
  defaults = {
    enabled = true,
    -- The round bag button on the minimap's rim, standing in for Blizzard's bag bar.
    bagButton = {
      -- Where it sits on the rim (degrees, counter-clockwise from east); set by dragging it.
      angle = Style.Minimap.BAG_DEFAULT_ANGLE,
      -- Its size, in percent.
      scale = Style.Minimap.MISC_BUTTON_SCALE,
      showFreeSlots = true,
      -- A ring round the button that fills, green to red, as the bags fill.
      showFillRing = true,
      hideBlizzardBar = true,
      isLocked = false,
    },
    -- The round button on the minimap's rim opening a drawer of other addons' minimap buttons.
    addonDrawer = {
      angle = Style.Minimap.DRAWER_DEFAULT_ANGLE,
      scale = Style.Minimap.MISC_BUTTON_SCALE,
      -- Shows how many buttons the drawer holds.
      showCount = true,
      isLocked = false,
      -- The buttons' order in the drawer, by name, set by dragging them there; others follow.
      order = {},
    },
  },
})
ns.module = Module

-- Registers the options page; nothing is built before login.
function Module:OnInitialize()
  -- Always on, with no switch (CLAUDE.md section 7 exception): each feature has its own.
  self.db.enabled = true
  self:RegisterOptionsPage()
end

-- Builds each feature.
function Module:OnEnable()
  ns.BagButton:Enable()
  ns.AddonDrawer:Enable()
end

-- Re-applies every feature's settings after the profile changed.
function Module:OnProfileChanged()
  self.db.enabled = true
  if self.isEnabled then
    ns.BagButton:ApplySettings()
    ns.AddonDrawer:ApplySettings()
  end
end
