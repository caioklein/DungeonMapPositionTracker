local _, atlas = ...

atlas.names = {
    [33] = "Shadowfang Keep", [34] = "The Stockade", [36] = "The Deadmines",
    [43] = "Wailing Caverns", [47] = "Razorfen Kraul", [48] = "Blackfathom Deeps",
    [70] = "Uldaman", [90] = "Gnomeregan", [109] = "Sunken Temple",
    [129] = "Razorfen Downs", [189] = "Scarlet Monastery", [209] = "Zul'Farrak",
    [229] = "Blackrock Spire", [230] = "Blackrock Depths", [249] = "Onyxia's Lair",
    [289] = "Scholomance", [309] = "Zul'Gurub", [329] = "Stratholme",
    [349] = "Maraudon", [389] = "Ragefire Chasm", [409] = "Molten Core",
    [429] = "Dire Maul", [469] = "Blackwing Lair", [509] = "Ruins of Ahn'Qiraj",
    [531] = "Temple of Ahn'Qiraj",
    [2959] = "City of Dalaran", [2970] = "The Drowned City", [2974] = "Blackmaw Hold",
    [2994] = "Alcaz Prison", [2998] = "Excavation Site: Wetlands", [2999] = "Ruins of Lordaeron",
    [3001] = "Shaper's Terrace", [3039] = "Krol'dok Stronghold", [3065] = "The Hall of Thanes",
}

-- Enter via the west passage, take the east wing into Dark Iron Ingress,
-- then return through Plunder's hall and cross the bridge to the Reliquary.
-- These coordinates use the same native minimap reference as the boss pins.
local hallRoute = {
    { 438, 659 }, { 437, 645 }, { 437, 568 }, { 371, 568 }, { 371, 483 },
    { 399, 483 }, { 413, 493 }, { 442, 508 }, { 442, 532 },
    { 502, 532 }, { 502, 509 }, { 582, 509 }, { 585, 470 },
    { 590, 447 }, { 593, 423 }, { 553, 421 }, { 532, 419 },
    { 506, 414 }, { 478, 424 }, { 438, 430 }, { 437, 397 },
    { 437, 317 }, { 437, 244 },
}
for _, point in ipairs(hallRoute) do
    point[1], point[2] = point[1] / 1002, point[2] / 668
end

function atlas.GetDungeon(id)
    local native = atlas.MapDungeonMaps[id]
    local floors = native or atlas.StandaloneMaps[id]
    local overrides = atlas.overrides[id]
    if not floors and not overrides then return nil end

    local guide = atlas.routeGuide[id] or {}
    local dungeon = {
        id = id, name = atlas.names[id] or ("Instance " .. id), floors = {},
        isRaid = atlas.raidInstances[id] == true,
        levels = guide.levels, finderLevel = guide.finderLevel,
        entrances = atlas.GetEntrances(id, guide.entrances), bossRoutes = guide.bosses or {},
        preferMinimapRoom = id == 289 or id == 230,
    }
    if id == 109 and atlas.temple then
        local temple = atlas.temple
        dungeon.entryFloor, dungeon.entrances, dungeon.bossRoutes = temple.entryFloor, temple.entrances, temple.bossRoutes
        dungeon.guardianTarget, dungeon.guardianReturnStep = temple.guardianTarget, temple.guardianReturnStep
        dungeon.guardianDescentStep = temple.guardianDescentStep
        dungeon.terrainTracking = true
        dungeon.visualSurvey = temple.floors[1].world
        for index, page in ipairs(temple.floors) do
            local floor = {}
            for key, value in pairs(page) do floor[key] = value end
            floor.credit = "Dungeon Map Position Tracker (Blizzard terrain)"
            floor.stack = atlas.floorStacks and atlas.floorStacks[id][index]
            dungeon.floors[index] = floor
        end
        return dungeon
    end
    local pins = atlas.MapDungeonBosses[id] or {}
    local surveyed = atlas.ForeverBossPins[id] or {}
    local references = native and atlas.referenceFloors[id] or {}
    local stackFloors = atlas.floorStacks and atlas.floorStacks[id]
    local count = floors and #floors or 0
    for index in pairs(overrides or {}) do count = math.max(count, index) end
    for index = 1, count do
        local base = floors and floors[index]
        local custom = overrides and overrides[index]
        local reference = references[index]
        local floor = {
            index = index,
            name = base and base.name or (count == 1 and dungeon.name or "Floor " .. index),
            wing = base and base.wing,
            subzones = base and base.subzones,
            tiles = base and base.tiles,
            nativeTiles = native and base and base.tiles,
            texture = base and base.texture,
            texCoord = base and base.texCoord,
            credit = base and (base.credit or (native and "Blizzard Entertainment")),
            yards = base and base.yards,
            anchors = base and base.anchors,
            referenceMapID = reference and reference.mapID,
            world = reference and reference.world,
            width = 1002,
            height = 668,
            stack = stackFloors and stackFloors[index],
        }
        local navigation = atlas.navigation[id] and atlas.navigation[id][index]
        if navigation then
            for key, value in pairs(navigation) do floor[key] = value end
            if navigation.entry then dungeon.entryFloor = index end
        end
        if id == 3065 and index == 1 then floor.paths = { hallRoute } end
        if custom then
            for key, value in pairs(custom) do floor[key] = value end
        end
        local bossPoints = {}
        for name, pin in pairs(pins) do
            if not surveyed[name] and pin[1] == index then bossPoints[name] = { pin[2], pin[3] } end
        end
        for name, pin in pairs(surveyed) do
            if pin[1] == index then bossPoints[name] = { pin[2], pin[3] } end
        end
        for name, pin in pairs(floor.routeBosses or {}) do
            if not bossPoints[name] then bossPoints[name] = pin end
        end
        for name, pin in pairs(floor.bosses or {}) do bossPoints[name] = pin or nil end
        floor.bosses = bossPoints
        dungeon.floors[index] = floor
    end
    return dungeon
end
