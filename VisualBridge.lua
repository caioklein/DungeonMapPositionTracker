local _, atlas = ...

-- Screen-only protocol. Normalized frame bounds and an art transform are
-- drawn in a small, dark grid in the header for the desktop tracker.
local palette = {
    { 28, 20, 14 }, { 28, 20, 28 }, { 28, 34, 14 }, { 42, 20, 14 },
    { 28, 34, 28 }, { 42, 34, 28 },
}
local bytes, columns, rows = 44, 23, 9
local cellWidth, cellHeight = 3, 2
local indoorRadius = { 150, 120, 90, 60, 40, 25 }
local outdoorRadius = { 700 / 3, 200, 500 / 3, 400 / 3, 100, 200 / 3 }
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

local function surveyTransform(bounds, floor, stack)
    local n, w, s, e = unpack(bounds)
    if stack then
        local x0, y0 = stack:Project(floor.index, 0, 0)
        local x1, y1 = stack:Project(floor.index, 1, 0)
        local x2, y2 = stack:Project(floor.index, 0, 1)
        if not (x0 and x1 and x2) then return end
        return x1 - x0, x2 - x0, x0, y1 - y0, y2 - y0, y0
    end
    local pn, pw, ps, pe = unpack(floor.world or bounds)
    return (e - w) / (pe - pw), 0, (w - pw) / (pe - pw),
        0, (s - n) / (ps - pn), (n - pn) / (ps - pn)
end

local function minimapRadius(nativeMap)
    if C_Minimap and C_Minimap.GetViewRadius then
        local ok, value = pcall(C_Minimap.GetViewRadius)
        local radius = ok and atlas.Number(value)
        if radius and radius > 0 then return radius end
    end
    local zoom = nativeMap.GetZoom and atlas.Number(nativeMap:GetZoom())
    if not zoom or not indoorRadius[zoom + 1] then return 0 end

    -- When the saved zoom levels differ, the current zoom identifies the
    -- active minimap scale without changing the player's zoom setting.
    local getCVar = C_CVar and C_CVar.GetCVar or GetCVar
    if getCVar then
        local okOutdoor, outdoor = pcall(getCVar, "minimapZoom")
        local okIndoor, indoor = pcall(getCVar, "minimapInsideZoom")
        outdoor = okOutdoor and tonumber(atlas.Text(outdoor))
        indoor = okIndoor and tonumber(atlas.Text(indoor))
        if outdoor and indoor and outdoor ~= indoor then
            if zoom == outdoor then return outdoorRadius[zoom + 1] end
            if zoom == indoor then return indoorRadius[zoom + 1] end
        end
    end
    if IsOutdoors then
        local ok, outdoors = pcall(IsOutdoors)
        if ok and not (issecretvalue and issecretvalue(outdoors)) and outdoors == true then
            return outdoorRadius[zoom + 1]
        end
    end
    return indoorRadius[zoom + 1]
end

function atlas.UpdateVisualBridge(window, dungeon, floor, page, canvas, nativeMap, stack)
    if not (dungeon and floor and (floor.visual or dungeon.visualSurvey)
        and nativeMap and nativeMap:IsVisible()) then
        atlas.HideVisualBridge()
        return
    end

    -- Surveyed references use the same world rectangle as the 3D floor stack.
    local surveyed = dungeon.visualSurvey
    local data = { surveyed and 2 or 1 }
    word(data, dungeon.id)
    local view = floor.index
    if surveyed and stack then view = view + 128 + (stack:OtherOpacity() > 0 and 64 or 0) end
    data[#data + 1] = view
    local a, b, c, d, e, f
    if surveyed then
        a, b, c, d, e, f = surveyTransform(surveyed, floor, stack)
    else
        a, b, c, d, e, f = atlas.ArtTransform(floor)
    end
    if not a then
        atlas.HideVisualBridge()
        return
    end
    if not surveyed and floor.referenceToMap then
        local g, h, i, j, k, l = unpack(floor.referenceToMap)
        a, b, c, d, e, f = a*g+b*j, a*h+b*k, a*i+b*l+c, d*g+e*j, d*h+e*k, d*i+e*l+f
    end
    if stack then
        if not surveyed then
            -- Express positions on the tilted artwork as points in the canvas.
            local x0, y0 = stack:Project(floor.index, c, f)
            if not x0 then
                atlas.HideVisualBridge()
                return
            end
            local x1, y1 = stack:Project(floor.index, a + c, d + f)
            local x2, y2 = stack:Project(floor.index, b + c, e + f)
            a, b, c, d, e, f = x1 - x0, x2 - x0, x0, y1 - y0, y2 - y0, y0
        end
        local w, h = canvas:GetWidth(), canvas:GetHeight()
        if w <= 0 or h <= 0 then
            atlas.HideVisualBridge()
            return
        end
        a, b, c, d, e, f = a / w, b / w, c / w, d / h, e / h, f / h
    end
    -- A surveyed 3D page is the canvas. Use its redundant bounds to send level spacing.
    local wrotePage = surveyed and stack and numbers(data, 0, stack.spacing * stack.layout.scale / canvas:GetHeight(), 0, 0)
    if not ((wrotePage or numbers(data, bounds(stack and canvas or page)))
        and numbers(data, bounds(canvas)) and numbers(data, bounds(nativeMap))
        and numbers(data, a, b, c, d, e, f)) then
        atlas.HideVisualBridge()
        return
    end
    local radius = minimapRadius(nativeMap)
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
