local _, atlas = ...

-- Corrections and notes for specific floors. See README.md for replacement art.
atlas.overrides = {
    [33] = { [1] = { auditNote = "The courtyard route needs an in-game check." } },
    [36] = { [2] = { auditNote = "Ship and dock routing needs an in-game check." } },
    [43] = {
        [1] = {
            texture = "Interface\\AddOns\\DungeonMapPositionTracker\\Media\\Maps\\WailingCaverns",
            texCoord = { 0, 1002 / 1024, 0, 668 / 1024 },
        },
    },
    [47] = { [1] = { auditNote = "Roogug's reported location differs from the route guide." } },
    [48] = {
        [2] = { auditNote = "The approach into Aku'mai's room has partial terrain coverage." },
        [3] = { auditNote = "Old Serra'kis and the swim transition need an in-game check." },
    },
    [229] = { [3] = { auditNote = "Highlord Omokk's room needs an in-game check." } },
    [230] = {
        [1] = { auditNote = "The Black Anvil section needs an in-game check." },
        [2] = { auditNote = "The approach to General Angerforge needs an in-game check." },
    },
    [2974] = { [3] = { auditNote = "The approach to Unbound Spirit needs an in-game check." } },
    [3001] = { [2] = { auditNote = "The cave route is approximate." } },
}
