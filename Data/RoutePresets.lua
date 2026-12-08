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
        elseif part.boss then
            points[#points + 1] = { part[1], part[2] }
            stops[#stops + 1] = { part.boss, #points }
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

local function drownedCity(view)
    local city, depths = unpack(view.floors)
    local start = view.entrances[1]
    local cityStairs, depthsStairs = city.links[2], depths.links[2]
    city.links[2] = { cityStairs[1], cityStairs[2], 2, "Deep Archives passage",
        "Take this passage to Primeval Elemental.", "deep-archives" }
    depths.links[2] = { depthsStairs[1], depthsStairs[2], 1, "Deep Archives passage",
        "Return this way and retrace your steps to the east corridor.", "deep-archives" }

    local archives = {
        { .66030, .54934 }, { .65859, .56990 }, { .65859, .58660 }, { .65431, .59945 },
        { .64488, .60716 }, { .62518, .61358 }, { .60291, .61872 }, { .58064, .63029 },
        { .56180, .64185 }, { .55409, .65470 }, { .55238, .68039 }, { .55238, .71123 },
        { .54981, .74463 }, { .54552, .76519 }, { .53953, .77804 }, { .53182, .78703 },
    }
    local varTaka = {
        archives[#archives], { .52411, .79217 }, { .51811, .79089 }, { .51469, .78189 },
        { .51383, .76134 }, { .51469, .73307 },
    }
    local passage = {
        archives[#archives], { .54295, .78446 }, { .55066, .78832 }, { .55837, .79603 },
        { .56351, .81016 }, { .57379, .82172 }, { cityStairs[1], cityStairs[2] },
    }
    local hollow = section(city, { start[2], start[3] },
        { .82904, .50438 }, { .80763, .49153 }, { .78621, .46969 }, { .77165, .45555 },
        { .76052, .45427 }, { .74767, .45941 }, { .73568, .47097 }, { .72369, .48896 },
        { .71598, .50695 }, { .71341, .52493 }, { .71426, .54806 }, "Zul'Alai",
        { .70741, .57119 }, { .69799, .57890 }, { .69028, .57633 }, { .68343, .56605 },
        { .67658, .55191 }, { .66887, .54421 }, slice(archives, 1, #archives),
        slice(varTaka, 2, #varTaka), "Var'Taka", slice(varTaka, #varTaka, 1),
        slice(passage, 2, #passage))
    local chamber = {
        { depthsStairs[1], depthsStairs[2] }, { .309, .777 }, { .344, .777 },
        { .369, .749 }, { .403, .697 }, { .432, .642 }, { .458, .583 }, { .474, .551 },
        { .481, .516 }, { .490, .481 }, { .514, .451 }, { .555, .454 }, { .600, .471 },
        { .6251, .4947 },
    }
    local elemental = section(depths, slice(chamber, 1, #chamber), "Primeval Elemental", slice(chamber, #chamber, 1))
    local upperCity = section(city, slice(passage, #passage, 2), slice(archives, #archives, 1),
        { .66373, .53007 }, { .66287, .49795 }, { .66030, .45941 }, { .66030, .43628 },
        { .65602, .42343 }, { .64745, .41958 }, { .63461, .41829 }, { .61148, .42215 },
        { .59606, .42343 }, { .58921, .41572 }, { .58750, .39260 }, { .58578, .37204 },
        { .57893, .35919 }, { .56694, .35277 }, { .55495, .35277 }, "Captain Dreadrise",
        { .53696, .37718 }, { .53268, .40030 }, { .52840, .41572 }, { .51897, .42728 },
        { .50955, .43114 }, { .49242, .43114 }, { .47358, .42857 }, { .45987, .42985 },
        { .44959, .43499 }, { .44188, .44656 }, { .43846, .46069 }, { .43846, .49152 },
        { .43760, .51465 }, { .43246, .52493 }, { .42218, .53135 }, { .40505, .53521 },
        { .38278, .53392 }, { .35880, .53264 }, { .35109, .52878 }, "Deathless Guardians",
        { .33739, .53007 }, { .33053, .53778 }, { .31683, .54163 }, { .29028, .54291 },
        { .26030, .54420 }, { .23289, .54163 }, { .21490, .53777 }, { .20377, .53263 },
        { .19863, .52493 }, { .19863, .51465 }, "Min'loth the Serpent")
    city.notes = "After Zul'Alai and Var'Taka, enter the passage at the south end of Deep Archives for Primeval Elemental. Return the same way, then take the east corridor north to Captain Dreadrise."
    depths.notes = "Defeat Primeval Elemental, retrace your steps to the Deep Archives passage, and backtrack to the east corridor."
    recordRoutes(view, { preset("Full clear", city.notes, 1, { hollow, elemental, upperCity }) }, true)
end

local function wetlands(view)
    local floor = view.floors[1]
    local start = view.entrances[1]
    local fork = { .10063, .47335 }
    local horrorApproach = {
        fork, { .09421, .45728 }, { .08778, .43961 }, { .08136, .42034 }, { .07707, .40267 },
        { .07707, .38661 },
    }
    local track = section(floor, { start[2], start[3] },
        { .87699, .25328 }, { .85022, .24525 }, { .82344, .23561 }, { .80096, .23722 },
        { .78918, .22598 }, { .77633, .20991 }, { .76883, .20831 }, { .75598, .21795 },
        { .74099, .23401 }, { .71529, .24846 }, { .68531, .25971 }, { .66496, .26935 },
        { .64140, .28541 }, { .61677, .30147 }, { .60285, .31111 }, { .59000, .33360 },
        { .57929, .35287 }, { .56537, .37536 }, "Saltspine",
        { .53432, .41070 }, { .51397, .42997 }, { .49149, .44925 }, { .46686, .46692 },
        { .44116, .47816 }, { .41439, .48619 }, { .38654, .48780 }, { .35870, .48780 },
        { .34585, .49101 }, { .33729, .49904 }, { .32979, .51511 },
        { .31908, .52314, boss = "Shadetooth" }, { .31052, .51992 },
        { .30409, .50707 }, { .29981, .48780 }, { .29231, .47013 }, { .28160, .45086 },
        { .27089, .43961 }, { .26019, .43801 }, { .25590, .45246 }, { .25269, .47334 },
        { .24626, .49262 }, { .23556, .50226 }, { .22592, .50547 }, { .21200, .49744 },
        { .19272, .48941 }, { .17131, .48298 }, { .14668, .47977 }, { .12526, .48138 },
        { .11027, .47977 }, slice(horrorApproach, 1, #horrorApproach), "Highland Horror",
        slice(horrorApproach, #horrorApproach, 1),
        { .09314, .49101 }, { .08885, .52153 }, { .08457, .55366 }, { .08243, .58578 },
        { .08457, .60988 }, { .09099, .62915 }, { .10813, .64040 }, { .12098, .65646 },
        { .13597, .68216 }, { .14561, .69180 }, { .16060, .70304 }, { .17452, .70786 },
        { .18844, .72071 }, { .20236, .73034 }, { .21307, .73195 }, { .22485, .72231 },
        { .23663, .71428 }, { .24841, .71107 }, { .26126, .71749 }, { .27518, .72713 },
        { .28910, .73195 }, { .30088, .72874 }, { .31266, .71749 }, { .32444, .69661 },
        { .33193, .67734 }, "Relic Guardian")
    floor.notes = "Do NOT touch the tall grass or it will spawn raptors. Pull the second boss to the water area for an easier fight as he fears your party."
    recordRoutes(view, { preset("Full clear", floor.notes, 1, { track }) }, true)
end

local function blackmaw(view)
    local grove, cave, fallen, elders, burrow, lower = unpack(view.floors)
    local entry = grove.paths[1]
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
    local exit, crossing = grove.links[1], grove.links[2]
    local bridge = section(grove, { exit[1], exit[2] },
        { .47551, .33218 }, { .46952, .35660 }, { .46267, .38230 }, { .46095, .40158 },
        { .46267, .41957 }, { .46867, .43885 }, { .47809, .45684 }, { .49266, .47483 },
        { .50979, .49153 }, { .52778, .50567 }, { .54920, .51723 }, { .57148, .52751 },
        { .59547, .53394 }, { .61860, .54036 }, { .64431, .54421 }, { .67344, .54421 },
        { .70085, .54421 }, { .72570, .54163 }, { .74883, .53649 }, { .76597, .52749 },
        { .77453, .51978 }, { crossing[1], crossing[2] })
    grove.sharedRouteSegments = { [bonesnout[2]] = #switchback }
    local entryHall = section(fallen, slice(tree, 1, #tree))
    local toElders = section(burrow, slice(lowerBurrow, 1, 2), slice(upperBurrow, 32, #upperBurrow))
    local bloodmane = section(elders, slice(elder, 1, 25), "Elder Shaman Bloodmane", slice(elder, 26, #elder))
    local unbound = section(fallen, slice(spirit, 1, #spirit), "Unbound Spirit", slice(spirit, #spirit, 1))
    local returnFromSpirit = section(elders, slice(elder, #elder, 1))
    local behemoth = section(burrow, slice(upperBurrow, #upperBurrow, 14), "Blackmaw Behemoth", slice(upperBurrow, 13, 1))
    local final = section(lower, slice(varrox, 1, #varrox), "Varrox Bleakhoof")
    grove.notes = "Climb to Impaan, then double back to the fork and loop through the thicket. Clear the four Ritualists before Bonesnout, then enter the east cave mouth. After Withermaw, leave by the west mouth and cross the suspension bridge."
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
    if id ~= 109 and id ~= 189 and id ~= 329 and id ~= 349 and id ~= 429 and id ~= 2970
        and id ~= 2974 and id ~= 2998 and id ~= 3001 then return base end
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
    elseif id == 2970 then
        drownedCity(view)
    elseif id == 2974 then
        blackmaw(view)
    elseif id == 2998 then
        wetlands(view)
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
