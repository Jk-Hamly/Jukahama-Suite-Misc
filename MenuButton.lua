local addonName, ns = ...
local Jukahama = Jukahama

local L = Jukahama.L

-- A round button on the minimap's rim standing in for Blizzard's menu bar (MicroMenu, its row of
-- micro buttons): clicked, it opens a menu with a row per micro button (character, professions,
-- talents, achievements, quest log, guild, group finder, collections, adventure guide, Legacy,
-- game menu), each with its own icon and name. A row is a secure button that clicks Blizzard's
-- own micro button (SecureActionButtonTemplate, type "click"), so each window opens through
-- Blizzard's code, as from the bar. Secure rows make the menu a protected frame: it cannot open
-- or close in combat, so it closes as combat starts and does not open during it. The button can
-- hide Blizzard's bar (only its buttons, MicroMenu; its container stays, as the action bars are
-- anchored to it). A whole ring inside the button shows the player's latency by its colour
-- (Style.Minimap.MENU_PING_COLORS), as Blizzard's game menu button does; as it turns red, the
-- button pulses red for a while (Style.Minimap.MENU_PING_ALERT_SECONDS); /juka pingtest shows
-- it. While the bar is hidden, Blizzard's help tips pointing at a micro button ("You have unspent
-- talent points", new collections...) point at this button instead (CLAUDE.md section 3 exception):
-- a hooksecurefunc on HelpTip's Show and on each such tip's AnchorAndRotate anchors it here,
-- through the tip's own methods; nothing else on it changes. The addon drawer leaves this button
-- on the rim.
local MenuButton = {}
ns.MenuButton = MenuButton
MenuButton.NAME = "Jukahama_MenuButton"

-- Blizzard's micro buttons, in the bar's order (Blizzard's own list in Forever's
-- ActionButtonUtilOverrides.lua, without the social toast, which is not on the bar).
local MICRO_BUTTONS = {
  "CharacterMicroButton",
  "ProfessionMicroButton",
  "PlayerSpellsMicroButton",
  "AchievementMicroButton",
  "QuestLogMicroButton",
  "GuildMicroButton",
  "LFDMicroButton",
  "CollectionsMicroButton",
  "EJMicroButton",
  "LegacyMicroButton",
  "MainMenuMicroButton",
}

local launcher, panel
local rows = {}
-- The red pulse over the button, its animation, the timer ending it, and whether the latency was
-- red at the last check (a pulse starts only as it turns red).
local alert, alertPulse, alertTimer
local wasHigh = false
-- True while /juka pingtest shows the red pulse: the latency checks wait until it ends.
local isTesting = false
local UpdatePing
-- True while this button has Blizzard's bar hidden.
local isBarHidden = false
-- Blizzard's micro buttons (frame -> true), the help tips hooked already (pooled, so each is
-- hooked once), and whether a tip is being anchored here (its own hook then leaves it).
local microButtons = {}
local hookedTips = {}
local isAnchoringTip = false

-- The button's settings.
local function GetSettings()
  return ns.module.db.menuButton
end

-- Returns the player's latency in ms: the higher of home and world, as Blizzard's menu shows.
local function GetLatency()
  local _, _, latencyHome, latencyWorld = GetNetStats()
  return math.max(latencyHome or 0, latencyWorld or 0)
end

-- Ends the red pulse; after a test, the ring takes the real latency's colour again.
local function StopAlert()
  alertTimer = nil
  alertPulse:Stop()
  alert:Hide()
  if isTesting then
    isTesting = false
    UpdatePing()
  end
end

-- Pulses the button red for MENU_PING_ALERT_SECONDS.
local function StartAlert()
  if alertTimer then
    alertTimer:Cancel()
  end
  alert:Show()
  alertPulse:Play()
  alertTimer = C_Timer.NewTimer(Jukahama.Style.Minimap.MENU_PING_ALERT_SECONDS, StopAlert)
end

