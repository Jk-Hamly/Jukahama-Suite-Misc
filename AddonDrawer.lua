local addonName, ns = ...
local Jukahama = Jukahama

local L = Jukahama.L

-- A round button on the minimap's rim that opens a drawer holding every other addon's minimap
-- button, taken off the rim. A button is taken when it is a named Button on the minimap whose
-- name starts "LibDBIcon10_" (the shared minimap button library, and addons copying its names)
-- or contains "minimap", and whose global was set by an addon, not by Blizzard's secure code.
-- Only the bag, menu, calendar and markers filter buttons (and the drawer's own) stay on the rim,
-- with any button the player keeps out (the options page's list): a button kept out after it was
-- taken is given back its parent, frame level and anchors as they were. Taken buttons are
-- re-parented to the drawer, put back in their cell whenever their addon anchors them to the
-- minimap again, and cannot be dragged there: dragged in the open drawer, a button follows the
-- cursor and is dropped into another cell, which reorders the drawer (the order is kept in the
-- profile, by button name). In the drawer every button has one look: the size of the suite's
-- round buttons, and the suite's gold ring in place of its own minimap border (given back with
-- the button).
-- The drawer also holds the entries of Blizzard's addon compartment by the minimap
-- (AddonCompartmentFrame.registeredAddons), each as a round button of its own that runs the
-- entry's click and hover handlers, except an entry whose addon's minimap button the drawer
-- already holds; and it can hide Blizzard's compartment, keeping it hidden as Blizzard shows it.
local AddonDrawer = {}
ns.AddonDrawer = AddonDrawer

-- The shared minimap button library, and the message it sends as it makes a button.
local ICON_LIBRARY = "LibDBIcon-1.0"
local ICON_CREATED = "LibDBIcon_IconCreated"
local LIBRARY_PREFIX = "^LibDBIcon10_"
local LAUNCHER_NAME = "Jukahama_AddonDrawerButton"
local NAME_PART = "minimap"

local launcher, panel
-- The taken buttons, in the order they were taken; taken[button] is true for each, and each
-- one's parent, frame level and anchors before, to give back if it is kept out later.
local takenButtons, taken = {}, {}
local before = {}
-- Each shown taken button's cell middle (offsets from the drawer's top left).
local cellX, cellY = {}, {}
-- True while this file anchors a taken button, so its SetPoint hook leaves that alone.
local isPlacing = false
-- The taken button being dragged to a new cell, and the shown buttons in their drawn order.
local draggedButton
local shownButtons = {}
local isLayoutQueued, isScanQueued = false, false
-- The drawer's buttons for Blizzard's addon compartment entries: by entry, and each one's name
-- (the drawer's order and Keep out list use it) -> the entry's text; and the name prefix.
local entryButtons, entryTexts = {}, {}
-- Entry buttons hidden as their addon's minimap button is in the drawer already: button -> true.
local duplicates = {}
local ENTRY_PREFIX = "Jukahama_DrawerEntry_"
-- How long a name must be to match a longer one it is found inside (see IsSameName).
local SAME_NAME_MIN_LENGTH = 5
-- True while this drawer has Blizzard's compartment hidden.
local isCompartmentHidden = false

-- The drawer's settings.
local function GetSettings()
  return ns.module.db.addonDrawer
end

-- True for another addon's minimap button, one the drawer can hold (kept out or not).
local function IsCandidate(frame)
  if frame:GetObjectType() ~= "Button" or frame:IsProtected() then
    return false
  end
  local name = frame:GetName()
  if not name or name == LAUNCHER_NAME or name == ns.BagButton.NAME
      or name == ns.MenuButton.NAME or name == ns.CalendarButton.NAME
      or name == ns.TrackingButton.NAME then
    return false
  end
  if not name:find(LIBRARY_PREFIX) and not name:lower():find(NAME_PART, 1, true) then
    return false
  end
  -- Blizzard's frames get their globals from secure code; an addon's never do.
  return not issecurevariable(name)
end

-- True for a minimap button the drawer should take now: not taken yet, nor kept out.
local function IsAddonButton(frame)
  return not taken[frame] and IsCandidate(frame)
    and not GetSettings().excluded[frame:GetName()]
end

-- Anchors a taken button in its cell, or in the drawer's middle while it has none (hidden).
local function Place(button)
  isPlacing = true
  button:ClearAllPoints()
  if cellX[button] then
    -- Offsets are in the button's own units, which its drawer scale enlarges or shrinks.
    local scale = button:GetScale()
    button:SetPoint("CENTER", panel, "TOPLEFT", cellX[button] / scale, cellY[button] / scale)
  else
    button:SetPoint("CENTER", panel, "CENTER")
  end
  isPlacing = false
end

-- Its addon anchored a taken button again (to the minimap, mostly): put it back in its cell.
local function OnTakenSetPoint(button)
  if taken[button] and not isPlacing then
    Place(button)
  end
end

-- Returns the cursor's place in the drawer, from its top left, in the drawer's units.
local function GetCursorInPanel()
  local x, y = GetCursorPosition()
  local scale = panel:GetEffectiveScale()
  return x / scale - panel:GetLeft(), panel:GetTop() - y / scale
end

-- The line showing where a dragged button will land, made with the drawer.
local dropLine

-- Returns the gap under the cursor a dragged button would drop into, read left to right along
-- the drawer's rows: its place in the drawn order (1 is first), and the line's spot (the gap's
-- top, from the drawer's top left).
local function GetDropGap()
  local metrics = Jukahama.Style.Minimap
  local cell, padding, columns = metrics.DRAWER_CELL_SIZE, metrics.DRAWER_PADDING,
    metrics.DRAWER_COLUMNS
  local x, y = GetCursorInPanel()
  local count = #shownButtons
  local rows = math.max(1, math.ceil(count / columns))
  local row = math.min(math.max(math.floor((y - padding) / cell), 0), rows - 1)
  local inRow = math.max(math.min(columns, count - row * columns), 0)
  local gap = math.min(math.max(math.floor((x - padding) / cell + 0.5), 0), inRow)
  return row * columns + gap + 1, padding + gap * cell, -(padding + row * cell)
end

-- Keeps a dragged button under the cursor, and the line at the gap it would drop into.
local function FollowCursor(button)
  local x, y = GetCursorPosition()
  local scale = button:GetEffectiveScale()
  isPlacing = true
  button:ClearAllPoints()
  button:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / scale, y / scale)
  isPlacing = false
  local _, lineX, lineY = GetDropGap()
  dropLine:ClearAllPoints()
  dropLine:SetPoint("TOP", panel, "TOPLEFT", lineX, lineY)
  dropLine:Show()
end

-- A drag in the drawer must not move the button round the minimap or save a new spot there:
-- instead of the cursor following its addon starts, the button follows the cursor here, to be
-- dropped into another cell.
-- shortcut: an addon that sets OnDragStart again (the library's Refresh, Lock, Unlock) drops
-- this hook, so a drag still saves its new rim spot (the SetPoint hook keeps the button in
-- place); hook those library calls if it matters.
local function OnTakenDragStart(button)
  -- A button given back drags round the minimap as its addon makes it.
  if not taken[button] then
    return
  end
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

-- Drops a dragged button into the gap the line showed, the others moving along to make room,
-- and keeps the new order.
local Layout
local function OnTakenDragStop(button)
  if draggedButton ~= button then
    return
  end
  draggedButton = nil
  button:SetScript("OnUpdate", nil)
  dropLine:Hide()
  local target = GetDropGap()
  for index, shown in ipairs(shownButtons) do
    if shown == button then
      table.remove(shownButtons, index)
      -- The gaps after it move back one as it leaves its place.
      if index < target then
        target = target - 1
      end
      break
    end
  end
  table.insert(shownButtons, math.min(target, #shownButtons + 1), button)
  SaveOrder()
  C_Sound.PlaySound(Jukahama.Style.ClickSounds.ON)
  Layout()
end

-- Shows the number of buttons in the drawer.
local function UpdateCount(count)
  launcher.countText:SetText(count)
end

-- Sorts the taken buttons in the saved order; buttons not in it yet follow, by name (A to Z, so
-- left to right along the rows).
local function SortTaken()
  local rank = {}
  for index, name in ipairs(ns.module.db.addonDrawer.order) do
    rank[name] = index
  end
  local names = {}
  for _, button in ipairs(takenButtons) do
    names[button] = AddonDrawer:GetDisplayName(button:GetName()):lower()
  end
  table.sort(takenButtons, function(a, b)
    local rankA, rankB = rank[a:GetName()], rank[b:GetName()]
    if rankA and rankB then
      return rankA < rankB
    elseif rankA or rankB then
      return rankA ~= nil
    end
    if names[a] ~= names[b] then
      return names[a] < names[b]
    end
    return a:GetName() < b:GetName()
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

-- Each taken button from another addon -> the suite's ring drawn over it in the drawer.
local rings = {}

-- True for the suite's own ring buttons (Style:CreateMinimapRingButton), which have the ring
-- already: the core's options button, the drawer's compartment entries.
local function IsSuiteRingButton(button)
  return button.art ~= nil and button.glow ~= nil and button.icon ~= nil
end

-- Gives a taken button the drawer's one look, noting what it changes to give it back: the
-- suite's ring buttons their own size; another addon's its body at that size (scaled), its
-- minimap border hidden (Blizzard's tracking border, which the shared library and most addons
-- use) and the suite's gold ring drawn over it instead.
local function UnifyLook(button)
  local Style = Jukahama.Style
  local saved = before[button]
  saved.scale = button:GetScale()
  if IsSuiteRingButton(button) then
    button:SetScale(1)
    return
  end
  local width = button:GetWidth()
  if width and width > 0 then
    button:SetScale(Style.RingButton.SIZE / width)
  end
  saved.hidden = saved.hidden or {}
  for _, region in ipairs({ button:GetRegions() }) do
    if region:IsObjectType("Texture") and region:GetTextureFileID() == Style.Textures.MINIMAP_BORDER
        and region:IsShown() then
      region:Hide()
      saved.hidden[#saved.hidden + 1] = region
    end
  end
  local ring = rings[button]
  if not ring then
    ring = button:CreateTexture(nil, "OVERLAY")
    ring:SetTexture(Style.RingButton.RING_FILE)
    ring:SetTexCoord(unpack(Style.RingButton.RING_TEXCOORD))
    ring:SetPoint("CENTER")
    rings[button] = ring
  end
  -- In the button's own units: drawn at the ring's size once the button is scaled.
  local ringSize = (width and width > 0 and width or Style.RingButton.SIZE)
    * Style.RingButton.RING_SIZE / Style.RingButton.SIZE
  ring:SetSize(ringSize, ringSize)
  ring:Show()
end

-- Gives a button back its own look: its scale, its border, and no ring of the suite's.
local function RestoreLook(button)
  local saved = before[button]
  if saved.scale then
    button:SetScale(saved.scale)
  end
  for _, region in ipairs(saved.hidden or {}) do
    region:Show()
  end
  saved.hidden = nil
  if rings[button] then
    rings[button]:Hide()
  end
end

-- Moves another addon's minimap button into the drawer, noting where it was. Its hooks are set
-- once: a button given back and taken again keeps them.
local function Take(button)
  local points = {}
  for index = 1, button:GetNumPoints() do
    points[index] = { button:GetPoint(index) }
  end
  before[button] = { parent = button:GetParent(), level = button:GetFrameLevel(),
    points = points, isHooked = before[button] and before[button].isHooked }
  taken[button] = true
  takenButtons[#takenButtons + 1] = button
  button:SetParent(panel)
  -- Above the drawer's backdrop, as the library's buttons (fixed at this level) already are.
  button:SetFrameLevel(Jukahama.Style.Minimap.FRAME_LEVEL)
  UnifyLook(button)
  if not before[button].isHooked then
    before[button].isHooked = true
    hooksecurefunc(button, "SetPoint", OnTakenSetPoint)
    button:HookScript("OnDragStart", OnTakenDragStart)
    button:HookScript("OnDragStop", OnTakenDragStop)
    -- Its addon showing or hiding it, even while the drawer is closed (when OnShow and OnHide do
    -- not fire), changes the drawer's cells and count.
    hooksecurefunc(button, "Show", QueueLayout)
    hooksecurefunc(button, "Hide", QueueLayout)
    hooksecurefunc(button, "SetShown", QueueLayout)
  end
  Jukahama:Debug(("Misc: the addon drawer took %s"):format(button:GetName()))
end

-- Gives a taken button back to the minimap: its parent, frame level and anchors as they were.
local function GiveBack(button)
  taken[button] = nil
  cellX[button], cellY[button] = nil, nil
  for index, other in ipairs(takenButtons) do
    if other == button then
      table.remove(takenButtons, index)
      break
    end
  end
  local saved = before[button]
  RestoreLook(button)
  button:SetParent(saved.parent)
  button:SetFrameLevel(saved.level)
  button:ClearAllPoints()
  for _, point in ipairs(saved.points) do
    button:SetPoint(unpack(point))
  end
  Jukahama:Debug(("Misc: the addon drawer gave back %s"):format(button:GetName()))
end

-- Returns a compartment entry's text without its colour and link codes, for names and matching.
local function GetEntryText(entry)
  return C_StringUtil.StripHyperlinks(tostring(entry.text or "")):gsub("|c%x%x%x%x%x%x%x%x", "")
    :gsub("|r", "")
end

-- Returns a name for matching: lower case letters and digits only.
local function Squash(text)
  return (text:lower():gsub("[^%w]", ""))
end

-- True when two squashed names are one addon's: the same, or one holding the other (an addon's
-- minimap button and its compartment entry are often named a little apart: GearQuest and
-- GearQuestForever). Short names must match whole, as they are found inside others by chance.
local function IsSameName(a, b)
  if a == b then
    return true
  end
  local shorter, longer = a, b
  if #a > #b then
    shorter, longer = b, a
  end
  return #shorter >= SAME_NAME_MIN_LENGTH and longer:find(shorter, 1, true) ~= nil
end

-- Returns a minimap button's icon file, or nil: the shared library's icon, else the button's
-- first artwork texture.
local function GetButtonIconFile(button)
  local icon = button.icon
  if not (icon and icon.GetTextureFileID) then
    icon = nil
    for _, region in ipairs({ button:GetRegions() }) do
      if region:IsObjectType("Texture") and region:GetDrawLayer() == "ARTWORK" then
        icon = region
        break
      end
    end
  end
  return icon and icon:GetTextureFileID()
end

-- A texture never shown, which turns a compartment entry's icon path into its file to compare.
local iconProbe

-- Returns a compartment entry's icon file, or nil (none, or an atlas).
local function GetEntryIconFile(entry)
  local icon = entry.icon
  if not icon or (type(icon) == "string" and C_Texture.GetAtlasInfo(icon)) then
    return nil
  end
  iconProbe = iconProbe or panel:CreateTexture()
  iconProbe:SetTexture(icon)
  return iconProbe:GetTextureFileID()
end

-- True when the drawer already holds another addon's minimap button for the same addon as a
-- compartment entry: one by the same name (see IsSameName), or one showing the same icon.
local function HasMinimapButtonFor(entry, text)
  local squashed = Squash(text)
  local iconFile = GetEntryIconFile(entry)
  for _, button in ipairs(takenButtons) do
    if not entryTexts[button:GetName()] then
      if IsSameName(Squash(button:GetName():gsub(LIBRARY_PREFIX, "")), squashed)
          or (iconFile and GetButtonIconFile(button) == iconFile) then
        return true
      end
    end
  end
  return false
end

-- Runs a compartment entry's click, as Blizzard's compartment menu does (its button's name as
-- the menu's input).
local function OnEntryClick(button, mouseButton)
  local entry = button.entry
  if entry.func then
    entry.func(entry, { buttonName = mouseButton }, button)
  end
end

-- Runs a compartment entry's hover handler, or names it in a tooltip when it has none.
local function OnEntryEnter(button)
  if button.entry.funcOnEnter then
    button.entry.funcOnEnter(button)
    return
  end
  GameTooltip:SetOwner(button, "ANCHOR_LEFT")
  GameTooltip:SetText(button.entry.text)
  GameTooltip:Show()
end

-- Runs a compartment entry's leave handler, or hides its tooltip.
local function OnEntryLeave(button)
  if button.entry.funcOnLeave then
    button.entry.funcOnLeave(button)
  elseif GameTooltip:IsOwned(button) then
    GameTooltip:Hide()
  end
end

-- Returns a name for a compartment entry's button, from its text, unique among the frames.
local function MakeEntryName(text)
  local base = ENTRY_PREFIX .. text:gsub("[^%w]", "")
  local name, index = base, 1
  while _G[name] do
    index = index + 1
    name = base .. index
  end
  return name
end

-- Makes the drawer's button for a compartment entry: a round minimap button with the entry's
-- icon (an atlas or a file, as the compartment takes either), in the drawer, dragged in it as
-- the other buttons are.
local function CreateEntryButton(entry, text)
  local Style = Jukahama.Style
  local name = MakeEntryName(text)
  local button = Style:CreateMinimapButton(name, nil)
  local icon = entry.icon
  if icon and C_Texture.GetAtlasInfo(icon) then
    button.icon:SetAtlas(icon)
  else
    button.icon:SetTexture(icon or Style.Textures.SUITE_ICON)
    button.icon:SetTexCoord(unpack(Style.Minimap.ICON_TEXCOORD))
  end
  button.entry = entry
  button:SetParent(panel)
  button:SetFrameLevel(Style.Minimap.FRAME_LEVEL)
  button:RegisterForClicks("AnyUp")
  button:RegisterForDrag("LeftButton")
  button:SetScript("OnClick", OnEntryClick)
  -- Hooked: the round button shows its hover glow from these scripts too.
  button:HookScript("OnEnter", OnEntryEnter)
  button:HookScript("OnLeave", OnEntryLeave)
  button:SetScript("OnDragStart", OnTakenDragStart)
  button:SetScript("OnDragStop", OnTakenDragStop)
  entryTexts[name] = text
  taken[button] = true
  takenButtons[#takenButtons + 1] = button
  entryButtons[entry] = button
  return button
end

-- Holds every entry of Blizzard's addon compartment in the drawer, but those it holds another
-- addon's minimap button for (hidden as that button turns up) and those the player keeps out.
local function TakeCompartmentEntries()
  local entries = AddonCompartmentFrame and AddonCompartmentFrame.registeredAddons
  if not entries then
    return
  end
  local excluded = GetSettings().excluded
  for _, entry in ipairs(entries) do
    local text = GetEntryText(entry)
    local button = entryButtons[entry]
    -- Asked every scan: an addon's minimap button may come after its compartment entry.
    local isDuplicate = text == "" or HasMinimapButtonFor(entry, text)
    if not isDuplicate then
      button = button or CreateEntryButton(entry, text)
    end
    if button then
      duplicates[button] = isDuplicate or nil
      button:SetShown(not isDuplicate and not excluded[button:GetName()])
    end
  end
end

-- Takes every addon minimap button on the minimap not taken yet, and the compartment's entries.
local function Scan()
  isScanQueued = false
  local found = false
  for _, frame in ipairs({ Minimap:GetChildren() }) do
    if IsAddonButton(frame) then
      Take(frame)
      found = true
    end
  end
  TakeCompartmentEntries()
  Layout()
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

-- Hides Blizzard's addon compartment while the setting asks for it, or lets Blizzard show it
-- again (it shows itself while any addon is in it).
local function ApplyCompartmentShown()
  if not AddonCompartmentFrame then
    return
  end
  isCompartmentHidden = GetSettings().hideBlizzardButton
  if isCompartmentHidden then
    AddonCompartmentFrame:Hide()
  else
    AddonCompartmentFrame:UpdateDisplay()
  end
end

-- Blizzard showed or updated its compartment: hide it again, and hold any new entries.
local function OnCompartmentUpdated()
  if GetSettings().hideBlizzardButton then
    AddonCompartmentFrame:Hide()
  end
  QueueScan()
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
  -- Above the buttons, so it shows in the narrow gaps between their rings.
  local metrics = Style.Minimap
  local lineHolder = CreateFrame("Frame", nil, panel)
  lineHolder:SetAllPoints()
  lineHolder:SetFrameLevel(metrics.FRAME_LEVEL + metrics.DRAWER_DROP_LINE_LEVEL)
  dropLine = lineHolder:CreateTexture(nil, "OVERLAY")
  dropLine:SetColorTexture(unpack(metrics.DRAWER_DROP_LINE_COLOR))
  dropLine:SetSize(metrics.DRAWER_DROP_LINE_WIDTH, metrics.DRAWER_CELL_SIZE)
  dropLine:Hide()
  panel:HookScript("OnHide", function()
    dropLine:Hide()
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
  if AddonCompartmentFrame then
    hooksecurefunc(AddonCompartmentFrame, "UpdateDisplay", OnCompartmentUpdated)
    AddonCompartmentFrame:HookScript("OnShow", OnCompartmentUpdated)
    if GetSettings().hideBlizzardButton then
      ApplyCompartmentShown()
    end
  end
end

-- Gives back the taken buttons now kept out, and takes those no longer kept out.
local function ApplyExcluded()
  local excluded = GetSettings().excluded
  for index = #takenButtons, 1, -1 do
    local button = takenButtons[index]
    if excluded[button:GetName()] and not entryTexts[button:GetName()] then
      GiveBack(button)
    end
  end
  Scan()
  Layout()
end

-- Applies every setting of the drawer again (after a profile change): its button's place and
-- size on the rim, its count, the buttons kept out and the order of the others.
function AddonDrawer:ApplySettings()
  ns.RimButton:ApplyScale(launcher)
  ApplyCountShown()
  ApplyExcluded()
  if GetSettings().hideBlizzardButton or isCompartmentHidden then
    ApplyCompartmentShown()
  end
end

-- Returns the names of every addon minimap button the drawer can hold (taken or kept out),
-- sorted, for the options page's list.
function AddonDrawer:GetButtonNames()
  local names = {}
  for _, button in ipairs(takenButtons) do
    if not duplicates[button] then
      names[#names + 1] = button:GetName()
    end
  end
  for _, frame in ipairs({ Minimap:GetChildren() }) do
    if not taken[frame] and IsCandidate(frame) then
      names[#names + 1] = frame:GetName()
    end
  end
  table.sort(names)
  return names
end

-- Returns a button's name as the options page lists it: without the shared library's prefix,
-- and a compartment entry's as its own text.
function AddonDrawer:GetDisplayName(name)
  return entryTexts[name] or (name:gsub(LIBRARY_PREFIX, ""))
end

-- Keeps a button (by name) out of the drawer, on the minimap, or lets the drawer take it again.
function AddonDrawer:SetExcluded(name, isExcluded)
  GetSettings().excluded[name] = isExcluded or nil
  ApplyExcluded()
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
  elseif key == "hideBlizzardButton" then
    ApplyCompartmentShown()
  end
end
