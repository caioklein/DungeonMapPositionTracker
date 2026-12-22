local _, atlas = ...

local locator = {}
atlas.NavigationLocator = locator

local MIN_RANGES, MAX_RANGES = 5, 12
local RANGE_AGE, FIX_AGE = 1.9, 0.35
local PIN_TIMEOUT, NODE_RETRY = 0.22, 8
local REACQUIRE_INTERVAL = 2.5
local context, message

local function call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b = pcall(fn, ...)
    if ok then return a, b end
end

local function secret(value)
    return issecretvalue and issecretvalue(value)
end

local function readRangeResult(ok, ...)
    if not ok or secret((...)) then return nil, "Navigation range is restricted" end
    if select("#", ...) == 0 then return nil, "WoW provides no navigation distance here" end
    return atlas.Number((...))
end

local function readRange()
    if not (C_Navigation and type(C_Navigation.GetDistance) == "function") then
        return nil, "Client navigation API unavailable"
    end
    return readRangeResult(pcall(C_Navigation.GetDistance))
end

local function pin()
    local kind, id = call(C_SuperTrack.GetSuperTrackedMapPin)
    return atlas.Number(kind), atlas.Number(id)
end

local function owns(state)
    local kind, id = pin()
    return kind == state.taxi and state.node and id == state.node[1]
end

local function remember()
    local kind, id = pin()
    local contentType, contentID = call(C_SuperTrack.GetSuperTrackedContent)
    local vignette = call(C_SuperTrack.GetSuperTrackedVignette)
    local waypoint = call(C_SuperTrack.IsSuperTrackingUserWaypoint)
    return {
        kind = kind, id = id,
        priority = atlas.Number(call(C_SuperTrack.GetHighestPrioritySuperTrackingType)),
        quest = atlas.Number(call(C_SuperTrack.GetSuperTrackedQuestID)),
        waypoint = not secret(waypoint) and waypoint == true,
        contentType = atlas.Number(contentType), contentID = atlas.Number(contentID),
        vignette = atlas.Text(vignette),
    }
end

