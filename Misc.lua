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
    -- The round button on the minimap's rim opening a menu of Blizzard's micro buttons,
    -- standing in for Blizzard's menu bar.
    menuButton = {
      angle = Style.Minimap.MENU_DEFAULT_ANGLE,
      scale = Style.Minimap.MISC_BUTTON_SCALE,
      hideBlizzardBar = true,
      isLocked = false,
    },
    -- The round button on the minimap's rim opening the calendar.
    calendarButton = {
      angle = Style.Minimap.CALENDAR_DEFAULT_ANGLE,
      scale = Style.Minimap.MISC_BUTTON_SCALE,
      hideBlizzardButton = true,
      -- Shows how many calendar invites wait for an answer.
      showCount = true,
      isLocked = false,
    },
    -- The round button on the minimap's rim opening the minimap markers filter.
    trackingButton = {
      angle = Style.Minimap.TRACKING_DEFAULT_ANGLE,
      scale = Style.Minimap.MISC_BUTTON_SCALE,
      hideBlizzardButton = true,
      isLocked = false,
    },
    -- Parts of Blizzard's minimap the player can hide: the coordinates under it, and the zone
    -- name and clock above it.
    minimapParts = {
      hideCoordinates = false,
      hideZone = false,
    },
    -- Zooms the minimap back out all the way this many seconds after it was zoomed in.
    minimapZoom = {
      autoReset = false,
      resetSeconds = 15,
    },
    -- Blizzard's day/night indicator (the sun or moon on the minimap's rim), dragged round the
    -- rim: its angle, whether the player has placed it yet (until then it keeps Blizzard's spot),
    -- and whether it is locked.
    dayNightIndicator = {
      angle = Style.Minimap.DAY_NIGHT_DEFAULT_ANGLE,
      isPlaced = false,
      isLocked = false,
    },
    -- The round button on the minimap's rim opening a drawer of other addons' minimap buttons.
    addonDrawer = {
      angle = Style.Minimap.DRAWER_DEFAULT_ANGLE,
      scale = Style.Minimap.MISC_BUTTON_SCALE,
      -- Shows how many buttons the drawer holds.
      showCount = true,
      -- Hides Blizzard's addon compartment by the minimap, whose entries the drawer holds too.
      hideBlizzardButton = true,
      isLocked = false,
      -- The buttons' order in the drawer, by name, set by dragging them there; others follow.
      order = {},
      -- Buttons kept out of the drawer, on the minimap as their addon placed them: name -> true.
      excluded = {},
    },
  },
})
ns.module = Module

-- Registers the options page; nothing is built before login.
function Module:OnInitialize()
  -- Always on, with no switch (CLAUDE.md section 7): each feature has its own.
  self.db.enabled = true
  self:RegisterOptionsPage()
end

-- Builds each feature.
function Module:OnEnable()
  ns.BagButton:Enable()
  ns.MenuButton:Enable()
  ns.CalendarButton:Enable()
  ns.TrackingButton:Enable()
  ns.DayNightButton:Enable()
  ns.MinimapParts:Enable()
  ns.MinimapZoom:Enable()
  ns.AddonDrawer:Enable()
end

-- Re-applies every feature's settings after the profile changed.
function Module:OnProfileChanged()
  self.db.enabled = true
  if self.isEnabled then
    ns.BagButton:ApplySettings()
    ns.MenuButton:ApplySettings()
    ns.CalendarButton:ApplySettings()
    ns.TrackingButton:ApplySettings()
    ns.DayNightButton:ApplySettings()
    ns.MinimapParts:ApplySettings()
    ns.MinimapZoom:ApplySettings()
    ns.AddonDrawer:ApplySettings()
  end
end
