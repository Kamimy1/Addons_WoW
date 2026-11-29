-- QuestCompleteOnlySound
-- Plays a custom sound the moment a quest's objectives become fully complete.
--
-- ADDON_NAME: the folder/addon name, provided automatically by the client.
-- ns: a private table shared across every file of this addon (the second
--     vararg). We use it to expose a couple of things to the options panel
--     (QuestCompleteOnlySound_Options.lua) without creating extra globals.
local ADDON_NAME, ns = ...

-- Full path to the bundled sound file.
local SOUND_FILE = "Interface\\AddOns\\" .. ADDON_NAME .. "\\QuestComplete_Sound.ogg"

-- Default values used the first time the addon runs (before QCOSDB exists)
-- and to backfill any missing keys after an update.
local DEFAULTS = {
    enabled = true,
    volume = 100,
}
ns.DEFAULTS = DEFAULTS

local frame = CreateFrame("Frame")

-- Tracks whether we've already seen each quest reach a "complete" state,
-- keyed by questID. This is what lets us detect the incomplete -> complete
-- transition instead of firing every time the quest log updates.
local questStates = {}

-- QUEST_LOG_UPDATE can fire many times in quick succession (e.g. while
-- loading in, or when several quests update at once). These two variables
-- let us collapse a burst of events into a single scan.
local scanPending = false
local pendingCanPlaySound = false

-- How long (seconds) the master volume stays reduced while the sound plays.
local SOUND_DURATION = 3

