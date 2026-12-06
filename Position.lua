local _, atlas = ...

local function readable(value)
    return not (issecretvalue and issecretvalue(value))
end

function atlas.Number(value)
    if readable(value) and type(value) == "number" and value == value and math.abs(value) < math.huge then
        return value
    end
end

function atlas.Text(value)
    return readable(value) and type(value) == "string" and value or nil
end

local function query(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c, d = pcall(fn, ...)
    if ok then return a, b, c, d end
end

local function onFloor(x, y)
    return x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1
end

-- Map three reference landmarks to the same three landmarks on replacement
-- art. This handles rotation, scale, cropping, and skew without rounding.
function atlas.ArtTransform(floor)
    local points = floor.anchors
    if not points then return 1, 0, 0, 0, 1, 0 end
    local a, b, c = points[1], points[2], points[3]
    if not (a and b and c) then return nil end
    local bx, by = b[1] - a[1], b[2] - a[2]
    local cx, cy = c[1] - a[1], c[2] - a[2]
    local det = bx * cy - by * cx
    local outputDet = (b[3] - a[3]) * (c[4] - a[4]) - (b[4] - a[4]) * (c[3] - a[3])
    if math.abs(det) < 0.000001 or math.abs(outputDet) < 0.000001 then return nil end
    local function axis(i)
        local p, q = b[i] - a[i], c[i] - a[i]
        local x, y = (p * cy - q * by) / det, (q * bx - p * cx) / det
        return x, y, a[i] - x * a[1] - y * a[2]
    end
    local xx, xy, x0 = axis(3)
    local yx, yy, y0 = axis(4)
    return xx, xy, x0, yx, yy, y0
end

function atlas.ArtPoint(floor, x, y)
    if not onFloor(x, y) then return nil end
    local xx, xy, x0, yx, yy, y0 = atlas.ArtTransform(floor)
    if not xx then return nil end
    local artX, artY = xx * x + xy * y + x0, yx * x + yy * y + y0
    if onFloor(artX, artY) then return artX, artY end
end

local function vectorXY(pos)
    if not readable(pos) or type(pos) ~= "table" then return nil end
    if not pos.GetXY then return atlas.Number(pos.x), atlas.Number(pos.y) end
    local x, y = query(pos.GetXY, pos)
    return atlas.Number(x), atlas.Number(y)
end

local function mapPosition(id)
    if not id or not C_Map then return nil end
    local x, y = vectorXY(query(C_Map.GetPlayerMapPosition, id, "player"))
    if onFloor(x, y) and (x ~= 0 or y ~= 0) then return x, y end
end

local function floorForMap(dungeon, mapID)
    if not mapID then return nil end
    dungeon.floorByMap = dungeon.floorByMap or {}
    if dungeon.floorByMap[mapID] ~= nil then return dungeon.floorByMap[mapID] or nil end
    local fileIDs = C_Map and query(C_Map.GetMapArtLayerTextures, mapID, 1)
    local hasFiles = readable(fileIDs) and type(fileIDs) == "table"
    for _, floor in ipairs(dungeon.floors) do
        if floor.uiMapID == mapID then
            dungeon.floorByMap[mapID] = floor
            return floor
        end
        local base = floor.nativeTiles
        if base and hasFiles and #fileIDs == #base then
            local matches = true
            for index, fileID in ipairs(base) do
                if atlas.Number(fileIDs[index]) ~= fileID then
                    matches = false
                    break
                end
            end
            if matches then
                dungeon.floorByMap[mapID] = floor
                return floor
            end
        end
    end
    -- The art can be unavailable while the client loads a new map.
    if hasFiles and #fileIDs > 0 then dungeon.floorByMap[mapID] = false end
end

local function mapWorldPosition(mapID)
    local u, v = mapPosition(mapID)
    if not u then return end
    local id, pos = query(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(u, v))
    local x, y = vectorXY(pos)
    local world = atlas.Number(id)
    if x and y and world and (x ~= 0 or y ~= 0) then return x, y, nil, world end
end

local function unitWorldPosition()
    local x, y, z, world = query(UnitPosition, "player")
    local noCoordinates = readable(x) and readable(y) and x == nil and y == nil
    return atlas.Number(x), atlas.Number(y), atlas.Number(z), atlas.Number(world), noCoordinates
end

local function worldPosition(best, minimap, instance)
    local x, y, z, world = unitWorldPosition()
    if x and y and world == instance and (x ~= 0 or y ~= 0) then
        return x, y, z, "World coordinates"
    end
    if not (C_Map and CreateVector2D) then return nil end
    x, y, z, world = mapWorldPosition(best)
    if (not x or world ~= instance) and minimap ~= best then
        x, y, z, world = mapWorldPosition(minimap)
    end
    if x and world == instance then return x, y, z, "Map API (world projection)" end
end

local function worldPoint(floor, x, y, z, registration)
    if floor.zRange and (not z or z < floor.zRange[1] or z > floor.zRange[2]) then return nil end
    if floor.world then
        -- north/west world coordinates at the upper-left and lower-right.
        local north, west, south, east = unpack(floor.world)
        if north == south or west == east then return nil end
        return (y - west) / (east - west), (x - north) / (south - north)
    end
    if floor.yards then
        local left, top, width = unpack(floor.yards)
        return (17066.666667 - y - left) / width,
            (17066.666667 - x - top) / (width * 668 / 1002)
    end
    if registration and registration.referenceArt and floor.referenceToMap then
        local north, west, south, east = unpack(registration.world)
        if north == south or west == east then return end
        local u, v = (y - west) / (east - west), (x - north) / (south - north)
        local a, b, c, d, e, f = unpack(floor.referenceToMap)
        return a * u + b * v + c, d * u + e * v + f
    end
end

-- The Temple's spiral landings repeat at the same XY. Score the collision
-- surface in nearby elevation bands as well as its horizontal position.
function atlas.TerrainScore(registration, x, y, z, uncertainty, radius)
    if not (registration and registration.terrain and z and onFloor(x, y)) then return 0 end
    radius = radius or 1
    local columns, rows = unpack(atlas.coverageGrid)
    local col = math.min(columns, math.floor(x * columns) + 1)
    local row = math.min(rows, math.floor(y * rows) + 1)
    local band = math.floor(z / 6)
    local margin = math.min(3, math.ceil((uncertainty or 0) / 6))
    local best = 0
    for level = band - radius - margin, band + radius + margin do
        local cells = registration.terrain[level]
        if cells then
            local heightGap = math.max(0, level * 6 - z, z - (level + 1) * 6)
            for j = math.max(1, row - radius), math.min(rows, row + radius) do
                for i = math.max(1, col - radius), math.min(columns, col + radius) do
                    if cells:byte((j - 1) * columns + i) == 49 then
                        best = math.max(best, 20 - heightGap * 1.5 - (math.abs(i - col) + math.abs(j - row)) * 4)
                    end
                end
            end
        end
    end
    return best
end

local function floorForName(dungeon, name)
    if not name or name == "" or name == dungeon.name then return end
    local found
    for _, floor in ipairs(dungeon.floors) do
        local match = name == floor.name
        for _, label in ipairs(floor.subzones or {}) do match = match or name == label end
        for _, label in ipairs(floor.routeSubzones or {}) do match = match or name == label end
        if match then
            if found then return nil end
            found = floor
        end
    end
    return found
end

local function roomLabels()
    return atlas.Text(query(GetMinimapZoneText)), atlas.Text(query(GetSubZoneText))
end

local function roomFloor(dungeon, minimapRoom, subzone)
    local minimap = floorForName(dungeon, minimapRoom)
    local sub = floorForName(dungeon, subzone)
    if minimap and (dungeon.preferMinimapRoom or not sub or minimap == sub) then
        return minimap, minimapRoom
    end
    if not minimap then return sub, sub and subzone end
end

local function currentMapIDs()
    local best = C_Map and atlas.Number(query(C_Map.GetBestMapForUnit, "player"))
    local minimap = C_Minimap and atlas.Number(query(C_Minimap.GetUiMapID))
    return best, minimap
end

local function agreedFloor(first, second)
    if not first or not second or first == second then return first or second end
end

local function suggestFloor(dungeon, best, minimap, minimapRoom, subzone)
    local floor, room = roomFloor(dungeon, minimapRoom, subzone)
    if floor then return floor, room end
    return agreedFloor(floorForMap(dungeon, best), floorForMap(dungeon, minimap))
end

function atlas.SuggestFloor(dungeon)
    local best, minimap = currentMapIDs()
    return suggestFloor(dungeon, best, minimap, roomLabels())
end

local function terrainPosition(dungeon, wx, wy, z, radius)
    local index, bestX, bestY, highest, second = nil, nil, nil, 0, 0
    for i, candidate in ipairs(dungeon.floors) do
        local x, y = worldPoint(candidate, wx, wy, z)
        local score = atlas.TerrainScore(atlas.calibration[dungeon.id][i], x, y, z, nil, radius)
        if score > highest then
            index, bestX, bestY, highest, second = i, x, y, score, highest
        else
            second = math.max(second, score)
        end
    end
    if radius then
        if highest >= 5 and highest - second >= 3 then
            return index, bestX, bestY, "World coordinates (floor estimated)", true
        end
    elseif highest > 0 and highest - second >= 1.5 then
        return index, bestX, bestY, "World coordinates"
    end
end

function atlas.Position(dungeon, recovering)
    local best, minimap = currentMapIDs()
    local first, second = floorForMap(dungeon, best), floorForMap(dungeon, minimap)
    local named = roomFloor(dungeon, roomLabels())
    local useReferenceMap = true
    if dungeon.preferMinimapRoom and named then
        -- Floor IDs can lag behind the room text during a stair transition.
        if first and first ~= named then best, first, useReferenceMap = nil, nil, false end
        if second and second ~= named then minimap, second, useReferenceMap = nil, nil, false end
    end
    local floor = agreedFloor(first, second) or named
    local function floorMapPoint(candidate)
        local x, y
        if candidate == first then x, y = mapPosition(best) end
        if not x and candidate == second and (candidate ~= first or minimap ~= best) then
            x, y = mapPosition(minimap)
        end
        local id = candidate.uiMapID or candidate.referenceMapID
        if not x and useReferenceMap and id and id ~= best and id ~= minimap and floorForMap(dungeon, id) == candidate then
            x, y = mapPosition(id)
        end
        return atlas.ArtPoint(candidate, x, y)
    end
    if floor then
        local artX, artY = floorMapPoint(floor)
        if artX then return floor.index, artX, artY, "Map API" end
    elseif not first and not second then
        local matched, hitX, hitY
        for _, candidate in ipairs(dungeon.floors) do
            local x, y = floorMapPoint(candidate)
            if x then
                if matched then
                    matched = nil
                    break
                end
                matched, hitX, hitY = candidate, x, y
            end
        end
        if matched then return matched.index, hitX, hitY, "Map API" end
    end

    local wx, wy, z, source = worldPosition(best, minimap, dungeon.id)
    if wx then
        if dungeon.terrainTracking then
            local index, x, y, method = terrainPosition(dungeon, wx, wy, z)
            if index then return index, x, y, method end
            if recovering then return terrainPosition(dungeon, wx, wy, z, 2) end
            return
        end
        local matched, hitX, hitY
        local hint = named or floor
        local registrations = atlas.calibration and atlas.calibration[dungeon.id]
        for _, candidate in ipairs(dungeon.floors) do
            if not hint or candidate == hint then
                local x, y = worldPoint(candidate, wx, wy, z, registrations and registrations[candidate.index])
                if onFloor(x, y) then
                    if matched then return nil end
                    matched, hitX, hitY = candidate, x, y
                end
            end
        end
        if matched then
            local artX, artY = atlas.ArtPoint(matched, hitX, hitY)
            if artX then return matched.index, artX, artY, source end
        end
    end
end

function atlas.Probe(dungeon, manual)
    local best, mini = currentMapIDs()
    local minimapRoom, subzone = roomLabels()
    local bestX, bestY = mapPosition(best)
    local miniX, miniY = mapPosition(mini)
    local x, y, z, world, noCoordinates = unitWorldPosition()
    local function coordinates(a, b, c)
        if not a or not b then return "unavailable" end
        return ("%.4f, %.4f%s"):format(a, b, c and (", %.4f"):format(c) or "")
    end
    local lines = {
        ("Instance %s, subzone %s"):format(dungeon and dungeon.id or "none", subzone ~= "" and subzone or "?"),
        ("Minimap text: %s"):format(minimapRoom ~= "" and minimapRoom or "?"),
        ("UnitPosition('player'), instance %s: %s"):format(world or "?",
            noCoordinates and "no coordinates returned" or coordinates(x, y, z)),
        ("UI map %s: %s"):format(best or "?", coordinates(bestX, bestY)),
        ("Minimap UI map %s: %s"):format(mini or "?", coordinates(miniX, miniY)),
    }
    if dungeon then
        local index, artX, artY, source = atlas.Position(dungeon, manual)
        local floor, room
        if not index then floor, room = suggestFloor(dungeon, best, mini, minimapRoom, subzone) end
        lines[#lines + 1] = "Position source: " .. (source or (floor and "floor hint only") or "unavailable")
        lines[#lines + 1] = index and ("Floor %d (%s): %s"):format(index, source, coordinates(artX, artY))
            or floor and ("Floor hint: %s. Coordinates unavailable."):format(room or floor.name)
            or "No calibrated floor position"
    end
    return lines
end
