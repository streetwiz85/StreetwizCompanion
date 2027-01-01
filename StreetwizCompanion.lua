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

-- Missing data is different from zero. Keep each quest independent.
local function status(value)
    if not visible(value) then return end
    if value == true or value == 1 then return 1 end
    if value == false or value == 0 then return 0 end
    if value == -1 then return -1 end
end

local function questState(api, info, id)
    if status(info.isFailed) == 1 or status(info.isComplete) == -1 then return -1 end
    if api.IsComplete then
        local ok, value = pcall(api.IsComplete, id)
        if ok and status(value) then return status(value) end
    end
    return status(info.isComplete)
end

local function amount(n)
    if integer(n) and n >= 0 and n < 100000000 then return n end
    return -1
end

-- Compact records use four leading separators. Labels may contain slashes.
local function objective(row)
    if not visible(row) or type(row) ~= "table" then return end
    local text, kind = row.text, row.type
    if not visible(text) or type(text) ~= "string" or #text > 480 then text = "" end
    if not visible(kind) or type(kind) ~= "string" or not kind:match("^%a+$") or #kind > 24 then kind = "other" end
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub('[%c"\\|]', ' ')
    return table.concat({amount(row.numFulfilled), amount(row.numRequired),
        status(row.finished) or -1, kind, text}, "/")
end

local function collectObjectives(api, id, key, result)
    if not api.GetQuestObjectives then return end
    local list = api.GetQuestObjectives(id)
    if not visible(list) or type(list) ~= "table" then return end
    for i = 1, math.min(#list, 32) do
        local ok, record = pcall(objective, list[i])
        if ok and record then result[key .. "o" .. i] = record end
    end
end

local function quests()
    local api = C_QuestLog
    if not api or not api.GetNumQuestLogEntries or not api.GetInfo then return end
    local rows, total = api.GetNumQuestLogEntries()
    if not integer(rows) or rows < 0 or rows > 1000 then return end
    local active, seen, states, objectives = {}, 0, {}, {}
    for i = 1, rows do
        local d = api.GetInfo(i)
        if not visible(d) or type(d) ~= "table" or not visible(d.isHeader) then return end
        if not d.isHeader then
            local id = d.questID
            if not identifier(id) then return end
            local k = "q" .. id
            if not active[k] then
                active[k] = true
                local ok, value = pcall(questState, api, d, id)
                if ok then states[k] = value end
                pcall(collectObjectives, api, id, k, objectives)
                seen = seen + 1
            end
        end
    end
    -- Do not treat hidden entries or a failed read as an empty quest log.
    if not visible(total) or (integer(total) and total > seen) then return end
    if rows == 0 and total ~= 0 then return end
    return active, seen, states, objectives
end

-- Only consume a server response. A missing response does not imply a free ID.
local raidPending = false
local function requestRaids()
    if ready and type(RequestRaidInfo) == "function" then pcall(RequestRaidInfo) end
end

local function raidLabel(value)
    if not visible(value) or type(value) ~= "string" then return end
    if #value == 0 or #value > 180 or value:find('[%c/|"\\]') then return end
    return value
end

local function raidSnapshot(stamp)
    if type(GetNumSavedInstances) ~= "function" or type(GetSavedInstanceInfo) ~= "function" then return end
    local count = GetNumSavedInstances()
    if not integer(count) or count < 0 or count > 200 then return end
    local log, found = {}, 0
    for i = 1, count do
        local name, _, reset, _, locked, _, _, isRaid, _, _, total, progress = GetSavedInstanceInfo(i)
        if not visible(isRaid) or type(isRaid) ~= "boolean" then return end
        if isRaid then
            if not visible(locked) or type(locked) ~= "boolean" then return end
            if locked then
                if not integer(reset) or reset < 0 or reset > 2678400 then return end
                if reset > 0 then
                    if not raidLabel(name) or not integer(total) or total < 0 or total > 64 then return end
                    if not integer(progress) or progress < 0 or progress > total then return end
                    found = found + 1
                    local key = "r" .. found
                    log[key] = name .. "/" .. (stamp + reset) .. "/" .. total .. "/" .. progress
                    if type(GetSavedInstanceEncounterInfo) == "function" then
                        for j = 1, total do
                            local ok, boss, _, killed = pcall(GetSavedInstanceEncounterInfo, i, j)
                            if ok and raidLabel(boss) and visible(killed) and type(killed) == "boolean" then
                                log[key .. "b" .. j] = (killed and "1/" or "0/") .. boss
                            end
                        end
                    end
                end
            end
        end
    end
    return log, found
end


local function capture()
    if not ready then return end
    local guid = UnitGUID("player")
    if not visible(guid) or type(guid) ~= "string" or not guid:match("^Player%-") then return end
    if identity and identity ~= guid then return end
    identity = guid
    local db = StreetwizCompanionDB
    if type(db) ~= "table" or (db.schema ~= 1 and db.schema ~= 2) or db.guid ~= guid then
        db = {schema = 2, guid = guid}
    end
    local stamp = GetServerTime()
    if not integer(stamp) or stamp < 1 then return end
    local ok, reps, nr = pcall(reputation, db.reps)
    if ok and reps then
        db.reps, db.repCount, db.repTime = reps, nr, stamp
    end
    local success, active, nq, states, objectives = pcall(quests)
    if success and active then
        db.schema, db.states, db.objectives = 2, states, objectives
        db.active, db.questCount, db.questTime = active, nq, stamp
    end
    if raidPending then
        local valid, log, n = pcall(raidSnapshot, stamp)
        raidPending = false
        if valid and log then
            db.raidLog, db.raidCount, db.raidTime = log, n, stamp
        end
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
pcall(events.RegisterEvent, events, "UPDATE_INSTANCE_INFO")
pcall(events.RegisterEvent, events, "BOSS_KILL")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGOUT" then
        capture()
        ready = false
        return
    end
    if event == "PLAYER_ENTERING_WORLD" then
        ready = true
        requestRaids()
    elseif event == "UPDATE_INSTANCE_INFO" and ready then
        raidPending = true
    elseif event == "BOSS_KILL" and ready and type(RequestRaidInfo) == "function" then
        C_Timer.After(3, requestRaids)
    end
    schedule()
end)

SLASH_STREETWIZCOMPANION1 = "/swcomp"
SlashCmdList.STREETWIZCOMPANION = function()
    capture()
    requestRaids()
    local db = StreetwizCompanionDB or {}
    local goals, complete = 0, 0
    for _ in pairs(db.objectives or {}) do goals = goals + 1 end
    for _, state in pairs(db.states or {}) do
        if state == 1 then complete = complete + 1 end
    end
    print("Streetwiz Companion 0.3.0 | Factions", db.repCount or "-", "| Quests", db.questCount or "-",
        "| Objectives", goals, "| Ready", complete, "| Saved raids", db.raidCount or "-", "| Wait for raid info, then /reload")
end
