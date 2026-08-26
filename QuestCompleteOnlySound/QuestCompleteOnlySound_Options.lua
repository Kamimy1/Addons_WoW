-- QuestCompleteOnlySound - Options panel
-- Adds a "QCOS" entry under Options -> AddOns with:
--   - A short usage guide
--   - A checkbox to enable/disable the automatic sound
--   - A volume slider
--   - A "Test sound" button (uses the current slider volume)
local ADDON_NAME, ns = ...

local CURSEFORGE_URL = "https://www.curseforge.com/wow/addons/questcompleteonlysound"
local WAGO_URL = "https://addons.wago.io/addons/quest-complete-only-sound"

-- ============================================================
-- Panel frame
-- ============================================================

local panel = CreateFrame("Frame")
panel.name = "QCOS"

local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
title:SetPoint("TOPLEFT", 16, -16)
title:SetText("QuestCompleteOnlySound")

local subtitle = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
subtitle:SetText("It works!")

-- ------------------------------------------------------------
-- Guide box: short explanation of what the addon does and how
-- to use it, plus where to report bugs.
-- ------------------------------------------------------------

local guideHeader = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
guideHeader:SetPoint("TOPLEFT", subtitle, "BOTTOMLEFT", 0, -20)
guideHeader:SetText("Quick guide")

local guideBody = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
guideBody:SetPoint("TOPLEFT", guideHeader, "BOTTOMLEFT", 0, -8)
guideBody:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
guideBody:SetJustifyH("LEFT")
guideBody:SetSpacing(4)
guideBody:SetText(
    "This addon automatically plays a sound when a quest changes from\n" ..
    "\"in progress\" to \"complete\" (not when you accept it or turn it in).\n\n" ..
    "Use the checkbox and slider below to enable/disable the sound and\n" ..
    "adjust its volume. The \"Test Sound\" button plays the sound at the\n" ..
    "current volume, without needing to complete any quest.\n\n" ..
    "Available commands:\n" ..
    "  /qcos soundtesting - manually test the sound.\n" ..
    "  /qcos help - show the available commands in chat."
)

local bugsHeader = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
bugsHeader:SetPoint("TOPLEFT", guideBody, "BOTTOMLEFT", 0, -16)
bugsHeader:SetText("Found a bug?")

local bugsBody = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
bugsBody:SetPoint("TOPLEFT", bugsHeader, "BOTTOMLEFT", 0, -8)
bugsBody:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
bugsBody:SetJustifyH("LEFT")
bugsBody:SetText("You can report it by leaving a comment on the CurseForge or Wago page:")

-- Read-only-ish: an EditBox is used (instead of a plain FontString) so the
-- player can select and copy the URL to paste it in a browser.
local function CreateLinkEditBox(name, anchorTo, url)
    local editBox = CreateFrame("EditBox", name, panel)
    editBox:SetPoint("TOPLEFT", anchorTo, "BOTTOMLEFT", 0, -6)
    editBox:SetSize(420, 20)
    editBox:SetAutoFocus(false)
    editBox:SetFontObject("GameFontHighlightSmall")
    editBox:SetText(url)
    editBox:SetCursorPosition(0)
    editBox:SetScript("OnEscapePressed", editBox.ClearFocus)
    editBox:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    editBox:SetScript("OnChar", function(self) self:SetText(url) end)
    return editBox
end

local curseForgeLink = CreateLinkEditBox("QCOSCurseForgeLink", bugsBody, CURSEFORGE_URL)
local wagoLink = CreateLinkEditBox("QCOSWagoLink", curseForgeLink, WAGO_URL)

-- ------------------------------------------------------------
-- Checkbox: enable / disable
-- ------------------------------------------------------------

local enabledCheckbox = CreateFrame("CheckButton", "QCOSEnabledCheckbox", panel, "UICheckButtonTemplate")
enabledCheckbox:SetPoint("TOPLEFT", wagoLink, "BOTTOMLEFT", -2, -20)
enabledCheckbox.Text:SetText("Enable quest complete sound")

-- ------------------------------------------------------------
-- Slider: volume
-- ------------------------------------------------------------

local volumeSlider = CreateFrame("Slider", "QCOSVolumeSlider", panel, "OptionsSliderTemplate")
volumeSlider:SetPoint("TOPLEFT", enabledCheckbox, "BOTTOMLEFT", 4, -32)
volumeSlider:SetWidth(260)
volumeSlider:SetMinMaxValues(0, 100)
volumeSlider:SetValueStep(1)
volumeSlider:SetObeyStepOnDrag(true)

_G[volumeSlider:GetName() .. "Low"]:SetText("0")
_G[volumeSlider:GetName() .. "High"]:SetText("100")
_G[volumeSlider:GetName() .. "Text"]:SetText("Volume")

local volumeValueText = volumeSlider:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
volumeValueText:SetPoint("TOP", volumeSlider, "BOTTOM", 0, 0)

-- ------------------------------------------------------------
-- Button: test sound (uses the slider's current volume)
-- ------------------------------------------------------------

local testButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
testButton:SetPoint("TOPLEFT", volumeSlider, "BOTTOMLEFT", -4, -28)
testButton:SetSize(140, 22)
testButton:SetText("Test Sound")
testButton:SetScript("OnClick", function()
    if ns.PlayQuestCompleteSound then
        ns.PlayQuestCompleteSound()
    end
end)

-- ------------------------------------------------------------
-- Save / refresh logic
-- ------------------------------------------------------------

-- Guards against the slider's OnValueChanged firing (and writing to
-- QCOSDB) while we're just refreshing the UI from saved data, rather than
-- from an actual user interaction.
local isRefreshing = false

local function RefreshUI()
    if not QCOSDB then
        return
    end

    isRefreshing = true

    enabledCheckbox:SetChecked(QCOSDB.enabled ~= false)
    volumeSlider:SetValue(QCOSDB.volume or 100)
    volumeValueText:SetText(math.floor(QCOSDB.volume or 100))

    isRefreshing = false
end

enabledCheckbox:SetScript("OnClick", function(self)
    QCOSDB.enabled = self:GetChecked() and true or false
end)

volumeSlider:SetScript("OnValueChanged", function(self, value)
    value = math.floor(value + 0.5)
    volumeValueText:SetText(value)

    if isRefreshing then
        return
    end

    QCOSDB.volume = value
end)

panel:SetScript("OnShow", RefreshUI)

-- Exposed so QuestCompleteOnlySound.lua can refresh the panel right after
-- QCOSDB is initialized (ADDON_LOADED), in case the panel was somehow shown
-- before that point.
ns.RefreshOptionsUI = RefreshUI

-- ============================================================
-- Register the panel in the AddOns list
-- ============================================================

if Settings and Settings.RegisterCanvasLayoutCategory then
    -- Modern API (Dragonflight and later).
    local category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
    category.ID = ADDON_NAME
    Settings.RegisterAddOnCategory(category)

    ns.optionsCategoryID = category:GetID()
else
    -- Fallback for older clients.
    InterfaceOptions_AddCategory(panel)
end