-- Makes the red pulse as the map's search pulse looks (MapWindow.lua's place pulse): the map's
-- player ring art, tinted red, shrinking onto the button's ring from a few times its size,
-- fading in, and fading out as it lands; then nothing until the next second.
local function CreateAlert()
  local Style = Jukahama.Style
  local map, metrics = Style.Map, Style.Minimap
  -- On a frame of its own above the minimap's pieces (its day/night indicator), which the
  -- pulse, a few times the button's size, passes over.
  local holder = CreateFrame("Frame", nil, launcher)
  holder:SetAllPoints()
  holder:SetFrameStrata(metrics.MENU_PING_PULSE_STRATA)
  holder:SetFrameLevel(metrics.MENU_PING_PULSE_LEVEL)
  alert = holder:CreateTexture(nil, "OVERLAY")
  alert:SetTexture(Style.Textures.MINIMAP_FRAME)
  alert:SetTexCoord(unpack(map.PLAYER_FINDER_TEXCOORD))
  alert:SetSize(Style.RingButton.RING_SIZE, Style.RingButton.RING_SIZE)
  alert:SetPoint("CENTER")
  alert:SetVertexColor(unpack(metrics.MENU_PING_HIGH_COLOR))
  alert:SetAlpha(0)
  alert:Hide()
  alertPulse = alert:CreateAnimationGroup()
  alertPulse:SetLooping("REPEAT")
  local seconds = map.PLAYER_PULSE_SECONDS
  local fadeOutSeconds = seconds * map.PLACE_PULSE_FADE_OUT
  local shrink = alertPulse:CreateAnimation("Scale")
  shrink:SetScaleFrom(map.PLAYER_PULSE_START_SCALE, map.PLAYER_PULSE_START_SCALE)
  shrink:SetScaleTo(1, 1)
  shrink:SetDuration(seconds)
  shrink:SetSmoothing("OUT")
  local fadeIn = alertPulse:CreateAnimation("Alpha")
  fadeIn:SetFromAlpha(0)
  fadeIn:SetToAlpha(1)
  fadeIn:SetDuration(seconds - fadeOutSeconds)
  local fadeOut = alertPulse:CreateAnimation("Alpha")
  fadeOut:SetFromAlpha(1)
  fadeOut:SetToAlpha(0)
  fadeOut:SetDuration(fadeOutSeconds)
  fadeOut:SetStartDelay(seconds - fadeOutSeconds)
  -- Unseen for the rest of the second, so a pulse starts every MENU_PING_PULSE_EVERY seconds.
  local rest = alertPulse:CreateAnimation("Alpha")
  rest:SetFromAlpha(0)
  rest:SetToAlpha(0)
  rest:SetStartDelay(seconds)
  rest:SetDuration(metrics.MENU_PING_PULSE_EVERY - seconds)
end

-- Colours the ring by the player's latency, and pulses the button as it turns red.
function UpdatePing()
  if isTesting then
    return
  end
  local metrics = Jukahama.Style.Minimap
  local latency = GetLatency()
  local color = metrics.MENU_PING_HIGH_COLOR
  for _, range in ipairs(metrics.MENU_PING_COLORS) do
    if latency <= range[1] then
      color = range[2]
      break
    end
  end
  launcher.fill:SetSwipeColor(color[1], color[2], color[3], metrics.BAG_FILL_ALPHA)
  local isHigh = color == metrics.MENU_PING_HIGH_COLOR
  if isHigh and not wasHigh then
    StartAlert()
  elseif not isHigh and alertTimer then
    alertTimer:Cancel()
    StopAlert()
  end
  wasHigh = isHigh
end

-- /juka pingtest: shows the ring and pulse as a red latency would, for the pulse's length.
local function TestAlert()
  local color = Jukahama.Style.Minimap.MENU_PING_HIGH_COLOR
  isTesting = true
  launcher.fill:SetSwipeColor(color[1], color[2], color[3], Jukahama.Style.Minimap.BAG_FILL_ALPHA)
  StartAlert()
  Jukahama:Print(L["Showing the menu button's red latency pulse."])
  -- Says where the pulse draws against the minimap's day/night indicator, which it must cover.
  local holder = alert:GetParent()
  local indicator = MinimapCluster and MinimapCluster.DielFrame
  Jukahama:Debug(("Misc: ping pulse at %s %d; day/night indicator at %s %d"):format(
    holder:GetFrameStrata(), holder:GetFrameLevel(),
    indicator and indicator:GetFrameStrata() or "none",
    indicator and indicator:GetFrameLevel() or 0))
end

-- Hides Blizzard's micro buttons while the setting asks for it, or shows them again.
local function ApplyBarShown()
  if InCombatLockdown() and MicroMenu:IsProtected() then
    Jukahama.Combat:Queue(ApplyBarShown)
    return
  end
  isBarHidden = GetSettings().hideBlizzardBar
  MicroMenu:SetShown(not isBarHidden)
end

-- Blizzard showed its micro buttons again (leaving a vehicle, say): hide them once more.
local function OnBarShow()
  if GetSettings().hideBlizzardBar then
    ApplyBarShown()
  end
end

