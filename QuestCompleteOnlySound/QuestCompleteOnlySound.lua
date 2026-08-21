local ADDON_NAME = ...
local SOUND_FILE = "Interface\\AddOns\\" .. ADDON_NAME .. "\\QuestComple_Sound.ogg"

local frame = CreateFrame("Frame")
local questStates = {}
local scanPending = false
local pendingCanPlaySound = false

local function PlayQuestCompleteSound()
    PlaySoundFile(SOUND_FILE, "Master")
end

local function PrintHelp()
    print("|cff33ff99QuestCompleteOnlySound|r commands:")
    print("|cff00ff00/qcos soundtesting|r - Test the quest complete sound.")
    print("|cff00ff00/qcos help|r - Show available commands.")
end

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
                if canPlaySound and questStates[questID] ~= true and objectiveState == true then
                    shouldPlaySound = true
                end

                questStates[questID] = objectiveState
            end
        end
    end

    if shouldPlaySound then
        PlayQuestCompleteSound()
    end
end

local function QueueScan(canPlaySound)
    if scanPending then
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

frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("QUEST_ACCEPTED")
frame:RegisterEvent("QUEST_LOG_UPDATE")
frame:RegisterEvent("QUEST_REMOVED")

frame:SetScript("OnEvent", function(_, event, ...)
    if event == "PLAYER_LOGIN" then
        ScanQuestLog(false)
        return
    end

    if event == "QUEST_ACCEPTED" then
        QueueScan(false)
        return
    end

    if event == "QUEST_REMOVED" then
        local questID = ...
        if questID then
            questStates[questID] = nil
        end
        return
    end

    if event == "QUEST_LOG_UPDATE" then
        QueueScan(true)
    end
end)

SLASH_QCOS1 = "/qcos"
SlashCmdList["QCOS"] = function(message)
    message = string.lower(message or "")
    message = string.match(message, "^%s*(.-)%s*$")

    if message == "soundtesting" then
        PlayQuestCompleteSound()
    elseif message == "help" then
        PrintHelp()
    end
end
