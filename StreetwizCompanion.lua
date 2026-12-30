-- Streetwiz Companion. WoW writes the per-character table on logout or /reload.
local events = CreateFrame("Frame")
local ready, queued = false, false
local identity

-- Never attempt to inspect a value restricted by the game.
local function visible(value)
    return not issecretvalue or not issecretvalue(value)
end

local function integer(value)
    return visible(value) and type(value) == "number" and value == math.floor(value)
end

local function identifier(value)
    return integer(value) and value > 0 and value < 100000000
end

-- Some reputation groups may be folded. Query known IDs without changing the UI.
local common = {
    21, 59, 67, 68, 76, 81, 87, 92, 93, 169, 270, 349, 369, 470, 471,
    510, 529, 530, 576, 577, 609, 630, 729, 730, 749, 809, 889, 890,
    909, 910, 2586, 2587, 2641, 2740, 2747, 2758, 2765, 2778, 2779,
    2782, 2787, 2798, 2819, 2826, 2827
}

local function reputation(previous)
    local api = C_Reputation
    if not api or not api.GetNumFactions or not api.GetFactionDataByIndex then return end
    local count = api.GetNumFactions()
    if not integer(count) or count < 1 or count > 2000 then return end
    local reps, seen = {}, 0
    local function collect(get, key)
        local d = get(key)
        if not visible(d) or type(d) ~= "table" then return end
        if not visible(d.isHeader) or not visible(d.isHeaderWithRep) then return end
        if d.isHeader and not d.isHeaderWithRep then return end
        local id, points = d.factionID, d.currentStanding
        if not identifier(id) or not integer(points) then return end
        if points < -42000 or points > 43000 then return end
        if not integer(d.reaction) or d.reaction < 1 or d.reaction > 8 then return end
        local k = "f" .. id
        if reps[k] == nil then seen = seen + 1 end
        reps[k] = points
    end
    for i = 1, count do pcall(collect, api.GetFactionDataByIndex, i) end
    if api.GetFactionDataByID then
        local function byID(id)
            if identifier(id) and reps["f" .. id] == nil then
                pcall(collect, api.GetFactionDataByID, id)
            end
        end
        for _, id in ipairs(common) do byID(id) end
        if type(previous) == "table" then
            for key in pairs(previous) do
                if type(key) == "string" then byID(tonumber(key:match("^f(%d+)$"))) end
            end
        end
    end
    if seen > 0 then return reps, seen end
end

local function quests()
    local api = C_QuestLog
    if not api or not api.GetNumQuestLogEntries or not api.GetInfo then return end
    local rows, total = api.GetNumQuestLogEntries()
    if not integer(rows) or rows < 0 or rows > 1000 then return end
    local active, seen = {}, 0
    for i = 1, rows do
        local d = api.GetInfo(i)
        if not visible(d) or type(d) ~= "table" or not visible(d.isHeader) then return end
        if not d.isHeader then
            local id = d.questID
            if not identifier(id) then return end
            local k = "q" .. id
            if not active[k] then
                active[k] = true
                seen = seen + 1
            end
        end
    end
    -- Do not treat hidden entries or a failed read as an empty quest log.
    if not visible(total) or (integer(total) and total > seen) then return end
    if rows == 0 and total ~= 0 then return end
    return active, seen
end

local function capture()
    if not ready then return end
    local guid = UnitGUID("player")
    if not visible(guid) or type(guid) ~= "string" or not guid:match("^Player%-") then return end
    if identity and identity ~= guid then return end
    identity = guid
    local db = StreetwizCompanionDB
    if type(db) ~= "table" or db.schema ~= 1 or db.guid ~= guid then
        db = {schema = 1, guid = guid}
    end
    local stamp = GetServerTime()
    if not integer(stamp) or stamp < 1 then return end
    local ok, reps, nr = pcall(reputation, db.reps)
    if ok and reps then
        db.reps, db.repCount, db.repTime = reps, nr, stamp
    end
    local success, active, nq = pcall(quests)
    if success and active then
        db.active, db.questCount, db.questTime = active, nq, stamp
    end
    StreetwizCompanionDB = db
end

local function schedule()
    if queued or not ready then return end
    queued = true
    C_Timer.After(1, function()
        queued = false
        capture()
    end)
end

events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("UPDATE_FACTION")
events:RegisterEvent("QUEST_LOG_UPDATE")
events:RegisterEvent("PLAYER_LOGOUT")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGOUT" then
        capture()
        ready = false
        return
    end
    if event == "PLAYER_ENTERING_WORLD" then ready = true end
    schedule()
end)

SLASH_STREETWIZCOMPANION1 = "/swcomp"
SlashCmdList.STREETWIZCOMPANION = function()
    capture()
    local db = StreetwizCompanionDB or {}
    print("Streetwiz Companion 0.1.0 | Factions", db.repCount or "-", "| Quests", db.questCount or "-", "| Save with /reload")
end