-- Fills the rows from Blizzard's micro buttons as they are now (shown, enabled, named) and lays
-- out the shown ones down the menu, sizing it to fit. Only out of combat (secure rows).
local function LayOutRows()
  local metrics = Jukahama.Style.Minimap
  local count = 0
  for _, row in ipairs(rows) do
    local micro = row.micro
    local isShown = micro:IsShown()
    row:SetShown(isShown)
    if isShown then
      count = count + 1
      row:ClearAllPoints()
      row:SetPoint("TOPLEFT", metrics.MENU_PADDING,
        -(metrics.MENU_PADDING + (count - 1) * metrics.MENU_ROW_HEIGHT))
      row:SetPoint("RIGHT", -metrics.MENU_PADDING, 0)
      row.label:SetText(micro.tooltipText or micro:GetName())
      local normal = micro:GetNormalTexture()
      local atlas = normal and normal:GetAtlas()
      row.icon:SetShown(atlas ~= nil)
      if atlas then
        row.icon:SetAtlas(atlas)
      end
      local isEnabled = micro:IsEnabled()
      row:SetEnabled(isEnabled)
      row:SetAlpha(isEnabled and 1 or metrics.MENU_DISABLED_ALPHA)
    end
  end
  panel:SetSize(metrics.MENU_WIDTH, metrics.MENU_PADDING * 2 + count * metrics.MENU_ROW_HEIGHT)
end

-- Closes the menu, unless combat has it locked.
local function CloseMenu()
  if panel:IsShown() and not InCombatLockdown() then
    panel:Hide()
  end
end

-- Combat is starting: the menu closes while it still can.
local function OnCombatStart()
  if panel and panel:IsShown() then
    panel:Hide()
  end
end

-- Opens the menu beside the button, towards the middle of the screen, so it stays on it.
local function OpenMenu()
  LayOutRows()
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

