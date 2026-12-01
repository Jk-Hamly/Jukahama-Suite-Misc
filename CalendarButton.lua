local addonName, ns = ...
local Jukahama = Jukahama

local L = Jukahama.L

-- A round button on the minimap's rim that opens and closes the calendar, as Blizzard's calendar
-- button does (its ToggleCalendar, which loads the calendar the first time), with the number of
-- pending calendar invites on it while there are any. It can hide Blizzard's own calendar button
-- (GameTimeFrame), which it stands in for, never moving it. The addon drawer leaves it on the rim.
local CalendarButton = {}
ns.CalendarButton = CalendarButton
CalendarButton.NAME = "Jukahama_CalendarButton"

local button
-- True while this button has Blizzard's calendar button hidden.
local isBlizzardHidden = false

-- The button's settings.
local function GetSettings()
  return ns.module.db.calendarButton
end

-- Shows how many calendar invites wait for an answer, or nothing while none do.
local function UpdateInvites()
  local count = C_Calendar.GetNumPendingInvites()
  button.countText:SetText(count > 0 and count or "")
  button.countText:SetShown(GetSettings().showCount)
end

-- Hides Blizzard's calendar button while the setting asks for it, or shows it again.
local function ApplyBlizzardShown()
  isBlizzardHidden = GetSettings().hideBlizzardButton
  GameTimeFrame:SetShown(not isBlizzardHidden)
end

-- Blizzard showed its calendar button again: hide it once more.
local function OnBlizzardShow()
  if GetSettings().hideBlizzardButton then
    GameTimeFrame:Hide()
  end
end

-- Opens or closes the calendar, through Blizzard's own toggle.
local function OnClick()
  ToggleCalendar()
end

-- Shows the button's tooltip: the invites waiting, and what clicking and dragging do.
local function OnEnter(self)
  GameTooltip:SetOwner(self, "ANCHOR_LEFT")
  GameTooltip_SetTitle(GameTooltip, L["Calendar"])
  local count = C_Calendar.GetNumPendingInvites()
  if count > 0 then
    GameTooltip:AddLine(L["%d calendar invites waiting"]:format(count), 1, 1, 1)
  end
  GameTooltip_AddInstructionLine(GameTooltip, L["Click to open or close the calendar."])
  ns.RimButton:AddMoveLine(self)
  GameTooltip:Show()
end

-- Hides the button's tooltip.
local function OnLeave()
  GameTooltip:Hide()
end

-- Builds the button on the minimap's rim and follows the calendar's invites.
function CalendarButton:Enable()
  button = ns.RimButton:Create(CalendarButton.NAME, Jukahama.Style.Textures.CALENDAR_ICON,
    GetSettings())
  button:SetScript("OnClick", OnClick)
  button:SetScript("OnEnter", OnEnter)
  button:SetScript("OnLeave", OnLeave)
  ns.module:RegisterEvent("CALENDAR_UPDATE_PENDING_INVITES", UpdateInvites)
  UpdateInvites()
  if GameTimeFrame then
    GameTimeFrame:HookScript("OnShow", OnBlizzardShow)
    -- Left alone unless asked to hide: Blizzard decides when it shows.
    if GetSettings().hideBlizzardButton then
      ApplyBlizzardShown()
    end
  end
end

-- Applies the button's settings again (after a profile change): its place and size on the rim,
-- and Blizzard's calendar button.
function CalendarButton:ApplySettings()
  ns.RimButton:ApplyScale(button)
  UpdateInvites()
  if GameTimeFrame and (GetSettings().hideBlizzardButton or isBlizzardHidden) then
    ApplyBlizzardShown()
  end
end

-- Changes one of the button's settings (a key of db.calendarButton) and applies it.
function CalendarButton:SetSetting(key, value)
  GetSettings()[key] = value
  if key == "scale" then
    ns.RimButton:ApplyScale(button)
  elseif key == "hideBlizzardButton" and GameTimeFrame then
    ApplyBlizzardShown()
  elseif key == "showCount" then
    UpdateInvites()
  end
end
