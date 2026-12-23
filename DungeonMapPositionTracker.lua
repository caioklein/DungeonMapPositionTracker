local addonName, atlas = ...

local palette = {
    canvas = { 0.063, 0.051, 0.039, 1 },
    button = { 0.240, 0.155, 0.079, 1 },
    line = { 0.47, 0.34, 0.21, 0.78 },
    ink = { 0.97, 0.88, 0.69 },
    muted = { 0.75, 0.66, 0.50 },
    live = { 0.35, 0.92, 0.83 },
    boss = { 1, 0.78, 0.41 },
}

local function background(frame, color, layer)
    local texture = frame:CreateTexture(nil, layer or "BACKGROUND")
    texture:SetAllPoints()
    texture:SetColorTexture(unpack(color))
    return texture
end

local function label(frame, font, color)
    local text = frame:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
    text:SetTextColor(unpack(color or palette.ink))
    return text
end

local function horizontalRule(frame, inset, y, color)
    local rule = frame:CreateTexture(nil, "BORDER")
    rule:SetPoint("TOPLEFT", frame, "TOPLEFT", inset, y)
    rule:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -inset, y)
    rule:SetHeight(1)
    rule:SetColorTexture(unpack(color))
end

local function button(frame, text, width, onClick)
    local control = CreateFrame("Button", nil, frame)
    control:SetSize(width, 28)
    atlas.SkinFrame(control, "Button")
    control:HookScript("OnEnter", function(self) atlas.SkinFrame(self, "Hover") end)
    control:HookScript("OnLeave", function(self) atlas.SkinFrame(self, self.restingStyle or "Button") end)
    control.label = label(control, "GameFontHighlightSmall")
    control.label:SetPoint("CENTER")
    control.label:SetText(text)
    control:SetScript("OnClick", onClick)
    return control
end

local function decorateDropdown(control, caption)
    local divider = control:CreateTexture(nil, "ARTWORK")
    divider:SetPoint("TOPRIGHT", -26, -6)
    divider:SetPoint("BOTTOMRIGHT", -26, 6)
    divider:SetWidth(1)
    divider:SetColorTexture(unpack(palette.line))
    for index = 1, 2 do
        local edge = control:CreateLine(nil, "OVERLAY")
        edge:SetStartPoint("RIGHT", control, index == 1 and -19 or -9, 2)
        edge:SetEndPoint("RIGHT", control, -14, -3)
        edge:SetThickness(1.8)
        edge:SetColorTexture(0.94, 0.75, 0.48, 1)
    end
    control.label:ClearAllPoints()
    if caption then
        local heading = label(control, "GameFontHighlightSmall", palette.muted)
        heading:SetPoint("LEFT", 10, 0)
        heading:SetText(caption)
        control.label:SetPoint("LEFT", 50, 0)
    else
        control.label:SetPoint("CENTER", -11, 0)
    end
end

local function setEnabled(control, enabled)
    control:SetEnabled(enabled)
    control:SetAlpha(enabled and 1 or 0.4)
end

local function setButtonStyle(control, style)
    control.restingStyle = style
    if control.mapSkinStyle ~= "Hover" then atlas.SkinFrame(control, style) end
end

local function chat(text)
    DEFAULT_CHAT_FRAME:AddMessage("|cff64e2d2Dungeon Map Position Tracker|r  " .. text)
end

local window = CreateFrame("Frame", "DungeonAtlasWindow", UIParent)
window:Hide()
window:SetPoint("CENTER")
window:SetFrameStrata("DIALOG")
window:SetClampedToScreen(true)
atlas.SkinFrame(window, "Window")
horizontalRule(window, 18, -70, palette.line)
table.insert(UISpecialFrames, window:GetName())

local title = label(window, "GameFontNormalHuge", palette.boss)
title:SetPoint("TOPLEFT", 20, -17)
local viewHint = label(window, "GameFontHighlightSmall", palette.muted)
local floorLabel = label(window, "GameFontHighlightSmall", palette.muted)
floorLabel:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 1, -6)
local close = button(window, "Close", 62, function() window:Hide() end)
close:SetPoint("TOPRIGHT", -16, -17)

local worldMapRequest = 0
local function showWorldMap()
    window:Hide()
    worldMapRequest = worldMapRequest + 1
    local request = worldMapRequest
    if not (WorldMapFrame and WorldMapFrame:IsShown()) then ToggleWorldMap() end

    local function dismissDungeonOverlays()
        if request ~= worldMapRequest or window:IsShown()
            or not (WorldMapFrame and WorldMapFrame:IsShown()) then return end
        local journal = _G.ForeverDungeonJournal_NS
        if journal and journal.DetachWorldMapOverlay then journal.DetachWorldMapOverlay() end
        local openMap = _G.OpenMap
        local module = openMap and openMap.GetModule and openMap:GetModule("worldmap")
        if module and module.CloseDungeonView then module.CloseDungeonView() end
    end

    dismissDungeonOverlays()
    -- OpenMap can open its dungeon panel a tenth of a second after OnShow.
    if _G.OpenMap and C_Timer and C_Timer.After then C_Timer.After(0.20, dismissDungeonOverlays) end
end

local worldButton = button(window, "World Map", 81, showWorldMap)
worldButton:SetPoint("TOPRIGHT", close, "TOPLEFT", -6, 0)

local sidebar = CreateFrame("Frame", nil, window)
sidebar:SetPoint("TOPRIGHT", -16, -72)
sidebar:SetPoint("BOTTOMRIGHT", -16, 39)
sidebar:SetWidth(218)
atlas.SkinFrame(sidebar, "Panel")

local canvas = CreateFrame("Frame", nil, window)
canvas:SetPoint("TOPLEFT", 16, -72)
canvas:SetPoint("BOTTOMRIGHT", sidebar, "BOTTOMLEFT", -12, 0)
canvas:SetClipsChildren(true)
canvas:EnableMouse(true)
canvas:EnableMouseWheel(true)
background(canvas, palette.canvas)

local function parchmentPage()
    local map = CreateFrame("Frame", nil, canvas)
    map.tiles = {}
    for index = 1, 12 do map.tiles[index] = map:CreateTexture(nil, "ARTWORK") end
    map.artwork = map:CreateTexture(nil, "ARTWORK")
    map.artwork:SetAllPoints()
    return map
end

local function showParchment(map, floor)
    if floor.texture then
        map.artwork:SetTexture(floor.texture, nil, nil, "TRILINEAR")
        map.artwork:SetTexCoord(unpack(floor.texCoord or { 0, 1, 0, 1 }))
    end
    map.artwork:SetShown(floor.texture ~= nil)
    for index, tile in ipairs(map.tiles) do
        local path = not floor.texture and floor.tiles and floor.tiles[index]
        if path then tile:SetTexture(path, nil, nil, "TRILINEAR") end
        tile:SetShown(path and true or false)
    end
end

local function sizeParchment(map, floor, width, height)
    map:SetSize(width, height)
    if floor.texture then return end
    for index, tile in ipairs(map.tiles) do
        local left = ((index - 1) % 4) * 256
        local top = math.floor((index - 1) / 4) * 256
        local tileWidth, tileHeight = math.min(256, 1002 - left), math.min(256, 668 - top)
        tile:ClearAllPoints()
        tile:SetPoint("TOPLEFT", map, "TOPLEFT", left / 1002 * width, -top / 668 * height)
        tile:SetSize(tileWidth / 1002 * width, tileHeight / 668 * height)
        tile:SetTexCoord(0, tileWidth / 256, 0, tileHeight / 256)
    end
end

local previousPage, page = parchmentPage(), parchmentPage()
previousPage:Hide()
page:SetFrameLevel(previousPage:GetFrameLevel() + 1)

local routeLayer = CreateFrame("Frame", nil, page)
routeLayer:SetAllPoints()
routeLayer:SetFrameLevel(page:GetFrameLevel() + 1)
routeLayer:Hide()
local routeFlow = atlas.NewRouteFlow(routeLayer)

local markerLayer = CreateFrame("Frame", nil, page)
markerLayer:SetAllPoints()
markerLayer:SetFrameLevel(page:GetFrameLevel() + 2)

local function diamond(parent, size, color)
    local shape = parent:CreateTexture(nil, "ARTWORK")
    shape:SetSize(size, size)
    shape:SetPoint("CENTER")
    shape:SetColorTexture(unpack(color))
    shape:SetRotation(math.pi / 4)
end

local player = CreateFrame("Frame", nil, markerLayer)
player:SetSize(26, 26)
player:SetFrameLevel(markerLayer:GetFrameLevel() + 6)
diamond(player, 14, palette.canvas)
diamond(player, 9, palette.live)
player:Hide()

local mapMessage = label(canvas, "GameFontHighlight", palette.muted)
mapMessage:SetPoint("CENTER")
mapMessage:SetText("No floor plan is available for this instance.")

local status = label(window, "GameFontHighlightSmall", palette.muted)
status:SetPoint("BOTTOMLEFT", 18, 14)
local credit = label(window, "GameFontHighlightSmall", palette.muted)
credit:SetPoint("BOTTOMRIGHT", -18, 14)
status:SetPoint("RIGHT", credit, "LEFT", -10, 0)
status:SetJustifyH("LEFT")
status:SetWordWrap(false)

local guideCard = CreateFrame("Frame", nil, sidebar)
guideCard:SetHeight(115)
atlas.SkinFrame(guideCard, "Panel")
guideCard:Hide()
local guideNote = label(guideCard, "GameFontHighlightSmall", palette.ink)
guideNote:SetPoint("TOPLEFT", 10, -11)
guideNote:SetWidth(176)
guideNote:SetJustifyH("LEFT")
guideNote:SetWordWrap(true)

