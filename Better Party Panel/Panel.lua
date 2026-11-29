-- Better Party Panel - The panel itself
--
--  ▌Grupo                      [2/2]  —     <- header: drag to move, "—" collapses
--  ──────────────────────────────────────   <- class-colored line
--   MARCAS DE OBJETIVO ──────────────────
--   ★  ●  ◆  ▼  ☾  ■  ✖  ☠  ⊘              <- the one on your target is highlighted
--   MARCADORES DE SUELO ─────────────────
--   ■  ▲  ◆  ✖  ★  ●  ☾  ☠  ⊘
--   ACCIONES ────────────────────────────
--   [ Listos ] [ Roles ] [ Pull 10 ]
--   [ A banda      ] [ Avisos: Todos  ]
--   [        Abandonar grupo          ]
--
-- Everything is drawn with plain textures (no backdrops) and 1px lines are
-- snapped to real screen pixels, so borders stay crisp at any UI scale.
--
-- Marker buttons and the collapse button are secure, which makes the whole
-- panel "protected": it can't be moved, resized or shown/hidden by addon
-- code during combat. Visibility uses a secure state driver, so the panel
-- still appears/disappears correctly in combat.
local ADDON_NAME, ns = ...
local L = ns.L

local FONT = STANDARD_TEXT_FONT
local RAID_ICON = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_"
local CLEAR_ICON = "Interface\\Buttons\\UI-GroupLoot-Pass-Up"

local PAD = 10
local ICON = 22
local ICON_GAP = 4
local ICONS_PER_ROW = 9
local WIDTH = PAD * 2 + ICONS_PER_ROW * ICON + (ICONS_PER_ROW - 1) * ICON_GAP
local HEADER_H = 26
local ROW_H = 24
local ROW_GAP = 4

-- Raid target icon -> Blizzard's world marker number for the same symbol.
-- Raid icons:     1 star, 2 circle, 3 diamond, 4 triangle, 5 moon, 6 square, 7 cross, 8 skull
-- World markers:  1 square, 2 triangle, 3 diamond, 4 cross, 5 star, 6 circle, 7 moon, 8 skull
local RAID_ICON_TO_WORLD_MARKER = { 5, 6, 3, 2, 7, 1, 4, 8 }

-- ============================================================
-- Palette
-- ============================================================

local classColor = RAID_CLASS_COLORS[select(2, UnitClass("player"))] or NORMAL_FONT_COLOR
local A = { r = classColor.r, g = classColor.g, b = classColor.b } -- accent

local C = {
    bgTop      = { 0.10, 0.11, 0.14, 0.94 },
    bgBottom   = { 0.06, 0.07, 0.09, 0.94 },
    headTop    = { 0.13, 0.14, 0.18, 0.97 },
    headBottom = { 0.09, 0.10, 0.13, 0.97 },
    border     = { 0, 0, 0, 0.9 },
    label      = { 0.55, 0.58, 0.65 },
    divider    = { 1, 1, 1, 0.07 },
    text       = { 0.92, 0.93, 0.96 },
    textOff    = { 0.42, 0.44, 0.48 },
    btnTop     = { 0.19, 0.20, 0.25, 1 },
    btnBottom  = { 0.14, 0.15, 0.19, 1 },
    btnOffTop  = { 0.13, 0.13, 0.16, 1 },
    btnOffBot  = { 0.11, 0.11, 0.13, 1 },
    dangerTop  = { 0.36, 0.10, 0.12, 1 },
    dangerBot  = { 0.26, 0.07, 0.09, 1 },
    dangerText = { 1, 0.62, 0.62 },
    iconBg     = { 1, 1, 1, 0.04 },
}

-- ============================================================
-- Drawing helpers
-- ============================================================

local pixelLines = {}

local function SolidTexture(parent, layer, color, subLevel)
    local t = parent:CreateTexture(nil, layer, nil, subLevel or 0)
    t:SetColorTexture(color[1], color[2], color[3], color[4] or 1)
    return t
end

-- Vertical gradient, top color -> bottom color.
local function GradientTexture(parent, layer, top, bottom, subLevel)
    local t = parent:CreateTexture(nil, layer, nil, subLevel or 0)
    t:SetColorTexture(1, 1, 1, 1)
    t:SetGradient("VERTICAL",
        CreateColor(bottom[1], bottom[2], bottom[3], bottom[4] or 1),
        CreateColor(top[1], top[2], top[3], top[4] or 1))
    return t