-- The player's real master volume while we have it temporarily lowered
-- (nil when we're not touching it), plus a counter so that overlapping
-- plays only restore the volume after the LAST one finishes.
local savedMasterVolume = nil
local restoreToken = 0

local function RestoreMasterVolume()
    if savedMasterVolume ~= nil then
        SetCVar("Sound_MasterVolume", savedMasterVolume)
        savedMasterVolume = nil
    end
end
ns.RestoreMasterVolume = RestoreMasterVolume

-- Plays the completion sound at the volume stored in QCOSDB.volume (0-100).
--
-- The WoW API has no way to set a volume per PlaySoundFile call. The slider
-- is therefore a percentage of the player's OWN master volume: at 100 we
-- don't touch any cvar at all, and below 100 we temporarily scale the master
-- volume down (never up) and restore it once the short sound has finished.
local function PlayQuestCompleteSound()
    local volume = (QCOSDB and QCOSDB.volume) or DEFAULTS.volume
    volume = math.max(0, math.min(100, volume))

    if volume >= 100 then
        -- Play at the player's normal game volume, no cvar changes needed.
        PlaySoundFile(SOUND_FILE, "Master")
        return
    end

    -- Only capture the real volume if we aren't already overriding it
    -- (otherwise a second sound would "save" our lowered value).
    if savedMasterVolume == nil then
        savedMasterVolume = tonumber(GetCVar("Sound_MasterVolume")) or 1
    end

    SetCVar("Sound_MasterVolume", savedMasterVolume * volume / 100)
    PlaySoundFile(SOUND_FILE, "Master")

    restoreToken = restoreToken + 1
    local myToken = restoreToken
    C_Timer.After(SOUND_DURATION, function()
        if myToken == restoreToken then
            RestoreMasterVolume()
        end
    end)
end
ns.PlayQuestCompleteSound = PlayQuestCompleteSound

-- Prints the list of available slash commands to chat.
local function PrintHelp()
    print("|cff33ff99QuestCompleteOnlySound|r commands:")
    print("|cff00ff00/qcos soundtesting|r - Test the quest complete sound.")
    print("|cff00ff00/qcos help|r - Show available commands.")
end

-- Returns whether every objective of the given quest is finished.
-- Return values:
--   true  -> quest exists and all objectives are finished
--   false -> quest exists but at least one objective is unfinished
--   nil   -> quest has no trackable objectives (ignore it)
local function GetQuestObjectiveState(questID)
    if not questID or not C_QuestLog or not C_QuestLog.GetQuestObjectives then
        return nil
    end

    local objectives = C_QuestLog.GetQuestObjectives(questID)
    if not objectives or #objectives == 0 then
        return nil
    end

    for _, objective in ipairs(objectives) do
        if not objective.finished then
            return false
        end
    end

    return true
end

-- Walks the full quest log and plays the sound for any quest that just
-- transitioned from "not complete" to "complete" since the last scan.
--
-- canPlaySound: when false, the scan only records current quest states
-- without playing anything. This is used for the initial login scan and
-- for QUEST_ACCEPTED, so newly accepted or already-complete quests don't
-- trigger a sound the first time we see them.
local function ScanQuestLog(canPlaySound)
    if not C_QuestLog or not C_QuestLog.GetNumQuestLogEntries then
        return
    end

    local shouldPlaySound = false
    local numEntries = C_QuestLog.GetNumQuestLogEntries()

    for index = 1, numEntries do
        local info = C_QuestLog.GetInfo(index)
        if info and not info.isHeader and info.questID then
            local questID = info.questID
            local objectiveState = GetQuestObjectiveState(questID)

            if objectiveState ~= nil then
                -- Only flag a "completed" transition if we previously knew
                -- this quest was NOT complete (or hadn't seen it yet) and it
                -- is now complete.
                if canPlaySound and questStates[questID] ~= true and objectiveState == true then
                    shouldPlaySound = true
                end

                questStates[questID] = objectiveState
            end
        end
    end

    -- Respect the "enabled" toggle from the options panel. QCOSDB may not
    -- exist yet (e.g. very first load before ADDON_LOADED runs), in which
    -- case we default to enabled.
    if shouldPlaySound and (not QCOSDB or QCOSDB.enabled ~= false) then
        PlayQuestCompleteSound()
    end
end

-- Debounces quest log scans: several QUEST_LOG_UPDATE events firing in the
-- same frame/tick only result in a single scan 0.2s later.
local function QueueScan(canPlaySound)
    if scanPending then
        -- If any queued call says "don't play a sound", keep it that way,
        -- so we never play a sound for an update we were told to ignore.
        pendingCanPlaySound = pendingCanPlaySound and canPlaySound
        return
    end

    scanPending = true
    pendingCanPlaySound = canPlaySound

    C_Timer.After(0.2, function()
        local playSoundForThisScan = pendingCanPlaySound
        scanPending = false
        pendingCanPlaySound = false
        ScanQuestLog(playSoundForThisScan)
    end)
end

frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("QUEST_ACCEPTED")
frame:RegisterEvent("QUEST_LOG_UPDATE")
frame:RegisterEvent("QUEST_REMOVED")
frame:RegisterEvent("PLAYER_LOGOUT")

frame:SetScript("OnEvent", function(_, event, ...)
    if event == "PLAYER_LOGOUT" then
        -- Never let a temporarily lowered volume get saved to the config
        -- if the player logs out / reloads while the sound is playing.
        RestoreMasterVolume()
        return
    end

    if event == "ADDON_LOADED" then
        local loadedAddonName = ...
        if loadedAddonName == ADDON_NAME then
            -- QCOSDB is the SavedVariable declared in the .toc file. Create
            -- it on first run and backfill any missing keys (e.g. after an
            -- addon update that adds a new setting).
            QCOSDB = QCOSDB or {}
            if QCOSDB.enabled == nil then
                QCOSDB.enabled = DEFAULTS.enabled
            end
            if QCOSDB.volume == nil then
                QCOSDB.volume = DEFAULTS.volume
            end

            -- If the options panel already built its widgets, make sure
            -- they reflect the saved values now that QCOSDB is ready.
            if ns.RefreshOptionsUI then
                ns.RefreshOptionsUI()
            end
        end
        return
    end

    if event == "PLAYER_LOGIN" then
        -- Initial scan on login: record the current state of every quest
        -- without playing a sound, so already-complete quests don't trigger
        -- it the moment you log in.
        ScanQuestLog(false)
        return
    end

    if event == "QUEST_ACCEPTED" then
        -- Newly accepted quests shouldn't play a sound even if they happen
        -- to start in a completed state.
        QueueScan(false)
        return
    end

    if event == "QUEST_REMOVED" then
        -- Forget the state of a quest once it's turned in/abandoned, so if
        -- it's picked up again later it's treated as a fresh quest.
        local questID = ...
        if questID then
            questStates[questID] = nil
        end
        return
    end

    if event == "QUEST_LOG_UPDATE" then
        -- Regular quest progress updates: allowed to trigger the sound.
        QueueScan(true)
    end
end)

SLASH_QCOS1 = "/qcos"
SlashCmdList["QCOS"] = function(message)
    message = string.lower(message or "")
    message = string.match(message, "^%s*(.-)%s*$")

    if message == "soundtesting" then
        -- Always plays, even if the sound is disabled in the options panel,
        -- since this is an explicit manual test.
        PlayQuestCompleteSound()
    elseif message == "help" then
        PrintHelp()
    end
end
