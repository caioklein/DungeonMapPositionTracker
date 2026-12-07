local _, atlas = ...

local function flag(value)
    return not (issecretvalue and issecretvalue(value)) and (value == true or value == 1)
end

local function read(fields, name, ...)
    local get = fields and fields[name]
    if type(get) == "function" then
        local ok, result = pcall(get, ...)
        if ok and not (issecretvalue and issecretvalue(result)) then return result end
    end
end

function atlas.QuestPinStatus()
    local api, db = Questie and Questie.API, LibQuestieDB
    if not (api and db and db.Quest and db.Npc and db.Item and db.Object and C_QuestLog) then
        return "Enable Questie and QuestieDB to see dungeon quests."
    end
    if not api.isReady then return "Questie is loading." end
end

local zoneData, parents, aliases

local function dungeonAreas(db, instance)
    local zones = read(db.Support, "Get", "ZoneDB")
    if not zones then return function() return false end end
    if zones ~= zoneData then
        zoneData, parents, aliases = zones, {}, {}
        local data = zones.private or {}
        for _, key in ipairs({ "subZoneToParentZone", "subZoneToParentZoneOverride" }) do
            local source = data[key]
            if type(source) == "string" then
                for area, parent in source:gmatch("%[(%d+)%]%s*=%s*(%d+)") do
                    parents[tonumber(area)] = tonumber(parent)
                end
            elseif type(source) == "table" then
                for area, parent in pairs(source) do parents[area] = parent end
            end
        end
        for area, record in pairs(data.dungeons or {}) do
            for _, alias in ipairs(record[2] or {}) do aliases[alias] = area end
        end
    end
    local root = zones.instanceIdToAreaId and zones.instanceIdToAreaId[instance]
    root = root and (aliases[root] or root)
    return function(area)
        -- A bounded walk also handles circular aliases in provider data.
        for _ = 1, 12 do
            if not (area and root) then return false end
            area = aliases[area] or area
            if area == root then return true end
            area = parents[area]
        end
        return false
    end
end

local function hasSpawn(spawns, inDungeon)
    if type(spawns) ~= "table" then return false end
    for area in pairs(spawns) do
        if inDungeon(area) then return true end
    end
    return false
end

local function mapPoint(dungeon, location)
    if not location then return end
    if location.boss then
        for page, floor in ipairs(dungeon.floors) do
            local boss = floor.bosses and floor.bosses[location.boss]
            if boss then
                local x, y = atlas.ArtPoint(floor, boss[1], boss[2])
                if x then return page, x, y end
            end
        end
    elseif location.page and dungeon.floors[location.page] then
        local x, y = atlas.ArtPoint(dungeon.floors[location.page], location.x, location.y)
        if x then return location.page, x, y end
    end
end

local objectiveTypes = { npc = "monster", object = "object", item = "item", trigger = "event" }

local function matchObjective(step, steps, objectives)
    local nameMatch, typeMatch, nameCount, typeCount = nil, nil, 0, 0
    local name = step.name and step.name:lower()
    for _, objective in ipairs(objectives) do
        local text = atlas.Text(objective.text)
        if name and name ~= "" and text and text:lower():find(name, 1, true) then
            nameMatch, nameCount = objective, nameCount + 1
        end
        if atlas.Text(objective.type) == objectiveTypes[step.kind] then
            typeMatch, typeCount = objective, typeCount + 1
        end
    end
    if nameCount == 1 then return nameMatch end
    if #steps == 1 and #objectives == 1 then return objectives[1] end
    if typeCount == 1 then
        for _, other in ipairs(steps) do
            if other ~= step and other.kind == step.kind then return end
        end
        return typeMatch
    end
end

local function isFinished(objective)
    local done, needed = atlas.Number(objective.numFulfilled), atlas.Number(objective.numRequired)
    return flag(objective.finished) or (done and needed and needed > 0 and done >= needed)
end