end

local function SetGradientColors(t, top, bottom)
    t:SetGradient("VERTICAL",
        CreateColor(bottom[1], bottom[2], bottom[3], bottom[4] or 1),
        CreateColor(top[1], top[2], top[3], top[4] or 1))
end

-- A 1-physical-pixel line (re-snapped whenever the scale changes).
local function PixelLine(parent, layer, color, horizontal, subLevel)
    local t = SolidTexture(parent, layer, color, subLevel)
    t.horizontal = horizontal
    tinsert(pixelLines, t)
    return t
end

local function RefreshPixelLines()
    for _, t in ipairs(pixelLines) do
        if PixelUtil then
            if t.horizontal then
                PixelUtil.SetHeight(t, 1, 1)
            else
                PixelUtil.SetWidth(t, 1, 1)
            end
        elseif t.horizontal then
            t:SetHeight(1)
        else
            t:SetWidth(1)
        end
    end
end

-- sides: any of "T", "B", "L", "R"
local function AddBorder(frame, sides, color, layer)
    layer = layer or "BORDER"
    if sides:find("T") then
        local t = PixelLine(frame, layer, color, true)
        t:SetPoint("TOPLEFT")
        t:SetPoint("TOPRIGHT")
    end
    if sides:find("B") then
        local t = PixelLine(frame, layer, color, true)
        t:SetPoint("BOTTOMLEFT")
        t:SetPoint("BOTTOMRIGHT")
    end
    if sides:find("L") then
        local t = PixelLine(frame, layer, color, false)
        t:SetPoint("TOPLEFT")
        t:SetPoint("BOTTOMLEFT")
    end
    if sides:find("R") then
        local t = PixelLine(frame, layer, color, false)
        t:SetPoint("TOPRIGHT")
        t:SetPoint("BOTTOMRIGHT")
    end
end

-- Soft shadow around a frame (two translucent layers). The header skips
-- its bottom edge and the body its top edge so they don't overlap.
local function AddShadow(frame, skipTop, skipBottom)
    for i, alpha in ipairs({ 0.35, 0.15 }) do
        local s = SolidTexture(frame, "BACKGROUND", { 0, 0, 0, alpha }, -8 + i)
        local o = i * 2
        s:SetPoint("TOPLEFT", -o, skipTop and 0 or o)
        s:SetPoint("BOTTOMRIGHT", o, skipBottom and 0 or -o)
    end
end

local function SetFont(fs, size, color)
    fs:SetFont(FONT, size or 11, "")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 0.9)
    if color then
        fs:SetTextColor(color[1], color[2], color[3])
    end
end

-- ============================================================
-- Tooltips
-- ============================================================

local function ShowTooltip(self)
    if not self.tooltip then
        return
    end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(self.tooltipTitle or "", 1, 1, 1)
    GameTooltip:AddLine(self.tooltip, nil, nil, nil, true)
    if self.unusableReason then
        GameTooltip:AddLine(self.unusableReason, 1, 0.35, 0.35, true)
    end
    GameTooltip:Show()
end

-- ============================================================
-- Buttons
-- ============================================================