local opacityPanel = CreateFrame("Frame", nil, sidebar)
opacityPanel:SetSize(194, 62)
opacityPanel:SetPoint("TOP", 0, -13)
opacityPanel:Hide()
local opacityTitle = label(opacityPanel, "GameFontHighlightSmall")
opacityTitle:SetPoint("TOPLEFT", 3, 0)
opacityTitle:SetText("Other floors")
local opacityValue = label(opacityPanel, "GameFontHighlightSmall", palette.boss)
opacityValue:SetPoint("TOPRIGHT", -3, 0)
local opacitySlider = CreateFrame("Slider", nil, opacityPanel)
opacitySlider:SetPoint("TOPLEFT", 3, -14)
opacitySlider:SetPoint("TOPRIGHT", -3, -14)
opacitySlider:SetHeight(13)
opacitySlider:SetOrientation("HORIZONTAL")
opacitySlider:SetMinMaxValues(0, 100)
opacitySlider:SetValueStep(1)
opacitySlider:SetObeyStepOnDrag(true)
opacitySlider:EnableMouse(true)
local track = opacitySlider:CreateTexture(nil, "BACKGROUND")
track:SetPoint("LEFT", 5, 0)
track:SetPoint("RIGHT", -5, 0)
track:SetHeight(4)
track:SetColorTexture(0.44, 0.32, 0.19, 1)
opacitySlider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
opacitySlider:GetThumbTexture():SetSize(13, 16)

local bossHeading = label(sidebar, "GameFontNormalLarge", palette.boss)
local bossScroll = CreateFrame("ScrollFrame", nil, sidebar)
bossScroll:SetPoint("TOPLEFT", bossHeading, "BOTTOMLEFT", 0, -7)
bossScroll:SetPoint("BOTTOMRIGHT", -10, 9)
bossScroll:EnableMouseWheel(true)
local bossList = CreateFrame("Frame", nil, bossScroll)
bossList:SetSize(192, 1)
bossScroll:SetScrollChild(bossList)
bossScroll:SetScript("OnMouseWheel", function(self, delta)
    local target = math.max(0, math.min(self:GetVerticalScrollRange(), self:GetVerticalScroll() - delta * 42))
    self:SetVerticalScroll(target)
end)

local progress = { zoom = 1, offsetX = 0, offsetY = 0 }
local dungeon, baseDungeon, floor, trackedFloor, manualFloor, visitID
local encounterIndex, encounterNames = {}, {}
local browser, minimapButton
local pins, rows, routeLines, transitions, entrances, guardPins = {}, {}, { {}, {} }, {}, {}, {}
local routeSegments, defeated, manualDefeated, previewDefeated = {}, {}, {}, {}
local routeVisible = false
local routeTarget, routeChoice, lastSection
local updateTracking, renderFloor, selectFloor, switchView
local refreshBosses, lootPane, lootBoss, questPane, layoutSidebar
local lastVisit, lastFloor
local stackActive, stackAvailable
local follow
local stack = atlas.NewFloorStack(canvas, function(index) selectFloor(index) end)

local function finishFloorMotion()
    stack.motion = nil
    if progress.pageMotion then
        progress.pageMotion = nil
        previousPage:Hide()
        page:SetAlpha(1)
    end
end

local function startFloorMotion(previous)
    local nextLevel = floor.stack and floor.stack.level or floor.index
    local oldLevel = previous.stack and previous.stack.level or previous.index
    local direction = nextLevel > oldLevel and 1 or -1
    if stackActive then
        stack:StartMotion(direction)
    elseif page:IsShown() then
        local last = progress.pageMotion
        local remaining = last and 1 - atlas.FloorMotionProgress(last.elapsed) or 0
        progress.pageMotion = {
            elapsed = 0, shift = direction * 25, x = progress.offsetX,
            y = progress.offsetY + (last and last.shift * remaining or 0), alpha = page:GetAlpha(),
        }
        showParchment(previousPage, previous)
        sizeParchment(previousPage, previous, page:GetWidth(), page:GetHeight())
        previousPage:Show()
    end
end

local function startDrag(button)
    if progress.dragButton or not floor then return end
    if button == "LeftButton" or (button == "RightButton" and stackActive) then
        progress.dragX, progress.dragY = GetCursorPosition()
        progress.dragButton, progress.dragDistance = button, 0
        return true
    end
end

local function wasMarkerDrag(frame, button)
    if button and frame.pressButton ~= button then return false end
    if not frame.pressX then return frame.blockClick end
    local x, y = GetCursorPosition()
    local distance = math.abs(x - frame.pressX) + math.abs(y - frame.pressY)
    return (frame.dragStarted and progress.dragDistance >= 5) or distance >= canvas:GetEffectiveScale() * 5
end

local function bindMarkerDrag(frame)
    frame:HookScript("OnMouseDown", function(self, button)
        if button ~= "LeftButton" and button ~= "RightButton" then return end
        self.pressButton, self.blockClick = button, false
        self.pressX, self.pressY = GetCursorPosition()
        self.dragStarted = startDrag(button)
    end)
    frame:HookScript("OnMouseUp", function(self, button)
        if self.pressButton ~= button or not self.pressX then return end
        self.blockClick = wasMarkerDrag(self, button)
        if self.dragStarted and progress.dragButton == button then progress.dragButton = nil end
        self.pressX, self.pressY, self.dragStarted = nil, nil, nil
    end)
end

local function currentInstance()
    local inside, kind = IsInInstance()
    if not inside or (kind ~= "party" and kind ~= "raid") then return nil end
    local name, _, _, _, _, _, _, id = GetInstanceInfo()
    return atlas.Number(id), atlas.Text(name)
end

local function placePoint(frame, x, y)
    frame:ClearAllPoints()
    if stackActive then
        local sx, sy = stack:Project(frame.stackFloor or floor.index, x, y)
        if sx then frame:SetPoint("CENTER", stack.root, "TOPLEFT", sx, -sy) end
    else
        frame:SetPoint("CENTER", page, "TOPLEFT", x * page:GetWidth(), -y * page:GetHeight())
    end
end

local function placeRoute(width, height)
    if not routeLayer:IsShown() then return end
    if stackActive and not stack.layout then return end
    local host = stackActive and stack.root or page
    routeFlow.host = host
    for _, segment in ipairs(routeSegments) do
        local x0, y0, x1, y1 = segment[1] * width, segment[2] * height, segment[3] * width, segment[4] * height
        if stackActive then
            x0, y0 = stack:Project(segment.floor or floor.index, segment[1], segment[2])
            x1, y1 = stack:Project(segment.floor or floor.index, segment[3], segment[4])
        end
        segment.screenX0, segment.screenY0, segment.screenX1, segment.screenY1 = x0, y0, x1, y1
    end
    -- Paint the blue center over the wider gold stroke where the return
    -- doubles back through the same stairs or corridors.
    for pass, lines in ipairs(routeLines) do
        local visible = 0
        for _, segment in ipairs(routeSegments) do
            local blue = segment.guardianLeg == "guardians"
            if not segment.shared and blue == (pass == 2) then
                visible = visible + 1
                local path = lines[visible]
                if not path then
                    local shadow = routeLayer:CreateLine(nil, "BORDER")
                    shadow:SetThickness(5)
                    shadow:SetColorTexture(0.20, 0.10, 0.038, 0.90)
                    local stroke = routeLayer:CreateLine(nil, blue and "OVERLAY" or "ARTWORK")
                    path = { shadow, stroke }
                    lines[visible] = path
                end
                local leg = segment.guardianLeg or "normal"
                if path.leg ~= leg then
                    path[2]:SetThickness(leg == "return" and 3.5 or 2.5)
                    if blue then path[2]:SetColorTexture(0.43, 0.83, 1, 1)
                    else path[2]:SetColorTexture(1, 0.79, 0.32, 1) end
                    path.leg = leg
                end
                local alpha = stackActive and segment.floor ~= floor.index and (stack.opacity or 0.12) or 1
                for _, line in ipairs(path) do
                    line:SetAlpha(alpha)
                    line:SetStartPoint("TOPLEFT", host, segment.screenX0, -segment.screenY0)
                    line:SetEndPoint("TOPLEFT", host, segment.screenX1, -segment.screenY1)
                    line:Show()
                end
            end
        end
        for index = visible + 1, #lines do
            for _, line in ipairs(lines[index]) do line:Hide() end
        end
    end
    routeFlow:Advance(0)
end

local syncingOpacity
local function layout()
    if not floor then return end
    local width, height = canvas:GetWidth(), canvas:GetHeight()
    if width < 1 or height < 1 then return end
    if stackActive then
        if opacityPanel:IsShown() then
            local percent = math.floor(stack:OtherOpacity() * 100 + 0.5)
            opacityValue:SetText(percent .. "%")
            syncingOpacity = true
            if opacitySlider:GetValue() ~= percent then opacitySlider:SetValue(percent) end
            syncingOpacity = false
        end
        stack:Draw()
        for _, group in ipairs({ pins, transitions, entrances, guardPins }) do
            for _, pin in ipairs(group) do
                if pin:IsShown() then placePoint(pin, pin.x, pin.y) end
            end
        end
        if player:IsShown() then placePoint(player, player.x, player.y) end
        placeRoute(width, height)
        return
    end
    stack:ShowFloorButtons(floor.index)
    local scale = math.min(width / floor.width, height / floor.height) * progress.zoom
    local mapWidth, mapHeight = floor.width * scale, floor.height * scale
    local limitX, limitY = mapWidth / 2, mapHeight / 2
    progress.offsetX = math.max(-limitX, math.min(limitX, progress.offsetX))
    progress.offsetY = math.max(-limitY, math.min(limitY, progress.offsetY))
    sizeParchment(page, floor, mapWidth, mapHeight)
    page:ClearAllPoints()
    local motion = progress.pageMotion
    local offsetY = progress.offsetY
    if motion then
        local t = atlas.FloorMotionProgress(motion.elapsed)
        offsetY = offsetY + motion.shift * (1 - t)
        page:SetAlpha(0.28 + 0.72 * t)
        previousPage:ClearAllPoints()
        previousPage:SetPoint("CENTER", canvas, "CENTER", motion.x, motion.y - motion.shift * t)
        previousPage:SetAlpha(motion.alpha * (1 - t))
    end
    page:SetPoint("CENTER", canvas, "CENTER", progress.offsetX, offsetY)
    for _, pin in ipairs(pins) do
        if pin:IsShown() then placePoint(pin, pin.x, pin.y) end
    end
    for _, pin in ipairs(transitions) do
        if pin:IsShown() then placePoint(pin, pin.x, pin.y) end
    end
    for _, pin in ipairs(entrances) do
        if pin:IsShown() then placePoint(pin, pin.x, pin.y) end
    end
    for _, pin in ipairs(guardPins) do
        if pin:IsShown() then placePoint(pin, pin.x, pin.y) end
    end
    questPane:PlacePins()
    if player:IsShown() then placePoint(player, player.x, player.y) end
    placeRoute(mapWidth, mapHeight)
end

