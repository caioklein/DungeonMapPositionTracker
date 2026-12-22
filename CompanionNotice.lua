local _, atlas = ...
local noticeVersion = 1
local releaseURL = "https://github.com/caioklein/Dungeon-Map-Companion-Tracker/releases"

function atlas.ShowCompanionNotice()
    if DungeonAtlasDB.companionNotice == noticeVersion then return end

    local frame = CreateFrame("Frame", "DungeonMapPositionTrackerCompanionNotice", UIParent)
    frame:SetSize(460, 235)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    atlas.SkinFrame(frame, "Window")

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOP", 0, -19)
    title:SetText("Live dungeon tracking")

    local text = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetPoint("TOPLEFT", 26, -51)
    text:SetPoint("TOPRIGHT", -26, -51)
    text:SetJustifyH("LEFT")
    text:SetText("Dungeon Map Position Tracker uses the map and navigation indicators the game makes available "
        .. "to estimate your position inside dungeons. The marker may take a moment to appear, and some floors "
        .. "may need to be selected manually.\n\n"
        .. "The Windows companion is optional. It can also track from the visible minimap.")

    local link = CreateFrame("EditBox", nil, frame)
    link:SetPoint("BOTTOMLEFT", 26, 56)
    link:SetPoint("BOTTOMRIGHT", -26, 56)
    link:SetHeight(25)
    link:SetAutoFocus(false)
    link:SetFontObject("GameFontHighlightSmall")
    link:SetTextInsets(7, 7, 0, 0)
    atlas.SkinFrame(link, "Panel")
    link:SetText(releaseURL)
    link:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    link:SetScript("OnEditFocusLost", function(self) self:HighlightText(0, 0) end)
    link:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    link:SetScript("OnTextChanged", function(self)
        if self:GetText() ~= releaseURL then
            self:SetText(releaseURL)
            self:HighlightText()
        end
    end)

    local hint = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("BOTTOMLEFT", 28, 26)
    hint:SetText("Click the link and press Ctrl+C to copy.")

    local close = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    close:SetSize(86, 25)
    close:SetPoint("BOTTOMRIGHT", -26, 17)
    close:SetText("Got it")
    close:SetScript("OnClick", function()
        link:ClearFocus()
        frame:Hide()
    end)
    DungeonAtlasDB.companionNotice = noticeVersion
    frame:Show()
end