-- Text button. style: "normal" or "danger".
local function CreateTextButton(parent, text, style)
    local danger = (style == "danger")
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(ROW_H)
    b.usable = true
    b.colTop = danger and C.dangerTop or C.btnTop
    b.colBottom = danger and C.dangerBot or C.btnBottom
    b.textColor = danger and C.dangerText or C.text

    b.bg = GradientTexture(b, "BACKGROUND", b.colTop, b.colBottom)
    b.bg:SetAllPoints()

    -- Hover glow: accent (or red for danger) wash over the button.
    b.hover = b:CreateTexture(nil, "ARTWORK")
    b.hover:SetAllPoints()
    b.hover:SetColorTexture(1, 1, 1, 1)
    if danger then
        b.hover:SetGradient("VERTICAL", CreateColor(0.9, 0.2, 0.2, 0.15), CreateColor(0.9, 0.2, 0.2, 0.35))
    else
        b.hover:SetGradient("VERTICAL", CreateColor(A.r, A.g, A.b, 0.12), CreateColor(A.r, A.g, A.b, 0.32))
    end
    b.hover:Hide()

    -- Subtle top shine + dark outline.
    local shine = PixelLine(b, "ARTWORK", { 1, 1, 1, 0.07 }, true, 1)
    shine:SetPoint("TOPLEFT", 1, -1)
    shine:SetPoint("TOPRIGHT", -1, -1)
    AddBorder(b, "TBLR", C.border, "OVERLAY")

    -- Accent underline that appears on hover.
    b.underline = SolidTexture(b, "OVERLAY", danger and { 1, 0.35, 0.35, 1 } or { A.r, A.g, A.b, 1 }, 1)
    b.underline:SetPoint("BOTTOMLEFT", 1, 1)
    b.underline:SetPoint("BOTTOMRIGHT", -1, 1)
    b.underline:SetHeight(2)
    b.underline:Hide()

    b.text = b:CreateFontString(nil, "OVERLAY")
    SetFont(b.text, 11, b.textColor)
    b.text:SetPoint("CENTER", 0, 0)
    b.text:SetText(text)

    b:SetScript("OnEnter", function(self)
        if self.usable then
            self.hover:Show()
            self.underline:Show()
            self.text:SetTextColor(1, 1, 1)
        end
        ShowTooltip(self)
    end)
    b:SetScript("OnLeave", function(self)
        self.hover:Hide()
        self.underline:Hide()
        if self.usable then
            self.text:SetTextColor(self.textColor[1], self.textColor[2], self.textColor[3])
        end
        GameTooltip:Hide()
    end)
    b:SetScript("OnMouseDown", function(self)
        if self.usable then
            self.text:SetPoint("CENTER", 0, -1)
        end
    end)
    b:SetScript("OnMouseUp", function(self)
        self.text:SetPoint("CENTER", 0, 0)
    end)
    return b
end

-- Icon button (secure: markers need it in Midnight).
local function CreateIconButton(parent, texture)
    local b = CreateFrame("Button", nil, parent, "SecureActionButtonTemplate")
    b:SetSize(ICON, ICON)
    b.isSecure = true
    b.usable = true

    b.bg = SolidTexture(b, "BACKGROUND", C.iconBg)
    b.bg:SetAllPoints()

    -- Highlight for the marker that's on your current target.
    b.selected = SolidTexture(b, "BORDER", { A.r, A.g, A.b, 0.28 })
    b.selected:SetAllPoints()
    b.selected:Hide()
    b.selectedBar = SolidTexture(b, "OVERLAY", { A.r, A.g, A.b, 1 })
    b.selectedBar:SetPoint("BOTTOMLEFT")
    b.selectedBar:SetPoint("BOTTOMRIGHT")
    b.selectedBar:SetHeight(2)
    b.selectedBar:Hide()

    b.hover = SolidTexture(b, "BORDER", { A.r, A.g, A.b, 0.22 }, 1)
    b.hover:SetAllPoints()
    b.hover:Hide()

    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("CENTER")
    b.icon:SetSize(ICON - 6, ICON - 6)
    b.icon:SetTexture(texture)

    b:HookScript("OnEnter", function(self)
        if self.usable then
            self.hover:Show()
            self.icon:SetSize(ICON - 2, ICON - 2) -- little "pop"
        end
        ShowTooltip(self)
    end)
    b:HookScript("OnLeave", function(self)
        self.hover:Hide()
        self.icon:SetSize(ICON - 6, ICON - 6)
        GameTooltip:Hide()
    end)
    b:HookScript("OnMouseDown", function(self)
        if self.usable then
            self.icon:SetSize(ICON - 8, ICON - 8)
        end
    end)
    b:HookScript("OnMouseUp", function(self)
        self.icon:SetSize(self:IsMouseOver() and self.usable and (ICON - 2) or (ICON - 6),
                          self:IsMouseOver() and self.usable and (ICON - 2) or (ICON - 6))
    end)
    return b
end

-- Secure buttons react on key down or key up depending on the
-- "ActionButtonUseKeyDown" setting. Registering only the matching one
-- avoids a single click firing twice (which would set and then remove
-- a toggled marker).
local function RegisterSecureClicks(button)
    if GetCVarBool("ActionButtonUseKeyDown") then
        button:RegisterForClicks("AnyDown")
    else
        button:RegisterForClicks("AnyUp")
    end
