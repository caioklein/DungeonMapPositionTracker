# 1.1.8

- Live tracking turns on automatically when you enter a dungeon or raid. Use `/da estimate off` to pause it for the current visit.
- Added Hyjal Summit and The Barrow Deeps with seven floors, 22 boss markers, clickable floor links and suggested routes. The new routes and marker positions still need in-game verification.
- Added parchment details to every 3D map so paths and landmarks are easier to see, especially in Zul'Farrak.
- Removed the first-time welcome popup.

# 1.1.7

- Track your position in 2D and 3D without a companion app. Look for the turquoise diamond and the confidence estimate below the map.
- Fixed a startup issue that could leave the map empty when WoW had no active navigation pin. Tracking can also share landmarks with another open map.
- The marker keeps moving while you rotate the map or cross into another room. Floor selection now checks the walkable paths where floors overlap.
- Use `/da estimate off` to disable position estimates and `/da estimate on` to turn them back on. The desktop companion remains optional.

# 1.1.6

- This release pairs with Dungeon Map Companion Tracker 1.0.3 and Camelas WoW Companion 1.1.3. Both companions now recognize Scholomance's entrance minimap on floor 1 and place the Lower Blackrock Spire marker on the correct walkable area when the minimap shows overlapping terrain.

# 1.1.5

- Live companion tracking now uses the shared zoom fix across all 34 supported instances. Updated companions support wide minimap zooms and can suggest a different floor when they recognize its terrain.
- Added companion tracking for Blackrock Spire's 3D areas and Sunken Temple's six surveyed floors. Use Dungeon Map Companion Tracker 1.0.2 or Camelas WoW Companion 1.1.2 with this addon version.
- In Sunken Temple, follow blue to the six Guardians and gold back toward Jammal'an. The entrance landing shows updated directions when you select the Guardian route.
- Rounded route corners in 2D and 3D while keeping the original waypoints, stairs, and backtracks.

# 1.1.4

- Restored companion-based tracking in Blackrock Depths. The companion matches your minimap against all 16 surveyed areas and projects the marker onto the 2D parchment or 3D stack.
- Removed the six Dark Keeper routes from Blackrock Depths. Their encounter and loot entries are still available.
- Added a **Quests** panel to 2D maps for players using Questie and QuestieDB. Verified objectives and turn-ins get map pins. Use `/dmpt questnotes` to find steps that need a location.

# 1.1.3

- A one-time notice explains the dungeon coordinate restriction and links to the Windows companion.
- Restored visible-minimap tracking through the companion in 2D and supported 3D views when the game withholds coordinates.
- Refresh the floor hint when the minimap room changes and report the available position sources in `/dmpt probe`.

# 1.1.2

- The route selector switches between Upper and Lower Blackrock Spire in 2D and keeps the selected wing when you move between map views.
- The 3D route selector now respects your choice in Stratholme and Dire Maul.
- Updated the routes in The Drowned City, Blackmaw Hold, and Excavation Site: Wetlands. The Wetlands guide explains how to avoid the tall grass and where to pull Shadetooth.
- All routes use the same gold line, and the direction arrow moves 50% faster.

# 1.1.1

- A small moving arrow shows which way to follow a route in 2D and 3D, even when the trail doubles back.
- The route picker and map view picker have matching gold dropdown arrows.
- **Blackmaw Hold** follows red to Impaan, blue through the thicket to Bonesnout, and yellow to the east cave mouth. The route continues through Withermaw's cave and out the west mouth toward the suspension bridge.
- **Shaper's Terrace** starts at Terrace Overlook. The full circuit visits Cinder, Titanosaur, Snowtalon, Vitrix, Bolt, Venomridge, Thunderhoof, Direhorn Matriarch, and Nanaya. Prismatic Talus is an optional detour.

# 1.1.0

### Maps and controls

- The sidebar lists every boss in the dungeon and highlights the ones on your current floor. Click a boss on another floor to jump to its location, or right-click a name to see its loot.
- Zoom farther out from small rooms. Map titles recommend 2D for wide outdoor maps and 3D for heavily stacked maps.
- Open the original parchment in 2D wherever the client provides it. Explore shaded floor shapes in 3D, including new outdoor cutouts for Blackmaw Grove, Shaper's Terrace, and the Wetlands excavation.
- Read directions in the sidebar for the selected route or area.

### Dungeon routes

- **Blackrock Depths** has 16 mapped areas. Choose a full clear, the lower dungeon, the Emperor shortcut, the Molten Core approach, or a Dark Keeper route.
- **Blackrock Spire** splits Upper and Lower at the shared entrance. The Upper door, Voone's room, and the Lower return paths have been redrawn.
- **Blackmaw Hold** starts with Impaan, then Bonesnout and his four Ritualists. Continue through Withermaw's cave, leave by the far opening, and cross the bridge into the lower Hold.
- **Shaper's Terrace** offers a full circuit and a shorter run through the four Titan control panels to Nanaya. Ravasaur Hunters appear as roaming enemies in the list.
- **Stratholme** has separate Living and Undead routes. **Maraudon** offers Purple, Orange, the Scepter skip, and a full clear.
- Pick a wing in **Scarlet Monastery** and **Dire Maul**, a tribute run in **Dire Maul North**, or the guardian and statue routes in **Sunken Temple**.

# 1.0.1

- Tracking samples again after a lost position and checks nearby terrain in Sunken Temple when a landing is just outside the mapped surface.
- Toggle **Follow** to keep your marker centered in 2D or 3D at your current zoom.
- Floor 5 of Sunken Temple now describes the jump after the sixth guardian and the dragonkin to clear on the way to Jammal'an.

# 1.0.0

- Browse dungeons and raids in separate minimap tabs with name search and level filters.
- Choose **2D** or **3D** from the map view menu. Both views have fixed floor buttons.
- See map artwork credits at the bottom of the map window.
- Follow clearer directions from Sunken Temple's entrance to the six guardians and Jammal'an.