opacitySlider:SetScript("OnValueChanged", function(_, value)
    if syncingOpacity then return end
    DungeonAtlasDB.otherFloorOpacity = value
    stack.opacity = value / 100
    layout()
    updateTracking()
end)

local function refreshStairLinks(control)
    control.label:SetText(stack.linksVisible and "Hide stair links" or "Show stair links")
    setButtonStyle(control, stack.linksVisible and "Selected" or "Button")
end

local stairLinks = button(opacityPanel, "Hide stair links", 194, function(self)
    stack.linksVisible = not stack.linksVisible
    DungeonAtlasDB.showFloorLinks = stack.linksVisible
    refreshStairLinks(self)
    layout()
end)
stairLinks:SetHeight(25)
stairLinks:SetPoint("TOP", 0, -33)
stairLinks:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("Stair links")
    GameTooltip:AddLine("Blue pulses travel from the selected floor toward the other landing.", 0.65, 0.84, 1, true)
    GameTooltip:Show()
end)
stairLinks:SetScript("OnLeave", function() GameTooltip:Hide() end)

local function fitPage()
    progress.zoom, progress.offsetX, progress.offsetY = 1, 0, 0
end

local function centerPlayerView(x, y, previousScale)
    if stackActive then return stack:Follow(x, y, previousScale) end
    local scale = math.min(canvas:GetWidth() / floor.width, canvas:GetHeight() / floor.height) * progress.zoom
    local offsetX = (0.5 - x) * floor.width * scale
    local offsetY = (y - 0.5) * floor.height * scale
    if offsetX == progress.offsetX and offsetY == progress.offsetY then return false end
    progress.offsetX, progress.offsetY = offsetX, offsetY
    return true
end

local function setFollowing(enabled)
    if progress.following == enabled then return end
    progress.following = enabled
    follow.label:SetText(enabled and "Following" or "Follow")
    setButtonStyle(follow, enabled and "Selected" or "Follow")
end

local function focusView(landingX, landingY, previousPageZoom)
    if not floor then return end
    if stackActive then
        if landingX then stack:CenterOn(floor.index, landingX, landingY, stack.layout and stack.layout.scale)
        else stack:Select(floor.index, true) end
    else
        local width, height = canvas:GetWidth(), canvas:GetHeight()
        local fit = math.min(width / floor.width, height / floor.height)
        if fit > 0 and landingX then
            progress.zoom = previousPageZoom or 1
            local zoomed = fit * progress.zoom
            progress.offsetX = (0.5 - landingX) * floor.width * zoomed
            progress.offsetY = (landingY - 0.5) * floor.height * zoomed
        end
    end
end

local function resetView()
    finishFloorMotion()
    setFollowing(false)
    progress.focused = false
    fitPage()
    stack:Fit()
    layout()
end

local floorMenu = CreateFrame("Frame", nil, window)
floorMenu:SetFrameStrata("FULLSCREEN_DIALOG")
atlas.SkinFrame(floorMenu, "Window")
floorMenu:Hide()
local floorChoices = {}
local modeMenu = CreateFrame("Frame", nil, window)
modeMenu:SetFrameStrata("FULLSCREEN_DIALOG")
modeMenu:SetSize(88, 71)
atlas.SkinFrame(modeMenu, "Window")
modeMenu:Hide()
local runMenu = CreateFrame("Frame", nil, window)
runMenu:SetFrameStrata("FULLSCREEN_DIALOG")
atlas.SkinFrame(runMenu, "Window")
runMenu:Hide()

selectFloor = function(index, landingX, landingY)
    if not dungeon or not dungeon.floors[index] then return end
    setFollowing(false)
    manualFloor = true
    progress.focused = true
    floorMenu:Hide()
    modeMenu:Hide()
    runMenu:Hide()
    GameTooltip:Hide()
    renderFloor(index, landingX, landingY)
    updateTracking()
end