end

-- Visual enable/disable that works for both normal and secure buttons
-- (secure buttons can't be disabled in combat, so we only dim them).
-- reason: shown in red in the tooltip while the button is unusable.
local function SetUsable(button, usable, reason)
    button.usable = usable
    button.unusableReason = (not usable) and reason or nil
    if not button.isSecure and not button.alwaysClickable and not InCombatLockdown() then
        button:SetEnabled(usable)
    end

    if button.icon then
        button.icon:SetDesaturated(not usable)
        button.icon:SetAlpha(usable and 1 or 0.35)
    end
    if button.text then
        local color = usable and button.textColor or C.textOff
        button.text:SetTextColor(color[1], color[2], color[3])
        if usable then
            SetGradientColors(button.bg, button.colTop, button.colBottom)
        else
            SetGradientColors(button.bg, C.btnOffTop, C.btnOffBot)
        end
    end
    if not usable and button.hover then
        button.hover:Hide()
        if button.underline then
            button.underline:Hide()
        end
    end
end

-- "MARCAS DE OBJETIVO ─────────"
local function CreateSectionLabel(parent, text, y)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    SetFont(fs, 9, C.label)
    fs:SetText(strupper(text))
    fs:SetPoint("TOPLEFT", PAD, y)

    local line = PixelLine(parent, "ARTWORK", C.divider, true)
    line:SetPoint("LEFT", fs, "RIGHT", 6, 0)
    line:SetPoint("RIGHT", parent, "RIGHT", -PAD, 0)
    return fs
end

-- ============================================================
-- Permissions
-- ============================================================

-- Ready check, role poll, countdown: leader, or assistant in a raid.
local function CanLead()
    if not IsInGroup() then
        return false
    end
    if UnitIsGroupLeader("player") then
        return true
    end
    return IsInRaid() and UnitIsGroupAssistant("player") or false
end

-- Role poll doesn't work in automatic groups (dungeon finder, follower
-- dungeons, LFR...), only in groups you formed yourself.
local function IsInstanceGroupOnly()
    return IsInGroup(LE_PARTY_CATEGORY_INSTANCE) and not IsInGroup(LE_PARTY_CATEGORY_HOME)
end

local function CanRolePoll()
    return CanLead() and not IsInstanceGroupOnly()
end

-- Markers: anyone in a party, leader/assistants in a raid.
local function CanMark()
    if not IsInRaid() then
        return true
    end
    return CanLead()
end

