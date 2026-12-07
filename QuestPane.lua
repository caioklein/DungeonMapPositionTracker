local _, atlas = ...

local gold = { 1, 0.78, 0.41 }
local muted = { 0.75, 0.66, 0.50 }
local pointIcon = "Interface\\GossipFrame\\AvailableQuestIcon"
local turnInIcon = "Interface\\GossipFrame\\ActiveQuestIcon"

local function sourceLabel(source)
    local label = ("%s %d"):format(source.kind, source.id)
    if source.name then label = source.name .. " (" .. label .. ")" end
    if source.room then label = label .. " · " .. source.room end
    return label
end

function atlas.NewQuestPane(sidebar, heading, page, button, label, changed, focus, chat)
    local pane = { rows = {}, pins = {}, dirty = true }
    local toggle = button(sidebar, "Quests", 58, function()
        pane.enabled = not pane.enabled
        pane.scroll:SetVerticalScroll(0)
        changed()
    end)
    toggle:SetHeight(22)
    toggle:Hide()
    pane.button = toggle

    local scroll = CreateFrame("ScrollFrame", nil, sidebar)
    scroll:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -10)
    scroll:SetPoint("BOTTOMRIGHT", sidebar, "BOTTOMRIGHT", -12, 9)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        self:SetVerticalScroll(math.max(0, math.min(self:GetVerticalScrollRange(), self:GetVerticalScroll() - delta * 42)))
    end)
    scroll:Hide()
    pane.scroll = scroll

    local list = CreateFrame("Frame", nil, scroll)
    list:SetSize(192, 1)
    scroll:SetScrollChild(list)
    local message = label(list, "GameFontHighlightSmall", muted)
    message:SetPoint("TOPLEFT", 0, -2)
    message:SetPoint("TOPRIGHT", -2, -2)
    message:SetJustifyH("LEFT")
    message:SetWordWrap(true)

    local layer = CreateFrame("Frame", nil, page)
    layer:SetAllPoints(page)
    layer:SetFrameLevel(page:GetFrameLevel() + 13)
    layer:Hide()
    pane.layer = layer

    local function invalidate()
        pane.dirty = true
    end

    local events = CreateFrame("Frame")
    events:RegisterEvent("ADDON_LOADED")
    events:RegisterEvent("QUEST_LOG_UPDATE")
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    pcall(events.RegisterEvent, events, "QUEST_DATA_LOAD_RESULT")
    local questieAPI
    local function connect()
        local api = Questie and Questie.API
        if not api or questieAPI == api then return end
        questieAPI = api
        if api.RegisterOnReady then api.RegisterOnReady(invalidate) end
        if api.RegisterForQuestUpdates then api.RegisterForQuestUpdates(invalidate) end
    end
    events:SetScript("OnEvent", function(_, event, name)
        if event ~= "ADDON_LOADED" or name == "Questie" or name == "QuestieDB" then
            connect()
            invalidate()
        end
    end)
    connect()

    local function tooltip(control, entries)
        GameTooltip:SetOwner(control, "ANCHOR_RIGHT")
        for index, entry in ipairs(entries) do
            if index > 1 then GameTooltip:AddLine(" ") end
            GameTooltip:AddLine(("%s (#%d)"):format(entry.title, entry.questID), unpack(gold))
            GameTooltip:AddLine(entry.text, 0.97, 0.88, 0.69, true)
            if entry.progressUnknown then GameTooltip:AddLine("Objective progress unavailable.", unpack(muted)) end
            if entry.sources then
                for _, source in ipairs(entry.sources) do
                    GameTooltip:AddLine(sourceLabel(source), 0.75, 0.66, 0.50, true)
                end
            end
        end
        GameTooltip:Show()
    end

    local function rowAt(index)
        if pane.rows[index] then return pane.rows[index] end
        local row = CreateFrame("Button", nil, list)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(15, 15)
        row.icon:SetPoint("TOPLEFT", 2, -3)
        row.title = label(row, "GameFontNormalSmall", gold)
        row.title:SetPoint("TOPLEFT", 21, -2)
        row.title:SetPoint("TOPRIGHT", -2, -2)
        row.title:SetJustifyH("LEFT")
        row.title:SetWordWrap(true)
        row.body = label(row, "GameFontHighlightSmall")
        row.body:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -3)
        row.body:SetPoint("TOPRIGHT", row.title, "BOTTOMRIGHT", 0, -3)
        row.body:SetJustifyH("LEFT")
        row.body:SetWordWrap(true)
        row.location = label(row, "GameFontHighlightSmall", muted)
        row.location:SetPoint("TOPLEFT", row.body, "BOTTOMLEFT", 0, -3)
        row.location:SetPoint("TOPRIGHT", row.body, "BOTTOMRIGHT", 0, -3)
        row.location:SetJustifyH("LEFT")
        row.location:SetWordWrap(true)
        row:SetScript("OnEnter", function(self) tooltip(self, { self.entry }) end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row:SetScript("OnClick", function(self)
            local target = self.entry.target
            if target then focus(target.page, target.x, target.y) end
        end)
        pane.rows[index] = row
        return row
    end

    local function pinAt(index)
        if pane.pins[index] then return pane.pins[index] end
        local pin = CreateFrame("Button", nil, layer)
        pin:SetSize(18, 18)
        pin.icon = pin:CreateTexture(nil, "ARTWORK")
        pin.icon:SetAllPoints()
        pin:SetScript("OnEnter", function(self) tooltip(self, self.entries) end)
        pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
        pane.pins[index] = pin
        return pin
    end

    local function snapshot(dungeon)
        if pane.dirty or pane.dungeon ~= dungeon then
            pane.entries = atlas.DungeonQuestPins(dungeon)
            pane.dirty, pane.dungeon = false, dungeon
        end
        return pane.entries
    end

    function pane:PlacePins()
        if not layer:IsShown() then return end
        for _, pin in ipairs(self.pins) do
            if pin:IsShown() then
                local target = pin.target
                pin:ClearAllPoints()
                -- Keep the quest icon clear of the boss skull and its upper-left number.
                pin:SetPoint("CENTER", layer, "TOPLEFT",
                    target.x * page:GetWidth() - (target.boss and 16 or 0),
                    -target.y * page:GetHeight() - (target.boss and 14 or 0))
            end
        end
    end

    function pane:Show(active, dungeon, floor)
        scroll:SetShown(active)
        layer:SetShown(active)
        if not active then return end
        local entries = snapshot(dungeon)
        local width = sidebar:GetWidth() - 24
        if width < 1 then width = 192 end
        list:SetWidth(width)
        message:SetShown(#entries == 0)
        if #entries == 0 then message:SetText(atlas.QuestPinStatus() or "No active dungeon quests found.") end
        local height = 2
        local index, pins = 0, {}
        for i, entry in ipairs(entries) do
            local row = rowAt(i)
            row.entry = entry
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -height)
            row:SetWidth(width)
            row.icon:SetTexture(entry.turnIn and turnInIcon or pointIcon)
            row.title:SetText(entry.title)
            row.body:SetText(entry.text)
            local target = entry.target
            local room
            for _, source in ipairs(entry.sources or {}) do
                if source.room then room = source.room; break end
            end
            row.location:SetText(target and dungeon.floors[target.page].name
                or room and (room .. " · Location unverified") or "Location unverified")
            local rowHeight = math.ceil(row.title:GetStringHeight() + row.body:GetStringHeight()
                + row.location:GetStringHeight()) + 12
            row:SetHeight(rowHeight)
            row:Show()
            height = height + rowHeight + 4
            for _, source in ipairs(entry.sources or {}) do
                if source.page == floor.index and source.x then
                    local key = ("%.5f:%.5f"):format(source.x, source.y)
                    local pin = pins[key]
                    if not pin then
                        index = index + 1
                        pin = pinAt(index)
                        pin.target, pin.entries = source, {}
                        pin.icon:SetTexture(entry.turnIn and turnInIcon or pointIcon)
                        pins[key] = pin
                        pin:Show()
                    end
                    if pin.entries[#pin.entries] ~= entry then pin.entries[#pin.entries + 1] = entry end
                    if entry.turnIn then pin.icon:SetTexture(turnInIcon) end
                end
            end
        end
        for i = #entries + 1, #self.rows do self.rows[i]:Hide() end
        for i = index + 1, #self.pins do self.pins[i]:Hide() end
        list:SetHeight(#entries > 0 and height or 55)
        scroll:SetVerticalScroll(math.min(scroll:GetVerticalScroll(), scroll:GetVerticalScrollRange()))
        self:PlacePins()
    end

    function pane:Notes(dungeon)
        local status = atlas.QuestPinStatus()
        if status then chat(status); return end
        if not dungeon then chat("Open a dungeon map first."); return end
        local count = 0
        for _, entry in ipairs(snapshot(dungeon)) do
            local notes = {}
            for _, source in ipairs(entry.sources or {}) do
                if not source.page then notes[#notes + 1] = sourceLabel(source) end
            end
            if #notes > 0 or not entry.target then
                count = count + 1
                local progress = entry.progressUnknown and " · Progress unverified" or ""
                chat(("#%d %s · %s%s%s"):format(entry.questID, entry.title, entry.text,
                    #notes > 0 and (" · " .. table.concat(notes, ", ")) or "", progress))
            end
        end
        if count == 0 then chat("No unverified locations for your active quests in " .. dungeon.name .. ".") end
    end

    return pane
end