local function questEntries(dungeon, db, inDungeon, questID, title, entries)
    local locations = atlas.questLocations[dungeon.id] or {}
    local steps = {}
    local function addStep(kind, id, name, spawns)
        if not atlas.Number(id) then return end
        local entity = kind == "npc" and db.Npc or kind == "object" and db.Object or kind == "item" and db.Item
        local step = { kind = kind, id = id, name = atlas.Text(name) or atlas.Text(read(entity, "name", id)), sources = {} }
        steps[#steps + 1] = step
        local function addSource(sourceKind, sourceID, data)
            if not atlas.Number(sourceID) then return end
            local fields = sourceKind == "npc" and db.Npc or sourceKind == "object" and db.Object
            local sourceLocations = locations[sourceKind]
            local location = sourceLocations and sourceLocations[sourceID]
            local points = data or read(fields, "spawns", sourceID)
            local hasPoints = type(points) == "table" and next(points) ~= nil
            local area = read(fields, "zoneID", sourceID)
            if hasPoints or area or location then step.hasSource = true end
            if location or hasSpawn(points, inDungeon) or (not hasPoints and inDungeon(area)) then
                step.sources[#step.sources + 1] = {
                    kind = sourceKind, id = sourceID, location = location,
                    name = atlas.Text(read(fields, "name", sourceID)),
                }
            end
        end
        if kind == "item" then
            for _, npc in ipairs(read(db.Item, "npcDrops", id) or {}) do addSource("npc", npc) end
            for _, object in ipairs(read(db.Item, "objectDrops", id) or {}) do addSource("object", object) end
        else
            addSource(kind, id, spawns)
        end
    end

    local turnIn = flag(read(C_QuestLog, "ReadyForTurnIn", questID)) or flag(read(C_QuestLog, "IsComplete", questID))
    local objectives = {}
    if turnIn then
        local finishers = read(db.Quest, "finishedBy", questID) or {}
        for group, kind in ipairs({ "npc", "object" }) do
            for _, id in ipairs(finishers[group] or {}) do addStep(kind, id) end
        end
    else
        objectives = read(C_QuestLog, "GetQuestObjectives", questID) or {}
        local data = read(db.Quest, "objectives", questID) or {}
        for group, kind in ipairs({ "npc", "object", "item" }) do
            for _, row in ipairs(data[group] or {}) do addStep(kind, row[1]) end
        end
        for _, row in ipairs(data[5] or {}) do
            for _, id in ipairs(row[1] or {}) do addStep("npc", id, row[3]) end
        end
        local trigger = read(db.Quest, "triggerEnd", questID)
        if trigger then addStep("trigger", questID, trigger[1], trigger[2]) end
    end

    local categoryMatches = inDungeon(read(db.Quest, "zoneOrSort", questID))
    if #steps == 0 and categoryMatches and not turnIn then
        for _, objective in ipairs(objectives) do
            if not isFinished(objective) then
                entries[#entries + 1] = { questID = questID, title = title, text = atlas.Text(objective.text) or "Objective" }
            end
        end
    end
    for _, step in ipairs(steps) do
        local objective = not turnIn and matchObjective(step, steps, objectives)
        if not (objective and isFinished(objective)) then
            local text = turnIn and ("Turn in to " .. (step.name or "quest finisher"))
                or (objective and atlas.Text(objective.text)) or step.name or "Objective"
            if #step.sources == 0 and categoryMatches and not step.hasSource and not turnIn then
                step.sources[1] = { kind = step.kind, id = step.id }
            end
            local pins, seen = {}, {}
            for _, source in ipairs(step.sources) do
                local key = source.kind .. ":" .. source.id
                if not seen[key] then
                    seen[key] = true
                    local location = source.location
                    local page, x, y
                    if turnIn or objective then page, x, y = mapPoint(dungeon, location) end
                    pins[#pins + 1] = {
                        kind = source.kind, id = source.id, name = source.name,
                        room = location and location.room, boss = location and location.boss,
                        page = page, x = x, y = y,
                    }
                end
            end
            if #pins > 0 then
                local pin
                for _, candidate in ipairs(pins) do
                    if candidate.page then pin = candidate; break end
                end
                entries[#entries + 1] = {
                    questID = questID, title = title, text = text, turnIn = turnIn,
                    target = pin, sources = pins,
                    progressUnknown = not turnIn and not objective,
                }
            end
        end
    end
end

function atlas.DungeonQuestPins(dungeon)
    local entries = {}
    if not dungeon or atlas.QuestPinStatus() then return entries end
    local db = LibQuestieDB
    local inDungeon = dungeonAreas(db, dungeon.id)
    local count = atlas.Number(read(C_QuestLog, "GetNumQuestLogEntries")) or 0
    for index = 1, count do
        local info = read(C_QuestLog, "GetInfo", index)
        local id = info and atlas.Number(info.questID)
        if id and id > 0 and not flag(info.isHeader) then
            local title = atlas.Text(info.title) or atlas.Text(read(db.Quest, "name", id)) or ("Quest " .. id)
            questEntries(dungeon, db, inDungeon, id, title, entries)
        end
    end
    return entries
end
