local _, atlas = ...

function atlas.NewBossLootPane(parent, button, label, close, mark)
    local pane = CreateFrame("Frame", nil, parent)
    pane:Hide()
    local back = button(pane, "Bosses", 61, close)
    back:SetPoint("TOPRIGHT")
    local heading = label(pane, "GameFontNormalLarge", { 1, 0.78, 0.41 })
    heading:SetPoint("TOPLEFT", 2, -3)
    heading:SetText("Boss loot")
    local boss = label(pane, "GameFontHighlight", { 0.97, 0.88, 0.69 })
    boss:SetPoint("TOPLEFT", 2, -34)
    boss:SetPoint("TOPRIGHT", -2, -34)
    boss:SetJustifyH("LEFT")
    boss:SetWordWrap(true)
    local source = label(pane, "GameFontHighlightSmall", { 0.75, 0.66, 0.50 })
    source:SetPoint("TOPLEFT", boss, "BOTTOMLEFT", 0, -5)
    local defeat = button(pane, "Mark as dead", 194, mark)
    defeat:SetPoint("BOTTOM", 0, 2)

    local scroll = CreateFrame("ScrollFrame", nil, pane)
    scroll:SetPoint("TOPLEFT", source, "BOTTOMLEFT", 0, -9)
    scroll:SetPoint("BOTTOMRIGHT", -1, 36)
    scroll:EnableMouseWheel(true)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(192, 1)
    scroll:SetScrollChild(content)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        self:SetVerticalScroll(math.max(0, math.min(self:GetVerticalScrollRange(), self:GetVerticalScroll() - delta * 58)))
    end)
    local empty = label(content, "GameFontHighlightSmall", { 0.75, 0.66, 0.50 })
    empty:SetPoint("TOPLEFT", 2, -6)
    empty:SetWidth(185)
    empty:SetJustifyH("LEFT")
    empty:SetText("No drops recorded for this boss.")

    local rows = {}
    local getInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
    local getQuality = C_Item and C_Item.GetItemQualityColor or GetItemQualityColor

    local function drawItem(row)
        local itemID = row.itemID
        local seed = atlas.lootItems[itemID]
        local itemName, quality, icon
        if getInfo then
            local name, _, itemQuality, _, _, _, _, _, _, texture = getInfo(itemID)
            itemName, quality, icon = name, itemQuality, texture
        end
        row.label:SetText(itemName or seed and seed[1] ~= "" and seed[1] or ("Item #%d"):format(itemID))
        row.icon:SetTexture(icon or seed and seed[2] ~= 0 and seed[2] or "Interface\\Icons\\INV_Misc_QuestionMark")
        if quality and getQuality then
            local r, g, b = getQuality(quality)
            row.label:SetTextColor(r, g, b)
        else
            row.label:SetTextColor(0.97, 0.88, 0.69)
        end
        return itemName
    end

    local function itemRow(index)
        local row = rows[index]
        if row then return row end
        row = button(content, "", 192)
        row:SetHeight(29)
        row:SetPoint("TOPLEFT", 0, -(index - 1) * 32)
        row.label:ClearAllPoints()
        row.label:SetPoint("LEFT", 32, 0)
        row.label:SetPoint("RIGHT", -5, 0)
        row.label:SetJustifyH("LEFT")
        row.label:SetWordWrap(false)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetPoint("LEFT", 5, 0)
        row.icon:SetSize(22, 22)
        row:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:SetHyperlink("item:" .. self.itemID)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        rows[index] = row
        return row
    end

    function pane:SetBoss(name, drops, classic)
        boss:SetText(name)
        source:SetText(classic and "Wowhead Classic reference" or "WoW Forever drops")
        local count = drops and #drops or 0
        for index = 1, count do
            local row = itemRow(index)
            row.itemID = drops[index]
            local cached = drawItem(row)
            if not cached and C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(row.itemID) end
            row:Show()
        end
        for index = count + 1, #rows do rows[index]:Hide() end
        empty:SetShown(count == 0)
        content:SetHeight(math.max(24, count * 32))
        scroll:SetVerticalScroll(0)
    end

    function pane:SetDefeatState(killed, manuallyMarked)
        defeat.label:SetText(killed and "Defeated in this run" or (manuallyMarked and "Undo dead mark" or "Mark as dead"))
        defeat:SetEnabled(not killed)
        defeat:SetAlpha(killed and 0.55 or 1)
    end

    pane:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    pane:SetScript("OnEvent", function(self, _, itemID, succeeded)
        if not succeeded or not self:IsVisible() then return end
        for _, row in ipairs(rows) do
            if row:IsShown() and row.itemID == itemID then drawItem(row) end
        end
    end)
    return pane
end
