local _, atlas = ...
local locator = atlas.NavigationLocator
local indicator = atlas.IndicatorLocator
local directPosition = atlas.Position
local lastFloor, nextFloor, nextFloorSince, lastInstance
local lastHeight, lastHeightError, lostSince, nearbyTerrain
local direct, nextDirect = nil, 0
local primary
local status
local RECOVERY_DELAY = 1

local function normalized(bounds, x, y)
    local n, w, s, e = unpack(bounds)
    return (y - w) / (e - w), (x - n) / (s - n)
end

local function contains(x, y)
    return x >= 0 and x <= 1 and y >= 0 and y <= 1
end

local function centerFor(dungeon, registrations)
    if dungeon.navigationCenter then return dungeon.navigationCenter end
    local n, w, s, e = -math.huge, -math.huge, math.huge, math.huge
    for _, registration in ipairs(registrations) do
        local bounds = registration.world
        n, w, s, e = math.max(n, bounds[1]), math.max(w, bounds[2]),
            math.min(s, bounds[3]), math.min(e, bounds[4])
    end
    local radius = math.sqrt((n - s) ^ 2 + (w - e) ^ 2) * 0.6 + 120
    dungeon.navigationCenter = { (n + s) / 2, (w + e) / 2, radius }
    return dungeon.navigationCenter
end

local function footprintScore(mask, x, y)
    if not mask or not contains(x, y) then return 0 end
    local width, height = unpack(atlas.coverageGrid)
    local col, row = math.min(width, math.floor(x * width) + 1), math.min(height, math.floor(y * height) + 1)
    local score = 0
    for j = math.max(1, row - 1), math.min(height, row + 1) do
        for i = math.max(1, col - 1), math.min(width, col + 1) do
            local k = (j - 1) * width + i
            if mask:byte(k) == 49 then score = score + (i == col and j == row and 4 or 1) end
        end
    end
    return score
end

local function routeDistance(floor, x, y)
    local distance = math.huge
    for _, path in ipairs(floor.paths or {}) do
        for index = 2, #path do
            local a, b = path[index - 1], path[index]
            local dx, dy = b[1] - a[1], (b[2] - a[2]) * 2 / 3
            local ox, oy = x - a[1], (y - a[2]) * 2 / 3
            local t = math.max(0, math.min(1, (dx * ox + dy * oy) / math.max(dx * dx + dy * dy, 1e-12)))
            distance = math.min(distance, (ox - dx * t) ^ 2 + (oy - dy * t) ^ 2)
        end
    end
    return distance
end

local function project(floor, registration, x, y)
    local u, v = normalized(registration.world, x, y)
    if registration.referenceArt and floor.referenceToMap then
        local a, b, c, d, e, f = unpack(floor.referenceToMap)
        local px, py = a * u + b * v + c, d * u + e * v + f
        if contains(px, py) then return px, py, u, v end
    else
        local px, py = atlas.ArtPoint(floor, u, v)
        if px then return px, py, u, v end
    end
end

local function relativeHeight(registration, z, error)
    if not registration.zRange or error > 16 then return 0 end
    local low, high = unpack(registration.zRange)
    if z + error + 3 < low or z - error - 3 > high then return -14 end
    if z - error >= low and z + error <= high then return 5 end
    return 0
end

local function choose(dungeon, registrations, x, y, z, fix, manual, previousFloor, terrainRadius)
    local hint = atlas.SuggestFloor(dungeon)
    local candidates, highest, second, previous, manualResult = 0
    for index, floor in ipairs(dungeon.floors) do
        local area = registrations[index]
        if area then
            local px, py, u, v = project(floor, area, x, y)
            if px then
                local score
                if area.terrain then
                    score = atlas.TerrainScore(area, u, v, z, fix.zError, terrainRadius)
                    if score == 0 then score = -16 end
                else
                    score = footprintScore(area.footprint, u, v) + relativeHeight(area, z, fix.zError)
                end
                if #dungeon.floors > 1 and not area.terrain then
                    -- Check the final artwork as well as the coarser world
                    -- mask. A corridor on one floor can be void on another.
                    local plate=floor.stack
                    if fix.confidence and plate and plate.hit and not atlas.surveys[dungeon.id] then
                        local col,row=atlas.PlateCell(plate,px,py)
                        if col and plate.hit:byte(row*atlas.stackGrid[1]+col+1)==49 then
                            score=score+4
                        end
                    end
                    local roomDistance = routeDistance(floor, px, py)
                    score = score + math.max(0, 5 - math.sqrt(roomDistance) * 100)
                end
                if hint == floor and not area.terrain then score = score + 20 end
                local result = { index = index, x = px, y = py, score = score }
                if index == previousFloor then previous = result end
                if index == manual then manualResult = result end
                if not highest or score > highest.score then
                    highest, second = result, highest
                elseif not second or score > second.score then
                    second = result
                end
                candidates = candidates + 1
            end
        end
    end
    if not highest or (dungeon.terrainTracking and highest.score <= 0) then
        status = "Position is outside the registered map pages"
        return nil, nil, true
    end
    if terrainRadius then
        if highest.score >= 5 and (not second or highest.score - second.score >= 3) then
            return highest, true
        end
        return
    end
    if candidates == 1 or highest.score - second.score >= 3 then return highest end
    if manualResult and manualResult.score >= highest.score - 3 then return manualResult, true end
    if previous and previous.score >= highest.score - 3 then return previous, true end
    status = "Floors overlap here. Choose a floor to show your position."