-- ============================================================
-- Ping restriction (Blizzard's "Restrict pings to")
-- ============================================================

local PING_ORDER, PING_TEXT = {}, {}
if Enum and Enum.RestrictPingsTo then
    local E = Enum.RestrictPingsTo
    PING_ORDER = { E.None, E.Lead, E.Assist, E.TankHealer }
    PING_TEXT = {
        [E.None] = L.PINGS_ALL,
        [E.Lead] = L.PINGS_LEAD,
        [E.Assist] = L.PINGS_ASSIST,
        [E.TankHealer] = L.PINGS_TANKHEAL,
    }
end

local function HasPingAPI()
    return C_PartyInfo and C_PartyInfo.GetRestrictPings and C_PartyInfo.SetRestrictPings and #PING_ORDER > 0
end

local function CycleRestrictPings()
    local current = C_PartyInfo.GetRestrictPings()
    local nextIndex = 1
    for i, value in ipairs(PING_ORDER) do
        if value == current then
            nextIndex = (i % #PING_ORDER) + 1
            break
        end
    end
    C_PartyInfo.SetRestrictPings(PING_ORDER[nextIndex])
end

-- ============================================================
-- Build the panel
-- ============================================================

local panel, header, body
local titleText, countPill, collapseButton
local actionButtons = {}
local markerButtons = {}
local worldButtons = {}
local convertButton, pingButton

local function UpdateCollapseIcon()
    -- "—" when expanded, "+" when collapsed.
    collapseButton.vBar:SetShown(ns.db.collapsed)
end

local function CreateHeader()
    header = CreateFrame("Frame", nil, panel)
    header:SetAllPoints(panel)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")

    AddShadow(header, false, true)
    local bg = GradientTexture(header, "BACKGROUND", C.headTop, C.headBottom)
    bg:SetAllPoints()
    AddBorder(header, "TLR", C.border)

    -- Class-colored line at the bottom of the header (fades to the right).
    local line = header:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(1, 1, 1, 1)
    line:SetGradient("HORIZONTAL", CreateColor(A.r, A.g, A.b, 1), CreateColor(A.r, A.g, A.b, 0.15))
    line:SetPoint("BOTTOMLEFT", 0, 0)
    line:SetPoint("BOTTOMRIGHT", 0, 0)
    line:SetHeight(2)

    -- Small accent bar before the title.
    local bar = SolidTexture(header, "ARTWORK", { A.r, A.g, A.b, 1 })
    bar:SetSize(3, 12)
    bar:SetPoint("LEFT", PAD, 1)

    titleText = header:CreateFontString(nil, "OVERLAY")
    SetFont(titleText, 12, C.text)
    titleText:SetPoint("LEFT", bar, "RIGHT", 6, 0)

    header:SetScript("OnDragStart", function()
        if ns.db.locked then
            return
        end
        if InCombatLockdown() then
            ns.Print(L.COMBAT_BLOCKED)
            return
        end
        panel:StartMoving()
    end)
    header:SetScript("OnDragStop", function()
        panel:StopMovingOrSizing()
        ns.SavePosition()
    end)
    header:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L.TITLE, 1, 1, 1)
        GameTooltip:AddLine(ns.db.locked and L.TIP_LOCKED or L.TIP_DRAG, nil, nil, nil, true)
        GameTooltip:AddLine(L.TIP_OPTIONS, nil, nil, nil, true)
        GameTooltip:Show()
    end)
    header:SetScript("OnLeave", GameTooltip_Hide)
    header:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" then
            ns.OpenOptions()
        end
    end)
end

local function CreateCollapseButton()
    collapseButton = CreateFrame("Button", nil, header, "SecureHandlerClickTemplate")
    collapseButton:SetSize(20, 20)
    collapseButton:SetPoint("RIGHT", -4, 1)

    collapseButton.hover = SolidTexture(collapseButton, "BACKGROUND", { 1, 1, 1, 0.08 })
    collapseButton.hover:SetAllPoints()
    collapseButton.hover:Hide()

    collapseButton.hBar = SolidTexture(collapseButton, "ARTWORK", C.text)
    collapseButton.hBar:SetSize(9, 2)
    collapseButton.hBar:SetPoint("CENTER")
    collapseButton.vBar = SolidTexture(collapseButton, "ARTWORK", C.text)
    collapseButton.vBar:SetSize(2, 9)
    collapseButton.vBar:SetPoint("CENTER")

    local function AfterCollapseClick()
        ns.db.collapsed = not body:IsShown()
        UpdateCollapseIcon()
    end

    -- Secure path (works in combat) if the secure handler template applied
    -- correctly; otherwise a plain toggle that only works out of combat.
    local setFrameRef = collapseButton.SetFrameRef or SecureHandlerSetFrameRef
    if setFrameRef and collapseButton:GetScript("OnClick") then
        setFrameRef(collapseButton, "body", body)
        collapseButton:SetAttribute("_onclick", [[
            local b = self:GetFrameRef("body")
            if b:IsShown() then b:Hide() else b:Show() end
        ]])
        collapseButton:HookScript("OnClick", AfterCollapseClick)
    else
        collapseButton:SetScript("OnClick", function()
            if InCombatLockdown() then
                ns.Print(L.COMBAT_BLOCKED)
                return
            end
            body:SetShown(not body:IsShown())
            AfterCollapseClick()
        end)
    end

    collapseButton:HookScript("OnEnter", function(self)
        self.hover:Show()
        self.hBar:SetColorTexture(A.r, A.g, A.b, 1)
        self.vBar:SetColorTexture(A.r, A.g, A.b, 1)
    end)
    collapseButton:HookScript("OnLeave", function(self)
        self.hover:Hide()
        self.hBar:SetColorTexture(C.text[1], C.text[2], C.text[3], 1)
        self.vBar:SetColorTexture(C.text[1], C.text[2], C.text[3], 1)
    end)
