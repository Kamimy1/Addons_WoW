local ADDON_NAME = ...

local BetterRotation = {}
local DEFAULTS = {
    enabled = true,
    skipUnavailable = true,
    rotationText = "",
    currentIndex = 1,
}

local db
local tokens = {}
local actionButtons = {}
local activeGlows = {}
local desiredGlows = {}
local glowsToHide = {}
local statusLine
local highlightedIndex
local elapsedSinceRefresh = 0
local needsScan = true

local lower = string.lower

local function ClearTable(tbl)
    for key in pairs(tbl) do
        tbl[key] = nil
    end
end

local function Trim(value)
    value = tostring(value or "")
    return (value:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function Lower(value)
    value = tostring(value or "")
    if strlower then
        return strlower(value)
    end
    return lower(value)
end

local function Print(message)
    DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99BetterRotation|r: " .. tostring(message))
end

local function CopyDefaults(target, defaults)
    for key, value in pairs(defaults) do
        if target[key] == nil then
            target[key] = value
        end
    end
end

local function SpellName(spellID)
    spellID = tonumber(spellID)
    if not spellID then
        return nil
    end

    if C_Spell and C_Spell.GetSpellInfo then
        local info = C_Spell.GetSpellInfo(spellID)
        if type(info) == "table" then
            return info.name
        end
    end

    if GetSpellInfo then
        local name = GetSpellInfo(spellID)
        return name
    end

    return nil
end

local function OverrideSpell(spellID)
    spellID = tonumber(spellID)
    if spellID and C_Spell and C_Spell.GetOverrideSpell then
        local overrideID = C_Spell.GetOverrideSpell(spellID)
        if overrideID and overrideID ~= 0 then
            return overrideID
        end
    end
    return spellID
end

local function TokenLabel(token)
    if not token then
        return "nada"
    end

    if token.kind == "id" then
        local name = SpellName(token.value)
        if name then
            return name .. " (" .. token.value .. ")"
        end
        return tostring(token.value)
    end

    return token.raw or token.value
end

local function ParseRotation(text)
    ClearTable(tokens)

    text = tostring(text or "")
    text = text:gsub("[,;]", "\n")

    for rawLine in text:gmatch("[^\r\n]+") do
        local value = Trim(rawLine)
        if value ~= "" then
            local spellID = tonumber(value)
            if spellID then
                tokens[#tokens + 1] = {
                    kind = "id",
                    value = spellID,
                    raw = value,
                }
            else
                tokens[#tokens + 1] = {
                    kind = "name",
                    value = Lower(value),
                    raw = value,
                }
            end
        end
    end

    if #tokens == 0 then
        db.currentIndex = 1
    elseif db.currentIndex < 1 or db.currentIndex > #tokens then
        db.currentIndex = 1
    end
end

local function GetButtonAction(button)
    if not button then
        return nil
    end

    local action = rawget(button, "action")

    if not action and button.GetAttribute then
        action = button:GetAttribute("action")
    end

    return tonumber(action)
end

local function GetActionSpellID(action)
    if not action or not GetActionInfo then
        return nil
    end

    local actionType, id = GetActionInfo(action)
    if actionType == "spell" then
        return tonumber(id)
    end

    if actionType == "macro" and GetMacroSpell then
        local _, _, spellID = GetMacroSpell(id)
        return tonumber(spellID)
    end

    return nil
end

local function ActionMatchesToken(action, token)
    if not action or not token then
        return false
    end

    local spellID = GetActionSpellID(action)
    if not spellID then
        return false
    end

    if token.kind == "id" then
        if spellID == token.value then
            return true
        end

        local tokenOverride = OverrideSpell(token.value)
        local actionOverride = OverrideSpell(spellID)
        return spellID == tokenOverride
            or actionOverride == token.value
            or actionOverride == tokenOverride
    end

    local name = SpellName(spellID)
    return name and (Lower(name) == token.value or name == token.raw)
end

local function SpellMatchesToken(spellID, token)
    if not spellID or not token then
        return false
    end

    spellID = tonumber(spellID)
    if not spellID then
        return false
    end

    if token.kind == "id" then
        if spellID == token.value then
            return true
        end

        local tokenOverride = OverrideSpell(token.value)
        local castOverride = OverrideSpell(spellID)
        return spellID == tokenOverride
            or castOverride == token.value
            or castOverride == tokenOverride
    end

    local name = SpellName(spellID)
    return name and (Lower(name) == token.value or name == token.raw)
end

local function IsButtonVisible(button)
    return button
        and button.IsShown
        and button:IsShown()
        and button.IsVisible
        and button:IsVisible()
end

local function IsActionReady(action)
    if not action or not HasAction or not HasAction(action) then
        return false
    end

    if IsUsableAction then
        local usable = IsUsableAction(action)
        if not usable then
            return false
        end
    end

    if IsActionInRange then
        local inRange = IsActionInRange(action)
        if inRange == false then
            return false
        end
    end

    if GetActionCooldown and GetTime then
        local startTime, duration, enabled = GetActionCooldown(action)
        if enabled == 0 then
            return false
        end

        if startTime and duration and duration > 2 then
            local remaining = startTime + duration - GetTime()
            if remaining > 0.1 then
                return false
            end
        end
    end

    return true
end

local function ConfigureTemplateGlow(glow)
    if glow.animOut then
        glow.animOut:SetScript("OnFinished", function(group)
            group:GetParent():Hide()
        end)
    end
end

local function CreateFallbackGlow(button)
    local glow = CreateFrame("Frame", nil, button)
    glow.texture = glow:CreateTexture(nil, "OVERLAY")
    glow.texture:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    glow.texture:SetBlendMode("ADD")
    glow.texture:SetVertexColor(0.15, 0.85, 1, 1)
    glow.texture:SetAllPoints()
    return glow
end

local function CreateGlow(button)
    local ok, glow = pcall(CreateFrame, "Frame", nil, button, "ActionBarButtonSpellActivationAlert")
    if ok and glow then
        ConfigureTemplateGlow(glow)
        return glow
    end

    return CreateFallbackGlow(button)
end

local function PositionGlow(button, glow)
    local width, height = button:GetSize()
    if not width or width <= 0 then
        width = 36
    end
    if not height or height <= 0 then
        height = width
    end

    glow:SetParent(button)
    glow:SetFrameStrata("HIGH")
    glow:SetFrameLevel((button:GetFrameLevel() or 1) + 8)
    glow:ClearAllPoints()
    glow:SetPoint("TOPLEFT", button, "TOPLEFT", -width * 0.2, height * 0.2)
    glow:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", width * 0.2, -height * 0.2)
end

local function ShowGlow(button)
    local glow = button.__BetterRotationGlow
    if not glow then
        glow = CreateGlow(button)
        button.__BetterRotationGlow = glow
    end

    PositionGlow(button, glow)

    if glow.animOut and glow.animOut:IsPlaying() then
        glow.animOut:Stop()
    end

    if activeGlows[button] and glow:IsShown() then
        return
    end

    glow:Show()

    if glow.animIn then
        if glow.animIn:IsPlaying() then
            glow.animIn:Stop()
        end
        glow.animIn:Play()
    end

    activeGlows[button] = true
end

local function HideGlow(button)
    local glow = button and button.__BetterRotationGlow
    if not glow or not glow:IsShown() then
        activeGlows[button] = nil
        return
    end

    if glow.animIn and glow.animIn:IsPlaying() then
        glow.animIn:Stop()
    end

    if glow.animOut then
        if not glow.animOut:IsPlaying() then
            glow.animOut:Play()
        end
    else
        glow:Hide()
    end

    activeGlows[button] = nil
end

local function HideAllGlows()
    for button in pairs(activeGlows) do
        glowsToHide[#glowsToHide + 1] = button
    end

    for _, button in ipairs(glowsToHide) do
        HideGlow(button)
    end

    ClearTable(glowsToHide)
end

local function HideUndesiredGlows()
    for button in pairs(activeGlows) do
        if not desiredGlows[button] then
            glowsToHide[#glowsToHide + 1] = button
        end
    end

    for _, button in ipairs(glowsToHide) do
        HideGlow(button)
    end

    ClearTable(glowsToHide)
end

function BetterRotation:ScanActionButtons()
    ClearTable(actionButtons)

    local frame = EnumerateFrames and EnumerateFrames()
    while frame do
        if not (frame.IsForbidden and frame:IsForbidden()) then
            local action = GetButtonAction(frame)
            if action and frame.GetSize and frame.GetFrameLevel then
                actionButtons[#actionButtons + 1] = frame
            end
        end
        frame = EnumerateFrames(frame)
    end

    needsScan = false
end

function BetterRotation:FindButtonsForToken(token, outButtons)
    ClearTable(outButtons)

    if needsScan then
        self:ScanActionButtons()
    end

    for _, button in ipairs(actionButtons) do
        local action = GetButtonAction(button)
        if action and ActionMatchesToken(action, token) and IsButtonVisible(button) then
            outButtons[#outButtons + 1] = button
        end
    end
end

local matchingButtons = {}

function BetterRotation:FindHighlightIndex()
    if #tokens == 0 then
        return nil
    end

    if not db.skipUnavailable then
        return db.currentIndex
    end

    for offset = 0, #tokens - 1 do
        local index = ((db.currentIndex + offset - 1) % #tokens) + 1
        self:FindButtonsForToken(tokens[index], matchingButtons)

        for _, button in ipairs(matchingButtons) do
            if IsActionReady(GetButtonAction(button)) then
                return index
            end
        end
    end

    return nil
end

function BetterRotation:UpdateStatus()
    if not statusLine then
        return
    end

    if not db.enabled then
        statusLine:SetText("Desactivado.")
    elseif #tokens == 0 then
        statusLine:SetText("Sin rotacion. Anade una habilidad por linea.")
    elseif highlightedIndex then
        statusLine:SetText("Paso " .. highlightedIndex .. "/" .. #tokens .. ": " .. TokenLabel(tokens[highlightedIndex]))
    else
        statusLine:SetText("No hay una habilidad lista en tus barras.")
    end
end

function BetterRotation:Refresh(forceScan)
    if forceScan then
        needsScan = true
    end

    ClearTable(desiredGlows)
    highlightedIndex = nil

    if not db or not db.enabled or #tokens == 0 then
        HideAllGlows()
        self:UpdateStatus()
        return
    end

    highlightedIndex = self:FindHighlightIndex()
    if not highlightedIndex then
        HideAllGlows()
        self:UpdateStatus()
        return
    end

    self:FindButtonsForToken(tokens[highlightedIndex], matchingButtons)
    for _, button in ipairs(matchingButtons) do
        if not db.skipUnavailable or IsActionReady(GetButtonAction(button)) then
            desiredGlows[button] = true
            ShowGlow(button)
        end
    end

    HideUndesiredGlows()
    self:UpdateStatus()
end

function BetterRotation:AdvanceFromCast(spellID)
    if not db or not db.enabled or #tokens == 0 then
        return
    end

    local index = highlightedIndex or db.currentIndex
    if SpellMatchesToken(spellID, tokens[index]) then
        db.currentIndex = (index % #tokens) + 1
        self:Refresh()
        return
    end

    for i, token in ipairs(tokens) do
        if SpellMatchesToken(spellID, token) then
            db.currentIndex = (i % #tokens) + 1
            self:Refresh()
            return
        end
    end
end

function BetterRotation:SetEnabled(enabled)
    db.enabled = not not enabled
    self:Refresh(true)
    Print(db.enabled and "activado." or "desactivado.")
end

function BetterRotation:ResetStep()
    db.currentIndex = 1
    self:Refresh()
    Print("paso reiniciado.")
end

function BetterRotation:NudgeStep(delta)
    if #tokens == 0 then
        return
    end

    db.currentIndex = ((db.currentIndex + delta - 1) % #tokens) + 1
    self:Refresh()
end

function BetterRotation:SetRotationText(text)
    db.rotationText = tostring(text or "")
    db.currentIndex = 1
    ParseRotation(db.rotationText)
    self:Refresh(true)
end

function BetterRotation:RefreshOptions()
    if not self.options then
        return
    end

    self.options.enabled:SetChecked(db.enabled)
    self.options.skipUnavailable:SetChecked(db.skipUnavailable)
    self.options.editBox:SetText(db.rotationText or "")
    self:UpdateStatus()
end

function BetterRotation:CreateOptions()
    if self.options then
        return
    end

    local frame = CreateFrame("Frame", "BetterRotationOptionsFrame", UIParent, "BasicFrameTemplateWithInset")
    frame:SetSize(430, 380)
    frame:SetPoint("CENTER")
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:Hide()

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    title:SetPoint("TOPLEFT", 16, -10)
    title:SetText("BetterRotation")

    local subtitle = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    subtitle:SetPoint("TOPLEFT", 18, -42)
    subtitle:SetPoint("RIGHT", -18, 0)
    subtitle:SetJustifyH("LEFT")
    subtitle:SetText("IDs o nombres localizados. Una habilidad por linea; tambien valen comas.")

    local enabled = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
    enabled:SetPoint("TOPLEFT", 14, -68)
    (enabled.Text or enabled.text):SetText("Activado")
    enabled:SetScript("OnClick", function(button)
        db.enabled = button:GetChecked()
        BetterRotation:Refresh(true)
    end)

    local skipUnavailable = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
    skipUnavailable:SetPoint("LEFT", enabled, "RIGHT", 125, 0)
    (skipUnavailable.Text or skipUnavailable.text):SetText("Saltar no listas")
    skipUnavailable:SetScript("OnClick", function(button)
        db.skipUnavailable = button:GetChecked()
        BetterRotation:Refresh(true)
    end)

    local scrollBackground = frame:CreateTexture(nil, "BACKGROUND")
    scrollBackground:SetColorTexture(0, 0, 0, 0.35)
    scrollBackground:SetPoint("TOPLEFT", 18, -108)
    scrollBackground:SetPoint("BOTTOMRIGHT", -32, 74)

    local scrollFrame = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", 22, -112)
    scrollFrame:SetPoint("BOTTOMRIGHT", -50, 78)

    local editBox = CreateFrame("EditBox", nil, scrollFrame)
    editBox:SetMultiLine(true)
    editBox:SetAutoFocus(false)
    editBox:SetFontObject(ChatFontNormal)
    editBox:SetWidth(340)
    editBox:SetTextInsets(4, 4, 4, 4)
    editBox:SetScript("OnEscapePressed", function(box)
        box:ClearFocus()
    end)
    editBox:SetScript("OnTextChanged", function(box)
        local height = math.max(190, box:GetStringHeight() + 20)
        box:SetHeight(height)
    end)
    scrollFrame:SetScrollChild(editBox)

    local save = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    save:SetSize(84, 24)
    save:SetPoint("BOTTOMLEFT", 18, 40)
    save:SetText("Guardar")
    save:SetScript("OnClick", function()
        BetterRotation:SetRotationText(editBox:GetText())
        editBox:ClearFocus()
        Print("rotacion guardada.")
    end)

    local reset = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    reset:SetSize(84, 24)
    reset:SetPoint("LEFT", save, "RIGHT", 8, 0)
    reset:SetText("Reset paso")
    reset:SetScript("OnClick", function()
        BetterRotation:ResetStep()
    end)

    local close = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    close:SetSize(84, 24)
    close:SetPoint("BOTTOMRIGHT", -18, 40)
    close:SetText("Cerrar")
    close:SetScript("OnClick", function()
        frame:Hide()
    end)

    statusLine = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    statusLine:SetPoint("BOTTOMLEFT", 20, 18)
    statusLine:SetPoint("BOTTOMRIGHT", -20, 18)
    statusLine:SetJustifyH("LEFT")

    frame.enabled = enabled
    frame.skipUnavailable = skipUnavailable
    frame.editBox = editBox
    self.options = frame
end

function BetterRotation:ToggleOptions()
    self:CreateOptions()
    self:RefreshOptions()

    if self.options:IsShown() then
        self.options:Hide()
    else
        self.options:Show()
    end
end

function BetterRotation:PrintHelp()
    Print("/br - abre la ventana.")
    Print("/br set 12345, Nombre de hechizo - reemplaza la rotacion.")
    Print("/br on | off | reset | next | prev")
end

function BetterRotation:HandleSlash(message)
    message = Trim(message)

    local command, rest = message:match("^(%S*)%s*(.-)$")
    command = Lower(command or "")
    rest = Trim(rest)

    if command == "" or command == "config" then
        self:ToggleOptions()
    elseif command == "on" then
        self:SetEnabled(true)
    elseif command == "off" then
        self:SetEnabled(false)
    elseif command == "reset" then
        self:ResetStep()
    elseif command == "next" then
        self:NudgeStep(1)
    elseif command == "prev" then
        self:NudgeStep(-1)
    elseif command == "set" and rest ~= "" then
        self:SetRotationText(rest:gsub("[,;]", "\n"))
        Print("rotacion actualizada.")
    elseif command == "list" then
        if #tokens == 0 then
            Print("sin rotacion configurada.")
        else
            for index, token in ipairs(tokens) do
                Print(index .. ". " .. TokenLabel(token))
            end
        end
    else
        self:PrintHelp()
    end
end

local eventFrame = CreateFrame("Frame")

local function RegisterEventSafe(eventName)
    pcall(eventFrame.RegisterEvent, eventFrame, eventName)
end

RegisterEventSafe("ADDON_LOADED")
RegisterEventSafe("PLAYER_LOGIN")
RegisterEventSafe("ACTIONBAR_SLOT_CHANGED")
RegisterEventSafe("ACTIONBAR_PAGE_CHANGED")
RegisterEventSafe("UPDATE_BONUS_ACTIONBAR")
RegisterEventSafe("ACTIONBAR_UPDATE_USABLE")
RegisterEventSafe("ACTIONBAR_UPDATE_COOLDOWN")
RegisterEventSafe("SPELL_UPDATE_COOLDOWN")
RegisterEventSafe("SPELL_UPDATE_USABLE")
RegisterEventSafe("PLAYER_TARGET_CHANGED")
RegisterEventSafe("UNIT_POWER_UPDATE")
RegisterEventSafe("UNIT_SPELLCAST_SUCCEEDED")
RegisterEventSafe("PLAYER_REGEN_ENABLED")

eventFrame:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        local loadedAddon = ...
        if loadedAddon ~= ADDON_NAME then
            return
        end

        BetterRotationDB = BetterRotationDB or {}
        db = BetterRotationDB
        CopyDefaults(db, DEFAULTS)
        ParseRotation(db.rotationText)

        SLASH_BETTERROTATION1 = "/br"
        SLASH_BETTERROTATION2 = "/betterrotation"
        SlashCmdList.BETTERROTATION = function(message)
            BetterRotation:HandleSlash(message)
        end
    elseif event == "PLAYER_LOGIN" then
        BetterRotation:ScanActionButtons()
        BetterRotation:Refresh(true)
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        local unitToken, _, spellID = ...
        if unitToken == "player" then
            BetterRotation:AdvanceFromCast(spellID)
        end
    elseif event == "ACTIONBAR_SLOT_CHANGED"
        or event == "ACTIONBAR_PAGE_CHANGED"
        or event == "UPDATE_BONUS_ACTIONBAR"
        or event == "PLAYER_REGEN_ENABLED" then
        BetterRotation:Refresh(true)
    else
        BetterRotation:Refresh()
    end
end)

eventFrame:SetScript("OnUpdate", function(_, elapsed)
    elapsedSinceRefresh = elapsedSinceRefresh + elapsed
    if elapsedSinceRefresh < 0.2 then
        return
    end

    elapsedSinceRefresh = 0
    if db and db.enabled then
        BetterRotation:Refresh()
    end
end)
