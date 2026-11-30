local addonName, ns = ...
local Jukahama = Jukahama

local L = Jukahama.L
local Module = ns.module

-- Registers the Misc page with the core options window: a section per feature.
function Module:RegisterOptionsPage()
  local Options = Jukahama.Options

  -- Returns a function reading one setting of a feature (a key of db), so its control follows a
  -- profile change; the feature's table is the same one all session.
  local function Get(feature, key)
    return function()
      return self.db[feature][key]
    end
  end

  -- Builds the page the first time it is shown.
  local function BuildPage(panel)
    local layout = Options:CreateLayout(panel)
    Options:AddHeading(layout, L["Misc"], "HEADING")
    Options:AddDescription(layout, L["Small additions round the minimap. Drag either button "
      .. "round the minimap's edge to move it."])
    -- The buttons' spots on the rim are set by dragging them, so they have no control here.
    Options:AddHeading(layout, L["Bag button"], "HEADER")
    Options:AddDescription(layout, L["A round button on the minimap's edge that opens every "
      .. "bag."])
    Options:AddCheckbox(layout, L["Show the free slot count"], Get("bagButton", "showFreeSlots"),
      function(checkbox)
        ns.BagButton:SetSetting("showFreeSlots", checkbox:GetChecked())
      end, L["The number of empty bag slots over the button's icon."])
    Options:AddCheckbox(layout, L["Show how full the bags are round the button"],
      Get("bagButton", "showFillRing"), function(checkbox)
        ns.BagButton:SetSetting("showFillRing", checkbox:GetChecked())
      end, L["A band inside the button's ring fills, green to red, as the bags fill."])
    local metrics = Jukahama.Style.Minimap
    Options:AddSlider(layout, L["Size (%)"], Get("bagButton", "scale"),
      metrics.MISC_BUTTON_SCALE_MIN, metrics.MISC_BUTTON_SCALE_MAX, function(scale)
        ns.BagButton:SetSetting("scale", scale)
      end, L["The button's size, in percent of the minimap's own buttons."])
    Options:AddCheckbox(layout, L["Hide Blizzard's bag bar"], Get("bagButton", "hideBlizzardBar"),
      function(checkbox)
        ns.BagButton:SetSetting("hideBlizzardBar", checkbox:GetChecked())
      end, L["Hides the row of bag slots beside the action bars; the button opens the bags."])
    Options:AddCheckbox(layout, L["Lock its position on the minimap"],
      Get("bagButton", "isLocked"), function(checkbox)
        ns.BagButton:SetSetting("isLocked", checkbox:GetChecked())
      end, L["Stops the button from being dragged."])

    Options:AddHeading(layout, L["Addon drawer"], "HEADER")
    Options:AddDescription(layout, L["One button on the minimap's edge that opens a drawer "
      .. "holding every addon's minimap button."])
    Options:AddCheckbox(layout, L["Show the number of addon buttons"],
      Get("addonDrawer", "showCount"), function(checkbox)
        ns.AddonDrawer:SetSetting("showCount", checkbox:GetChecked())
      end, L["How many buttons the drawer holds, over its button's icon."])
    Options:AddSlider(layout, L["Size (%)"], Get("addonDrawer", "scale"),
      metrics.MISC_BUTTON_SCALE_MIN, metrics.MISC_BUTTON_SCALE_MAX, function(scale)
        ns.AddonDrawer:SetSetting("scale", scale)
      end, L["The button's size, in percent of the minimap's own buttons."])
    Options:AddCheckbox(layout, L["Lock its position on the minimap"],
      Get("addonDrawer", "isLocked"), function(checkbox)
        ns.AddonDrawer:SetSetting("isLocked", checkbox:GetChecked())
      end, L["Stops the button from being dragged."])
    Options:AddButton(layout, L["Reset the drawer's order"], function()
      ns.AddonDrawer:ResetOrder()
    end, L["Puts the buttons in the drawer back in their first order. Drag a button in the "
      .. "open drawer onto another's place to move it."])
  end

  -- The bag button's own icon: the page is mostly the bag button's.
  Options:RegisterPage(self.name, L["Misc"], BuildPage, Jukahama.Style.Textures.BAG_ICON)
end