locator.Remember = remember
function locator.Restore(saved)
    if saved.kind and saved.id then
        call(C_SuperTrack.SetSuperTrackedMapPin, saved.kind, saved.id)
    else
        call(C_SuperTrack.ClearSuperTrackedMapPin)
    end
    local current = remember()
    local kind = Enum.SuperTrackingType or {}
    -- A map pin can outrank another destination. Restore the earlier priority
    -- only when the player has kept the same destination during sampling.
    if saved.priority == nil or current.priority == saved.priority then return end
    if saved.priority == kind.Quest and saved.quest and saved.quest == current.quest then
        call(C_SuperTrack.SetSuperTrackedQuestID, saved.quest)
    elseif saved.priority == kind.UserWaypoint and saved.waypoint and current.waypoint then
        call(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
    elseif saved.priority == kind.Vignette and saved.vignette and saved.vignette == current.vignette then
        call(C_SuperTrack.SetSuperTrackedVignette, saved.vignette)
    elseif saved.priority == kind.Content and saved.contentType and saved.contentID
        and saved.contentType == current.contentType and saved.contentID == current.contentID then
        call(C_SuperTrack.SetSuperTrackedContent, saved.contentType, saved.contentID)
    end
end

local function release(state)
    if owns(state) then locator.Restore(state.saved) end
end

function locator.Stop()
    if context then release(context) end
    context, message = nil, nil
end

function locator.Reacquire()
    local state = context
    if not state or state.yielded or state.resume then return end
    if #state.readings < MIN_RANGES then return end
    local now = GetTime()
    if state.reacquiredAt and now - state.reacquiredAt < REACQUIRE_INTERVAL then return end

    -- Keep the current navigation target and retry order. Only the old
    -- ranges and the motion inferred from them are stale after a drop.
    state.readings, state.fix, state.reacquiredAt = {}, nil, now
    message = "Reacquiring player position"
end

local function length(x, y, z)
    return math.sqrt(x * x + y * y + z * z)
end

local function determinant(a, b, c, d, e, f)
    return a * (d * f - e * e) - b * (b * f - c * e) + c * (b * e - c * d)
end

-- A small symmetric least-squares system, with a condition check before inversion.
local function solve(a, b, c, d, e, f, u, v, w)
    local det = determinant(a, b, c, d, e, f)
    if det <= 1e-11 * math.max(a, d, f) ^ 3 then return nil end
    local A, B, C = d * f - e * e, c * e - b * f, b * e - c * d
    local D, E, F = a * f - c * c, b * c - a * e, a * d - b * b
    return (A * u + B * v + C * w) / det,
        (B * u + D * v + E * w) / det,
        (C * u + E * v + F * w) / det, math.sqrt(F / det)
end

local function linearStart(readings, center)
    local samples, sx, sy, sz, st = {}, 0, 0, 0, 0
    for index, row in ipairs(readings) do
        local x, y, z = row.node[3] - center[1], row.node[4] - center[2], row.node[5]
        local rhs = (x * x + y * y + z * z - row.range ^ 2) * 0.5
        samples[index] = { x, y, z, rhs }
        sx, sy, sz, st = sx + x, sy + y, sz + z, st + rhs
    end
    local n = #samples
    sx, sy, sz, st = sx / n, sy / n, sz / n, st / n
    local a, b, c, d, e, f, u, v, w = 0, 0, 0, 0, 0, 0, 0, 0, 0
    for _, row in ipairs(samples) do
        local x, y, z, rhs = row[1] - sx, row[2] - sy, row[3] - sz, row[4] - st
        a, b, c, d, e, f = a + x*x, b + x*y, c + x*z, d + y*y, e + y*z, f + z*z
        u, v, w = u + x*rhs, v + y*rhs, w + z*rhs
    end
    local x, y, z = solve(a, b, c, d, e, f, u, v, w)
    if x then return x + center[1], y + center[2], z end
end

local function horizontalVelocity(readings, previous, now)
    if not previous then return 0, 0 end
    local a, b, c, u, v = 0, 0, 0, 0, 0
    for _, row in ipairs(readings) do
        if row.rate and now - row.when < 1 then
            local x, y = previous.x - row.node[3], previous.y - row.node[4]
            local r = math.max(1, length(x, y, previous.z - row.node[5]))
            x, y = x / r, y / r
            local weight = 1 / (1 + (now - row.when) * 3)
            a, b, c = a + weight*x*x, b + weight*x*y, c + weight*y*y
            u, v = u + weight*x*row.rate, v + weight*y*row.rate
        end
    end
    local det = a*c - b*b
    if det < 0.10 then return 0, 0 end
    local vx, vy = (c*u-b*v) / det, (a*v-b*u) / det
    if length(vx, vy, 0) > 36 then return 0, 0 end
    return vx, vy
end

local function fit(state, readings, now, previous)
    local x, y, z
    local vx, vy = horizontalVelocity(readings, previous, now)
    if previous then
        local dt = now - previous.when
        x, y, z = previous.x + vx * dt, previous.y + vy * dt, previous.z
    else
        x, y, z = linearStart(readings, state.center)
    end
    if not x then return nil end
    local grade, rms
    for iteration = 1, 5 do
        local a, b, c, d, e, f, u, v, w, cost, total = 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        for _, row in ipairs(readings) do
            local age = now - row.when
            local dx = x - row.node[3] - vx * age
            local dy = y - row.node[4] - vy * age
            local dz = z - row.node[5]
            local r = math.max(1e-9, length(dx, dy, dz))
            local error = row.range - r
            local weight = 1 / (1 + age * 1.5)
            if iteration > 1 then weight = weight * math.min(1, 3 / math.max(3, math.abs(error))) end
            dx, dy, dz = dx / r, dy / r, dz / r
            a, b, c = a + weight*dx*dx, b + weight*dx*dy, c + weight*dx*dz
            d, e, f = d + weight*dy*dy, e + weight*dy*dz, f + weight*dz*dz
            u, v, w = u + weight*dx*error, v + weight*dy*error, w + weight*dz*error
            cost, total = cost + weight*error*error, total + weight
        end
        local dx, dy, dz, amplification = solve(a, b, c, d, e, f, u, v, w)
        if not dx then return nil end
        grade, rms = amplification, math.sqrt(cost / total)
        x, y, z = x + dx, y + dy, z + dz
        if length(dx, dy, dz) < 0.0001 then break end
    end
    local radius = state.center[3]
    if rms > 7 or math.abs(z) > 2400 or grade > 320
        or length(x - state.center[1], y - state.center[2], 0) > radius then
        return nil
    end
    return { x = x, y = y, z = z, vx = vx, vy = vy, when = now, rms = rms,
        zError = grade * math.max(0.03, rms), count = #readings }
end

local function rankNodes(center)
    local options, order = {}, {}
    local faction = atlas.Text(call(UnitFactionGroup, "player"))
    for _, node in ipairs(atlas.flightNodes) do
        local x, y, z = node[3] - center[1], node[4] - center[2], node[5] - 50
        local distance = math.max(1, length(x, y, z))
        local sameFaction = node[6] == 3 or (faction == "Alliance" and node[6] == 1)
            or (faction == "Horde" and node[6] == 2)
        local weight = (sameFaction and 1 or 0.78) / (1 + distance / 18000)
        options[#options + 1] = { node, x / distance, y / distance, z * 9 / distance, weight }
    end
    for slot = 1, #options do
        local best, score
        local a, b, c, d, e, f = 0.18, 0, 0, 0.18, 0, 0.18
        for offset = math.max(1, #order - 5), #order do
            local item = order[offset]
            local x, y, z = item[2], item[3], item[4]
            a, b, c, d, e, f = a+x*x, b+x*y, c+x*z, d+y*y, e+y*z, f+z*z
        end
        for index, item in ipairs(options) do
            if not item.used then
                local x, y, z = item[2], item[3], item[4]
                local gain = (determinant(a+x*x, b+x*y, c+x*z, d+y*y, e+y*z, f+z*z)
                    - determinant(a, b, c, d, e, f)) * item[5]
                if not score or gain > score then best, score = index, gain end
            end
        end
        order[slot] = options[best]
        order[slot].used = true
    end
    for index, item in ipairs(order) do order[index] = item[1] end
    return order
end

local function choose(state, now)
    -- Refresh the oldest successful anchor when locked. Still try new
    -- anchors periodically, and on a stale or inconsistent fix.
    local preferred, oldest
    if state.fix and now - state.fix.when < FIX_AGE and state.switches % 11 ~= 0 then
        for _, row in ipairs(state.readings) do
            if row.node ~= state.node and (state.retry[row.node[1]] or 0) <= now
                and (not oldest or row.when < oldest) then
                preferred, oldest = row.node, row.when
            end
        end
    end
    if preferred then return preferred end
    for _ = 1, #state.order do
        state.cursor = state.cursor % #state.order + 1
        local node = state.order[state.cursor]
        if node ~= state.node and (state.retry[node[1]] or 0) <= now then return node end
    end
end

local function start(dungeon, center)
    local taxi = Enum and Enum.SuperTrackingMapPinType and Enum.SuperTrackingMapPinType.TaxiNode
    if not (taxi and C_SuperTrack and C_Navigation and C_Navigation.GetDistance
        and C_SuperTrack.GetSuperTrackedMapPin and C_SuperTrack.SetSuperTrackedMapPin
        and C_SuperTrack.ClearSuperTrackedMapPin) then
        message = "Client navigation API unavailable"
        return
    end
    context = {
        id = dungeon.id, center = center, taxi = taxi, saved = remember(),
        order = rankNodes(center), cursor = 0, switches = 0, retry = {}, readings = {},
    }
end

local function accept(state, range, now)
    local rate
    for i = #state.readings, 1, -1 do
        local row = state.readings[i]
        local age = now - row.when
        if row.node == state.node and age >= 0.12 and age <= RANGE_AGE then
            local speed = (range - row.range) / age
            if math.abs(speed) <= 36 then rate = speed end
        end
        if row.node == state.node or now - row.when > RANGE_AGE or i >= MAX_RANGES then
            table.remove(state.readings, i)
        end
    end
    table.insert(state.readings, 1, { node = state.node, range = range, when = now, rate = rate })
    if #state.readings < MIN_RANGES then return end
    local previous = state.fix
    if previous and now - previous.when >= 0.65 then previous = nil end
    local fix = fit(state, state.readings, now, previous)
    if previous and not fix then fix = fit(state, state.readings, now) end
    if fix then
        state.fix = fix
    elseif state.fix and now - state.fix.when > 0.65 then
        state.fix = nil
    end
end

function locator.Update(dungeon, center)
    if context and context.id ~= dungeon.id then locator.Stop() end
    if not context then start(dungeon, center) end
    local state = context
    if not state or state.yielded then return end
    local now = GetTime()
    if state.resume and now < state.resume then return end
    if state.node and not owns(state) then
        state.yielded, state.fix = true, nil
        message = "Navigation target changed. Reopen the map to resume."
        return
    end
    local range, unavailable = readRange()
    if unavailable then
        if state.node then release(state) end
        state.node, state.fix, state.pending, state.readings = nil, nil, nil, {}
        state.resume = now + 0.5
        message = unavailable
        return
    end
    if state.resume then
        state.saved, state.resume = remember(), nil
    end
    if state.pending then
        local age = now - state.switched
        local expected = Enum.SuperTrackingType and Enum.SuperTrackingType.MapPin
        local top = atlas.Number(call(C_SuperTrack.GetHighestPrioritySuperTrackingType))
        local fresh = range and range > 0 and range < 60000 and (not state.before
            or math.abs(range - state.before) > 36 * age + 0.08)
        if age >= 0.045 and fresh and (not expected or top == expected) then
            accept(state, range, now)
            state.pending = false
        elseif age >= PIN_TIMEOUT then
            if expected and top and top ~= expected then
                release(state)
                state.yielded, state.fix = true, nil
                message = "Another navigation destination has priority. Reopen the map to retry."
                return
            end
            state.retry[state.node[1]] = now + NODE_RETRY
            state.pending = false
        else
            return
        end
    end
    local node = choose(state, now)
    if not node then
        message = "Waiting for readable flight-node ranges"
        return
    end
    local prior = state.node
    call(C_SuperTrack.SetSuperTrackedMapPin, state.taxi, node[1])
    state.node = node
    if not owns(state) then
        state.node = prior
        state.retry[node[1]] = now + NODE_RETRY
        message = "Trying available flight nodes"
        return
    end
    state.before, state.switched, state.pending = range, now, true
    state.switches = state.switches + 1
    message = ("Measuring flight-node ranges (%d/%d)"):format(math.min(#state.readings, MIN_RANGES), MIN_RANGES)
end

function locator.Fix()
    local fix = context and context.fix
    if not fix then return nil end
    local age = GetTime() - fix.when
    if age > FIX_AGE then return nil end
    return fix.x + fix.vx * age, fix.y + fix.vy * age, fix.z, fix
end

function locator.Status(probe)
    local x, y, z, fix = locator.Fix()
    if fix then
        return ("Navigation XYZ %.2f, %.2f, %.2f | %d ranges | residual %.2f yd | height ±%.1f yd")
            :format(x, y, z, fix.count, fix.rms, fix.zError)
    end
    if probe and not context then
        local range, unavailable = readRange()
        return unavailable or (range and "Navigation distance is readable") or "Navigation distance unavailable"
    end
    return message or "Waiting for a dungeon position"
end
