local addonName, ns = ...
local Jukahama = Jukahama

local L = Jukahama.L
local Module = ns.module

-- Shows a table control's tooltip: its column's name, and what it does.
local function OnControlEnter(control)
  GameTooltip:SetOwner(control, "ANCHOR_RIGHT")
  GameTooltip_SetTitle(GameTooltip, control.tooltipTitle)
  GameTooltip_AddNormalLine(GameTooltip, control.tooltipText, true)
  GameTooltip:Show()
end

-- Hides a table control's tooltip.
local function OnControlLeave()
  GameTooltip:Hide()
end

-- Gives a table control its tooltip.
local function AttachTooltip(control, title, text)
  control.tooltipTitle, control.tooltipText = title, text
  control:HookScript("OnEnter", OnControlEnter)
  control:HookScript("OnLeave", OnControlLeave)
end

-- Registers the Misc page with the core options window: the minimap icons as one table (each
-- icon's size, lock and Blizzard part to hide in a row), then their additional settings.
function Module:RegisterOptionsPage()
  local Options = Jukahama.Options

  -- Returns a function reading one setting of a feature (a key of db), so its control follows a
  -- profile change; the feature's table is the same one all session.
  local function Get(feature, key)
    return function()
      return self.db[feature][key]
    end
  end

  -- The table's rows: each minimap icon, its art (a file or an atlas), its settings' feature and
  -- the file that applies them, and the Blizzard part it can hide (the setting's key and what to
  -- call it), if any. The day/night indicator is Blizzard's own, so it has no size.
  local function GetIconRows()
    local textures = Jukahama.Style.Textures
    return {
      { name = L["Bags"], icon = textures.BAG_ICON, feature = "bagButton", owner = ns.BagButton,
        hideKey = "hideBlizzardBar", hideText = L["Hides the row of bag slots beside the "
          .. "action bars; the button opens the bags."] },
      { name = L["Menu"], icon = textures.MENU_ICON, feature = "menuButton",
        owner = ns.MenuButton, hideKey = "hideBlizzardBar", hideText = L["Hides the row of "
          .. "menu buttons beside the action bars; the button opens the same windows."] },
      { name = L["Calendar"], icon = textures.CALENDAR_ICON, feature = "calendarButton",
        owner = ns.CalendarButton, hideKey = "hideBlizzardButton", hideText = L["Hides the "
          .. "calendar button Blizzard puts by the minimap; this button opens the same "
          .. "calendar."] },
      { name = L["Markers filter"], icon = textures.TRACKING_ICON, feature = "trackingButton",
        owner = ns.TrackingButton, hideKey = "hideBlizzardButton", hideText = L["Hides "
          .. "Blizzard's minimap markers filter button; this button opens the same menu."] },
      { name = L["Addon drawer"], icon = textures.DRAWER_ICON, feature = "addonDrawer",
        owner = ns.AddonDrawer, hideKey = "hideBlizzardButton", hideText = L["Hides Blizzard's "
          .. "addon compartment by the minimap; the drawer holds its addons too."] },
      { name = L["Day/night"], atlas = Jukahama.Style.Minimap.DAY_NIGHT_ATLAS,
        feature = "dayNightIndicator", owner = ns.DayNightButton, noSize = true },
      -- Blizzard's own parts by the minimap, which can only be hidden.
      { name = L["Coordinates"], feature = "minimapParts", owner = ns.MinimapParts,
        noSize = true, noLock = true, hideKey = "hideCoordinates", hideText = L["Hides "
          .. "Blizzard's coordinates under the minimap."] },
      { name = L["Location and time"], feature = "minimapParts", owner = ns.MinimapParts,
        noSize = true, noLock = true, hideKey = "hideZone", hideText = L["Hides Blizzard's "
          .. "zone name and clock above the minimap."] },
    }
  end

  -- Adds the minimap icons' table: a heading row (Icon, Size, Lock, Hide Blizzard's), then a row
  -- per icon with its art and name, its size slider, its lock box and its Hide Blizzard's box (a
  -- dash where it has nothing to hide, or no size).
  local function AddIconTable(layout)
    local Style = Jukahama.Style
    local metrics = Style.Minimap
    local columns = metrics.OPTIONS_COLUMNS
    local panel = layout.panel
    local rowHeight = Style.Checkbox.SIZE
    local width = Style.Options.TEXT_WIDTH - layout.indent

    -- Writes a cell's text at a column's offset from the row's left.
    local function AddCell(row, offset, fontKey, text)
      local cell = Style:CreateText(row, fontKey)
      cell:SetPoint("LEFT", offset, 0)
      cell:SetText(text)
      return cell
    end

    -- Adds a checkbox at a column, following its setting through profile changes.
    local function AddBox(row, offset, rowInfo, key, title, tooltip)
      local checkbox = Style:CreateCheckbox(row, "")
      checkbox:SetPoint("LEFT", offset, 0)
      checkbox:SetChecked(self.db[rowInfo.feature][key])
      checkbox:SetScript("OnClick", function(box)
        rowInfo.owner:SetSetting(key, box:GetChecked())
      end)
      AttachTooltip(checkbox, title, tooltip)
      panel.refreshers[#panel.refreshers + 1] = function()
        checkbox:SetChecked(self.db[rowInfo.feature][key])
      end
    end

    local header = CreateFrame("Frame", nil, panel)
    header:SetSize(width, rowHeight)
    AddCell(header, 0, "HEADER", L["Icon"])
    AddCell(header, columns.SIZE, "HEADER", L["Size (%)"])
    AddCell(header, columns.LOCK, "HEADER", L["Lock"])
    AddCell(header, columns.HIDE, "HEADER", L["Hide Blizzard's"])
    Options:Place(layout, header, layout.indent, rowHeight)

    for _, rowInfo in ipairs(GetIconRows()) do
      local row = CreateFrame("Frame", nil, panel)
      row:SetSize(width, rowHeight)
      if rowInfo.atlas or rowInfo.icon then
        local icon = row:CreateTexture(nil, "ARTWORK")
        icon:SetSize(metrics.OPTIONS_ICON_SIZE, metrics.OPTIONS_ICON_SIZE)
        icon:SetPoint("LEFT")
        if rowInfo.atlas then
          icon:SetAtlas(rowInfo.atlas)
        else
          icon:SetTexture(rowInfo.icon)
        end
      end
      AddCell(row, metrics.OPTIONS_ICON_SIZE + Style.Layout.SPACING, "BODY", rowInfo.name)
      if rowInfo.noSize then
        AddCell(row, columns.SIZE, "MUTED", "-")
      else
        local feature = rowInfo.feature
        local slider = Style:CreateSlider(row, self.db[feature].scale,
          metrics.MISC_BUTTON_SCALE_MIN, metrics.MISC_BUTTON_SCALE_MAX, function(scale)
            rowInfo.owner:SetSetting("scale", scale)
          end)
        slider:SetWidth(metrics.OPTIONS_SLIDER_WIDTH)
        slider:SetPoint("LEFT", columns.SIZE, 0)
        AttachTooltip(slider, L["Size (%)"],
          L["The button's size, in percent of the minimap's own buttons."])
        panel.refreshers[#panel.refreshers + 1] = function()
          slider:SetValue(self.db[feature].scale)
        end
      end
      if rowInfo.noLock then
        AddCell(row, columns.LOCK, "MUTED", "-")
      else
        AddBox(row, columns.LOCK, rowInfo, "isLocked", L["Lock"],
          L["Stops the icon from being dragged round the minimap's edge."])
      end
      if rowInfo.hideKey then
        AddBox(row, columns.HIDE, rowInfo, rowInfo.hideKey, L["Hide Blizzard's"],
          rowInfo.hideText)
      else
        AddCell(row, columns.HIDE, "MUTED", "-")
      end
      Options:Place(layout, row, layout.indent, rowHeight)
    end
  end

  -- Adds a sub-heading under the current section, in the section heading's font but with no
  -- line, set in as the section's controls are.
  local function AddSubHeading(layout, text)
    local Style = Jukahama.Style
    layout.offset = layout.offset + Style.Options.HEADING_GAP
    local heading = Style:CreateText(layout.panel, "HEADER")
    heading:SetText(text)
    Options:Place(layout, heading, layout.indent, heading:GetStringHeight())
  end

  -- Builds the page the first time it is shown.
  local function BuildPage(panel)
    local layout = Options:CreateLayout(panel)
    Options:AddHeading(layout, L["Misc"], "HEADING")
    Options:AddDescription(layout, L["Small additions round the minimap."])

    -- The icons' spots on the rim are set by dragging them, so they have no control here.
    Options:AddHeading(layout, L["Minimap icons"], "HEADER")
    Options:AddDescription(layout, L["Drag an icon round the minimap's edge to move it (hold "
      .. "Ctrl to snap it)."])
    AddIconTable(layout)

    AddSubHeading(layout, L["Additional settings"])
    Options:AddCheckbox(layout, L["Show the free bag slot count"],
      Get("bagButton", "showFreeSlots"), function(checkbox)
        ns.BagButton:SetSetting("showFreeSlots", checkbox:GetChecked())
      end, L["The number of empty bag slots over the bag button's icon."])
    Options:AddCheckbox(layout, L["Show how full the bags are round the bag button"],
      Get("bagButton", "showFillRing"), function(checkbox)
        ns.BagButton:SetSetting("showFillRing", checkbox:GetChecked())
      end, L["A band inside the bag button's ring fills, green to red, as the bags fill."])
    Options:AddCheckbox(layout, L["Show the calendar invite count"],
      Get("calendarButton", "showCount"), function(checkbox)
        ns.CalendarButton:SetSetting("showCount", checkbox:GetChecked())
      end, L["The number of calendar invites waiting, over the calendar button's icon."])
    Options:AddCheckbox(layout, L["Show the number of addon buttons"],
      Get("addonDrawer", "showCount"), function(checkbox)
        ns.AddonDrawer:SetSetting("showCount", checkbox:GetChecked())
      end, L["How many buttons the drawer holds, over its button's icon."])
    Options:AddCheckbox(layout, L["Zoom the minimap back out"],
      Get("minimapZoom", "autoReset"), function(checkbox)
        ns.MinimapZoom:SetSetting("autoReset", checkbox:GetChecked())
      end, L["After you zoom the minimap in, it zooms back out all the way once the time "
        .. "below has passed."])
    Options:AddSlider(layout, L["Seconds before zooming out"], Get("minimapZoom", "resetSeconds"),
      ns.MinimapZoom.MIN_SECONDS, ns.MinimapZoom.MAX_SECONDS, function(value)
        ns.MinimapZoom:SetSetting("resetSeconds", value)
      end, L["How long the minimap stays zoomed in, counted from your last zoom."])
    local excludeDropdown = Options:AddDropdown(layout, L["Keep out of the drawer"],
      function(_, root)
        local drawer = ns.AddonDrawer
        local names = drawer:GetButtonNames()
        for _, name in ipairs(names) do
          root:CreateCheckbox(drawer:GetDisplayName(name), function(value)
            return self.db.addonDrawer.excluded[value] == true
          end, function(value)
            drawer:SetExcluded(value, not self.db.addonDrawer.excluded[value])
          end, name)
        end
        if #names == 0 then
          root:CreateTitle(L["No addon minimap buttons found"])
        end
      end, L["Ticked buttons stay on the minimap where their addon puts them, instead of in "
        .. "the drawer."])
    excludeDropdown:SetDefaultText(L["Choose buttons"])
    Options:AddButton(layout, L["Reset the drawer's order"], function()
      ns.AddonDrawer:ResetOrder()
    end, L["Puts the buttons in the drawer back in their first order. Drag a button in the "
      .. "open drawer onto another's place to move it."])
  end

  -- The bag button's own icon: the page is mostly the minimap's icons.
  Options:RegisterPage(self.name, L["Misc"], BuildPage, Jukahama.Style.Textures.BAG_ICON)
end