end

local function CreateCountPill()
    countPill = CreateFrame("Frame", nil, header)
    countPill:SetHeight(16)
    countPill:SetPoint("RIGHT", collapseButton, "LEFT", -6, 0)
    local bg = SolidTexture(countPill, "BACKGROUND", { A.r, A.g, A.b, 0.16 })
    bg:SetAllPoints()
    AddBorder(countPill, "TBLR", { A.r, A.g, A.b, 0.35 })
    countPill.text = countPill:CreateFontString(nil, "OVERLAY")
    SetFont(countPill.text, 10, C.text)
    countPill.text:SetPoint("CENTER", 0, 0)
end

local function CreateBody()
    body = CreateFrame("Frame", nil, panel)
    body:SetPoint("TOPLEFT", panel, "BOTTOMLEFT", 0, 0)
    body:SetPoint("TOPRIGHT", panel, "BOTTOMRIGHT", 0, 0)

    AddShadow(body, true, false)
    local bg = GradientTexture(body, "BACKGROUND", C.bgTop, C.bgBottom)
    bg:SetAllPoints()
    AddBorder(body, "BLR", C.border)
end

local function CreateMarkerRows(y)
    -- ---------- Target markers (secure "raidtarget" buttons) ----------
    CreateSectionLabel(body, L.SECTION_MARKERS, y)
    y = y - 16

    for i = 1, ICONS_PER_ROW do
        local isClear = (i == ICONS_PER_ROW)
        local button = CreateIconButton(body, isClear and CLEAR_ICON or (RAID_ICON .. i))
        button:SetPoint("TOPLEFT", PAD + (i - 1) * (ICON + ICON_GAP), y)
        RegisterSecureClicks(button)
        button:SetAttribute("type", "raidtarget")
        button:SetAttribute("unit", "target")
        button:SetAttribute("raidtarget", isClear and 0 or i)
        button:SetAttribute("marker", isClear and 0 or i)
        button:SetAttribute("action", isClear and "clear" or "toggle")
        button.markerIndex = (not isClear) and i or nil
        button.tooltipTitle = isClear and L.CLEAR_MARKER or _G["RAID_TARGET_" .. i]
        button.tooltip = isClear and L.TIP_CLEAR_MARKER or L.TIP_MARKER
        button:HookScript("OnClick", function()
            if not UnitExists("target") then
                ns.Print(L.NO_TARGET)
            end
        end)
        markerButtons[i] = button
    end
    y = y - ICON - 12

    -- ---------- World markers (secure "worldmarker" buttons) ----------
    CreateSectionLabel(body, L.SECTION_WORLD, y)
    y = y - 16

    for i = 1, ICONS_PER_ROW do
        local isClear = (i == ICONS_PER_ROW)
        -- Same visual order as the target markers row; translate the icon
        -- at this position to Blizzard's world marker number.
        local texture = isClear and CLEAR_ICON or (RAID_ICON .. i)
        local marker = RAID_ICON_TO_WORLD_MARKER[i]
        local button = CreateIconButton(body, texture)
        button:SetPoint("TOPLEFT", PAD + (i - 1) * (ICON + ICON_GAP), y)
        RegisterSecureClicks(button)
        button:SetAttribute("type", "worldmarker")
        if isClear then
            -- No marker index = clear all world markers.
            button:SetAttribute("action", "clear")
            button.tooltipTitle = L.CLEAR_WORLD
            button.tooltip = L.TIP_CLEAR_WORLD
        else
            button:SetAttribute("marker", marker)
            button:SetAttribute("action1", "set")
            button:SetAttribute("action2", "clear")
            button.tooltipTitle = _G["WORLD_MARKER" .. marker] or _G["RAID_TARGET_" .. i] or (L.SECTION_WORLD .. " " .. marker)
            button.tooltip = L.TIP_WORLD
        end
        worldButtons[i] = button
    end
    return y - ICON - 12
end

