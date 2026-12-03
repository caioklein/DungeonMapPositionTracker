local _, atlas = ...

local textureRoot = "Interface\\AddOns\\DungeonMapPositionTracker\\Media\\Maps\\"
local function painted(prefix, name, subzones, credit)
    local tiles = {}
    for index = 1, 12 do
        tiles[index] = textureRoot .. prefix .. "_" .. index
    end
    return { name = name, tiles = tiles, subzones = subzones, credit = credit or "Santiago Reyes" }
end

local hall = painted("3065", "The Hall of Thanes")
hall.yards = { 16577.7, 16443.7, 1120.6 }
-- Register the illustrated boss room, central hall, and west vault to the
-- native minimap reference. Bosses, route, and live tracking share this fit.
hall.anchors = {
    { 437 / 1002, 243 / 668, 511 / 1002, 114 / 668 },
    { 437 / 1002, 509 / 668, 511 / 1002, 447 / 668 },
    { 300 / 1002, 509 / 668, 337 / 1002, 447 / 668 },
}

atlas.StandaloneMaps = {
    [2959] = {
        painted("2959", "City of Dalaran"),
        painted("dalaran-the-underbelly", "The Underbelly",
            { "The Underbelly", "Die Schattenseite", "Los Bajos Fondos", "Les Entrailles",
                "마법의 뒤안길", "Os Esgotos", "Клоака", "达拉然下水道", "城底區" }),
    },
    [2970] = {
        painted("the-drowned-city", "The Drowned City"),
        painted("ataal-byzal", "Ataal'Byzal", { "Atal'Byzal" }, "Dungeon Map Position Tracker (Blizzard terrain)"),
    },
    [2974] = {
        painted("2974", "Blackmaw Grove"),
        painted("blackmaw-hold-festering-grotto", "Festering Grotto"),
        painted("blackmaw-hold-depths-of-the-fallen-grove", "Depths of the Fallen Grove"),
        painted("blackmaw-hold-depths-of-the-elders", "Depths of the Elders"),
        painted("blackmaw-hold-depths-of-the-burrow", "Depths of the Burrow"),
        painted("blackmaw-hold-depths-of-forbidden-magic", "Depths of Forbidden Magic"),
    },
    [2994] = {
        painted("alcaz-prison", "Alcaz Prison", nil, "Dungeon Map Position Tracker (Blizzard terrain)"),
        painted("alcaz-maximum-security", "Maximum Security", nil, "Dungeon Map Position Tracker (Blizzard terrain)"),
    },
    [2998] = { painted("2998", "Excavation Site: Wetlands") },
    [2999] = {
        painted("2999", "Lordaeron"),
        -- Blizzard's Undercity art (Forever UiMap 1458, UiMapArt 2163).
        { name = "The Undercity", credit = "Blizzard Entertainment", tiles = { 8067697, 8067701, 8067702, 8067703, 8067704, 8067705,
            8067706, 8067707, 8067708, 8067698, 8067699, 8067700 } },
    },
    [3001] = {
        painted("shapers-terrace", "Shaper's Terrace"),
        painted("prismatic-talus", "Prismatic Talus"),
    },
    [3039] = { painted("kroldok-stronghold", "Krol'dok Stronghold") },
    [3065] = { hall },
}
