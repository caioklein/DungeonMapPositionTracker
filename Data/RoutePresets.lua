local _, atlas = ...

local function copy(record)
    local result = {}
    for key, value in pairs(record or {}) do result[key] = value end
    return result
end

-- Follow an existing path in either direction, with authored junctions
-- and encounter checkpoints where the guide takes a detour.
local function section(floor, ...)
    local points, stops = {}, {}
    for i = 1, select("#", ...) do
        local part = select(i, ...)
        if type(part) == "string" then
            points[#points + 1] = assert(floor.bosses[part])
            stops[#stops + 1] = { part, #points }
        elseif type(part[1]) == "table" then
            local path, start, finish = part[1], part[2], part[3]
            for index = start, finish, start <= finish and 1 or -1 do points[#points + 1] = path[index] end
        else
            points[#points + 1] = part
        end
    end
    floor.paths[#floor.paths + 1] = points
    return { floor.index, #floor.paths, #points, stops = stops }
end

local function preset(name, notes, start, plan)
    local steps, bossRoutes, number = {}, {}, 0
    for _, track in ipairs(plan) do
        for _, stop in ipairs(track.stops or {}) do
            number = number + 1
            local prefix = { number, unpack(steps) }
            prefix[#prefix + 1] = { track[1], track[2], stop[2] }
            bossRoutes[stop[1]] = prefix
        end
        steps[#steps + 1] = { track[1], track[2], track[3] }
    end
    return { name = name, notes = notes, start = start, steps = steps, bossRoutes = bossRoutes }
end

local function existing(name, notes, start, ...)
    return { name = name, notes = notes, start = start, steps = { ... } }
end

local function slice(path, first, last)
    return { path, first, last }
end

local function recordRoutes(view, routes, replaceBossRoutes)
    view.routes = routes
    if replaceBossRoutes then view.bossRoutes = {} else view.bossRoutes = copy(view.bossRoutes) end
    for _, plan in ipairs(routes) do
        for name, route in pairs(plan.bossRoutes or {}) do
            if not view.bossRoutes[name] then view.bossRoutes[name] = route end
        end
    end
end

local function maraudon(view)
    local outer, inner = unpack(view.floors)
    local purple, orange, vyletongue = unpack(outer.paths)
    local halls, gizlock = unpack(inner.paths)
    local purpleRun = section(outer, slice(purple, 1, 40), "Lord Vyletongue", slice(purple, 41, #purple))
    local orangeRun = section(outer, slice(orange, 1, 37), "Noxxion", slice(orange, 38, 50), "Razorlash",
        slice(orange, 51, #orange))
    local both = section(outer, slice(orange, 1, 37), "Noxxion", slice(orange, 38, 50), "Razorlash",
        slice(orange, 51, 95), slice(vyletongue, 2, #vyletongue), "Lord Vyletongue",
        slice(vyletongue, #vyletongue, 1), slice(orange, 96, #orange))
    local function finish(first)
        return section(inner, slice(halls, first, 28), slice(gizlock, 1, #gizlock), "Tinkerer Gizlock",
            slice(gizlock, #gizlock, 1), slice(halls, 29, 38), "Landslide", slice(halls, 39, 57),
            "Rotgrip", slice(halls, 58, #halls), "Princess Theradras")
    end
    local celebras = section(inner, slice(halls, 1, 7), "Celebras the Cursed")
    local descent = section(inner, slice(halls, 7, 10))
    local finishRun = finish(10)
    local landing = halls[10]
    view.entrances[#view.entrances + 1] = { 2, landing[1], landing[2], "Scepter route start", "dungeon",
        "Use the Scepter of Celebras in the outer middle cave. The route begins at Earth Song Falls." }
    recordRoutes(view, {
        preset("Full clear", "Enter through Orange for Noxxion and Razorlash. Take the side passage to Vyletongue, then descend through Poison Falls to Celebras and the Princess.",
            1, { both, celebras, descent, finishRun }),
        preset("Purple entrance", "Enter the purple portal and follow the tunnels through Vyletongue to Poison Falls. Defeat Celebras and descend to Earth Song Falls.",
            1, { purpleRun, celebras, descent, finishRun }),
        preset("Orange entrance", "Enter the orange portal and follow the caverns through Noxxion and Razorlash. Continue to Celebras and the inner falls.",
            1, { orangeRun, celebras, descent, finishRun }),
        preset("Scepter skip", "Use the Scepter of Celebras at the pedestal behind Kolk in the outer middle cave. From Earth Song Falls, follow the inner route to Theradras.",
            2, { finishRun }),
    }, true)
end

local function blackmaw(view)
    local grove, cave, fallen, elders, burrow, lower = unpack(view.floors)
    local entry, ridge, peak, thicket = unpack(grove.paths)
    local wither = cave.paths[1]
    local tree, spirit = unpack(fallen.paths)
    local elder = elders.paths[1]
    local lowerBurrow, upperBurrow = unpack(burrow.paths)
    local varrox = lower.paths[1]
    local start = view.entrances[1]
    local caveExit, outsideExit = { .803, .686 }, { .72, .321 }
    grove.links[#grove.links + 1] = { outsideExit[1], outsideExit[2], 2, "East cave mouth", "The far opening of the Festering Grotto.", "east-grotto" }
    cave.links[#cave.links + 1] = { caveExit[1], caveExit[2], 1, "East cave mouth", "Exit here and head south to the suspended bridge.", "east-grotto" }
    grove.links[1] = { entry[#entry][1], entry[#entry][2], 2, "West cave mouth", "Entrance to the Festering Grotto.", "west-grotto" }
    cave.links[1] = { wither[1][1], wither[1][2], 1, "West cave mouth", "Return to Blackmaw Grove.", "west-grotto" }
    local outdoor = section(grove, { start[2], start[3] }, { .193, .706 }, slice(entry, 1, 8),
        { .447, .422 }, slice(peak, 1, #peak), "Impaan the Imprisoner", slice(peak, 3, 1),
        slice(ridge, 4, 11), { .631, .567 }, { .624, .617 }, { .642, .674 }, thicket[2],
        { .674, .646 }, { .662, .602 }, "Bonesnout the Unbroken", { .631, .567 }, slice(ridge, 11, 1))
    local grotto = section(cave, slice(wither, 1, 28), "Withermaw", slice(wither, 28, 22),
        { .416, .412 }, { .449, .354 }, { .51, .298 }, { .552, .235 }, { .604, .222 },
        { .656, .259 }, { .709, .223 }, { .748, .207 }, { .77, .283 }, { .757, .386 },
        { .762, .467 }, { .754, .527 }, { .783, .604 }, caveExit)
    local bridge = section(grove, outsideExit, { .726, .369 }, { .739, .414 }, { .73, .461 },
        { .737, .493 }, slice(ridge, 16, 17))
    local entryHall = section(fallen, slice(tree, 1, #tree))
    local toElders = section(burrow, slice(lowerBurrow, 1, 2), slice(upperBurrow, 32, #upperBurrow))
    local bloodmane = section(elders, slice(elder, 1, 25), "Elder Shaman Bloodmane", slice(elder, 26, #elder))
    local unbound = section(fallen, slice(spirit, 1, #spirit), "Unbound Spirit", slice(spirit, #spirit, 1))
    local returnFromSpirit = section(elders, slice(elder, #elder, 1))
    local behemoth = section(burrow, slice(upperBurrow, #upperBurrow, 14), "Blackmaw Behemoth", slice(upperBurrow, 13, 1))
    local final = section(lower, slice(varrox, 1, #varrox), "Varrox Bleakhoof")
    grove.notes = "Take the uphill path to Impaan. Backtrack to the fork, descend into Bonesnout's Thicket, and kill four Legashi Ritualists before pulling Bonesnout. Enter the grotto next."
    cave.notes = "Kill Withermaw, retrace to the cave fork, then take the upper loop to the eastern exit. Head south to the suspended bridge into the Fallen Grove."
    fallen.notes = "Follow the switchbacks into the Hold. The spiked gate from the Elders leads back out to Elder Bramblesnap for Unbound Spirit."
    view.bossNotes = view.bossNotes or {}
    view.bossNotes["Bonesnout the Unbroken"] = "Kill the four Legashi Ritualists in the thicket to remove Profane Bulwark."
    recordRoutes(view, {
        preset("Full clear", "Start in the grove and visit Impaan, Bonesnout, and Withermaw before crossing into the Hold.", 1,
            { outdoor, grotto, bridge, entryHall, toElders, bloodmane, unbound, returnFromSpirit, behemoth, final }),
        preset("Inner Hold", "Begin at the eastern suspension bridge and cross into the Fallen Grove.", 3,
            { entryHall, toElders, bloodmane, unbound, returnFromSpirit, behemoth, final }),
    }, true)
end

local function shapersTerrace(view)
    local grounds, cave = unpack(view.floors)
    local main, cinder = unpack(grounds.paths)
    grounds.bosses["Ravasaur Hunters"] = nil
    view.roamingBosses = { ["Ravasaur Hunters"] = true }
    view.bossNotes = { ["Ravasaur Hunters"] = "Roaming enemies along the Path of the Shaper.",
        ["Nanaya"] = "Activate the four Titan panels and defeat their summoned guardians first." }
    local circuit = section(grounds, slice(main, 1, 5), "Titanosaur", slice(cinder, 1, #cinder),
        "Cinder", slice(cinder, #cinder, 1), slice(main, 6, 10), { .273, .4 }, slice(main, 55, 59),
        "Snowtalon", slice(main, 60, 70), "Vitrix", slice(main, 70, 63), { .214, .293 }, slice(main, 57, 48),
        "Bolt", slice(main, 47, 46), "Venomridge", slice(main, 45, 39), "Thunderhoof", slice(main, 38, 23),
        "Direhorn Matriarch", slice(main, 22, 16), slice(main, 73, #main), "Nanaya")
    local panels = section(grounds, slice(main, 1, 5), slice(cinder, 1, #cinder), "Cinder",
        slice(cinder, #cinder, 1), slice(main, 6, 10), { .273, .4 }, slice(main, 55, 59), "Snowtalon",
        slice(main, 60, 70), "Vitrix", slice(main, 70, 63), { .214, .293 }, slice(main, 57, 48), "Bolt",
        slice(main, 49, 54), slice(main, 10, 16), slice(main, 73, #main), "Nanaya")
    grounds.notes = "Summon Cinder south of the waterfall, Snowtalon behind it, Vitrix in the Regrowth Vestibule, and Bolt at the southern panel. After all four, cross from the Commons to Nanaya."
    cave.notes = "Prismatic Talus is a side cave. Return through its entrance to continue the terrace circuit."
    recordRoutes(view, {
        preset("Terrace circuit", grounds.notes, 1, { circuit }),
        preset("Panels and Nanaya", "Activate all four Titan panels, then return to the Commons from Bolt and cross to Nanaya. Bring 15 crystals of each color.",
            1, { panels }),
    }, true)
end

function atlas.ApplyRoutePresets(base)
    local id = base.id
    if id ~= 109 and id ~= 189 and id ~= 329 and id ~= 349 and id ~= 429 and id ~= 2974 and id ~= 3001 then return base end
    local view = copy(base)
    view.floors = {}
    for index, original in ipairs(base.floors) do
        local floor = copy(original)
        floor.paths, floor.links, floor.bosses = copy(floor.paths), copy(floor.links), copy(floor.bosses)
        view.floors[index] = floor
    end
    view.entrances = copy(base.entrances)
    if id == 349 then
        maraudon(view)
    elseif id == 2974 then
        blackmaw(view)
    elseif id == 3001 then
        shapersTerrace(view)
    elseif id == 329 then
        view.routes = {
            existing("Living side", "Enter at the Main Gate. Cross Crusader's Square, then clear the Scarlet Bastion to Balnazzar. The Unforgiven and Postmaster are side trips.", 1, {1,1}, {1,2}, {1,3}),
            existing("Undead side", "Enter at the Service Gate. Defeat the three ziggurat bosses and clear their acolytes, then take Slaughter Square to Rivendare.", 2, {2,1}),
        }
    elseif id == 189 then
        view.routes = {
            existing("Graveyard", "Take the Graveyard entrance and cross the cemetery to Thalnos.", 1, {1,1}, {1,2}),
            existing("Library", "Take the Library entrance. Pass Loksey and follow the halls to Doan.", 2, {2,1}),
            existing("Armory", "Take the Armory entrance and follow the halls to Herod.", 3, {3,1}),
            existing("Cathedral", "Cross the courtyard, then enter the cathedral to reach Mograine and Whitemane. Fairbanks is in a side room.", 4, {4,1}, {4,2}),
        }
    elseif id == 429 then
        local north = view.floors[1]
        local commons = north.paths[1]
        local tribute = section(north, slice(commons, 1, 24), { .281, .665 }, slice(commons, 29, #commons),
            "King Gordok")
        view.routes = {
            existing("North wing", "Enter Gordok Commons and follow the upper courtyard to King Gordok.", 1, {1,1}),
            existing("West wing", "Cross the Capital Gardens and clear the pylons. Visit Kalendris, then descend to Immol'thar and Tortheldrin.", 2, {2,1}, {3,1}, {2,2}, {4,1}),
            existing("East wing", "Enter Warpwood Quarter. Follow Pusillin's route, then continue through the shrine to Alzzin.", 5, {5,1}, {6,1}),
            preset("Gordok tribute", "Use the North entrance. Leave the guards, Kreeg, Kromcrush and Cho'Rush alive. Use the trap for Slip'kik and an ogre suit for Kromcrush, then kill King Gordok.", 1, { tribute }),
        }
    elseif id == 109 then
        local guardian = base.bossRoutes[base.guardianTarget]
        local altar = base.bossRoutes["Atal'alarion"]
        view.routes = {
            { name = "Temple route", start = base.entryFloor },
            { name = "Guardian circuit", start = base.entryFloor, steps = { unpack(guardian, 2) }, guardian = true,
                notes = "Clear the six Guardian Balconies, then return to the landing and follow the east spiral to Jammal'an." },
            { name = "Statue puzzle", start = base.entryFloor, steps = { unpack(altar, 2) },
                notes = "Use the lower altar, complete the statue puzzle, then descend to Atal'alarion." },
        }
    end
    return view
end