local function CreateActionRows(y)
    CreateSectionLabel(body, L.SECTION_ACTIONS, y)
    y = y - 16

    local inner = WIDTH - PAD * 2
    local thirdWidth = (inner - ROW_GAP * 2) / 3
    local halfWidth = (inner - ROW_GAP) / 2

    -- ---------- Ready / roles / pull ----------
    local readyButton = CreateTextButton(body, L.READY)
    readyButton:SetWidth(thirdWidth)
    readyButton:SetPoint("TOPLEFT", PAD, y)
    readyButton.tooltipTitle = READY_CHECK or L.READY
    readyButton.tooltip = L.TIP_READY
    readyButton:SetScript("OnClick", function() DoReadyCheck() end)

    local roleButton = CreateTextButton(body, L.ROLES)
    roleButton:SetWidth(thirdWidth)
    roleButton:SetPoint("LEFT", readyButton, "RIGHT", ROW_GAP, 0)
    roleButton.tooltipTitle = ROLE_POLL or L.ROLES
    roleButton.tooltip = L.TIP_ROLES
    roleButton.isRolePoll = true
    roleButton.alwaysClickable = true -- so it can explain why it does nothing
    roleButton:SetScript("OnClick", function()
        if not CanRolePoll() then
            ns.Print(L.ROLES_UNAVAILABLE)
            return
        end
        local poll = (C_PartyInfo and C_PartyInfo.InitiateRolePoll) or InitiateRolePoll
        if poll then
            poll()
        else
            ns.Print(L.ROLES_UNAVAILABLE)
        end
    end)

    local pullButton = CreateTextButton(body, L.PULL)
    pullButton:SetWidth(thirdWidth)
    pullButton:SetPoint("LEFT", roleButton, "RIGHT", ROW_GAP, 0)
    pullButton.tooltipTitle = L.PULL_TITLE
    pullButton.tooltip = L.TIP_PULL
    pullButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    pullButton:SetScript("OnClick", function(_, mouseButton)
        if C_PartyInfo and C_PartyInfo.DoCountdown then
            C_PartyInfo.DoCountdown(mouseButton == "RightButton" and 0 or 10)
        end
    end)

    tinsert(actionButtons, readyButton)
    tinsert(actionButtons, roleButton)
    tinsert(actionButtons, pullButton)
    y = y - ROW_H - ROW_GAP

    -- ---------- Convert / pings ----------
    convertButton = CreateTextButton(body, L.TO_RAID)
    convertButton:SetWidth(halfWidth)
    convertButton:SetPoint("TOPLEFT", PAD, y)
    convertButton.tooltip = L.TIP_CONVERT
    convertButton:SetScript("OnClick", function()
        if IsInRaid() then
            C_PartyInfo.ConvertToParty()
        else
            C_PartyInfo.ConvertToRaid()
        end
    end)

    pingButton = CreateTextButton(body, "")
    pingButton:SetWidth(halfWidth)
    pingButton:SetPoint("LEFT", convertButton, "RIGHT", ROW_GAP, 0)
    pingButton.tooltipTitle = L.PINGS_TITLE
    pingButton.tooltip = L.TIP_PINGS
    pingButton:SetScript("OnClick", function()
        if HasPingAPI() then
            CycleRestrictPings()
            C_Timer.After(0.2, ns.UpdatePanel)
        end
    end)
    y = y - ROW_H - ROW_GAP - 4

    -- ---------- Leave group ----------
    local leaveButton = CreateTextButton(body, PARTY_LEAVE or L.LEAVE, "danger")
    leaveButton:SetPoint("TOPLEFT", PAD, y)
    leaveButton:SetPoint("TOPRIGHT", -PAD, y)
    leaveButton:SetScript("OnClick", function()
        C_PartyInfo.LeaveParty()
    end)
    return y - ROW_H
end

local function CreatePanel()
    panel = CreateFrame("Frame", "BetterPartyPanelFrame", UIParent, "SecureHandlerStateTemplate")
    panel:SetSize(WIDTH, HEADER_H)
    panel:SetMovable(true)
    panel:SetClampedToScreen(true)
    panel:SetFrameStrata("MEDIUM")

    CreateHeader()
    CreateBody()
    CreateCollapseButton()
    CreateCountPill()

    local y = -PAD - 2
    y = CreateMarkerRows(y)
    y = CreateActionRows(y)
    body:SetHeight(-y + PAD)

    ns.panel = panel
end

-- ============================================================
-- Refresh (texts and permissions)
-- ============================================================

