local _, atlas = ...

-- Screen-only protocol. Normalized frame bounds and an art transform are
-- drawn in a small, dark grid in the header for the desktop tracker.
local palette = {
    { 28, 20, 14 }, { 28, 20, 28 }, { 28, 34, 14 }, { 42, 20, 14 },
    { 28, 34, 28 }, { 42, 34, 28 },
}
local bytes, columns, rows = 44, 23, 9
local cellWidth, cellHeight = 3, 2
local frame, cells, last
local previousRotation

local function northUp()
    if previousRotation ~= nil then return true end
    local options = C_CVar and C_CVar.GetCVarBool or GetCVarBool
    if options then
        local ok, rotates = pcall(options, "rotateMinimap")
        if ok and rotates == false then return true end
    end
    if not (C_Minimap and C_Minimap.IsRotateMinimapIgnored and C_Minimap.SetIgnoreRotateMinimap) then
        return false
    end
    local ok, saved = pcall(C_Minimap.IsRotateMinimapIgnored)
    if not ok or type(saved) ~= "boolean" then return false end
    if not pcall(C_Minimap.SetIgnoreRotateMinimap, true) then return false end
    previousRotation = saved
    return true
end

local function bounds(box)
    local left, top = box:GetLeft(), box:GetTop()
    if not left or not top or box:GetWidth() <= 0 or box:GetHeight() <= 0 then return nil end
    local scale = box:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    return left * scale / w, 1 - top * scale / h, box:GetWidth() * scale / w, box:GetHeight() * scale / h
end

local function word(data, number)
    data[#data + 1] = math.floor(number / 256)
    data[#data + 1] = number % 256
end

local function numbers(data, ...)
    for i = 1, select("#", ...) do
        local value = atlas.Number(select(i, ...))
        if not value or value < -8 or value >= 8 then return false end
        word(data, math.min(65535, math.floor(value * 4096 + 32768.5)))
    end
    return true
end

local function tint(texture, index)
    local r, g, b = unpack(palette[index])
    texture:SetColorTexture(r / 255, g / 255, b / 255)
end

local function init(window)
    frame = CreateFrame("Frame", nil, window)
    frame:SetSize(columns * cellWidth, rows * cellHeight)
    frame:SetPoint("TOPRIGHT", window, "TOPRIGHT", -16, -49)
    cells = {}
    for row = 0, rows - 1 do
        for column = 0, columns - 1 do
            local tex = frame:CreateTexture(nil, "OVERLAY")
            tex:SetSize(cellWidth, cellHeight)
            tex:SetPoint("TOPLEFT", frame, "TOPLEFT", column * cellWidth, -row * cellHeight)
            if row == 0 or column == 0 then
                tint(tex, 5 + (row + column) % 2)
            else
                cells[#cells + 1] = tex
            end
        end
    end
end

function atlas.HideVisualBridge()
    if frame then frame:Hide() end
    if previousRotation ~= nil then
        pcall(C_Minimap.SetIgnoreRotateMinimap, previousRotation)
        previousRotation = nil
    end
end

function atlas.UpdateVisualBridge(window, dungeon, floor, page, canvas, nativeMap, stack)
    if not (dungeon and floor and floor.visual
        and nativeMap and nativeMap:IsVisible()) then
        atlas.HideVisualBridge()
        return
    end

    local data = { 1 }
    word(data, dungeon.id)
    data[#data + 1] = floor.index
    local a, b, c, d, e, f = atlas.ArtTransform(floor)
    if not a then
        atlas.HideVisualBridge()
        return
    end
    if floor.referenceToMap then
        local g, h, i, j, k, l = unpack(floor.referenceToMap)
        a, b, c, d, e, f = a*g+b*j, a*h+b*k, a*i+b*l+c, d*g+e*j, d*h+e*k, d*i+e*l+f
    end
    if stack then
        -- Express positions on the tilted artwork as points in the canvas.
        local x0, y0 = stack:Project(floor.index, c, f)
        if not x0 then
            atlas.HideVisualBridge()
            return
        end
        local x1, y1 = stack:Project(floor.index, a + c, d + f)
        local x2, y2 = stack:Project(floor.index, b + c, e + f)
        local w, h = canvas:GetWidth(), canvas:GetHeight()
        if w <= 0 or h <= 0 then
            atlas.HideVisualBridge()
            return
        end
        a, b, c = (x1 - x0) / w, (x2 - x0) / w, x0 / w
        d, e, f = (y1 - y0) / h, (y2 - y0) / h, y0 / h
        page = canvas
    end
    if not (numbers(data, bounds(page)) and numbers(data, bounds(canvas)) and numbers(data, bounds(nativeMap))
        and numbers(data, a, b, c, d, e, f)) then
        atlas.HideVisualBridge()
        return
    end
    local radius = 0
    if C_Minimap and C_Minimap.GetViewRadius then
        local ok, value = pcall(C_Minimap.GetViewRadius)
        if ok then radius = atlas.Number(value) or 0 end
    end
    word(data, math.max(0, math.min(65535, math.floor(radius * 16 + 0.5))))
    if #data ~= bytes - 2 then
        atlas.HideVisualBridge()
        return
    end
    local a, b = 0, 0
    for _, value in ipairs(data) do
        a = (a + value) % 255
        b = (b + a) % 255
    end
    data[#data + 1], data[#data + 2] = a, b
    local signature = string.char(unpack(data))
    if not northUp() then
        atlas.HideVisualBridge()
        return
    end
    if not frame then init(window) end
    if signature ~= last then
        local cell = 0
        for _, value in ipairs(data) do
            for _, divisor in ipairs({ 64, 16, 4, 1 }) do
                cell = cell + 1
                tint(cells[cell], math.floor(value / divisor) % 4 + 1)
            end
        end
        last = signature
    end
    frame:Show()
    return true
end
