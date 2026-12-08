local _, atlas = ...

local RouteFlow = {}
RouteFlow.__index = RouteFlow
-- Measure motion on the source parchment so zoom and 3D tilt keep the same timing.
local speed, trailLength, pauseDistance = 103.5, 32, 32

function atlas.SmoothRoute(segments, floors)
    local result, nextX, nextY = {}
    local function append(segment, x0, y0, x1, y1)
        result[#result + 1] = {
            x0, y0, x1, y1, floor = segment.floor, shared = segment.shared, guardianLeg = segment.guardianLeg,
        }
    end
    for index, segment in ipairs(segments) do
        local a, b, x, y = unpack(segment)
        local x0, y0 = nextX or a, nextY or b
        nextX, nextY = nil, nil
        local following = segments[index + 1]
        local radius, before, after
        if following and following.join and segment.floor == following.floor and segment.shared == following.shared
            and segment.guardianLeg == following.guardianLeg and x == following[1] and y == following[2] then
            local floor = floors[segment.floor]
            local dx, dy = (x - a) * floor.width, (y - b) * floor.height
            local ox, oy = (following[3] - x) * floor.width, (following[4] - y) * floor.height
            before, after = math.sqrt(dx * dx + dy * dy), math.sqrt(ox * ox + oy * oy)
            if before > 0 and after > 0 then
                local dot = (dx * ox + dy * oy) / (before * after)
                -- Round a small area around a turn. Keep straight sections,
                -- reversals, route endpoints and changes of floor intact.
                if dot > -0.90 and dot < 0.985 then radius = math.min(2.5, before / 4, after / 4) end
            end
        end
        if radius and radius >= 0.5 then
            local entryX, entryY = x + (a - x) * radius / before, y + (b - y) * radius / before
            nextX = x + (following[3] - x) * radius / after
            nextY = y + (following[4] - y) * radius / after
            append(segment, x0, y0, entryX, entryY)
            local previousX, previousY = entryX, entryY
            for step = 1, 4 do
                local t = step / 4
                local s = 1 - t
                local px = s * s * entryX + 2 * s * t * x + t * t * nextX
                local py = s * s * entryY + 2 * s * t * y + t * t * nextY
                append(segment, previousX, previousY, px, py)
                previousX, previousY = px, py
            end
        else
            append(segment, x0, y0, x, y)
        end
    end
    return result
end

function atlas.NewRouteFlow(layer)
    local frame = CreateFrame("Frame", nil, layer)
    frame:SetAllPoints(layer)
    frame:SetFrameLevel(layer:GetFrameLevel() + 1)
    return setmetatable({ frame = frame, lines = {}, segments = {}, cursor = 1, distance = 0, length = 0 }, RouteFlow)
end

function RouteFlow:HideLines(first)
    for index = first, #self.lines do self.lines[index]:Hide() end
end

function RouteFlow:SetSegments(segments, floor)
    local active, length, previous, run = {}, 0, nil, 1
    for _, segment in ipairs(segments) do
        if segment.floor == floor.index then
            local dx = (segment[3] - segment[1]) * floor.width
            local dy = (segment[4] - segment[2]) * floor.height
            local distance = math.sqrt(dx * dx + dy * dy)
            if distance > 0.01 then
                if previous and (math.abs(previous[3] - segment[1]) > .0005
                    or math.abs(previous[4] - segment[2]) > .0005) then
                    length, run = length + pauseDistance, run + 1
                end
                active[#active + 1] = { segment = segment, start = length, finish = length + distance, run = run }
                length, previous = length + distance, segment
            end
        end
    end
    self.segments, self.length = active, length > 0 and length + pauseDistance or 0
    self.cursor, self.distance = 1, 0
    self:HideLines(1)
end

local function drawLine(self, index, x0, y0, x1, y1, width, r, g, b, alpha)
    local line = self.lines[index]
    if not line then
        line = self.frame:CreateLine(nil, "OVERLAY")
        self.lines[index] = line
    end
    line:SetThickness(width)
    line:SetColorTexture(r, g, b, alpha)
    line:SetStartPoint("TOPLEFT", self.host, x0, -y0)
    line:SetEndPoint("TOPLEFT", self.host, x1, -y1)
    line:Show()
end

function RouteFlow:Advance(elapsed)
    if self.length == 0 or not self.host then return end
    local distance = self.distance + math.min(elapsed, 0.2) * speed
    if distance >= self.length then self.cursor, distance = 1, distance % self.length end
    self.distance = distance
    local segments, cursor = self.segments, self.cursor
    while cursor < #segments and segments[cursor].finish <= distance do cursor = cursor + 1 end
    self.cursor = cursor
    local head = segments[cursor]
    if distance <= head.start or distance >= head.finish or not head.segment.screenX0 then
        self:HideLines(1)
        return
    end

    local used, tail = 0, distance - trailLength
    for index = cursor, 1, -1 do
        local piece = segments[index]
        if piece.run ~= head.run or piece.finish <= tail then break end
        local segment = piece.segment
        local length = piece.finish - piece.start
        local start = math.max(0, (tail - piece.start) / length)
        local finish = math.min(1, (distance - piece.start) / length)
        if finish > start and segment.screenX0 then
            local x0, y0 = segment.screenX0, segment.screenY0
            local dx, dy = segment.screenX1 - x0, segment.screenY1 - y0
            local alpha = .16 + .50 * (math.min(piece.finish, distance) - tail) / trailLength
            local blue = segment.guardianLeg == "guardians"
            used = used + 1
            drawLine(self, used, x0 + dx * start, y0 + dy * start, x0 + dx * finish, y0 + dy * finish,
                2.7, blue and .72 or 1, .94, blue and 1 or .79, alpha)
        end
    end

    local segment = head.segment
    local dx, dy = segment.screenX1 - segment.screenX0, segment.screenY1 - segment.screenY0
    local length = math.sqrt(dx * dx + dy * dy)
    if length > .01 then
        local t = (distance - head.start) / (head.finish - head.start)
        local x, y = segment.screenX0 + dx * t, segment.screenY0 + dy * t
        dx, dy = dx / length, dy / length
        local backX, backY = x - dx * 4.8, y - dy * 4.8
        local blue = segment.guardianLeg == "guardians"
        local r, b = blue and .78 or 1, blue and 1 or .84
        drawLine(self, used + 1, backX - dy * 3, backY + dx * 3, x, y, 1.5, r, .96, b, .94)
        drawLine(self, used + 2, backX + dy * 3, backY - dx * 3, x, y, 1.5, r, .96, b, .94)
        used = used + 2
    end
    self:HideLines(used + 1)
end