-- Points a help tip aimed at a hidden micro button at this button instead: its arrow on the
-- button's side facing the middle of the screen, as the menu opens. Runs after each of the tip's
-- own anchorings (Blizzard's re-anchors it every frame while it shows).
local function AnchorTip(tip)
  if isAnchoringTip or not isBarHidden or not microButtons[tip.relativeRegion] then
    return
  end
  isAnchoringTip = true
  local x, y = launcher:GetCenter()
  local scale = launcher:GetEffectiveScale() / UIParent:GetEffectiveScale()
  local screenX, screenY = UIParent:GetCenter()
  -- Below the button in the screen's top half, above it in the bottom half; reaching left from
  -- it on the right of the screen, right from it on the left.
  local point = y * scale > screenY and HelpTip.Point.BottomEdgeCenter
    or HelpTip.Point.TopEdgeCenter
  local alignment = x * scale > screenX and HelpTip.Alignment.Right or HelpTip.Alignment.Left
  tip:AnchorAndRotate(point, alignment)
  -- The tip anchors to its target; keep its point and offsets, on this button.
  local anchor, _, relativePoint, offsetX, offsetY = tip:GetPoint(1)
  tip:ClearAllPoints()
  tip:SetPoint(anchor, launcher, relativePoint, offsetX, offsetY)
  isAnchoringTip = false
end

-- A help tip showed: one aimed at a micro button is hooked (once) and pointed here.
local function OnHelpTipShown(_, _, info)
  for tip in HelpTip.framePool:EnumerateActive() do
    if tip.info == info and microButtons[tip.relativeRegion] then
      if not hookedTips[tip] then
        hookedTips[tip] = true
        hooksecurefunc(tip, "AnchorAndRotate", AnchorTip)
      end
      AnchorTip(tip)
    end
  end
end

-- Opens or closes the menu; in combat it stays as it is (its rows are secure).
local function OnClick()
  local Style = Jukahama.Style
  if InCombatLockdown() or not panel then
    Jukahama:Debug("Misc: the menu cannot open in combat")
    return
  end
  if panel:IsShown() then
    panel:Hide()
    PlaySound(Style.ClickSounds.OFF)
  else
    OpenMenu()
    PlaySound(Style.ClickSounds.ON)
  end
end

-- Shows the button's tooltip: what clicking and dragging do, and that combat locks the menu.
local function OnEnter(self)
  GameTooltip:SetOwner(self, "ANCHOR_LEFT")
  GameTooltip_SetTitle(GameTooltip, L["Menu"])
  local _, _, latencyHome, latencyWorld = GetNetStats()
  GameTooltip:AddLine(MAINMENUBAR_LATENCY_LABEL:format(latencyHome, latencyWorld), 1, 1, 1)
  if InCombatLockdown() then
    GameTooltip:AddLine(L["Not available in combat."], RED_FONT_COLOR:GetRGB())
  else
    GameTooltip_AddInstructionLine(GameTooltip, L["Click to open or close the menu."])
  end
  ns.RimButton:AddMoveLine(self)
  GameTooltip:Show()
end

-- Hides the button's tooltip.
local function OnLeave()
  GameTooltip:Hide()
end

-- Makes the menu's row for one micro button: a secure button clicking it, with its icon and
-- name, and a band under the pointer. A row picked closes the menu.
local function CreateRow(micro)
  local Style = Jukahama.Style
  local metrics = Style.Minimap
  local row = CreateFrame("Button", nil, panel, "SecureActionButtonTemplate")
  row:SetHeight(metrics.MENU_ROW_HEIGHT)
  row:SetAttribute("type", "click")
  row:SetAttribute("clickbutton", micro)
  -- Down and up both: the secure action runs on the one the game's key-down setting picks.
  row:RegisterForClicks("AnyUp", "AnyDown")
  row.micro = micro
  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.icon:SetSize(metrics.MENU_ICON_SIZE[1], metrics.MENU_ICON_SIZE[2])
  row.icon:SetPoint("LEFT")
  row.label = Style:CreateText(row, "BODY")
  row.label:SetPoint("LEFT", metrics.MENU_ICON_SIZE[1] + Style.Layout.SPACING, 0)
  row.label:SetPoint("RIGHT")
  row.label:SetWordWrap(false)
  Style:SetUpRowHighlight(row)
  row:HookScript("PostClick", CloseMenu)
  return row
end

-- Builds the menu and its secure rows, which cannot be made in combat (a reload during one):
-- then it waits for combat to end.
local function CreateMenu()
  local Style = Jukahama.Style
  panel = CreateFrame("Frame", nil, UIParent, Style.Templates.FLOATING_PANEL)
  panel:SetFrameStrata(Style.Minimap.STRATA)
  panel:SetFrameLevel(Style.Minimap.DRAWER_FRAME_LEVEL)
  panel:EnableMouse(true)
  panel:Hide()
  -- Left open with the pointer away, it closes by itself (never in combat: it closed already).
  Style:AutoClose(panel, launcher)
  for _, name in ipairs(MICRO_BUTTONS) do
    local micro = _G[name]
    if micro then
      rows[#rows + 1] = CreateRow(micro)
    else
      Jukahama:Debug(("Misc: the menu has no %s"):format(name))
    end
  end
  ns.module:RegisterEvent("PLAYER_REGEN_DISABLED", OnCombatStart)
end

-- Builds the button on the minimap's rim, its menu, and applies its settings.
function MenuButton:Enable()
  local Style = Jukahama.Style
  launcher = ns.RimButton:Create(MenuButton.NAME, Style.Textures.MENU_ICON, GetSettings(), true)
  -- Always whole: a swipe with nothing run yet covers the full circle.
  CooldownFrame_SetDisplayAsPercentage(launcher.fill, 0)
  launcher.fill:Show()
  CreateAlert()
  UpdatePing()
  Jukahama:RegisterCommand("pingtest", L["Show the menu button's red latency pulse."], TestAlert)
  C_Timer.NewTicker(Style.Minimap.MENU_PING_INTERVAL, UpdatePing)
  launcher:SetScript("OnClick", OnClick)
  launcher:SetScript("OnEnter", OnEnter)
  launcher:SetScript("OnLeave", OnLeave)
  if InCombatLockdown() then
    Jukahama.Combat:Queue(CreateMenu)
  else
    CreateMenu()
  end

  MicroMenu:HookScript("OnShow", OnBarShow)
  for _, name in ipairs(MICRO_BUTTONS) do
    if _G[name] then
      microButtons[_G[name]] = true
    end
  end
  hooksecurefunc(HelpTip, "Show", OnHelpTipShown)
  -- Left alone unless asked to hide: Blizzard decides when it shows.
  if GetSettings().hideBlizzardBar then
    ApplyBarShown()
  end
end

-- Applies every setting of the button again (after a profile change): its place and size on the
-- rim, and Blizzard's bar.
function MenuButton:ApplySettings()
  ns.RimButton:ApplyScale(launcher)
  if GetSettings().hideBlizzardBar or isBarHidden then
    ApplyBarShown()
  end
end

-- Changes one of the button's settings (a key of db.menuButton) and applies it.
function MenuButton:SetSetting(key, value)
  GetSettings()[key] = value
  if key == "scale" then
    ns.RimButton:ApplyScale(launcher)
  elseif key == "hideBlizzardBar" then
    ApplyBarShown()
  end
end
