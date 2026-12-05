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
    local entry, ridge = unpack(grove.paths)
    local wither = cave.paths[1]
    local tree, spirit = unpack(fallen.paths)
    local elder = elders.paths[1]
    local lowerBurrow, upperBurrow = unpack(burrow.paths)
    local varrox = lower.paths[1]
    local start = view.entrances[1]
    local caveEast, groveEast = { .803, .686 }, { .72, .321 }
    grove.links[#grove.links + 1] = { groveEast[1], groveEast[2], 2, "East cave mouth", "Enter Festering Grotto from Bonesnout's Thicket.", "east-grotto" }
    cave.links[#cave.links + 1] = { caveEast[1], caveEast[2], 1, "East cave mouth", "Return to Bonesnout's Thicket.", "east-grotto" }
    grove.links[1] = { entry[#entry][1], entry[#entry][2], 2, "West cave mouth", "Festering Grotto exit on the full clear route.", "west-grotto" }
    cave.links[1] = { wither[1][1], wither[1][2], 1, "West cave mouth", "Exit here, then head for the suspension bridge.", "west-grotto" }
    -- The climb and the return to the fork share the same switchback.
    local switchback = {
        { .49620, .60080 }, { .50262, .62970 }, { .50904, .66340 }, { .50476, .70353 },
        { .49299, .75008 }, { .48015, .78860 }, { .46410, .79823 }, { .45447, .79984 },
        { .44912, .78379 }, { .44805, .75811 }, { .44912, .72600 }, { .43949, .70995 },
    }
    local impaan = section(grove, { start[2], start[3] }, { .19872, .70514 }, { .21370, .66019 },
        { .23617, .62006 }, { .26613, .58957 }, { .29823, .55586 }, { .33248, .53981 },
        { .37314, .51894 }, { .40524, .51573 }, { .43307, .51894 }, { .45768, .53018 },
        { .47480, .54462 }, { .48443, .56709 }, slice(switchback, 1, #switchback), "Impaan the Imprisoner")
    local bonesnout = section(grove, grove.bosses["Impaan the Imprisoner"], slice(switchback, #switchback, 1),
        { .49513, .56709 }, { .49727, .54944 }, { .51225, .54141 }, { .52509, .54141 },
        { .53579, .55907 }, { .54650, .59438 }, { .55292, .64093 }, { .56255, .69872 },
        { .58288, .74687 }, { .60428, .76292 }, { .63317, .76132 }, { .64601, .75169 },
        { .65029, .72761 }, { .64815, .69551 }, { .64173, .66180 }, { .63638, .62167 },
        { .63103, .58957 }, "Bonesnout the Unbroken")
    local caveApproach = section(grove, grove.bosses["Bonesnout the Unbroken"], { .64173, .53018 },
        { .64708, .50449 }, { .65564, .47721 }, { .66635, .44831 }, { .68454, .42584 },
        { .69738, .39213 }, { .70808, .35843 }, groveEast)
    local grotto = section(cave, caveEast, { .783, .604 }, { .754, .527 }, { .762, .467 },
        { .757, .386 }, { .77, .283 }, { .748, .207 }, { .709, .223 }, { .656, .259 },
        { .604, .222 }, { .552, .235 }, { .51, .298 }, { .449, .354 }, { .416, .412 },
        slice(wither, 22, 28), "Withermaw", slice(wither, 28, 1))
    local bridge = section(grove, slice(ridge, 1, #ridge))
    grove.routeStyles = {
        [impaan[2]] = { color = { .94, .51, .37 } },
        [bonesnout[2]] = { color = { .47, .77, 1 }, shared = #switchback },
        [caveApproach[2]] = { color = { 1, .86, .50 } },
        [bridge[2]] = { color = { .89, .66, .44 } },
    }
    cave.routeStyles = { [grotto[2]] = { color = { .89, .66, .44 } } }
    local entryHall = section(fallen, slice(tree, 1, #tree))
    local toElders = section(burrow, slice(lowerBurrow, 1, 2), slice(upperBurrow, 32, #upperBurrow))
    local bloodmane = section(elders, slice(elder, 1, 25), "Elder Shaman Bloodmane", slice(elder, 26, #elder))
    local unbound = section(fallen, slice(spirit, 1, #spirit), "Unbound Spirit", slice(spirit, #spirit, 1))
    local returnFromSpirit = section(elders, slice(elder, #elder, 1))
    local behemoth = section(burrow, slice(upperBurrow, #upperBurrow, 14), "Blackmaw Behemoth", slice(upperBurrow, 13, 1))
    local final = section(lower, slice(varrox, 1, #varrox), "Varrox Bleakhoof")
    grove.notes = "Follow red up to Impaan. Double back to the fork and follow blue through the thicket. Clear the four Ritualists before Bonesnout, then follow yellow to the east cave mouth."
    cave.notes = "Take the upper loop from the east mouth to Withermaw. Retrace to the fork and take the lower tunnel to the west exit, then follow the bridge route into the Fallen Grove."
    fallen.notes = "Follow the switchbacks into the Hold. The spiked gate from the Elders leads back out to Elder Bramblesnap for Unbound Spirit."
    view.bossNotes = view.bossNotes or {}
    view.bossNotes["Bonesnout the Unbroken"] = "Kill the four Legashi Ritualists in the thicket to remove Profane Bulwark."
    recordRoutes(view, {
        preset("Full clear", grove.notes, 1,
            { impaan, bonesnout, caveApproach, grotto, bridge, entryHall, toElders, bloodmane, unbound,
                returnFromSpirit, behemoth, final }),
        preset("Inner Hold", "Begin at the eastern suspension bridge and cross into the Fallen Grove.", 3,
            { entryHall, toElders, bloodmane, unbound, returnFromSpirit, behemoth, final }),
    }, true)
end

local function shapersTerrace(view)
    local grounds, cave = unpack(view.floors)
    local main, cinder = unpack(grounds.paths)
    local overlook = {
        { .2365, .695 }, { .225, .692 }, { .213, .681 }, { .201, .675 }, { .179, .672 },
    }
    view.entrances[1] = { 1, overlook[1][1], overlook[1][2], "Terrace Overlook entrance", "dungeon" }
    grounds.bosses["Ravasaur Hunters"] = nil
    view.roamingBosses = { ["Ravasaur Hunters"] = true }
    view.bossNotes = { ["Ravasaur Hunters"] = "Roaming enemies along the Path of the Shaper.",
        ["Nanaya"] = "Activate the four Titan panels and defeat their summoned guardians first." }
    local circuit = section(grounds, slice(overlook, 1, #overlook), "Cinder", slice(cinder, #cinder - 1, 1),
        "Titanosaur", slice(main, 6, 10), { .273, .4 }, slice(main, 55, 59),
        "Snowtalon", slice(main, 60, 70), "Vitrix", slice(main, 70, 63), { .214, .293 }, slice(main, 57, 48),
        "Bolt", slice(main, 47, 46), "Venomridge", slice(main, 45, 39), "Thunderhoof", slice(main, 38, 23),
        "Direhorn Matriarch", slice(main, 22, 16), slice(main, 73, #main), "Nanaya")
    local panels = section(grounds, slice(overlook, 1, #overlook), "Cinder",
        slice(cinder, #cinder - 1, 1), slice(main, 6, 10), { .273, .4 }, slice(main, 55, 59), "Snowtalon",
        slice(main, 60, 70), "Vitrix", slice(main, 70, 63), { .214, .293 }, slice(main, 57, 48), "Bolt",
        slice(main, 49, 54), slice(main, 10, 16), slice(main, 73, #main), "Nanaya")
    grounds.notes = "Start at Terrace Overlook. Visit Cinder, Titanosaur, Snowtalon, and Vitrix. Backtrack for Bolt and Venomridge, then pass Thunderhoof and circle Shaper's Plateau to Direhorn Matriarch. Cross from the Commons to Nanaya."
    cave.notes = "Prismatic Talus is an optional detour if the rare is up. Return through the cave mouth to continue the terrace circuit."
    local mouth = grounds.links[1]
    grounds.links[1] = { mouth[1], mouth[2], mouth[3], "Prismatic Talus", "Optional detour if the rare is up." }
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
