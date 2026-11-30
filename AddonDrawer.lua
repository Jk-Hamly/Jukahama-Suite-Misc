local addonName, ns = ...
local Jukahama = Jukahama

local L = Jukahama.L

-- A round button on the minimap's rim that opens a drawer holding every other addon's minimap
-- button, taken off the rim. A button is taken when it is a named Button on the minimap whose
-- name starts "LibDBIcon10_" (the shared minimap button library, and addons copying its names)
-- or contains "minimap", and whose global was set by an addon, not by Blizzard's secure code.
-- Only the bag button (and the drawer's own) stays on the rim. Taken buttons are re-parented to
-- the drawer, put back in their cell whenever their addon anchors them to the minimap again, and
-- cannot be dragged there: dragged in the open drawer, a button follows the cursor and is dropped
-- into another cell, which reorders the drawer (the order is kept in the profile, by button name).
local AddonDrawer = {}
ns.AddonDrawer = AddonDrawer

-- The shared minimap button library, and the message it sends as it makes a button.
local ICON_LIBRARY = "LibDBIcon-1.0"
local ICON_CREATED = "LibDBIcon_IconCreated"
local LIBRARY_PREFIX = "^LibDBIcon10_"
local LAUNCHER_NAME = "Jukahama_AddonDrawerButton"
local NAME_PART = "minimap"

local launcher, panel
-- The taken buttons, in the order they were taken; taken[button] is true for each.
local takenButtons, taken = {}, {}
-- Each shown taken button's cell middle (offsets from the drawer's top left).
local cellX, cellY = {}, {}
-- True while this file anchors a taken button, so its SetPoint hook leaves that alone.
local isPlacing = false
-- The taken button being dragged to a new cell, and the shown buttons in their drawn order.
local draggedButton
local shownButtons = {}
local isLayoutQueued, isScanQueued = false, false

-- The drawer's settings.
local function GetSettings()
  return ns.module.db.addonDrawer
end

-- True for another addon's minimap button that the drawer should hold.
local function IsAddonButton(frame)
  if taken[frame] or frame:GetObjectType() ~= "Button" or frame:IsProtected() then
    return false
  end
  local name = frame:GetName()
  if not name or name == LAUNCHER_NAME or name == ns.BagButton.NAME then
    return false
  end
  if not name:find(LIBRARY_PREFIX) and not name:lower():find(NAME_PART, 1, true) then
    return false
  end
  -- Blizzard's frames get their globals from secure code; an addon's never do.
  return not issecurevariable(name)
end

-- Anchors a taken button in its cell, or in the drawer's middle while it has none (hidden).
local function Place(button)
  isPlacing = true
  button:ClearAllPoints()
  if cellX[button] then
    button:SetPoint("CENTER", panel, "TOPLEFT", cellX[button], cellY[button])
  else
    button:SetPoint("CENTER", panel, "CENTER")
  end
  isPlacing = false
end

-- Its addon anchored a taken button again (to the minimap, mostly): put it back in its cell.
local function OnTakenSetPoint(button)
  if not isPlacing then
    Place(button)
  end
end

-- Returns the cursor's place in the drawer, from its top left, in the drawer's units.
local function GetCursorInPanel()
  local x, y = GetCursorPosition()
  local scale = panel:GetEffectiveScale()
  return x / scale - panel:GetLeft(), panel:GetTop() - y / scale
end

-- Keeps a dragged button under the cursor.
local function FollowCursor(button)
  local x, y = GetCursorPosition()
  local scale = button:GetEffectiveScale()
  isPlacing = true
  button:ClearAllPoints()
  button:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / scale, y / scale)
  isPlacing = false
end

