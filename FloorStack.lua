local addonName, atlas = ...
local Stack = {}
Stack.__index = Stack

local textureRoot = "Interface\\AddOns\\" .. addonName .. "\\Media\\Floors\\"
local abs, sin, cos = math.abs, math.sin, math.cos

local function clamp(value, low, high)
    return math.max(low, math.min(high, value))
end

function atlas.FloorMotionProgress(elapsed)
    local t = math.min(elapsed / 0.22, 1)
    return t * t * (3 - 2 * t)
end

local function corners(rect)
    local l, t, r, b = unpack(rect)
    return { { l, t }, { l, b }, { r, t }, { r, b } }
end

local function extent(points)
    local l, t, r, b = math.huge, math.huge, -math.huge, -math.huge
    for _, point in ipairs(points) do
        l, t, r, b = math.min(l, point[1]), math.min(t, point[2]), math.max(r, point[1]), math.max(b, point[2])
    end
    return l, t, r, b
end

-- Project normalized artwork coordinates into the registered world plane.
local function world(plate, u, v)
    local a, b, c, d, e, f = unpack(plate.world)
    return a * u + b * v + c, d * u + e * v + f
end

function Stack:Plane(index, u, v)
    local plate = self.plates[index]
    local x, y = world(plate, u, v)
    local level = plate.level or index - 1
    return self.cosine * x - self.sine * y, (self.sine * x + self.cosine * y) * self.tilt - self.spacing * level
end

function Stack:Includes(index)
    local plate = self.plates[index]
    local active = self.plates[self.selected]
    return plate and (not active or not active.wing or plate.wing == active.wing)
end

function Stack:Project(index, u, v)
    if not (self.layout and self.plates[index]) then return end
    local x, y = self:Plane(index, u, v)
    local transform = self.layout
    return (x - transform.x) * transform.scale + transform.width / 2,
        (y - transform.y) * transform.scale + transform.height / 2
end

local function floorBounds(stack, plate)
    local projected = {}
    for index, corner in ipairs(corners(plate.rect)) do
        projected[index] = { stack:Plane(plate.index, unpack(corner)) }
    end
    return extent(projected)
end

function atlas.StairLanding(floor, target, link)
    local x, y = atlas.ArtPoint(floor, link[1], link[2])
    if not x then return end
    local registered = floor.stack and target.stack
    if registered then x, y = world(floor.stack, x, y) end
    local closest, landingX, landingY
    for _, reverse in ipairs(target.links or {}) do
        if reverse[3] == floor.index and (not link[6] or link[6] == reverse[6]) then
            local u, v = atlas.ArtPoint(target, reverse[1], reverse[2])
            if u then
                local tx, ty = u, v
                if registered then tx, ty = world(target.stack, u, v) end
                local distance = (tx - x)^2 + (ty - y)^2
                if not closest or distance < closest then closest, landingX, landingY = distance, u, v end
            end
        end
    end
    return landingX, landingY
end