local function CountMembers()
    local total = GetNumGroupMembers()
    if total == 0 then
        return 1, 1
    end
    local online = 0
    local ok = pcall(function()
        if IsInRaid() then
            for i = 1, total do
                if UnitIsConnected("raid" .. i) then
                    online = online + 1
                end
            end
        else
            online = 1 -- player
            for i = 1, total - 1 do
                if UnitIsConnected("party" .. i) then
                    online = online + 1
                end
            end
        end
    end)
    if not ok then
        online = total
    end
    return online, total
end

-- Highlights the marker currently on your target.
function ns.UpdateMarkers()
    if not panel then
        return
    end
    local current
    pcall(function()
        current = UnitExists("target") and GetRaidTargetIndex("target") or nil
    end)
    for _, button in ipairs(markerButtons) do
        -- pcall: in Midnight some unit info can be a "secret" value that
        -- can't be compared; in that case we simply don't highlight.
        local isCurrent = false
        pcall(function()
            isCurrent = button.markerIndex ~= nil and button.markerIndex == current
        end)
        button.selected:SetShown(isCurrent)
        button.selectedBar:SetShown(isCurrent)
    end
end

function ns.UpdatePanel()
    if not panel then
        return
    end

    titleText:SetText(IsInRaid() and (RAID or "Raid") or (PARTY or "Party"))
    local online, total = CountMembers()
    countPill.text:SetText(online .. "/" .. total)
    countPill:SetWidth(countPill.text:GetStringWidth() + 12)

    local canLead = CanLead()
    local canMark = CanMark()
    local isLeader = UnitIsGroupLeader("player")

    for _, button in ipairs(actionButtons) do
        if button.isRolePoll then
            SetUsable(button, CanRolePoll(), canLead and L.ROLES_UNAVAILABLE or L.NEED_LEAD)
        else
            SetUsable(button, canLead, L.NEED_LEAD)
        end
    end
    for _, button in ipairs(markerButtons) do
        SetUsable(button, canMark, L.NEED_LEAD)
    end
    for _, button in ipairs(worldButtons) do
        SetUsable(button, canMark and IsInGroup(), IsInGroup() and L.NEED_LEAD or L.NEED_GROUP)
    end

    -- Convert party <-> raid
    if IsInRaid() then
        convertButton.text:SetText(L.TO_PARTY)
        convertButton.tooltipTitle = CONVERT_TO_PARTY or L.TO_PARTY
        SetUsable(convertButton, isLeader and GetNumGroupMembers() <= 5, isLeader and L.TOO_MANY or L.NEED_LEADER)
    else
        convertButton.text:SetText(L.TO_RAID)
        convertButton.tooltipTitle = CONVERT_TO_RAID or L.TO_RAID
        SetUsable(convertButton, isLeader, L.NEED_LEADER)
    end

    -- Ping restriction
    if HasPingAPI() then
        local current = C_PartyInfo.GetRestrictPings()
        pingButton.text:SetText(L.PINGS .. ": " .. (PING_TEXT[current] or L.PINGS_ALL))
        SetUsable(pingButton, isLeader, L.NEED_LEADER)
    else
        pingButton.text:SetText(L.PINGS)
        SetUsable(pingButton, false)
    end

    UpdateCollapseIcon()
    ns.UpdateMarkers()
end

-- ============================================================
-- Layout (position, scale, visibility) - out of combat only
-- ============================================================

function ns.ApplyLayout()
    if not panel then
        CreatePanel()
    end
    if InCombatLockdown() then
        ns.pendingLayout = true
        return
    end
    ns.pendingLayout = false

    local db = ns.db
    panel:ClearAllPoints()
    panel:SetPoint(db.point, UIParent, db.relPoint, db.x, db.y)
    panel:SetScale(db.scale)
    body:SetShown(not db.collapsed)
    RefreshPixelLines()

    -- Show only in a group, unless "always show" is on.
    UnregisterStateDriver(panel, "visibility")
    RegisterStateDriver(panel, "visibility", db.alwaysShow and "show" or "[group] show; hide")

    ns.UpdatePanel()
end

function ns.SavePosition()
    local point, _, relPoint, x, y = panel:GetPoint(1)
    ns.db.point, ns.db.relPoint, ns.db.x, ns.db.y = point, relPoint, x, y
end
