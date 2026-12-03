local _, atlas = ...

atlas.raidInstances = {
    [249] = true, [309] = true, [409] = true, [469] = true, [509] = true, [531] = true,
}

-- Keep physical portals distinct from the two suggested routes out of the
-- shared Blackrock Spire entrance. Interior raid portals use their own icon.
local blackrockSpire = {
    { 4, 0.2538, 0.3898, "Blackrock Spire entrance", "dungeon", "Shared by Lower and Upper Blackrock Spire" },
    { 4, 0.3683, 0.4224, "Lower Blackrock Spire", "dungeon", "Lower wing route start" },
    { 5, 0.3711, 0.2972, "Upper Blackrock Spire", "raid", "Upper wing route start from the shared portal" },
    { 7, 0.5471, 0.2104, "Blackwing Lair", "raid", "Raid portal from Upper Blackrock Spire" },
}

function atlas.GetEntrances(id, seeds)
    if id == 229 then return blackrockSpire end
    if id == 289 then
        return { { 1, 0.3896, 0.6514, "Scholomance entrance", "dungeon", "Portal at the bottom of the Reliquary stairs" } }
    end
    local entrances = {}
    local kind = atlas.raidInstances[id] and "raid" or "dungeon"
    for index, entry in ipairs(seeds or {}) do
        entrances[index] = { entry[1], entry[2], entry[3], entry[4], kind }
    end
    if id == 230 then
        entrances[#entrances + 1] = { 2, 0.6706, 0.3574, "Molten Core", "raid", "Raid portal across the Molten Bridge" }
    end
    return entrances
end