local floorButton = button(window, "Floor", 76, function()
    if not floor or #dungeon.floors < 2 or floorMenu:IsShown() then
        floorMenu:Hide()
        return
    end
    modeMenu:Hide()
    runMenu:Hide()
    local rowsPerColumn = math.max(4, math.min(9, math.floor((window:GetHeight() - 66) / 30)))
    for index, option in ipairs(dungeon.floors) do
        local choice = floorChoices[index]
        if not choice then
            choice = button(floorMenu, "", 224, function() selectFloor(index) end)
            choice.label:ClearAllPoints()
            choice.label:SetPoint("LEFT", 8, 0)
            floorChoices[index] = choice
        end
        local slot = index - 1
        choice:ClearAllPoints()
        choice:SetPoint("TOPLEFT", 8 + math.floor(slot / rowsPerColumn) * 228, -8 - (slot % rowsPerColumn) * 30)
        choice.label:SetText(("%d. %s"):format(index, option.name))
        choice.label:SetTextColor(unpack(index == floor.index and palette.boss or palette.ink))
        choice:Show()
    end
    for index = #dungeon.floors + 1, #floorChoices do floorChoices[index]:Hide() end
    floorMenu:SetSize(12 + math.ceil(#dungeon.floors / rowsPerColumn) * 228,
        math.min(#dungeon.floors, rowsPerColumn) * 30 + 14)
    floorMenu:Show()
end)
floorButton:SetPoint("TOPRIGHT", worldButton, "TOPLEFT", -8, 0)
floorMenu:SetPoint("TOPRIGHT", floorButton, "BOTTOMRIGHT", 0, -3)
follow = button(window, "Follow", 64, function()
    setFollowing(not progress.following)
    if progress.following then
        manualFloor = false
        finishFloorMotion()
        layout()
        updateTracking()
    end
end)
setButtonStyle(follow, "Follow")
follow:SetPoint("TOPRIGHT", floorButton, "TOPLEFT", -6, 0)
local reset = button(window, "Fit", 42, resetView)
reset:SetPoint("TOPRIGHT", follow, "TOPLEFT", -8, 0)

local routeButton, guardianRoute, runButton

local function currentRoute()
    if not dungeon.routes then return end
    if routeChoice and dungeon.routes[routeChoice] then return dungeon.routes[routeChoice] end
    if dungeon.id == 189 or dungeon.id == 229 or dungeon.id == 329 or dungeon.id == 429 then
        for _, route in ipairs(dungeon.routes) do
            for _, step in ipairs(route.steps or {}) do
                if step[1] == floor.index then return route end
            end
        end
    end
    return dungeon.routes[1]
end

local function bossPlan(name)
    local preset = floor and currentRoute()
    return preset and preset.bossRoutes and preset.bossRoutes[name] or dungeon.bossRoutes[name]
end

local function buildRouteSegments()
    routeSegments = {}
    if not floor then return end
    local paths = floor.paths or {}
    local function addSegments(level, path, limit, xStop, yStop, xBoss, yBoss, sharedStart, guardianLeg)
        local lastX, lastY
        local first = #routeSegments
        local function addPoint(x, y, shared, rounding)
            local artX, artY = atlas.ArtPoint(level, x, y)
            if artX and lastX and (lastX ~= artX or lastY ~= artY) then
                routeSegments[#routeSegments + 1] = {
                    lastX, lastY, artX, artY, floor = level.index, shared = shared,
                    guardianLeg = guardianLeg, join = rounding and #routeSegments > first,
                }
            end
            lastX, lastY = artX, artY
        end
        for index = 1, math.min(limit or #path, #path) do
            addPoint(path[index][1], path[index][2], sharedStart and index <= sharedStart + 1, true)
        end
        if xStop then addPoint(xStop, yStop) end
        if xBoss then addPoint(xBoss, yBoss) end
    end
    local target = routeTarget and bossPlan(routeTarget)
    local preset = currentRoute()
    local plan, first = target, 2
    local guardian = target and routeTarget == dungeon.guardianTarget or not target and preset and preset.guardian
    if not plan and preset then plan, first = preset.steps, 1 end
    local descent = guardian and dungeon.guardianDescentStep + first - 2
    if plan then
        for index = first, #plan do
            local step = plan[index]
            local level = dungeon.floors[step[1]]
            local path = level and level.paths and level.paths[step[2]]
            if path and (level == floor or stackActive and stack:Includes(level.index)) then
                local sharedStart = level.sharedRouteSegments and level.sharedRouteSegments[step[2]]
                local guardianLeg = descent and (index < descent and "guardians" or "return")
                addSegments(level, path, step[3], step[4], step[5], step[6], step[7], sharedStart, guardianLeg)
            end
        end
    elseif floor.fullPaths then
        for _, index in ipairs(floor.fullPaths) do addSegments(floor, paths[index]) end
    else
        for _, path in ipairs(paths) do addSegments(floor, path) end
    end
    routeSegments = atlas.SmoothRoute(routeSegments, dungeon.floors)
    routeFlow:SetSegments(routeSegments, floor)
end

local function refreshRoute()
    local available = #routeSegments > 0
    setEnabled(routeButton, available or routeTarget ~= nil)
    routeButton.label:SetText(routeTarget and "Full route" or (routeVisible and available and "Hide route" or "Route"))
    setButtonStyle(routeButton, routeVisible and available and "Selected" or "Button")
    local preset = floor and currentRoute()
    if preset then runButton.label:SetText(preset.name) end
    local guardianSelected = dungeon and routeTarget and routeTarget == dungeon.guardianTarget
    setButtonStyle(guardianRoute, guardianSelected and "Selected" or "Button")
    guardianRoute.label:SetText(guardianSelected and "Show full route" or "Guardian route")
    routeLayer:SetShown(routeVisible and available)
    if routeLayer:IsShown() then placeRoute(page:GetWidth(), page:GetHeight()) end
    for _, pin in ipairs(pins) do
        pin.selection:SetShown(pin:IsShown() and routeTarget == pin.bossName)
    end
end

local function showBossRoute(name)
    if routeTarget == name then routeTarget = nil else routeTarget = name end
    routeVisible = true
    buildRouteSegments()
    refreshRoute()
    if floor and floor.guardianNote then layoutSidebar() end
end

local runChoices = {}
runButton = button(sidebar, "Full clear", 192, function()
    if runMenu:IsShown() then runMenu:Hide() return end
    floorMenu:Hide()
    modeMenu:Hide()
    for index, route in ipairs(dungeon.routes or {}) do
        local choice = runChoices[index]
        if not choice then
            choice = button(runMenu, "", 184, function()
                local selected = dungeon.routes[index]
                routeTarget, routeChoice, routeVisible = nil, index, true
                if not stackActive then lastSection = nil end
                runMenu:Hide()
                selectFloor(selected.start)
            end)
            choice:SetPoint("TOPLEFT", 8, -8 - (index - 1) * 29)
            runChoices[index] = choice
        end
        choice.label:SetText(route.name)
        setButtonStyle(choice, route == currentRoute() and "Selected" or "Button")
        choice:Show()
    end
    for index = #dungeon.routes + 1, #runChoices do runChoices[index]:Hide() end
    runMenu:SetSize(200, 16 + #dungeon.routes * 29)
    runMenu:Show()
end)
runButton:Hide()
decorateDropdown(runButton, "Route")
runMenu:SetPoint("TOPRIGHT", runButton, "BOTTOMRIGHT", 4, -3)

guardianRoute = button(guideCard, "Guardian route", 174, function()
    if dungeon and dungeon.guardianTarget then showBossRoute(dungeon.guardianTarget) end
end)
guardianRoute:SetPoint("BOTTOM", 0, 8)
guardianRoute:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("Unlock Jammal'an")
    GameTooltip:AddLine("Follow the route to the six numbered balconies and back to the entrance landing. Then take the east spiral to Jammal'an.", 0.93, 0.83, 0.64, true)
    GameTooltip:Show()
end)
guardianRoute:SetScript("OnLeave", function() GameTooltip:Hide() end)

routeButton = button(window, "Route", 72, function()
    if routeTarget then
        routeTarget = nil
        buildRouteSegments()
        if floor and floor.guardianNote then layoutSidebar() end
    else
        routeVisible = not routeVisible
    end
    refreshRoute()
end)
routeButton:SetScript("OnEnter", function(self)
    local note = floor and floor.auditNote
    if not routeTarget and not note and (not floor or not floor.estimatedRoute or #routeSegments == 0) then return end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:SetText(routeTarget and ("Route to " .. routeTarget) or (note and "Route notes" or "Approximate route"))
    if note then GameTooltip:AddLine(note, 0.95, 0.80, 0.49, true) end
    GameTooltip:Show()
end)
routeButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
routeButton:SetPoint("TOPRIGHT", reset, "TOPLEFT", -5, 0)
local stackButton = button(window, "2D", 65, function()
    if not stackAvailable then return end
    floorMenu:Hide()
    runMenu:Hide()
    modeMenu:SetShown(not modeMenu:IsShown())
end)
stackButton:SetPoint("TOPRIGHT", routeButton, "TOPLEFT", -6, 0)
decorateDropdown(stackButton)
modeMenu:SetPoint("TOPLEFT", stackButton, "BOTTOMLEFT", 0, -3)
local modeChoices = {}
for index, name in ipairs({ "2D", "3D" }) do
    local option = button(modeMenu, name, 72, function()
        modeMenu:Hide()
        DungeonAtlasDB.stackMode = name == "3D"
        local index = switchView(DungeonAtlasDB.stackMode)
        if index then renderFloor(index) end
        updateTracking()
    end)
    option:SetPoint("TOPLEFT", 8, -7 - (index - 1) * 29)
    modeChoices[index] = option
end
stackButton:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:SetText("Map view")
    GameTooltip:AddLine("Left-drag to pan, right-drag to rotate, and scroll to zoom.", 0.90, 0.81, 0.63, true)
    if floor and floor.stack and floor.stack.quality == "parchment" then
        GameTooltip:AddLine("This floor uses the full parchment to preserve areas with incomplete terrain coverage.",
            0.90, 0.81, 0.63, true)
    end
    GameTooltip:Show()
end)
stackButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
title:SetJustifyH("LEFT")
title:SetWordWrap(false)

local preferredViews = { [2974] = "2D", [2998] = "2D", [3001] = "2D", [109] = "3D", [229] = "3D", [230] = "3D" }
local function layoutTitle()
    local preference = dungeon and preferredViews[dungeon.id]
    title:ClearAllPoints()
    title:SetPoint("TOPLEFT", window, "TOPLEFT", 20, -17)
    title:SetPoint("TOPRIGHT", stackButton, "TOPLEFT", preference and -130 or -12, 0)
    viewHint:SetShown(preference ~= nil)
    if preference then
        viewHint:SetText("*better viewed in " .. preference)
        viewHint:ClearAllPoints()
        viewHint:SetPoint("LEFT", title, "LEFT", math.min(title:GetStringWidth(), title:GetWidth()) + 8, -1)
    end
end

local function transitionAt(index)
    if transitions[index] then return transitions[index] end
    local pin = CreateFrame("Button", nil, markerLayer)
    bindMarkerDrag(pin)
    pin:SetSize(23, 23)
    pin:SetFrameLevel(markerLayer:GetFrameLevel() + 4)
    diamond(pin, 15, palette.canvas)
    diamond(pin, 12, palette.boss)
    diamond(pin, 9, palette.button)
    for step = 1, 3 do
        local stair = pin:CreateTexture(nil, "OVERLAY")
        stair:SetSize(3, step * 2 + 1)
        stair:SetPoint("BOTTOMLEFT", pin, "CENTER", -4.5 + (step - 1) * 3, -3)
        stair:SetColorTexture(unpack(palette.ink))
        pin["step" .. step] = stair
    end
    pin.code = label(pin, "GameFontHighlightSmall", palette.ink)
    pin.code:SetPoint("CENTER")
    pin:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        local destination = dungeon.floors[self.destination].name
        GameTooltip:SetText(self.stairName or ("To " .. destination))
        if self.stairName then
            if self.stairName ~= "To " .. destination then GameTooltip:AddLine(destination, 0.58, 0.87, 0.94) end
            if self.stairNote then GameTooltip:AddLine(self.stairNote, 0.94, 0.85, 0.67, true) end
        end
        GameTooltip:Show()
    end)
    pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
    pin:SetScript("OnClick", function(self, button)
        if not wasMarkerDrag(self, button) then selectFloor(self.destination, self.landingX, self.landingY) end
    end)
    transitions[index] = pin
    return pin
end

local function guardianAt(index)
    if guardPins[index] then return guardPins[index] end
    local pin = CreateFrame("Button", nil, markerLayer)
    bindMarkerDrag(pin)
    pin:SetSize(21, 21)
    atlas.SkinFrame(pin, "Follow")
    pin.number = label(pin, "GameFontHighlightSmall")
    pin.number:SetPoint("CENTER")
    pin:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(("Guardian %d · %s balcony"):format(self.stop[3], self.stop[4]))
        GameTooltip:AddLine("Clear this balcony, then retrace your steps to the upper ring.", 0.94, 0.85, 0.67, true)
        GameTooltip:Show()
    end)
    pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
    guardPins[index] = pin
    return pin
end

local function entranceAt(index)
    if entrances[index] then return entrances[index] end
    local pin = CreateFrame("Frame", nil, markerLayer)
    bindMarkerDrag(pin)
    pin:SetSize(30, 30)
    pin:SetFrameLevel(markerLayer:GetFrameLevel() + 2)
    pin:EnableMouse(true)
    local icon = pin:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints()
    icon:SetTexture("Interface\\AddOns\\" .. addonName .. "\\Media\\DungeonEntrance")
    pin.icon = icon
    pin:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.entranceName)
        GameTooltip:AddLine(self.entranceKind == "raid" and "Raid entrance" or "Dungeon entrance",
            self.entranceKind == "raid" and 0.53 or 0.51, 0.92, 1)
        if self.detail then GameTooltip:AddLine(self.detail, 0.89, 0.80, 0.65, true) end
        GameTooltip:Show()
    end)
    pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
    entrances[index] = pin
    return pin
end

local function routeDirections()
    if not floor then return end
    local route = currentRoute()
    if floor.guardianNote and (routeTarget == dungeon.guardianTarget or not routeTarget and route and route.guardian) then
        return floor.guardianNote
    end
    if routeChoice and route and route.notes and route.start == floor.index then return route.notes end
    if floor.notes then return floor.notes end
    if route and route.notes then return route.notes end
    if dungeon.notes then return dungeon.notes end
    if not floor.paths or #floor.paths == 0 then return end
    local first, last
    for _, name in ipairs(encounterNames) do
        local plan = bossPlan(name)
        if floor.bosses[name] and plan then
            if not first or plan[1] < first.order then first = { name = name, order = plan[1] } end
            if not last or plan[1] > last.order then last = { name = name, order = plan[1] } end
        end
    end
    if first then
        if first == last or first.name == last.name then return "Follow the gold route to " .. first.name .. "." end
        return "Follow the gold route to " .. first.name .. ", then continue to " .. last.name .. "."
    end
    for _, link in ipairs(floor.links or {}) do
        if dungeon.floors[link[3]] then return "Follow the gold route to the passage into " .. dungeon.floors[link[3]].name .. "." end
    end
    return "Follow the gold route from the mapped entrance."
end

