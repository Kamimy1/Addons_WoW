-- Better Party Panel - Core
-- Saved settings, hiding Blizzard's party panel (CompactRaidFrameManager),
-- events and slash commands. The new panel itself lives in Panel.lua.
local ADDON_NAME, ns = ...
local L = ns.L

local MIN_SCALE, MAX_SCALE = 0.5, 2

local DEFAULTS = {
    point = "TOPLEFT",
    relPoint = "TOPLEFT",
    x = 10,
    y = -140,
    scale = 1,
    locked = false,       -- true = can't drag the header
    collapsed = false,
    alwaysShow = false,   -- true = also visible when not in a group
    hideBlizzard = true,  -- hide Blizzard's original panel
}

local function Print(msg)
    print("|cff33ff99" .. L.TITLE .. "|r: " .. msg)
end
ns.Print = Print

-- ============================================================
-- Blizzard's panel
-- ============================================================
-- We don't unregister its events (it also manages the raid frames'
-- visibility); we just move it into a hidden parent so it's never drawn.

local hiddenParent = CreateFrame("Frame")
hiddenParent:Hide()

local originalParent
local pendingBlizzard = false

local function ApplyBlizzardPanel()
    local manager = _G.CompactRaidFrameManager
    if not manager or not ns.db then
        return
    end
    if InCombatLockdown() then
        pendingBlizzard = true
        return
    end
    pendingBlizzard = false

    originalParent = originalParent or manager:GetParent() or UIParent
    if ns.db.hideBlizzard then
        manager:SetParent(hiddenParent)
    elseif manager:GetParent() == hiddenParent then
        manager:SetParent(originalParent)
    end
end
ns.ApplyBlizzardPanel = ApplyBlizzardPanel

-- ============================================================
-- Public actions (used by options and slash commands)
-- ============================================================

function ns.SetScale(scale)
    if InCombatLockdown() then
        Print(L.COMBAT_BLOCKED)
        return
    end
    scale = math.max(MIN_SCALE, math.min(MAX_SCALE, scale))
    ns.db.scale = math.floor(scale * 20 + 0.5) / 20 -- 5% steps
    ns.ApplyLayout()
end

function ns.SetOption(key, value)
    ns.db[key] = value
    if key == "hideBlizzard" then
        ApplyBlizzardPanel()
    else
        ns.ApplyLayout()
    end
end

function ns.Reset()
    if InCombatLockdown() then
        Print(L.COMBAT_BLOCKED)
        return
    end
    for k, v in pairs(DEFAULTS) do
        ns.db[k] = v
    end
    ns.ApplyLayout()
    ApplyBlizzardPanel()
    if ns.RefreshOptionsUI then
        ns.RefreshOptionsUI()
    end
    Print(L.RESET_DONE)
end

-- ============================================================
-- Events
-- ============================================================

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("GROUP_ROSTER_UPDATE")
events:RegisterEvent("PARTY_LEADER_CHANGED")
events:RegisterEvent("UNIT_CONNECTION")
events:RegisterEvent("PLAYER_TARGET_CHANGED")
events:RegisterEvent("RAID_TARGET_UPDATE")

events:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 == ADDON_NAME then
            BetterPartyPanelDB = BetterPartyPanelDB or {}
            local db = BetterPartyPanelDB
            for k, v in pairs(DEFAULTS) do
                if db[k] == nil then
                    db[k] = v
                end
            end
            ns.db = db
            ns.ApplyLayout()
            ApplyBlizzardPanel()
        elseif ns.db and arg1 == "Blizzard_CompactRaidFrames" then
            ApplyBlizzardPanel()
        end
    elseif event == "PLAYER_ENTERING_WORLD" then
        ApplyBlizzardPanel()
        ns.UpdatePanel()
    elseif event == "PLAYER_REGEN_ENABLED" then
        if ns.pendingLayout then
            ns.ApplyLayout()
        end
        if pendingBlizzard then
            ApplyBlizzardPanel()
        end
        ns.UpdatePanel()
    elseif event == "PLAYER_TARGET_CHANGED" or event == "RAID_TARGET_UPDATE" then
        ns.UpdateMarkers()
    else
        ns.UpdatePanel()
    end
end)

-- ============================================================
-- Slash commands
-- ============================================================

SLASH_BETTERPARTYPANEL1 = "/bpp"
SLASH_BETTERPARTYPANEL2 = "/betterpartypanel"

SlashCmdList.BETTERPARTYPANEL = function(msg)
    msg = strtrim(msg or ""):lower()
    if msg == "" or msg == "options" or msg == "opciones" or msg == "config" then
        ns.OpenOptions()
    elseif msg == "lock" or msg == "bloquear" then
        ns.SetOption("locked", not ns.db.locked)
        Print(ns.db.locked and L.LOCKED or L.UNLOCKED)
        if ns.RefreshOptionsUI then
            ns.RefreshOptionsUI()
        end
    elseif msg == "show" or msg == "mostrar" then
        ns.SetOption("alwaysShow", not ns.db.alwaysShow)
        if ns.RefreshOptionsUI then
            ns.RefreshOptionsUI()
        end
    elseif msg == "reset" then
        ns.Reset()
    else
        Print(L.HELP)
    end
end
