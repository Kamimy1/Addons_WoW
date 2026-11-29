-- Better Party Panel - Options panel (Options -> AddOns -> Better Party Panel)
local ADDON_NAME, ns = ...
local L = ns.L

local panel = CreateFrame("Frame")
panel.name = L.TITLE

local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
title:SetPoint("TOPLEFT", 16, -16)
title:SetText(L.TITLE)

local subtitle = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
subtitle:SetText(L.OPT_SUBTITLE)

-- ------------------------------------------------------------
-- Checkboxes
-- ------------------------------------------------------------

local checkboxes = {}

local function CreateCheckbox(key, label, anchor, offsetY)
    local cb = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
    cb:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, offsetY)
    cb.Text:SetText(label)
    cb:SetScript("OnClick", function(self)
        if InCombatLockdown() and key ~= "locked" then
            ns.Print(L.COMBAT_BLOCKED)
            self:SetChecked(ns.db[key])
            return
        end
        ns.SetOption(key, self:GetChecked() and true or false)
    end)
    checkboxes[key] = cb
    return cb
end

local lockCB = CreateCheckbox("locked", L.OPT_LOCK, subtitle, -16)
local showCB = CreateCheckbox("alwaysShow", L.OPT_ALWAYS_SHOW, lockCB, -2)
local hideCB = CreateCheckbox("hideBlizzard", L.OPT_HIDE_BLIZZ, showCB, -2)

-- ------------------------------------------------------------
-- Size slider
-- ------------------------------------------------------------

local sizeSlider = CreateFrame("Slider", "BetterPartyPanelSizeSlider", panel, "OptionsSliderTemplate")
sizeSlider:SetPoint("TOPLEFT", hideCB, "BOTTOMLEFT", 4, -30)
sizeSlider:SetWidth(300)
sizeSlider:SetMinMaxValues(50, 200)
sizeSlider:SetValueStep(5)
sizeSlider:SetObeyStepOnDrag(true)
_G[sizeSlider:GetName() .. "Low"]:SetText("50%")
_G[sizeSlider:GetName() .. "High"]:SetText("200%")
_G[sizeSlider:GetName() .. "Text"]:SetText(L.OPT_SIZE)

local sizeValueText = sizeSlider:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
sizeValueText:SetPoint("TOP", sizeSlider, "BOTTOM", 0, 0)

-- ------------------------------------------------------------
-- Reset button
-- ------------------------------------------------------------

local resetButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
resetButton:SetPoint("TOPLEFT", sizeSlider, "BOTTOMLEFT", -4, -28)
resetButton:SetSize(160, 24)
resetButton:SetText(L.OPT_RESET)
resetButton:SetScript("OnClick", function()
    ns.Reset()
end)

-- ------------------------------------------------------------
-- Guide
-- ------------------------------------------------------------

local guideHeader = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
guideHeader:SetPoint("TOPLEFT", resetButton, "BOTTOMLEFT", 0, -24)
guideHeader:SetText(L.OPT_GUIDE_HEADER)

local guideBody = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
guideBody:SetPoint("TOPLEFT", guideHeader, "BOTTOMLEFT", 0, -8)
guideBody:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
guideBody:SetJustifyH("LEFT")
guideBody:SetSpacing(4)
guideBody:SetText(L.OPT_GUIDE .. "\n\n" .. L.HELP)

-- ------------------------------------------------------------
-- Refresh / save
-- ------------------------------------------------------------

local isRefreshing = false

local function RefreshUI()
    if not ns.db then
        return
    end
    isRefreshing = true
    for key, cb in pairs(checkboxes) do
        cb:SetChecked(ns.db[key])
    end
    local percent = math.floor(ns.db.scale * 100 + 0.5)
    sizeSlider:SetValue(percent)
    sizeValueText:SetText(percent .. "%")
    isRefreshing = false
end
ns.RefreshOptionsUI = RefreshUI

sizeSlider:SetScript("OnValueChanged", function(_, value)
    value = math.floor(value + 0.5)
    sizeValueText:SetText(value .. "%")
    if isRefreshing or not ns.db then
        return
    end
    ns.SetScale(value / 100)
end)

panel:SetScript("OnShow", RefreshUI)

-- ------------------------------------------------------------
-- Register in Options -> AddOns
-- ------------------------------------------------------------

if Settings and Settings.RegisterCanvasLayoutCategory then
    -- Don't overwrite category.ID: OpenToCategory needs the numeric ID.
    local category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
    Settings.RegisterAddOnCategory(category)
    ns.optionsCategoryID = category:GetID()
end

function ns.OpenOptions()
    if Settings and Settings.OpenToCategory and ns.optionsCategoryID then
        Settings.OpenToCategory(ns.optionsCategoryID)
    end
end