end

local function isRecovering(now)
    return lostSince and now - lostSince >= RECOVERY_DELAY
end

local function markLost(now, retryRanges)
    nextFloor, nextFloorSince = nil, nil
    lostSince = lostSince or now
    if isRecovering(now) then
        lastFloor, lastHeight, lastHeightError = nil, nil, nil
        if retryRanges then locator.Reacquire() end
    end
end

function atlas.StopNavigation()
    locator.Stop()
    indicator.Stop()
    lastFloor, nextFloor, nextFloorSince, lastInstance = nil, nil, nil, nil
    lastHeight, lastHeightError, lostSince, nearbyTerrain = nil, nil, nil, nil
    direct, nextDirect, status = nil, 0, nil
    primary = nil
end

function atlas.GetNavigationStatus()
    return status or (primary and indicator.Status()) or locator.Status()
end

function atlas.UpdateNavigation(dungeon, refresh)
    if not dungeon then
        if lastInstance then atlas.StopNavigation() end
        return
    end
    if lastInstance ~= dungeon.id then
        atlas.StopNavigation()
        lastInstance = dungeon.id
    end
    local now = GetTime()
    local registrations = atlas.calibration[dungeon.id]
    local usePins = registrations and indicator.Available() or false
    -- Room labels may change several times on a stair. Keep observations
    -- in the same world space and re-evaluate the floor against the new label.
    if primary ~= usePins or (refresh and not usePins) then
        locator.Stop()
        indicator.Stop()
        primary, direct, nextDirect, status = usePins, nil, 0, nil
        nextFloor, nextFloorSince, lastHeight, lastHeightError = nil, nil, nil, nil
    end
    if primary then
        indicator.Update(dungeon)
        if indicator.Fix() then
            direct, nextDirect = nil, 0
            return
        end
    end
    if refresh or now >= nextDirect then
        nextDirect = now + 0.10
        local index, x, y, method, nearby = directPosition(dungeon, nearbyTerrain or isRecovering(now))
        if index then
            if not direct then locator.Stop() end
            direct = { index, x, y, method }
            lastFloor, lostSince, nearbyTerrain = index, nil, nearby
            lastHeight, lastHeightError, nextFloor, nextFloorSince = nil, nil, nil, nil
        else
            direct = nil
        end
    end
    if not primary and not direct and registrations then
        locator.Update(dungeon, centerFor(dungeon, registrations))
    end
end

function atlas.NavigationFix()
    if primary then return indicator.Fix() end
    return locator.Fix()
end

function atlas.Position(dungeon, manual)
    if lastInstance ~= dungeon.id then return directPosition(dungeon) end
    status = nil
    local x, y, z, fix = atlas.NavigationFix()
    if not x and direct then return unpack(direct) end
    local registrations = atlas.calibration[dungeon.id]
    if not registrations then return end
    local now = GetTime()
    if not x then
        markLost(now, not primary)
        return
    end

    -- A sizeable, well-measured elevation change can land far from any
    -- mapped stairs. Old floor preferences are unreliable after that jump.
    local previousFloor = lastFloor
    if lastHeight and math.abs(z - lastHeight) > math.max(10, 2 * (fix.zError + lastHeightError)) then
        previousFloor = nil
    end
    local result, estimated, outside = choose(dungeon, registrations, x, y, z, fix, manual, previousFloor)
    local nearby
    if not result and dungeon.terrainTracking and (nearbyTerrain or isRecovering(now)) and fix.zError <= 16 then
        result, estimated = choose(dungeon, registrations, x, y, z, fix, nil, nil, 2)
        nearby = result ~= nil
    end
    if not result then
        markLost(now, fix.zError > 16 or outside)
        return
    end
    status, lostSince, nearbyTerrain = nil, nil, nearby
    if lastFloor and result.index ~= lastFloor and result.index ~= manual then
        if result.index ~= nextFloor then nextFloor, nextFloorSince = result.index, fix.when end
        if fix.when - nextFloorSince < 0.22 then
            status = "Checking floor transition"
            return
        end
    end
    lastFloor, nextFloor = result.index, nil
    lastHeight, lastHeightError = z, fix.zError
    if primary then
        local label = estimated and "Navigation estimate · floor uncertain" or "Navigation estimate"
        return result.index, result.x, result.y, ("%s · %.0f%% confidence"):format(label, fix.confidence * 100)
    end
    return result.index, result.x, result.y, estimated and "Navigation distance (floor estimated)" or "Navigation distance"
end
