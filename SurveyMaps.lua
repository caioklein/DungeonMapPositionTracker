local _, atlas = ...

atlas.blackrockDepthsAliases = {
    ["Gorosh the Dervish"] = "Ring of Law", ["Grizzle"] = "Ring of Law",
    ["Eviscerator"] = "Ring of Law", ["Ok'thor the Breaker"] = "Ring of Law",
    ["Ok'Thor the Breaker"] = "Ring of Law", ["Hedrum the Creeper"] = "Ring of Law",
    ["Anub'shiah"] = "Ring of Law", ["The Vault"] = "Watchman Doomgrip",
    ["Warder Stilgiss & Verek"] = "Warder Stilgiss", ["Chest of The Seven"] = "The Seven",
}
atlas.blackrockSpireAliases = { ["Gizrul the Slavener"] = "Halycon" }

local function copy(source)
    local result = {}
    for key, value in pairs(source) do result[key] = value end
    return result
end

function atlas.MapView(base, in3D)
    if not base then return end
    local survey = atlas.surveys[base.id]
    if not survey and (in3D or base.id ~= 43 and base.id ~= 109) then return atlas.ApplyRoutePresets(base) end
    local view = copy(base)
    view.floors = {}
    local records = survey and (in3D and survey.stack or survey.flat)
    if records then
        view.bossRoutes, view.routes, view.entrances = records.bossRoutes, records.routes, records.entrances
        view.bossNotes = survey.bossNotes
        view.sectionView = in3D or nil
        view.visualSurvey = survey.common
        view.entryFloor = in3D and 1 or base.entryFloor
    end
    for index, record in ipairs(records and records.floors or base.floors) do
        local page = record.page or index
        local floor = copy(base.floors[page])
        for key, value in pairs(record) do floor[key] = value end
        if records then
            floor.index, floor.page = index, page
            floor.anchors = nil
            if in3D then
                floor.stack = copy(record.stack)
                floor.stack.index = index
                floor.stack.wing = record.wing
                floor.credit = "Dungeon Map Position Tracker (Blizzard terrain)"
            else
                floor.auditNote = nil
            end
        end
        if not in3D and (base.id == 43 or base.id == 109) then
            floor.tiles = atlas.MapDungeonMaps[base.id][1].tiles
            floor.texture, floor.texCoord = nil, nil
            floor.credit = "Blizzard Entertainment"
        end
        view.floors[index] = floor
    end
    return atlas.ApplyRoutePresets(view)
end

function atlas.ViewFloor(view, page, previous, route)
    if not view then return end
    if not view.sectionView then return view.floors[page] and page end
    if route then
        local first
        for _, step in ipairs(route.steps or {}) do
            local index = step[1]
            if view.floors[index] and view.floors[index].page == page then
                if index == previous then return index end
                first = first or index
            end
        end
        local start = view.floors[route.start]
        if start and start.page == page then return route.start end
        if first then return first end
    end
    if previous and view.floors[previous] and view.floors[previous].page == page then return previous end
    for index, floor in ipairs(view.floors) do
        if floor.page == page then return index end
    end
end

local function project(bounds, north, east)
    local n, w, s, e = unpack(bounds)
    return (east - w) / (e - w), (north - n) / (s - n)
end

-- Cache the two world-to-art basis vectors with the accepted floor. They
-- transform both small steps and facing without rescoring all the floors.
function atlas.MarkerBasis(base, view, index)
    local survey=atlas.surveys[base.id]
    local floor=base.floors[index]
    local area=atlas.calibration[base.id][index]
    local bounds
    local a,b,c,d,e=1,0,0,0,1
    if survey then
        bounds=view.sectionView and survey.common or floor.world or survey.common
    elseif area then
        bounds=area.world
        if area.referenceArt and floor.referenceToMap then
            a,b,c,d,e=unpack(floor.referenceToMap)
        else
            a,b,c,d,e=atlas.ArtTransform(floor)
        end
    end
    if not a or not bounds then return end
    local ns,ew=bounds[3]-bounds[1],bounds[4]-bounds[2]
    if ns==0 or ew==0 then return end
    return b/ns,a/ew,e/ns,d/ew
end

local function sectionScore(plate, u, v, z, uncertainty)
    local x, y = atlas.PlateCell(plate, u, v)
    if not x then return end
    local columns, rows = unpack(atlas.stackGrid)
    local cell = y * columns + x + 1
    if plate.hit:byte(cell) ~= 49 then return end
    if not z then return 0 end
    local best
    for band, mask in pairs(plate.heights) do
        local vertical = math.max(0, band * 6 - z, z - (band + 1) * 6)
        if vertical <= math.max(9, math.min(24, uncertainty * 2)) then
            for row = math.max(0, y - 1), math.min(rows - 1, y + 1) do
                for col = math.max(0, x - 1), math.min(columns - 1, x + 1) do
                    if mask:byte(row * columns + col + 1) == 49 then
                        local cost = vertical + (math.abs(row - y) + math.abs(col - x)) * 2
                        if not best or cost < best then best = cost end
                    end
                end
            end
        end
    end
    return best
end

function atlas.ViewPosition(base, view, manual, previous)
    local manualPage = manual and view.floors[manual] and view.floors[manual].page or manual
    local page, x, y, source = atlas.Position(base, manualPage)
    local survey = atlas.surveys[base.id]
    if not survey then return page, x, y, source end
    local north, east, z, fix = atlas.NavigationFix()
    if north and fix and fix.confidence and fix.zError > 16 then
        if not page then return end
        z = nil
    elseif not north or not z or not fix or fix.zError > 16 then
        local ok, a, b, c, instance = pcall(UnitPosition, "player")
        a, b, c, instance = atlas.Number(a), atlas.Number(b), atlas.Number(c), atlas.Number(instance)
        if ok and a and b and c and instance == base.id then
            north, east, z, fix = a, b, c, nil
        elseif page then
            local a, b, c, d, e, f = unpack(base.floors[page].stack.world)
            north, east, z, fix = -(d*x + e*y + f), -(a*x + b*y + c), nil, nil
        else
            return
        end
    end
    local u, v = project(survey.common, north, east)
    local chosen, score
    local uncertainty = fix and fix.zError or 0
    local sections = view.sectionView and view.floors or survey.stack.floors
    for index, floor in ipairs(sections) do
        local cost = sectionScore(floor.stack, u, v, z, uncertainty)
        if cost then
            if not z and floor.page ~= page then cost = cost + 4 end
            local displayed = view.sectionView and index or floor.page
            if displayed == previous then cost = cost - (uncertainty > 4 and 3 or 1) end
            if displayed == manual then cost = cost - 1 end
            if not chosen or cost < score then chosen, score = index, cost end
        end
    end
    if chosen then
        local method = source or (fix and "Navigation distance" or "World coordinates")
        if fix and fix.confidence and not source then
            method = ("Navigation estimate · %.0f%% confidence"):format(fix.confidence * 100)
        end
        if view.sectionView then return chosen, u, v, method end
        local native = sections[chosen].page
        local a, b = project(base.floors[native].world or survey.common, north, east)
        if a >= 0 and a <= 1 and b >= 0 and b <= 1 then return native, a, b, method end
    end
    if not view.sectionView then return page, x, y, source end
end
