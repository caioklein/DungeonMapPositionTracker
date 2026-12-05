local _, atlas = ...

local RouteFlow = {}
RouteFlow.__index = RouteFlow
-- Measure motion on the source parchment so zoom and 3D tilt keep the same timing.
local speed, trailLength, pauseDistance = 69, 32, 32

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
            local r, g, b = 1, .94, .79
            if segment.color then
                r, g, b = .62 + .38 * segment.color[1], .57 + .38 * segment.color[2], .51 + .38 * segment.color[3]
            end
            used = used + 1
            drawLine(self, used, x0 + dx * start, y0 + dy * start, x0 + dx * finish, y0 + dy * finish,
                2.7, r, g, b, alpha)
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
        drawLine(self, used + 1, backX - dy * 3, backY + dx * 3, x, y, 1.5, 1, .96, .84, .94)
        drawLine(self, used + 2, backX + dy * 3, backY - dx * 3, x, y, 1.5, 1, .96, .84, .94)
        used = used + 2
    end
    self:HideLines(used + 1)
end