local function getConnections(dungeon)
    local connections = {}
    for _, floor in ipairs(dungeon.floors) do
        for _, link in ipairs(floor.links or {}) do
            local target = dungeon.floors[link[3]]
            if target and target.index > floor.index then
                local x, y = atlas.ArtPoint(floor, link[1], link[2])
                if x then
                    local u, v = atlas.StairLanding(floor, target, link)
                    if u then
                        connections[#connections + 1] = { floor.index, x, y, target.index, u, v }
                    end
                end
            end
        end
    end
    return connections
end

function Stack:Load(dungeon)
    self.dungeon, self.plates, self.layout = dungeon, {}, nil
    self.motion = nil
    self.connections = {}
    if not dungeon then return false end
    local longest = 1
    for index, floor in ipairs(dungeon.floors) do
        if not floor.stack then
            self.plates = {}
            return false
        end
        local data = floor.stack
        self.plates[index] = data
        local l, t, r, b = unpack(data.rect)
        local ax, ay = world(data, l, t)
        local bx, by = world(data, r, b)
        longest = math.max(longest, abs(bx - ax), abs(by - ay))
    end
    self.selected = dungeon.entryFloor or 1
    self.spacing = clamp(longest * (dungeon.sectionView and 0.12 or 0.13), 28, dungeon.sectionView and 100 or 225)
    self.connections = getConnections(dungeon)
    self:Fit()
    return #self.plates > 0
end

local function linkAt(stack, index)
    local link = stack.lines[index]
    if not link then
        local outline = stack.linkLayer:CreateLine(nil, "BACKGROUND")
        outline:SetThickness(4)
        local track = stack.linkLayer:CreateLine(nil, "BORDER")
        track:SetThickness(1.4)
        link = { outline = outline, track = track, pulses = {} }
        for i = 1, 2 do
            local tail = stack.linkLayer:CreateLine(nil, "ARTWORK")
            tail:SetThickness(3)
            local head = stack.linkLayer:CreateLine(nil, "OVERLAY")
            head:SetThickness(2.1)
            link.pulses[i] = { tail = tail, head = head }
        end
        stack.lines[index] = link
    end
    return link
end

local function hideLink(link)
    link.outline:Hide()
    link.track:Hide()
    for _, pulse in ipairs(link.pulses) do
        pulse.tail:Hide()
        pulse.head:Hide()
    end
end

local function drawPulse(root, link, line, first, last)
    local startAt, endAt = clamp(first, 0, 1), clamp(last, 0, 1)
    if endAt - startAt <= 0 then
        line:Hide()
        return
    end
    line:SetStartPoint("TOPLEFT", root, link.x + link.dx * startAt, -link.y - link.dy * startAt)
    line:SetEndPoint("TOPLEFT", root, link.x + link.dx * endAt, -link.y - link.dy * endAt)
    line:Show()
end

function Stack:AdvanceLinks(elapsed)
    if not self.linksVisible or not self.root:IsShown() or self:OtherOpacity() == 0 then return end
    self.linkPhase = (self.linkPhase + elapsed * 0.85) % 1
    for index, link in ipairs(self.lines) do
        if link.track:IsShown() then
            for i, pulse in ipairs(link.pulses) do
                local head = ((self.linkPhase + index * 0.21 + (i - 1) * 0.5) % 1) * (1 + link.pulseLength)
                drawPulse(self.root, link, pulse.tail, head - link.pulseLength, head)
                drawPulse(self.root, link, pulse.head, head - link.pulseLength * 0.35, head)
            end
        end
    end
end

local function placeLinks(stack, opacity)
    if not stack.linksVisible or opacity == 0 then
        for _, link in ipairs(stack.lines) do hideLink(link) end
        return
    end
    local visible = 0
    local alpha = stack.opacity and opacity or 1
    for _, connection in ipairs(stack.connections) do
        local lower, upper = connection[1], connection[4]
        if (stack.selected == lower or stack.selected == upper) and stack:Includes(lower) and stack:Includes(upper) then
            local x, y = stack:Project(lower, connection[2], connection[3])
            local x1, y1 = stack:Project(upper, connection[5], connection[6])
            -- The pulse starts on the viewed floor.
            if stack.selected == upper then x, y, x1, y1 = x1, y1, x, y end
            visible = visible + 1
            local link = linkAt(stack, visible)
            link.x, link.y, link.dx, link.dy = x, y, x1 - x, y1 - y
            local length = math.sqrt(link.dx * link.dx + link.dy * link.dy)
            link.pulseLength = math.min(0.22, 23 / math.max(length, 1))
            link.outline:SetStartPoint("TOPLEFT", stack.root, x, -y)
            link.outline:SetEndPoint("TOPLEFT", stack.root, x1, -y1)
            link.outline:SetColorTexture(0.025, 0.065, 0.11, 0.88 * alpha)
            link.outline:Show()
            link.track:SetStartPoint("TOPLEFT", stack.root, x, -y)
            link.track:SetEndPoint("TOPLEFT", stack.root, x1, -y1)
            link.track:SetColorTexture(0.24, 0.55, 0.82, 0.58 * alpha)
            link.track:Show()
            for _, pulse in ipairs(link.pulses) do
                pulse.tail:SetColorTexture(0.17, 0.55, 1, 0.85 * alpha)
                pulse.head:SetColorTexture(0.56, 0.90, 1, alpha)
            end
        end
    end
    for index = visible + 1, #stack.lines do hideLink(stack.lines[index]) end
    stack:AdvanceLinks(0)
end

local function spriteAt(stack, index)
    local sprite = stack.sprites[index]
    if sprite then return sprite end
    local holder = CreateFrame("Frame", nil, stack.root)
    holder:SetAllPoints()
    local texture = holder:CreateTexture(nil, "ARTWORK")
    sprite = { holder = holder, texture = texture }
    stack.sprites[index] = sprite
    return sprite
end

-- WoW textures are axis-aligned frames. Inverse-map their four screen
-- corners back into the padded, transparent texture to draw a tilted plate.
local function paintPlate(stack, plate, active, alpha)
    local sprite = spriteAt(stack, plate.index)
    if alpha == 0 then sprite.holder:Hide() return end
    local l, t, r, b = unpack(plate.rect)
    local tlx, tly = stack:Project(plate.index, l, t)
    local blx, bly = stack:Project(plate.index, l, b)
    local trx, try = stack:Project(plate.index, r, t)
    local brx, bry = stack:Project(plate.index, r, b)
    local x0, x1 = math.min(tlx, blx, trx, brx), math.max(tlx, blx, trx, brx)
    local y0, y1 = math.min(tly, bly, try, bry), math.max(tly, bly, try, bry)
    local a, b0, c, d = trx - tlx, blx - tlx, try - tly, bly - tly
    local determinant = a * d - b0 * c
    if abs(determinant) < 1e-7 then sprite.holder:Hide() return end
    local u0, v0, u1, v1 = unpack(plate.uv)
    local function uv(x, y)
        x, y = x - tlx, y - tly
        return u0 + (x * d - y * b0) * (u1 - u0) / determinant,
            v0 + (y * a - x * c) * (v1 - v0) / determinant
    end
    local uTL, vTL = uv(x0, y0)
    local uBL, vBL = uv(x0, y1)
    local uTR, vTR = uv(x1, y0)
    local uBR, vBR = uv(x1, y1)
    sprite.holder:SetFrameLevel(stack.root:GetFrameLevel() + (active and 28 or plate.index))
    sprite.texture:ClearAllPoints()
    sprite.texture:SetPoint("TOPLEFT", stack.root, "TOPLEFT", x0, -y0)
    sprite.texture:SetSize(x1 - x0, y1 - y0)
    local path = textureRoot .. (plate.file or (stack.dungeon.id .. "-" .. plate.index .. ".tga"))
    if sprite.path ~= path then
        sprite.texture:SetTexture(path, "CLAMP", "CLAMP", "LINEAR")
        sprite.path = path
    end
    sprite.texture:SetTexCoord(uTL, vTL, uBL, vBL, uTR, vTR, uBR, vBR)
    sprite.texture:SetAlpha(alpha)
    sprite.holder:Show()
end

function Stack:ShowFloorButtons(selected)
    local stack = self
    local count = selected and #stack.dungeon.floors or 0
    local perColumn = math.max(1, math.floor((self.canvas:GetHeight() - 24) / 29))
    local visible = 0
    for index = count, 1, -1 do
        local control = stack.labels[index]
        if not control then
            control = CreateFrame("Button", nil, stack.controls)
            control:SetSize(34, 25)
            control:SetFrameLevel(stack.controls:GetFrameLevel() + 1)
            local number = control:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            number:SetPoint("CENTER")
            number:SetText(tostring(index))
            control:SetScript("OnClick", function() stack.onFloor(index) end)
            control:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(stack.dungeon.floors[index].name)
                GameTooltip:Show()
            end)
            control:SetScript("OnLeave", function() GameTooltip:Hide() end)
            stack.labels[index] = control
        end
        local available = not stack.dungeon.sectionView or stack:Includes(index)
            or stack.dungeon.floors[index].wing == "entrance"
        if available then visible = visible + 1 end
        control:ClearAllPoints()
        local slot = math.max(visible - 1, 0)
        control:SetPoint("TOPLEFT", stack.controls, "TOPLEFT", 12 + math.floor(slot / perColumn) * 37, -14 - (slot % perColumn) * 29)
        atlas.SkinFrame(control, index == selected and "Selected" or "Button")
        control:SetShown(count > 1 and available)
    end
    for index = count + 1, #stack.labels do stack.labels[index]:Hide() end
