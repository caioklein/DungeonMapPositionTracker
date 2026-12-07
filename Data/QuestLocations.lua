local _, atlas = ...

-- Manual locations are keyed by instance and QuestieDB entity ID. A boss uses
-- its existing parchment pin. A surveyed point uses page, x, y in the native
-- reference coordinates; area can retain the surveyed room for a future 3D pin.
atlas.questLocations = {
    [229] = {
        npc = {
            [9237] = { boss = "War Master Voone" },
            [9568] = { boss = "Overlord Wyrmthalak" },
            [10363] = { boss = "General Drakkisath" },
        },
    },
    [230] = {
        npc = {
            [9017] = { boss = "Lord Incendius" },
            [9019] = { boss = "Emperor Dagran Thaurissan" },
            [9023] = { room = "Detention Block", area = "230-detention.tga" },
            [9056] = { boss = "Fineous Darkvire", area = "230-crafting.tga" },
        },
        trigger = {
            [4322] = { room = "Detention Block", area = "230-detention.tga" },
        },
    },
    [289] = {
        npc = {
            [1853] = { boss = "Darkmaster Gandling" },
            [10508] = { boss = "Ras Frostwhisper" },
            [11261] = { boss = "Doctor Theolen Krastinov" },
        },
    },
    [329] = {
        npc = {
            [10440] = { boss = "Baron Rivendare" },
            [10813] = { boss = "Balnazzar" },
        },
    },
}