-- A drag in the drawer must not move the button round the minimap or save a new spot there:
-- instead of the cursor following its addon starts, the button follows the cursor here, to be
-- dropped into another cell.
-- shortcut: an addon that sets OnDragStart again (the library's Refresh, Lock, Unlock) drops
-- this hook, so a drag still saves its new rim spot (the SetPoint hook keeps the button in
-- place); hook those library calls if it matters.
local function OnTakenDragStart(button)
  button:SetScript("OnUpdate", nil)
  if panel:IsShown() and cellX[button] then
    draggedButton = button
    button:SetScript("OnUpdate", FollowCursor)
  end
end

-- Saves the drawer's order (every taken button's name, in drawn order then the hidden ones).
local function SaveOrder()
  local order = ns.module.db.addonDrawer.order
  wipe(order)
  for _, button in ipairs(shownButtons) do
    order[#order + 1] = button:GetName()
  end
  for _, button in ipairs(takenButtons) do
    if not cellX[button] then
      order[#order + 1] = button:GetName()
    end
  end
end

-- Drops a dragged button into the cell under the cursor, the others moving along to make room,
-- and keeps the new order.
local Layout
local function OnTakenDragStop(button)
  if draggedButton ~= button then
    return
  end
  draggedButton = nil
  button:SetScript("OnUpdate", nil)
  local metrics = Jukahama.Style.Minimap
  local cell, padding, columns = metrics.DRAWER_CELL_SIZE, metrics.DRAWER_PADDING,
    metrics.DRAWER_COLUMNS
  local x, y = GetCursorInPanel()
  local column = math.min(math.max(math.floor((x - padding) / cell), 0), columns - 1)
  local row = math.max(math.floor((y - padding) / cell), 0)
  local target = math.min(row * columns + column + 1, #shownButtons)
  for index, shown in ipairs(shownButtons) do
    if shown == button then
      table.remove(shownButtons, index)
      break
    end
  end
  table.insert(shownButtons, target, button)
  SaveOrder()
  C_Sound.PlaySound(Jukahama.Style.ClickSounds.ON)
  Layout()
end

-- Shows the number of buttons in the drawer.
local function UpdateCount(count)
  launcher.countText:SetText(count)
end

-- Sorts the taken buttons in the saved order; buttons not in it yet follow, as they were taken.
local function SortTaken()
  local rank = {}
  for index, name in ipairs(ns.module.db.addonDrawer.order) do
    rank[name] = index
  end
  local takenAt = {}
  for index, button in ipairs(takenButtons) do
    takenAt[button] = index
  end
  table.sort(takenButtons, function(a, b)
    local rankA, rankB = rank[a:GetName()], rank[b:GetName()]
    if rankA and rankB then
      return rankA < rankB
    elseif rankA or rankB then
      return rankA ~= nil
    end
    return takenAt[a] < takenAt[b]
  end)
end

-- Lays out the shown taken buttons in rows, in the saved order, sizes the drawer to fit, and
-- counts them. A button being dragged keeps following the cursor.
function Layout()
  isLayoutQueued = false
  local metrics = Jukahama.Style.Minimap
  local cell, padding, columns = metrics.DRAWER_CELL_SIZE, metrics.DRAWER_PADDING,
    metrics.DRAWER_COLUMNS
  SortTaken()
  wipe(shownButtons)
  local count = 0
  for _, button in ipairs(takenButtons) do
    if button:IsShown() then
      local column, row = count % columns, math.floor(count / columns)
      cellX[button] = padding + (column + 0.5) * cell
      cellY[button] = -(padding + (row + 0.5) * cell)
      count = count + 1
      shownButtons[count] = button
    else
      cellX[button], cellY[button] = nil, nil
    end
    if button ~= draggedButton then
      Place(button)
    end
  end
  local rows = math.max(1, math.ceil(count / columns))
  panel:SetSize(padding * 2 + math.max(1, math.min(count, columns)) * cell,
    padding * 2 + rows * cell)
  UpdateCount(count)
end

-- Lays the drawer out on the next frame, once for a burst of buttons showing or hiding.
local function QueueLayout()
  if not isLayoutQueued then
    isLayoutQueued = true
    C_Timer.After(0, Layout)
  end
end

-- Moves another addon's minimap button into the drawer.
local function Take(button)
  taken[button] = true
  takenButtons[#takenButtons + 1] = button
  button:SetParent(panel)
  -- Above the drawer's backdrop, as the library's buttons (fixed at this level) already are.
  button:SetFrameLevel(Jukahama.Style.Minimap.FRAME_LEVEL)
  hooksecurefunc(button, "SetPoint", OnTakenSetPoint)
  button:HookScript("OnDragStart", OnTakenDragStart)
  button:HookScript("OnDragStop", OnTakenDragStop)
  -- Its addon showing or hiding it, even while the drawer is closed (when OnShow and OnHide do
  -- not fire), changes the drawer's cells and count.
  hooksecurefunc(button, "Show", QueueLayout)
  hooksecurefunc(button, "Hide", QueueLayout)
  hooksecurefunc(button, "SetShown", QueueLayout)
  Jukahama:Debug(("Misc: the addon drawer took %s"):format(button:GetName()))
end

-- Takes every addon minimap button on the minimap not taken yet.
local function Scan()
  isScanQueued = false
  local found = false
  for _, frame in ipairs({ Minimap:GetChildren() }) do
    if IsAddonButton(frame) then
      Take(frame)
      found = true
    end
  end
  if found then
    Layout()
  end
end

-- Scans on the next frame: a library button is announced before its addon has finished it.
local function QueueScan()
  if not isScanQueued then
    isScanQueued = true
    C_Timer.After(0, Scan)
  end
end

-- Opens the drawer beside the launcher, towards the middle of the screen, so it stays on it.
local function OpenDrawer()
  Scan()
  Layout()
  local x, y = launcher:GetCenter()
  local scale = launcher:GetEffectiveScale() / UIParent:GetEffectiveScale()
  local screenX, screenY = UIParent:GetCenter()
  local vertical = y * scale > screenY and "TOP" or "BOTTOM"
  local isRight = x * scale > screenX
  panel:ClearAllPoints()
  panel:SetPoint(vertical .. (isRight and "RIGHT" or "LEFT"), launcher,
    vertical .. (isRight and "LEFT" or "RIGHT"))
  panel:Show()
end

-- Opens or closes the drawer.
local function OnClick()
  local Style = Jukahama.Style
  if panel:IsShown() then
    panel:Hide()
    PlaySound(Style.ClickSounds.OFF)
  else
    OpenDrawer()
    PlaySound(Style.ClickSounds.ON)
  end
end

-- Shows the launcher's tooltip: how many buttons the drawer holds, and what clicking and
-- dragging do.
local function OnEnter(self)
  local count = 0
  for _, button in ipairs(takenButtons) do
    if button:IsShown() then
      count = count + 1
    end
  end
  GameTooltip:SetOwner(self, "ANCHOR_LEFT")
  GameTooltip_SetTitle(GameTooltip, L["Addon buttons"])
  GameTooltip:AddLine(L["%d addon buttons"]:format(count))
  GameTooltip_AddInstructionLine(GameTooltip, L["Click to open or close the drawer."])
  ns.RimButton:AddMoveLine(self)
  GameTooltip:Show()
end

-- Hides the launcher's tooltip.
local function OnLeave()
  GameTooltip:Hide()
end

-- Shows or hides the count of buttons in the drawer.
local function ApplyCountShown()
  launcher.countText:SetShown(GetSettings().showCount)
end

-- Builds the launcher and the drawer, takes the buttons already on the minimap, and watches
-- for more.
function AddonDrawer:Enable()
  local Style = Jukahama.Style
  launcher = ns.RimButton:Create(LAUNCHER_NAME, Style.Textures.DRAWER_ICON, GetSettings())
  launcher:SetScript("OnClick", OnClick)
  launcher:SetScript("OnEnter", OnEnter)
  launcher:SetScript("OnLeave", OnLeave)
  ApplyCountShown()

  -- Not parented to the launcher, so its size setting leaves the addons' buttons alone. In the
  -- minimap buttons' strata, below the level the library's buttons are fixed at, so they draw
  -- over it.
  panel = CreateFrame("Frame", nil, UIParent, Style.Templates.FLOATING_PANEL)
  panel:SetFrameStrata(Style.Minimap.STRATA)
  panel:SetFrameLevel(Style.Minimap.DRAWER_FRAME_LEVEL)
  panel:EnableMouse(true)
  panel:Hide()
  -- Left open with the pointer away, it closes by itself.
  Style:AutoClose(panel, launcher)
  -- Closed during a drag: the button stops following the cursor and goes back to its cell.
  panel:HookScript("OnHide", function()
    if draggedButton then
      draggedButton:SetScript("OnUpdate", nil)
      draggedButton = nil
      Layout()
    end
  end)

  Scan()
  Layout()
  ns.module:RegisterEvent("PLAYER_ENTERING_WORLD", QueueScan)
  local library = LibStub and LibStub(ICON_LIBRARY, true)
  if library then
    library.RegisterCallback(AddonDrawer, ICON_CREATED, QueueScan)
  end
end

-- Applies every setting of the drawer again (after a profile change): its button's place and
-- size on the rim, its count, and the order of the buttons in it.
function AddonDrawer:ApplySettings()
  ns.RimButton:ApplyScale(launcher)
  ApplyCountShown()
  Layout()
end

-- Puts the drawer back in the order its buttons were taken.
function AddonDrawer:ResetOrder()
  wipe(GetSettings().order)
  Layout()
end

-- Changes one of the drawer's settings (a key of db.addonDrawer) and applies it.
function AddonDrawer:SetSetting(key, value)
  GetSettings()[key] = value
  if key == "showCount" then
    ApplyCountShown()
  elseif key == "scale" then
    ns.RimButton:ApplyScale(launcher)
  end
end