end

function Stack:OtherOpacity()
    return self.opacity or (self.focused and 0.12 or 0.61)
end

function Stack:StartMotion(direction)
    if self.layout then
        self.motion = { from = self.layout, direction = direction, elapsed = 0 }
    end
end

function Stack:AdvanceMotion(elapsed)
    if not self.motion then return false end
    self.motion.elapsed = self.motion.elapsed + elapsed
    if atlas.FloorMotionProgress(self.motion.elapsed) == 1 then self.motion = nil end
    return true
end

function Stack:Draw()
    if not self.root:IsShown() or #self.plates == 0 then return end
    local width, height = self.canvas:GetWidth(), self.canvas:GetHeight()
    if width < 1 or height < 1 then return end
    self.cosine, self.sine = cos(self.yaw), sin(self.yaw)
    local points, overview = {}, {}
    for _, plate in ipairs(self.plates) do
        if self:Includes(plate.index) then
            local l, t, r, b = floorBounds(self, plate)
            local first, last = { l, t }, { r, b }
            overview[#overview + 1], overview[#overview + 2] = first, last
            if not self.focused or plate.index == self.selected then
                points[#points + 1], points[#points + 2] = first, last
            end
        end
    end
    local l, t, r, b = extent(points)
    local fit = math.min(width * (self.focused and 0.73 or 0.87) / math.max(r - l, 1),
        height * (self.focused and 0.69 or 0.88) / math.max(b - t, 1))
    local left, top, right, bottom = extent(overview)
    local overviewFit = math.min(width * .87 / math.max(right - left, 1), height * .88 / math.max(bottom - top, 1))
    self.minZoom = math.min(.38, .45 * overviewFit / fit)
    if self.landingScale then
        -- The fit changes with plate size. Keep the rendered world scale
        -- whenever the destination's zoom limits allow it.
        self.zoom = clamp(self.landingScale / fit, self.minZoom, 4.6)
        self.landingScale = nil
    end
    local x, y = (l + r) / 2, (t + b) / 2
    if self.center then x, y = self:Plane(self.selected, unpack(self.center)) end
    local scale = fit * self.zoom
    x, y = x - self.panX / scale, y - self.panY / scale
    if self.motion then
        local from = self.motion.from
        local t = atlas.FloorMotionProgress(self.motion.elapsed)
        local offset = 0
        if not self.focused and from.y == y then
            -- The overview uses the same framing for every floor.
            offset = sin(math.pi * t) * self.motion.direction * 12 / scale
        end
        x = from.x + (x - from.x) * t
        y = from.y + (y - from.y) * t + offset
        scale = from.scale + (scale - from.scale) * t
    end
    self.layout = { x = x, y = y, scale = scale, width = width, height = height }
    local opacity = self:OtherOpacity()
    for _, plate in ipairs(self.plates) do
        local active = plate.index == self.selected
        paintPlate(self, plate, active, active and 1 or self:Includes(plate.index) and opacity or 0)
    end
    for index = #self.plates + 1, #self.sprites do self.sprites[index].holder:Hide() end
    placeLinks(self, opacity)
    self:ShowFloorButtons(self.selected)
end

function Stack:Fit()
    self.yaw, self.tilt, self.zoom, self.focused = -0.28, 0.44, 1, false
    self.center, self.landingScale = nil, nil
    self.panX, self.panY = 0, 0
    self.motion = nil
end

function Stack:Select(index, focus)
    if focus or index ~= self.selected then self.center, self.landingScale = nil, nil end
    self.selected = index
    if focus then
        self.focused, self.zoom = true, 1
        self.panX, self.panY = 0, 0
    end
end

function Stack:CenterOn(index, u, v, landingScale)
    self:Select(index, true)
    self.center, self.zoom = { u, v }, landingScale and 1 or 1.45
    self.landingScale = landingScale
end

function Stack:Follow(u, v, previousScale)
    if not previousScale and self.center and self.center[1] == u and self.center[2] == v
        and self.panX == 0 and self.panY == 0 then return false end
    self.center = { u, v }
    self.panX, self.panY = 0, 0
    if previousScale then self.landingScale = previousScale end
    return true
end

function Stack:Rotate(dx, dy)
    self.yaw = self.yaw + dx * 0.009
    self.tilt = clamp(self.tilt - dy * 0.002, 0.19, 0.65)
end

function Stack:Pan(dx, dy)
    local width, height = self.canvas:GetWidth(), self.canvas:GetHeight()
    self.panX = clamp(self.panX + dx, -2 * width, 2 * width)
    self.panY = clamp(self.panY + dy, -2 * height, 2 * height)
end

function Stack:Zoom(delta, x, y)
    local previous = self.zoom
    self.zoom = clamp(self.zoom * 1.2^delta, self.minZoom or .38, 4.6)
    if x and y and self.layout then
        local change = 1 - self.zoom / previous
        self:Pan((x - self.layout.width / 2 - self.panX) * change,
            (y - self.layout.height / 2 - self.panY) * change)
    end
end

function atlas.PlateCell(plate, u, v)
    local l, t, r, bottom = unpack(plate.rect)
    if u < l or u >= r or v < t or v >= bottom then return end
    local columns, rows = unpack(atlas.stackGrid)
    return math.floor((u - l) / (r - l) * columns), math.floor((v - t) / (bottom - t) * rows)
end

local function insidePlate(stack, plate, x, y)
    local x0, y0 = stack:Project(plate.index, 0, 0)
    local x1, y1 = stack:Project(plate.index, 1, 0)
    local x2, y2 = stack:Project(plate.index, 0, 1)
    local a, b, c, d = x1 - x0, x2 - x0, y1 - y0, y2 - y0
    local determinant = a * d - b * c
    if abs(determinant) < 1e-7 then return false end
    x, y = x - x0, y - y0
    local u, v = (x * d - y * b) / determinant, (y * a - x * c) / determinant
    local column, row = atlas.PlateCell(plate, u, v)
    return column and (not plate.hit or plate.hit:byte(row * atlas.stackGrid[1] + column + 1) == 49)
end

function Stack:Hit(x, y)
    if not self.layout then return end
    local selected = self.plates[self.selected]
    if selected and insidePlate(self, selected, x, y) then return selected.index end
    if self:OtherOpacity() == 0 then return end
    for index = #self.plates, 1, -1 do
        if index ~= self.selected and self:Includes(index) and insidePlate(self, self.plates[index], x, y) then return index end
    end
end

function atlas.NewFloorStack(canvas, onFloor)
    local root = CreateFrame("Frame", nil, canvas)
    root:SetAllPoints()
    root:Hide()
    local linkLayer = CreateFrame("Frame", nil, root)
    linkLayer:SetAllPoints(root)
    -- Above the selected plate (+28) and below the route and pin overlays.
    linkLayer:SetFrameLevel(root:GetFrameLevel() + 30)
    local controls = CreateFrame("Frame", nil, canvas)
    controls:SetAllPoints(canvas)
    controls:SetFrameLevel(root:GetFrameLevel() + 43)
    local stack = setmetatable({
        root = root, controls = controls, linkLayer = linkLayer, canvas = canvas, onFloor = onFloor, selected = 1,
        plates = {}, sprites = {}, lines = {}, labels = {}, connections = {},
        linkPhase = 0, linksVisible = true,
    }, Stack)
    stack:Fit()
    return stack
end