layoutSidebar = function()
    local showOpacity = stackActive and floor and #dungeon.floors > 1
    opacityPanel:SetShown(showOpacity and true or false)
    setEnabled(stairLinks, #stack.connections > 0)
    refreshStairLinks(stairLinks)
    bossHeading:ClearAllPoints()
    local top = showOpacity and -80 or -13
    local showLoot = lootBoss ~= nil
    runButton:SetShown(not showLoot and dungeon and dungeon.routes and #dungeon.routes > 1 or false)
    runButton:ClearAllPoints()
    runButton:SetPoint("TOP", sidebar, "TOP", 0, top)
    lootPane:ClearAllPoints()
    lootPane:SetPoint("TOPLEFT", sidebar, "TOPLEFT", 12, top)
    lootPane:SetPoint("BOTTOMRIGHT", sidebar, "BOTTOMRIGHT", -12, 7)
    lootPane:SetShown(showLoot)
    bossHeading:SetShown(not showLoot)
    local questToggle = not showLoot and not stackActive and floor ~= nil and Questie and Questie.API
    local showQuests = questToggle and questPane.enabled
    bossScroll:SetShown(not showLoot and not showQuests)
    if runButton:IsShown() then top = top - 36 end
    local directions = not showLoot and routeDirections()
    guideCard:SetShown(directions and true or false)
    guardianRoute:SetShown(dungeon and dungeon.guardianTarget ~= nil or false)
    if directions then
        guideNote:SetText(directions)
        guideCard:SetHeight(math.max(38, math.ceil(guideNote:GetStringHeight()) + (dungeon.guardianTarget and 53 or 18)))
    end
    guideCard:ClearAllPoints()
    guideCard:SetPoint("TOPLEFT", sidebar, "TOPLEFT", 10, top)
    guideCard:SetPoint("TOPRIGHT", sidebar, "TOPRIGHT", -10, top)
    local headingTop = top - (guideCard:IsShown() and guideCard:GetHeight() + 11 or 0)
    bossHeading:SetPoint("TOPLEFT", sidebar, "TOPLEFT", 12, headingTop)
    bossHeading:SetText(floor and (showQuests and "Dungeon quests"
        or (#encounterNames > 0 and "Dungeon bosses" or questToggle and "Dungeon bosses" or "No boss locations recorded")) or "")
    questPane.button:ClearAllPoints()
    questPane.button:SetPoint("TOPRIGHT", sidebar, "TOPRIGHT", -12, headingTop + 3)
    questPane.button:SetShown(questToggle and true or false)
    questPane.button.label:SetText(showQuests and "Bosses" or "Quests")
    questPane:Show(showQuests and true or false, dungeon, floor)
end

questPane = atlas.NewQuestPane(sidebar, bossHeading, page, button, label, layoutSidebar,
    function(index, x, y) selectFloor(index, x, y) end, chat)

local function manualMarks()
    if visitID then return manualDefeated end
    return previewDefeated[dungeon.id]
end

lootPane = atlas.NewBossLootPane(sidebar, button, label, function()
    lootBoss = nil
    layoutSidebar()
end, function()
    if not lootBoss or (visitID and defeated[lootBoss]) then return end
    local manual = manualMarks()
    if not manual then
        manual = {}
        previewDefeated[dungeon.id] = manual
    end
    manual[lootBoss] = not manual[lootBoss] or nil
    refreshBosses()
end)

local function openBossLoot(name)
    if not encounterIndex[name] then return end
    lootBoss = name
    local drops = atlas.bossLoot[dungeon.id]
    local wowhead = atlas.wowheadLoot[dungeon.id]
    local items = drops and drops[name]
    if dungeon.id == 229 and name == "Halycon" and drops then
        items = {}
        for _, list in ipairs({ drops.Halycon or {}, drops["Gizrul the Slavener"] or {} }) do
            for _, id in ipairs(list) do items[#items + 1] = id end
        end
    end
    lootPane:SetBoss(name, items, wowhead and wowhead[name])
    layoutSidebar()
    refreshBosses()
    GameTooltip:Hide()
end

local function pinAt(index)
    if pins[index] then return pins[index] end
    local pin = CreateFrame("Button", nil, markerLayer)
    pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    bindMarkerDrag(pin)
    pin:SetSize(24, 24)
    pin:SetFrameLevel(markerLayer:GetFrameLevel() + 3)
    pin.selection = pin:CreateTexture(nil, "BACKGROUND")
    pin.selection:SetSize(18, 18)
    pin.selection:SetPoint("CENTER")
    pin.selection:SetColorTexture(0.33, 0.77, 1, 0.70)
    pin.selection:SetRotation(math.pi / 4)
    pin.selection:Hide()
    local icon = pin:CreateTexture(nil, "ARTWORK")
    icon:SetSize(21, 21)
    icon:SetPoint("CENTER")
    if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("DungeonSkull") then
        icon:SetAtlas("DungeonSkull")
    else
        icon:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Skull")
    end
    pin.nameLabel = label(pin, "GameFontHighlightSmall")
    pin.nameLabel:SetShadowColor(0, 0, 0, 1)
    pin.nameLabel:SetShadowOffset(1, -1)
    local badge = CreateFrame("Frame", nil, pin)
    badge:SetSize(15, 13)
    badge:SetPoint("TOPLEFT", -4, 2)
    background(badge, { 0.20, 0.11, 0.045, 0.98 })
    horizontalRule(badge, 0, 0, palette.line)
    badge.label = label(badge, "GameFontHighlightSmall", palette.boss)
    badge.label:SetPoint("CENTER", 0, 0)
    pin.badge = badge
    local glow = pin:CreateTexture(nil, "HIGHLIGHT")
    glow:SetSize(18, 18)
    glow:SetPoint("CENTER")
    glow:SetColorTexture(1, 0.72, 0.49, 0.35)
    glow:SetRotation(math.pi / 4)
    pin:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.bossName)
        if self.defeated then GameTooltip:AddLine("Defeated", 0.72, 0.68, 0.61) end
        local note = dungeon.bossNotes and dungeon.bossNotes[self.bossName]
        if note then GameTooltip:AddLine(note, 0.94, 0.85, 0.67, true) end
        if bossPlan(self.bossName) then
            GameTooltip:AddLine(routeTarget == self.bossName and "Click for full route" or "Click to show route to this boss", 0.67, 0.84, 1)
        end
        GameTooltip:AddLine("Right-click to view loot", 0.67, 0.84, 1)
        GameTooltip:Show()
    end)
    pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
    pin:SetScript("OnClick", function(self, mouseButton)
        if wasMarkerDrag(self, mouseButton) then return end
        if mouseButton == "RightButton" then
            openBossLoot(self.bossName)
            return
        end
        if not bossPlan(self.bossName) then return end
        showBossRoute(self.bossName)
    end)
    pins[index] = pin
    return pin
end

local function rowAt(index)
    if rows[index] then return rows[index] end
    local row = CreateFrame("Button", nil, bossList)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row:SetHighlightTexture(background(row, { 0.66, 0.47, 0.25, 0.21 }, "HIGHLIGHT"))
    row:SetPoint("TOPLEFT", 0, -(index - 1) * 21)
    row:SetSize(192, 21)
    row.currentFloor = background(row, { 0.57, 0.36, 0.14, 0.28 })
    row.currentFloor:Hide()
    row.label = label(row, "GameFontHighlightSmall")
    row.label:SetPoint("LEFT", 3, 0)
    row.label:SetPoint("RIGHT", -2, 0)
    row.label:SetJustifyH("LEFT")
    row.label:SetWordWrap(false)
    row:SetScript("OnEnter", function(self)
        if self.pin then self.pin:LockHighlight() end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.bossName)
        if self.floorIndex then
            GameTooltip:AddLine(dungeon.floors[self.floorIndex].name, 0.94, 0.85, 0.67)
        end
        local note = dungeon.bossNotes and dungeon.bossNotes[self.bossName]
        if note then GameTooltip:AddLine(note, 0.94, 0.85, 0.67, true) end
        GameTooltip:AddLine("Right-click to view loot", 0.67, 0.84, 1)
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function(self)
        if self.pin then self.pin:UnlockHighlight() end
        GameTooltip:Hide()
    end)
    row:SetScript("OnClick", function(self, mouseButton)
        if mouseButton == "RightButton" then
            openBossLoot(self.bossName)
            return
        end
        if not self.x then return end
        if self.floorIndex ~= floor.index then
            selectFloor(self.floorIndex, self.x, self.y)
            return
        end
        setFollowing(false)
        if stackActive then
            progress.focused = true
            stack:CenterOn(floor.index, self.x, self.y)
            layout()
            return
        end
        progress.zoom = math.max(2, progress.zoom)
        layout()
        progress.offsetX = (0.5 - self.x) * page:GetWidth()
        progress.offsetY = (self.y - 0.5) * page:GetHeight()
        layout()
    end)
    rows[index] = row
    return row
end

refreshBosses = function()
    if not dungeon then return end
    local manual = manualMarks() or {}
    for _, row in ipairs(rows) do
        if row:IsShown() then
            local current = row.floorIndex and row.floorIndex == (trackedFloor or (floor and floor.index))
            row.currentFloor:SetShown(current and true or false)
            row.label:SetTextColor(unpack(current and palette.boss or palette.ink))
            local dimmed = (visitID and defeated[row.bossName]) or manual[row.bossName] or false
            local alpha = dimmed and 0.42 or 1
            row:SetAlpha(alpha)
            if row.pin then
                row.pin.defeated = dimmed
                row.pin:SetAlpha(alpha)
            end
        end
    end
    if lootBoss then lootPane:SetDefeatState(visitID and defeated[lootBoss], manual[lootBoss]) end
end

renderFloor = function(index, landingX, landingY)
    local previous = floor
    local previousPageZoom = landingX and progress.zoom
    floor = dungeon and dungeon.floors[index]
    if previous ~= floor then lootBoss = nil end
    if previous and floor and previous ~= floor then startFloorMotion(previous) end
    if floor and visitID then lastVisit, lastFloor = visitID, floor.page or index end
    if floor and stackActive then
        stack:Select(index, false)
        lastSection = index
        -- Only Spire's surveyed 3D sections hide the opposite wing.
        if dungeon.id == 229 and (floor.wing == "upper" or floor.wing == "lower") then
            routeChoice = floor.wing == "lower" and 2 or 1
            local plan = routeTarget and dungeon.bossRoutes[routeTarget]
            local targetFloor = plan and dungeon.floors[plan[#plan][1]]
            if targetFloor and targetFloor.wing ~= floor.wing then routeTarget = nil end
        end
    end
    buildRouteSegments()
    player:Hide()
    for _, pin in ipairs(pins) do
        pin:UnlockHighlight()
        pin:Hide()
    end
    for _, row in ipairs(rows) do row:Hide() end
    for _, pin in ipairs(transitions) do pin:Hide() end
    for _, pin in ipairs(entrances) do pin:Hide() end
    for _, pin in ipairs(guardPins) do pin:Hide() end
    local hasArt = floor and (floor.texture or floor.tiles)
    page:SetShown(hasArt and not stackActive or false)
    mapMessage:SetShown(not hasArt)
    setEnabled(floorButton, floor and #dungeon.floors > 1 or false)
    local labelName = dungeon and dungeon.sectionView and "Area" or "Floor"
    floorButton.label:SetText(floor and #dungeon.floors > 1 and ("%s %d"):format(labelName, index) or labelName)
    setEnabled(reset, hasArt and true or false)
    floorLabel:SetText(floor and (#dungeon.floors > 1 and
        ("%s   ·   %d / %d"):format(floor.name, index, #dungeon.floors)
        or (floor.name ~= dungeon.name and floor.name or "")) or "")
    credit:SetText(floor and floor.credit and ("Map by %s"):format(floor.credit) or "")
    layoutSidebar()
    refreshRoute()
    if not floor then
        stack:ShowFloorButtons()
        return
    end

    local transitionCount = 0
    for _, entry in ipairs(floor.links or {}) do
        local x, y = atlas.ArtPoint(floor, entry[1], entry[2])
        local destination = dungeon.floors[entry[3]]
        if x and destination then
            transitionCount = transitionCount + 1
            local pin = transitionAt(transitionCount)
            pin.x, pin.y, pin.destination = x, y, entry[3]
            pin.landingX, pin.landingY = atlas.StairLanding(floor, destination, entry)
            pin.stairName, pin.stairNote = entry[4], entry[5]
            pin.code:SetShown(entry[7] ~= nil)
            if entry[7] then
                pin.code:SetText(entry[7])
                if pin.destination > floor.index then pin.code:SetTextColor(0.60, 0.90, 1)
                else pin.code:SetTextColor(1, 0.81, 0.54) end
            end
            for step = 1, 3 do pin["step" .. step]:SetShown(entry[7] == nil) end
            pin:Show()
        end
    end
    for index, stop in ipairs(floor.stops or {}) do
        local pin = guardianAt(index)
        pin.stop = stop
        pin.x, pin.y = atlas.ArtPoint(floor, stop[1], stop[2])
        pin.number:SetText(tostring(stop[3]))
        pin:SetFrameLevel(markerLayer:GetFrameLevel() + 4)
        pin:Show()
    end
    local entranceCount = 0
    for _, entry in ipairs(dungeon.entrances or {}) do
        if entry[1] == index then
            local x, y = atlas.ArtPoint(floor, entry[2], entry[3])
            if x then
                entranceCount = entranceCount + 1
                local pin = entranceAt(entranceCount)
                pin.x, pin.y, pin.entranceName = x, y, entry[4]
                pin.entranceKind, pin.detail = entry[5], entry[6]
                local raid = entry[5] == "raid"
                pin.icon:SetDesaturated(raid)
                if raid then pin.icon:SetVertexColor(0.49, 1, 0.59)
                else pin.icon:SetVertexColor(1, 1, 1) end
                pin:Show()
            end
        end
    end

    if not stackActive then showParchment(page, floor) end

    local pinCount = 0
    for rowIndex, name in ipairs(encounterNames) do
        local encounter = encounterIndex[name]
        local position = floor.bosses[name]
        local x, y
        if position then x, y = atlas.ArtPoint(floor, position[1], position[2]) end
        local row = rowAt(rowIndex)
        row.bossName, row.floorIndex, row.x, row.y = name, encounter.floor, encounter.x, encounter.y
        row.pin = nil
        row.label:SetText(name)
        row:Show()
        if x and not name:match("^Dark Keeper ") then
            pinCount = pinCount + 1
            local pin = pinAt(pinCount)
            pin.x, pin.y, pin.bossName = x, y, name
            local plan = bossPlan(name)
            pin.badge:SetShown(plan ~= nil)
            if plan then pin.badge.label:SetText(tostring(plan[1])) end
            pin.selection:SetShown(routeTarget == name)
            pin.nameLabel:ClearAllPoints()
            if x > 0.76 then
                pin.nameLabel:SetPoint("RIGHT", pin, "LEFT", -2, 0)
            else
                pin.nameLabel:SetPoint("LEFT", pin, "RIGHT", 2, 0)
            end
            pin.nameLabel:SetText(name)
            row.pin = pin
            pin:Show()
        end
    end
    bossList:SetHeight(math.max(#encounterNames * 21, 1))
    refreshBosses()
    if not stackActive and not progress.following then
        fitPage()
    end
    if progress.following then
        if landingX then centerPlayerView(landingX, landingY, stack.layout and stack.layout.scale) end
    elseif progress.focused then
        focusView(landingX, landingY, previousPageZoom)
    end
    layout()
end

switchView = function(enabled)
    finishFloorMotion()
    local oldPage = floor and (floor.page or floor.index)
    stackActive = enabled and stackAvailable or false
    dungeon = atlas.MapView(baseDungeon, stackActive)
    encounterIndex, encounterNames = {}, {}
    if dungeon then
        for _, section in ipairs(dungeon.floors) do
            for name, position in pairs(section.bosses) do
                local x, y = atlas.ArtPoint(section, position[1], position[2])
                if not encounterIndex[name] then
                    encounterIndex[name] = { floor = section.index, x = x, y = y }
                    encounterNames[#encounterNames + 1] = name
                end
            end
        end
        for name in pairs(dungeon.roamingBosses or {}) do
            if not encounterIndex[name] then
                encounterIndex[name] = {}
                encounterNames[#encounterNames + 1] = name
            end
        end
        table.sort(encounterNames, function(a, b)
            local first, second = encounterIndex[a].floor or math.huge, encounterIndex[b].floor or math.huge
            if first ~= second then return first < second end
            local aPlan, bPlan = dungeon.bossRoutes[a], dungeon.bossRoutes[b]
            local aOrder, bOrder = aPlan and aPlan[1] or math.huge, bPlan and bPlan[1] or math.huge
            return aOrder < bOrder or aOrder == bOrder and a < b
        end)
    end
    stack:Load(dungeon)
    local browseRoute = (manualFloor or not visitID) and dungeon and dungeon.routes and dungeon.routes[routeChoice]
    local index = oldPage and atlas.ViewFloor(dungeon, oldPage, lastSection, browseRoute)
    if oldPage then floor = nil end
    stack.root:SetShown(stackActive)
    stackButton.label:SetText(stackActive and "3D" or "2D")
    for index, choice in ipairs(modeChoices) do
        setButtonStyle(choice, (index == 2) == stackActive and "Selected" or "Button")
    end
    setEnabled(stackButton, stackAvailable == true)
    local host = stackActive and stack.root or page
    local level = host:GetFrameLevel() + (stackActive and 32 or 1)
    for _, overlay in ipairs({ routeLayer, markerLayer }) do
        overlay:SetParent(host)
        overlay:ClearAllPoints()
        overlay:SetAllPoints(host)
    end
    routeLayer:SetFrameLevel(level)
    routeFlow.frame:SetFrameLevel(level + 1)
    markerLayer:SetFrameLevel(level + 1)
    for _, group in ipairs({ pins, transitions, entrances, guardPins }) do
        for _, pin in ipairs(group) do pin:SetFrameLevel(level + 4) end
    end
    player:SetFrameLevel(level + 7)
    if stackActive then atlas.HideVisualBridge() end
    return index
end

-- The locator predicts motion each frame. Keep the expensive floor lookup
-- on its normal timer, but move the diamond with the current camera and player.
local function animateMarker(north,west,fix)
    if not player.un then return end
    local dn,dw=north-player.north,west-player.west
    local x=player.originX+player.un*dn+player.uw*dw
    local y=player.originY+player.vn*dn+player.vw*dw
    if x<0 or x>1 or y<0 or y>1 then player:Hide() return end
    player.x,player.y=x,y
    placePoint(player,x,y)
    player:SetAlpha(.35+.65*fix.confidence)
end

updateTracking = function()
    player.liveFix=nil
    local previousTrack = trackedFloor
    local index, x, y, method
    local hint
    if dungeon and visitID and dungeon.id == visitID then
        index, x, y, method = atlas.ViewPosition(baseDungeon, dungeon, manualFloor and floor and floor.index or nil, trackedFloor)
        if not index then hint = atlas.SuggestFloor(baseDungeon) end
    end
    trackedFloor = index
    if previousTrack ~= trackedFloor then refreshBosses() end
    setEnabled(follow, visitID ~= nil and dungeon ~= nil)
    local selected = index or (hint and atlas.ViewFloor(dungeon, hint.index, lastSection))
    if selected and not manualFloor and (not floor or floor.index ~= selected) then
        renderFloor(selected, progress.following and x, progress.following and y)
    elseif index and progress.following and centerPlayerView(x, y) then
        layout()
    end
    if index and floor and (floor.index == index or stackActive and stack:OtherOpacity() > 0 and stack:Includes(index))
        and (floor.tiles or floor.texture) then
        player.x, player.y, player.stackFloor = x, y, index
        local north,west,_,fix = atlas.IndicatorLocator.Fix()
        if fix then
            player.un,player.uw,player.vn,player.vw=atlas.MarkerBasis(baseDungeon,dungeon,index)
        end
        if fix and player.un then
            player.liveFix,player.north,player.west=fix,north,west
            player.originX,player.originY=x,y
            animateMarker(north,west,fix)
        else
            placePoint(player, x, y)
            player:SetAlpha(1)
        end
        player:Show()
        status:SetText("Live position   ·   " .. method)
        status:SetTextColor(unpack(palette.live))
    else
        player:Hide()
        status:SetTextColor(unpack(palette.muted))
        if index then
            status:SetText("Player on " .. dungeon.floors[index].name)
        elseif visitID and dungeon then
            status:SetText(atlas.GetNavigationStatus())
        elseif visitID then
            status:SetText("Use the regular minimap")
        elseif stackActive and floor and floor.stack.quality == "parchment" then
            status:SetText("Full parchment   ·   Left-drag to pan")
        elseif stackActive then
            status:SetText("Left-drag to pan   ·   Right-drag to rotate   ·   Scroll to zoom")
        else
            status:SetText("Left-drag to pan   ·   Scroll to zoom")
        end
    end
end

canvas:SetScript("OnSizeChanged", layout)
canvas:SetScript("OnMouseWheel", function(self, delta)
    if not floor then return end
    finishFloorMotion()
    if stackActive then
        if progress.following then
            stack:Zoom(delta)
        else
            local x, y = GetCursorPosition()
            local scale = self:GetEffectiveScale()
            stack:Zoom(delta, x / scale - self:GetLeft(), self:GetTop() - y / scale)
        end
        layout()
        return
    end
    local ratio = progress.zoom
    progress.zoom = math.max(.45, math.min(4, progress.zoom * (1.25 ^ delta)))
    ratio = progress.zoom / ratio
    local x, y = 0, 0
    if not progress.following then
        x, y = GetCursorPosition()
        local scale = self:GetEffectiveScale()
        local cx, cy = self:GetCenter()
        x, y = x / scale - cx, y / scale - cy
    end
    progress.offsetX = x - (x - progress.offsetX) * ratio
    progress.offsetY = y - (y - progress.offsetY) * ratio
    layout()
end)
canvas:SetScript("OnMouseDown", function(_, key)
    startDrag(key)
end)
canvas:SetScript("OnMouseUp", function(self, key)
    if progress.dragButton ~= key then return end
    if stackActive and key == "LeftButton" and progress.dragDistance < 5 then
        local x, y = GetCursorPosition()
        local scale = self:GetEffectiveScale()
        local target = stack:Hit(x / scale - self:GetLeft(), self:GetTop() - y / scale)
        if target then selectFloor(target) end
    end
    progress.dragButton = nil
end)

local function show(id, titleOverride)
    if browser then browser:Hide() end
    worldMapRequest = worldMapRequest + 1
    if WorldMapFrame and WorldMapFrame:IsShown() then ToggleWorldMap() end
    visitID = currentInstance()
    if id and id ~= visitID then visitID = nil end
    if not baseDungeon or baseDungeon.id ~= id then routeTarget, routeChoice, lastSection = nil, nil, nil end
    baseDungeon = id and atlas.GetDungeon(id)
    floor, trackedFloor, manualFloor = nil, nil, false
    lootBoss = nil
    setFollowing(false)
    progress.focused = false
    fitPage()
    stackAvailable = stack:Load(baseDungeon)
    local opacity = atlas.Number(DungeonAtlasDB.otherFloorOpacity)
    stack.opacity = opacity and math.max(0, math.min(100, opacity)) / 100
    stack.linksVisible = DungeonAtlasDB.showFloorLinks ~= false
    switchView(DungeonAtlasDB.stackMode)
    window:SetSize(math.min(1040, UIParent:GetWidth() * 0.94), math.min(680, UIParent:GetHeight() * 0.90))
    title:SetText(dungeon and dungeon.name or titleOverride or "Dungeon Map Position Tracker")
    layoutTitle()
    window:Show()
    bossScroll:SetVerticalScroll(0)
    local suggested = visitID and baseDungeon and atlas.SuggestFloor(baseDungeon)
    local native = suggested and suggested.index or (visitID and visitID == lastVisit and lastFloor)
    local browseRoute = not visitID and dungeon and dungeon.routes and dungeon.routes[routeChoice]
    renderFloor(native and atlas.ViewFloor(dungeon, native, lastSection)
        or (browseRoute and browseRoute.start) or (dungeon and dungeon.entryFloor) or 1)
    atlas.UpdateNavigation(visitID and baseDungeon or nil)
    updateTracking()
end

local function searchKey(text)
    return (text:lower():gsub("[%p%s]", ""))
end

local function createBrowser()
    local frame = CreateFrame("Frame", "DungeonMapPositionTrackerBrowser", UIParent)
    frame:SetSize(382, math.min(500, UIParent:GetHeight() * 0.85))
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    atlas.SkinFrame(frame, "Window")
    local heading = label(frame, "GameFontNormalHuge", palette.boss)
    heading:SetPoint("TOPLEFT", 22, -18)
    heading:SetText("Dungeon & Raid Maps")
    horizontalRule(frame, 19, -154, palette.line)
    local done = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    done:SetPoint("TOPRIGHT", -6, -6)
    done:SetScript("OnClick", function() frame:Hide() end)

    local search = CreateFrame("EditBox", nil, frame)
    search:SetPoint("TOPLEFT", 20, -83)
    search:SetSize(281, 27)
    search:SetAutoFocus(false)
    search:SetFontObject("GameFontHighlight")
    search:SetTextInsets(10, 10, 0, 0)
    atlas.SkinFrame(search, "Panel")
    local placeholder = label(search, "GameFontHighlightSmall", palette.muted)
    placeholder:SetPoint("LEFT", 10, 0)
    placeholder:SetText("Search by name")
    local clearSearch = button(frame, "Clear", 53, function()
        search:SetText("")
        search:ClearFocus()
    end)
    clearSearch:SetPoint("LEFT", search, "RIGHT", 5, 0)
    search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    frame:SetScript("OnHide", function() search:ClearFocus() end)

    local list = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    list:SetPoint("TOPLEFT", 20, -165)
    list:SetPoint("BOTTOMRIGHT", -37, 23)
    local noMatches = label(frame, "GameFontHighlight", palette.muted)
    noMatches:SetPoint("TOP", 0, -185)
    local entries, seen = {}, {}
    for _, maps in ipairs({ atlas.MapDungeonMaps, atlas.StandaloneMaps, atlas.overrides }) do
        for id in pairs(maps) do
            if not seen[id] then
                seen[id] = true
                local map = atlas.GetDungeon(id)
                if map and #map.floors > 0 then entries[#entries + 1] = map end
            end
        end
    end
    table.sort(entries, function(a, b)
        local finderA, finderB = a.finderLevel or 0, b.finderLevel or 0
        if finderA ~= finderB then return finderA > finderB end
        local minA, minB = a.levels and a.levels[1] or 0, b.levels and b.levels[1] or 0
        if minA ~= minB then return minA > minB end
        local maxA, maxB = a.levels and a.levels[2] or 0, b.levels and b.levels[2] or 0
        if maxA ~= maxB then return maxA > maxB end
        return a.name < b.name or (a.name == b.name and a.id < b.id)
    end)

    local content = CreateFrame("Frame", nil, list)
    local rowWidth = 323
    content:SetSize(rowWidth, 1)
    list:SetScrollChild(content)
    local browserRows, filters = {}, {}
    for index, map in ipairs(entries) do
        local row = button(content, map.name, rowWidth, function() show(map.id) end)
        row.label:ClearAllPoints()
        row.label:SetPoint("LEFT", 10, 0)
        row.label:SetPoint("RIGHT", -65, 0)
        row.label:SetJustifyH("LEFT")
        row.label:SetWordWrap(false)
        local levels = label(row, "GameFontHighlightSmall", palette.muted)
        levels:SetPoint("RIGHT", -10, 0)
        if map.levels then
            local low, high = unpack(map.levels)
            levels:SetText(low == high and tostring(low) or ("%d–%d"):format(low, high))
        end
        row.searchKey = searchKey(map.name)
        browserRows[index] = row
    end

    local ranges = { { "All" }, { "10–20", 10, 20 }, { "20–30", 20, 30 },
        { "30–40", 30, 40 }, { "40–50", 40, 50 }, { "50–60", 50, 60 } }
    local selected, showRaids = 1, false
    local dungeonTab, raidTab
    local function filter()
        local range = ranges[selected]
        local text = search:GetText() or ""
        local query = searchKey(text)
        placeholder:SetShown(text == "")
        setEnabled(clearSearch, text ~= "")
        setButtonStyle(dungeonTab, showRaids and "Button" or "Selected")
        setButtonStyle(raidTab, showRaids and "Selected" or "Button")
        local visible = 0
        for index, map in ipairs(entries) do
            local row = browserRows[index]
            local inRange = not range[2] or (map.levels and map.levels[2] >= range[2] and map.levels[1] <= range[3])
            local showRow = map.isRaid == showRaids and inRange and row.searchKey:find(query, 1, true) ~= nil
            row:SetShown(showRow and true or false)
            if showRow then
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -visible * 32)
                visible = visible + 1
            end
        end
        noMatches:SetText(showRaids and "No raids match your filters." or "No dungeons match your filters.")
        noMatches:SetShown(visible == 0)
        content:SetHeight(math.max(1, visible * 32))
        list:SetVerticalScroll(0)
        for index, control in ipairs(filters) do
            control.label:SetTextColor(unpack(index == selected and palette.boss or palette.muted))
            control.selection:SetShown(index == selected)
        end
    end
    dungeonTab = button(frame, "Dungeons", 167, function()
        showRaids = false
        filter()
    end)
    dungeonTab:SetPoint("TOPLEFT", 20, -49)
    raidTab = button(frame, "Raids", 167, function()
        showRaids = true
        filter()
    end)
    raidTab:SetPoint("LEFT", dungeonTab, "RIGHT", 5, 0)
    for index, range in ipairs(ranges) do
        local control = button(frame, range[1], 53, function()
            selected = index
            filter()
        end)
        control:SetPoint("TOPLEFT", 20 + (index - 1) * 57, -119)
        control.selection = background(control, { 0.62, 0.43, 0.18, 0.20 }, "BORDER")
        filters[index] = control
    end
    search:SetScript("OnTextChanged", filter)
    filter()
    table.insert(UISpecialFrames, frame:GetName())
    return frame
end

local function toggleBrowser()
    if browser and browser:IsShown() then browser:Hide() return end
    window:Hide()
    browser = browser or createBrowser()
    browser:Show()
end

local function createMinimapButton()
    if minimapButton or not Minimap then return end
    local control = CreateFrame("Button", "DungeonMapPositionTrackerMinimapButton", Minimap)
    minimapButton = control
    control:SetSize(31, 31)
    control:SetFrameLevel(Minimap:GetFrameLevel() + 5)
    control:SetHighlightTexture(136477)

    local backing = control:CreateTexture(nil, "BACKGROUND")
    backing:SetTexture(136467)
    backing:SetSize(24, 24)
    backing:SetPoint("CENTER", -1, 1)
    local icon = control:CreateTexture(nil, "ARTWORK")
    icon:SetTexture("Interface\\AddOns\\DungeonMapPositionTracker\\Media\\CamelMapIcon.tga")
    icon:SetSize(22, 22)
    icon:SetPoint("CENTER", -1, 1)
    local rim = control:CreateTexture(nil, "OVERLAY")
    rim:SetTexture(136430)
    rim:SetSize(53, 53)
    rim:SetPoint("TOPLEFT")

    local function position()
        local angle = atlas.Number(DungeonAtlasDB.minimapAngle) or math.rad(225)
        local x = math.cos(angle) * Minimap:GetWidth() / 2
        local y = math.sin(angle) * Minimap:GetHeight() / 2
        control:ClearAllPoints()
        control:SetPoint("CENTER", Minimap, "CENTER", x, y)
    end
    position()
    Minimap:HookScript("OnSizeChanged", position)

    control:RegisterForClicks("LeftButtonUp")
    control:SetScript("OnClick", toggleBrowser)
    control:RegisterForDrag("LeftButton")
    control:SetScript("OnDragStart", function(self)
        GameTooltip:Hide()
        self:SetScript("OnUpdate", function()
            local centerX, centerY = Minimap:GetCenter()
            if not centerX or not centerY then return end
            local x, y = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            local atan2 = math.atan2 or math.atan
            DungeonAtlasDB.minimapAngle = atan2(y / scale - centerY, x / scale - centerX)
            position()
        end)
    end)
    control:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    control:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("Dungeon Map Position Tracker")
        GameTooltip:AddLine("Click to browse dungeon maps", 1, 1, 1)
        GameTooltip:Show()
    end)
    control:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function toggle()
    if window:IsShown() then window:Hide() return end
    local id, name = currentInstance()
    if id then show(id, name) else chat("Enter a dungeon or raid, or use /da map <instance ID>.") end
end

window:SetScript("OnHide", function()
    finishFloorMotion()
    progress.dragButton = nil
    floorMenu:Hide()
    modeMenu:Hide()
    runMenu:Hide()
    lootBoss = nil
    lootPane:Hide()
    atlas.HideVisualBridge()
    atlas.StopNavigation()
    GameTooltip:Hide()
end)
local elapsed = 0
window:SetScript("OnUpdate", function(_, dt)
    atlas.UpdateNavigation(visitID and baseDungeon or nil)
    if stackActive and stack:AdvanceMotion(dt) then layout() end
    if progress.pageMotion then
        progress.pageMotion.elapsed = progress.pageMotion.elapsed + dt
        if atlas.FloorMotionProgress(progress.pageMotion.elapsed) == 1 then finishFloorMotion() end
        layout()
    end
    if progress.dragButton and IsMouseButtonDown and not IsMouseButtonDown(progress.dragButton) then
        progress.dragButton = nil
    end
    if progress.dragButton then
        local x, y = GetCursorPosition()
        local scale = canvas:GetEffectiveScale()
        local dx, dy = (x - progress.dragX) / scale, (y - progress.dragY) / scale
        if dx ~= 0 or dy ~= 0 then
            finishFloorMotion()
            progress.dragDistance = progress.dragDistance + math.sqrt(dx * dx + dy * dy)
            if stackActive and progress.dragButton == "RightButton" then
                stack:Rotate(dx, dy)
            else
                setFollowing(false)
                if stackActive then
                    stack:Pan(dx, -dy)
                else
                    progress.offsetX = progress.offsetX + dx
                    progress.offsetY = progress.offsetY + dy
                end
            end
            progress.dragX, progress.dragY = x, y
            layout()
        end
    end
    if stackActive then stack:AdvanceLinks(dt) end
    if routeLayer:IsShown() then routeFlow:Advance(dt) end
    elapsed = elapsed + dt
    local north,west,_,fix=atlas.IndicatorLocator.Fix()
    if elapsed >= 0.10 or (player.liveFix and player.liveFix~=fix) then
        updateTracking()
        if questPane.dirty and questPane.scroll:IsShown() then layoutSidebar() end
        if visitID and dungeon and not trackedFloor then
            atlas.UpdateVisualBridge(window, dungeon, floor, page, canvas, Minimap, stackActive and stack)
        else
            atlas.HideVisualBridge()
        end
        elapsed = 0
    elseif player.liveFix and player:IsShown() then
        animateMarker(north,west,fix)
    end
end)

local bindingButton = CreateFrame("Button", "DungeonAtlasBindingButton", UIParent)
bindingButton:SetSize(1, 1)
bindingButton:EnableMouse(false)
bindingButton:RegisterForClicks("AnyUp")
bindingButton:SetScript("OnClick", toggle)
local events = CreateFrame("Frame")
local locationEvents = {
    ZONE_CHANGED_NEW_AREA = true, ZONE_CHANGED = true, ZONE_CHANGED_INDOORS = true, MINIMAP_ZONE_CHANGED = true,
}
for _, event in ipairs({
    "ADDON_LOADED", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED",
    "ZONE_CHANGED_INDOORS", "UPDATE_BINDINGS", "PLAYER_REGEN_ENABLED", "UI_SCALE_CHANGED",
    "BOSS_KILL", "ENCOUNTER_END", "PLAYER_LEAVING_WORLD", "PLAYER_LOGOUT",
}) do
    events:RegisterEvent(event)
end
pcall(events.RegisterEvent, events, "MINIMAP_ZONE_CHANGED")

local function updateBindings(id)
    if InCombatLockdown() then return end
    ClearOverrideBindings(events)
    if not id or DungeonAtlasDB.bindMap == false then return end
    if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("DungeonLens") then return end
    local first, second = GetBindingKey("TOGGLEWORLDMAP")
    if first then SetOverrideBindingClick(events, true, first, bindingButton:GetName()) end
    if second then SetOverrideBindingClick(events, true, second, bindingButton:GetName()) end
end

local function syncDefeated(id, initialLogin)
    local run = DungeonAtlasCharacterDB.run
    if not id then
        DungeonAtlasCharacterDB.run = nil
        defeated, manualDefeated = {}, {}
    else
        if initialLogin or type(run) ~= "table" or run.id ~= id or type(run.defeated) ~= "table" then
            run = { id = id, defeated = {} }
            DungeonAtlasCharacterDB.run = run
        end
        if type(run.manualDefeated) ~= "table" then run.manualDefeated = {} end
        defeated, manualDefeated = run.defeated, run.manualDefeated
    end
end

local hallEncounterNames = {
    [3493] = "Faldrim Anvilmar", [3494] = "Plunder", [3496] = "Durgen Dirgehammer",
}

local function bossKilled(id, encounterID, encounterName)
    if not id then return end
    local encounters = atlas.raidEncounterNames[id]
    local name = encounters and encounters[atlas.Number(encounterID)] or atlas.Text(encounterName)
    if id == 3065 then
        name = hallEncounterNames[atlas.Number(encounterID)] or (name == "Infurnus" and "Magmatus" or name)
    end
    if not name then return end
    local aliases = id == 230 and atlas.blackrockDepthsAliases or id == 229 and atlas.blackrockSpireAliases
    name = aliases and aliases[name] or name
    local map = dungeon and dungeon.id == id and dungeon or atlas.MapView(atlas.GetDungeon(id), false)
    if not map then return end
    for _, level in ipairs(map.floors) do
        if level.bosses[name] then
            defeated[name] = true
            if window:IsShown() then refreshBosses() end
            return
        end
    end
end

-- /da estimate off is a temporary override for this visit. A room change
-- within the same instance must not turn the estimator back on.
local estimateVisit
events:SetScript("OnEvent", function(_, event, argument, ...)
    if event == "PLAYER_LEAVING_WORLD" or event == "PLAYER_LOGOUT" then
        estimateVisit = nil
        window:Hide()
        atlas.StopNavigation()
        return
    end
    if event == "ADDON_LOADED" then
        if argument == addonName then
            if type(DungeonAtlasDB) ~= "table" then DungeonAtlasDB = {} end
            if type(DungeonAtlasCharacterDB) ~= "table" then DungeonAtlasCharacterDB = {} end
        elseif argument ~= "DungeonLens" then
            return
        end
    end
    if not DungeonAtlasDB or not DungeonAtlasCharacterDB then return end
    local id = currentInstance()
    if event == "PLAYER_ENTERING_WORLD" or locationEvents[event] or event == "ADDON_LOADED" then
        if id and id ~= estimateVisit then DungeonAtlasDB.estimate = true end
        estimateVisit = id
    end
    if id ~= lastVisit then lastVisit, lastFloor = nil, nil end
    if event == "BOSS_KILL" or event == "ENCOUNTER_END" then
        local name, _, _, success = ...
        if event == "BOSS_KILL" or atlas.Number(success) == 1 then
            syncDefeated(id)
            bossKilled(id, argument, name)
        end
        return
    end
    if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
        syncDefeated(id, event == "PLAYER_ENTERING_WORLD" and argument == true)
    end
    if event == "PLAYER_ENTERING_WORLD" then
        createMinimapButton()
    end
    if window:IsShown() and visitID then
        if id ~= visitID or event == "PLAYER_ENTERING_WORLD" then
            window:Hide()
        elseif dungeon and locationEvents[event] then
            atlas.UpdateNavigation(baseDungeon, true)
            updateTracking()
        end
    end
    if event == "UI_SCALE_CHANGED" and window:IsShown() then
        window:SetSize(math.min(1040, UIParent:GetWidth() * 0.94), math.min(680, UIParent:GetHeight() * 0.90))
        layoutTitle()
    end
    if event ~= "MINIMAP_ZONE_CHANGED" then updateBindings(id) end
end)

SLASH_DUNGEONATLAS1 = "/da"
SLASH_DUNGEONATLAS2 = "/dungeonatlas"
SLASH_DUNGEONATLAS3 = "/dmpt"
SlashCmdList.DUNGEONATLAS = function(input)
    local command, argument = input:lower():match("^%s*(%S*)%s*(.-)%s*$")
    if command == "" then
        toggle()
    elseif command == "probe" then
        local id = currentInstance()
        local map = baseDungeon and baseDungeon.id == id and baseDungeon or (id and atlas.GetDungeon(id))
        local selected = visitID == id and manualFloor and floor and (floor.page or floor.index)
        for _, line in ipairs(atlas.Probe(map or (id and { id = id, floors = {} }), selected)) do chat(line) end
        if id then
            chat(atlas.IndicatorLocator.Status())
            chat(atlas.IndicatorLocator.Probe(id))
            if not atlas.IndicatorLocator.Available() then chat(atlas.NavigationLocator.Status(true)) end
        end
    elseif command == "estimate" and (argument == "on" or argument == "off") then
        DungeonAtlasDB.estimate = argument == "on"
        atlas.StopNavigation()
        if window:IsShown() and visitID then
            atlas.UpdateNavigation(baseDungeon)
            updateTracking()
        end
        chat("Navigation indicator estimation " .. (argument == "off" and "off until the next instance" or "on"))
    elseif command == "map" then
        local id = tonumber(argument)
        if id and atlas.GetDungeon(id) then
            show(id)
        else
            chat("No floor plan with that instance ID is available.")
        end
    elseif command == "bind" and (argument == "on" or argument == "off") then
        DungeonAtlasDB.bindMap = argument == "on"
        updateBindings(currentInstance())
        chat(argument == "on" and "World-map binding enabled in instances." or "World-map binding disabled.")
    elseif command == "questnotes" then
        questPane:Notes(baseDungeon)
    else
        chat("/da · toggle   /da probe · positioning   /da map <ID> · preview   /da bind on|off   /da questnotes")
    end
end
