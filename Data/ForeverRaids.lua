local _, atlas = ...
local root = "Interface\\AddOns\\DungeonMapPositionTracker\\Media\\Maps\\"
atlas.raidEncounterNames = {}

-- Coordinates on the 600 by 400 working copies of the paintings. Boss points,
-- route endpoints and clickable stair landings share the same space in 2D/3D.
local function raid(id, name, entrances)
    local maps, pages, encounters, plans, steps = {}, {}, {}, {}, {}
    atlas.names[id], atlas.raidInstances[id] = name, true
    atlas.StandaloneMaps[id], atlas.navigation[id], atlas.raidEncounterNames[id] = maps, pages, encounters
    atlas.routeGuide[id] = { levels = {60,60}, finderLevel = 60, entrances = entrances, bosses = plans }
    for _, entry in ipairs(entrances) do
        entry[2], entry[3] = entry[2]/600, entry[3]/400
    end
    local function page(title, rooms, note)
        local i = #maps + 1
        maps[i] = { name = title, subzones = rooms, credit = "Santiago Reyes",
            texture = root .. id .. "-" .. i .. ".blp", texCoord = {0,1,0,683/1024} }
        pages[i] = { world = atlas.calibration[id][i].world, notes = note,
            estimatedRoute = true, links = {}, paths = {}, routeBosses = {} }
    end
    local function link(a,x,y,b,u,v)
        local function add(i,left,top,j)
            local links = pages[i].links
            links[#links+1] = {left/600, top/400, j, maps[j].name, "View " .. maps[j].name}
        end
        add(a,x,y,b)
        add(b,u,v,a)
    end
    local order = 0
    local function leg(index, points, encounter, boss)
        local floor, path = pages[index], {}
        for n = 1,#points,2 do path[#path+1] = {points[n]/600, points[n+1]/400} end
        floor.paths[#floor.paths+1] = path
        steps[#steps+1] = { index, #floor.paths }
        if not boss then return end
        order = order + 1
        floor.routeBosses[boss], encounters[encounter] = path[#path], boss
        plans[boss] = { order, unpack(steps) }
    end
    return page, link, leg
end

local page, link, leg = raid(2981, "Hyjal Summit", {{1,150,201,"Hyjal Summit entrance"}})
page("Hyjal Summit", {"Southern Peaks","Verdant Labyrinth","The Rootspire","Aviana's Rest"},
    "Suggested route from the west. Explore the lake north of the Rootspire, the eastern grove and the Southern Peaks. The waterfall leads to the Undergrove.")
page("The Undergrove", {"Hyjal Caverns","Burial Chamber","The Sunken Monolith"},
    "From the Sunken Monolith, follow the tunnels southeast to the Burial Chamber. Return to the surface for the Emerald Antechamber.")
page("Emerald Antechamber", {"The Emerald Antechamber"},
    "Follow the bridge west to the Council of Thorns and Nythus. Use the portal for the Dreambound Pinnacle.")
page("Dreambound Pinnacle", {"The Dreambound Pinnacle"}, "The Wild King awaits on the central platform.")
link(1,338,121,2,173,171)
link(1,240,201,3,518,262)
link(3,353,239,4,308,346)
-- The final platform is in a separate world region, far beyond the surface.
atlas.calibration[2981][4].remote = true
atlas.calibration[2981][4].startHeight = 1100
atlas.calibration[2981][1].zRange = {900,1500}
atlas.calibration[2981][2].zRange = {-1000,750}
atlas.calibration[2981][1].hasRemote = true
atlas.calibration[2981][1].startHeight = 1100
leg(1,{150,201,177,201,186,212,196,200,247,201},3337,"Bandalar")
leg(1,{247,201,275,201,300,189,314,181,314,153,284,146,297,123,304,102},3338,"Old Gloomlurker")
leg(1,{304,102,295,127,280,148,313,177,335,189,363,201},3344,"Ancient of Decay")
leg(1,{363,201,368,216,407,218,439,222,455,201},3339,"Time-Lost Battalion")
leg(1,{455,201,485,201,510,194,527,203,538,199},3340,"Sylvestris Dusksong")
leg(1,{538,199,487,202,454,201,439,180,409,182,382,178,365,189,312,185,277,201,240,201,
    239,235,225,243,249,260,226,272,222,282,200,281},3341,"Anara Chillwind")
leg(1,{200,281,210,294,203,314,176,314,181,344,158,359,157,378},3342,"Elder Minderel")
leg(1,{157,378,138,370,145,348,133,329,109,343,104,356},3343,"Tracker Stillwind")
leg(1,{104,356,134,329,160,311,203,313,221,282,249,260,225,243,240,229,240,201,278,201,314,180,322,154,338,121})
leg(2,{173,171,219,160,247,158},3345,"Gharalis the Abyssal")
leg(2,{247,158,291,189,312,199,335,204,358,232,343,250,357,268,381,278,419,300,473,303},3346,"Kathris the Haunted")
leg(2,{473,303,418,298,379,275,358,267,344,248,312,230,315,201,294,188,246,169,173,171})
leg(1,{338,121,322,153,314,180,276,201,240,201})
leg(3,{518,262,435,258,369,255},3347,"Council of Thorns")
leg(3,{369,255,354,254,328,254},3348,"Nythus the Dreambound")
leg(3,{328,254,353,239})
leg(4,{308,346,308,295,309,214},3349,"The Wild King")

page, link, leg = raid(3052,"The Barrow Deeps",{
    {1,195,50,"Mount Hyjal entrance"}, {1,256,254,"Winterspring entrance"}, {1,407,370,"Blackmaw Hold entrance"},
})
page("The Barrow Deeps", {"Shimmering Cavern","Fungi Forest","Blackmaw Den","Lucent Grotto","Silken Hollow","Lair of the Seer"},
    "Suggested route from Mount Hyjal. Clear the five outer encounters and return to the prison door with the Brooch of the Wardens.")
page("Vor'danaar Prison", {"Vor'danar Prison","Betrayer's Cell","Prison of Desire","Enfeeblement Chamber"},
    "Visit the northern and southern cells, then return to the center and take the eastern passage into the Shadow Expanse.")
page("The Shadow Expanse", {"Vault of Chains","Seat of the Raven","Shadow Expanse"},
    "Head north to the Seat of the Raven. Continue across the bridge to the Vault of Chains.")
link(1,387,193,2,93,222)
link(2,426,175,3,255,374)
leg(1,{195,50,209,61,221,80,231,86,235,113,257,117},3483,"Well of Sorrow")
leg(1,{257,117,265,144,281,162,309,166,321,184,344,188,361,199},3491,"Chillhowl")
leg(1,{361,199,363,174,351,154,389,136,407,117,412,92,402,80,377,77,358,44},3489,"Khalith the Dreadspinner")
leg(1,{358,44,377,78,412,85,404,121,398,138,429,134,438,164,451,191},3484,"Amethrax")
leg(1,{451,191,427,218,449,235,435,257,411,253,403,275,435,287,439,320,458,315},3486,"Elder Tangleclaw")
leg(1,{458,315,439,320,435,287,403,275,411,253,435,257,449,235,427,218,406,208,387,193})
leg(2,{93,222,193,222,193,199,229,199,229,222,274,222,283,191,311,180,311,109,228,108},3487,"Del'lynar Songwood")
leg(2,{228,108,311,108,311,181,282,200,282,248,311,268,311,336,222,337},3485,"Ravus and Darlissa")
leg(2,{222,337,311,336,311,269,338,247,341,222,425,222,426,175})
leg(3,{255,374,295,374,295,291,295,236},3490,"Sonya Darkhallow")
leg(3,{295,236,295,188,295,114,295,72},3488,"Umbrinoth")
