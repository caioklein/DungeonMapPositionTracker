# Dungeon Map Position Tracker

Dungeon Map Position Tracker is an addon for **World of Warcraft: Forever**. Browse 2D parchment maps or explore a rotatable 3D floor view, follow your position in a dungeon, and check stair links, boss routes, and loot.

## Install and use

1. Replace the old addon folder with the `DungeonMapPositionTracker` folder from the ZIP. The resulting path should be `Interface\AddOns\DungeonMapPositionTracker\DungeonMapPositionTracker.toc`. If upgrading from 0.4.0, move the old `DungeonAtlas` folder out of `AddOns`.
2. Enable **Dungeon Map Position Tracker** on the character selection screen.
3. Inside a dungeon or raid, open it with your world-map key or `/dmpt`. Escape closes it. If DungeonLens is also enabled, open this addon with `/dmpt`. The `/da` shortcut still works.

Click the camel minimap button and choose **Dungeons** or **Raids** to browse the 36 supported instances. Type part of a name in the search box, choose a level range, or use both together. The highest Dungeon Finder unlock levels appear first. Click an entry to preview its map from anywhere. Drag the camel button around the minimap to move it.

Use the view menu to choose **2D** or **3D**. In 2D, you see the complete original parchment where the client provides it. In 3D, you see shaded surfaces with terrain detail from the parchment. Scroll to zoom toward the cursor, hold the left mouse button to pan in either view, and hold the right button to rotate in 3D. **Fit** returns to the overview. Use the fixed number buttons, the **Floor** or **Area** menu, or a passage marker to change sections. A passage click animates to the destination landing and preserves your zoom within its limits.

In 3D, **Other floors** sets the visibility of every floor around the one you are viewing. At 0%, only the selected floor is visible. At 100%, the other floors use full opacity. The slider's setting is saved between sessions.

Blue pulses run from the floor you are viewing to connected landings. The lines stay visible over the terrain. Use **Hide stair links** below the opacity slider to turn off the lines and pulses. The setting is saved between sessions.

Blue swirls mark dungeon entrances and green swirls mark raid entrances. Hover a swirl for its name. Blackrock Spire marks the shared portal and the two wing starts. Blackwing Lair and Molten Core are marked on the dungeon maps that lead to them.

**Route** draws the full route, including in previews. Click a numbered skull to draw the route up to that boss. Click it again or choose **Full route** to restore the full route. Numbers show the suggested order and restart for independent wings. Some Forever routes are approximate, and a route can end at the nearest mapped corridor when its boss is off the path.

The sidebar lists bosses across the dungeon and highlights the ones on your floor. Select a boss to open its floor and center on its skull. Confirmed boss kills dim that skull and its list entry for the current visit, including after `/reload`.

With **Questie** and **QuestieDB** enabled, choose **Quests** in the 2D sidebar to see your active dungeon objectives and turn-ins. Click a quest step with a mapped location to jump to it. Steps labeled **Location unverified** stay in the list. Use `/dmpt questnotes` to print their quest and target IDs for future map updates.

Use the route menu above the boss list in dungeons with alternate runs. It includes both Stratholme sides, all four Maraudon routes, the Scarlet Monastery and Dire Maul wings, and the Blackrock runs. The directions below it explain the next passage or encounter requirement.

Right-click a boss skull or its name in the sidebar to see its drops. Hover an item to read its tooltip. Use **Mark as dead** at the bottom of the list to dim the boss, or **Undo dead mark** to reverse your mark. Marks made inside the dungeon last for that visit, including after `/reload`. Marks made while previewing a map stay with the preview for your current session.

The list uses WoW Forever drop records first. Classic raid drops appear with a **Wowhead Classic reference** label. Bosses without a documented drop show an empty list, and you can still mark them as dead. [Dungeon Journal](https://www.curseforge.com/wow/addons/dungeonjournal) · [Wowhead Forever dungeon guides](https://www.wowhead.com/forever/guide/dungeons-overview-locations-details) · [Wowhead Classic raid loot tables](https://www.wowhead.com/classic/news/classic-wow-raid-loot-tables-on-wowheads-database-292057)

### Sunken Temple

Open Sunken Temple from the dungeon list or enter `/dmpt map 109`. **Guardian route** and Jammal'an's skull both show the route through the six troll balconies. Follow the blue line up the northwest spiral and clear the six numbered stops. After the sixth guardian, follow the gold line back to the landing and take the east spiral to Jammal'an. Each labeled stair marker names the destination when hovered and opens it when clicked.

The Guardian Balconies and the Hall of the Cursed have separate pages. The lower Hall of Serpents and Pit of Refuse cover the optional statue puzzle and Atal'alarion. The guardian numbers label physical stops around the ring.

### Blackrock Depths and Blackrock Spire

In Blackrock Depths, **Full clear** visits the main encounters, including the Black Vault event and the rare Mold Foundry spawn. The route goes through the lower city from Incendius to Bael'Gar. Use the sidebar's route menu for the lower dungeon, the Emperor shortcut, or the Molten Core approach. Read the Vault nameplate to identify the active Dark Keeper. Hover the Ring of Law skull to see the possible opponents. Keep Princess Moira alive for the rescue quest.

Blackrock Spire begins at the shared entrance. Follow the left ramp to the locked Upper door or the right ramp into Lower. Each wing has its own 3D areas and route. Choose **Upper Spire** or **Lower Spire** in the sidebar to preview either branch.

**Follow** zooms to your current floor and keeps the view with you when you change floors.

**World Map** opens the regular map. Press your world-map key again inside the dungeon to switch back to the tracker.

- `/da map 43` previews Wailing Caverns from anywhere. Use `/da map 36` for the Deadmines.
- `/da probe` prints the current instance, coordinate sources, and the position projected onto the floor plan. Run it twice after moving inside the instance to check whether the values change.
- `/da estimate off` pauses navigation estimates for this visit. Use `/da estimate on` to resume sooner.
- `/da bind off` gives the world-map key back to WoW. `/da bind on` restores the instance shortcut.

## Live tracking

**Tracking turns on automatically when you enter a dungeon or raid.** No companion app is required. Open `/dmpt` inside a dungeon and hold the camera steady for a moment. The turquoise diamond shows your position on both the 2D and 3D maps. If the marker takes a while to appear, turn the camera and pause again.

The addon estimates your position from where WoW displays known landmarks on its navigation indicator. The status line shows how confident the estimate is. If floors overlap, select your floor or click a stair marker. Closing the map releases the temporary navigation pin.

If the addon can't locate you, [Dungeon Map Companion Tracker](https://github.com/caioklein/Dungeon-Map-Companion-Tracker/releases/latest) and Camelas WoW Companion can still match your minimap to the dungeon terrain. For this optional fallback, enable dungeon tracking in one app, keep your minimap visible, and use Windowed or Windowed (Fullscreen) mode.

## Coverage

The catalog has 36 instances. The 3D view has 113 floor and area layers. Classic dungeons use Blizzard's in-client parchment textures in 2D. The existing hand-painted maps are by Santiago Reyes. Ataal'Byzal and Alcaz Prison have parchment plans drawn from the installed game's terrain. Ruins of Lordaeron also includes Blizzard's Undercity map as an entrance reference. OpenMap is optional and is only consulted for compatibility when switching to the regular World Map.

**Hyjal Summit** has four maps and **The Barrow Deeps** has three. Open **Raids** from the camel button or preview them with `/da map 2981` and `/da map 3052`. Their routes and marker alignment are provisional. These seven pages use the in-game tracker only. The optional companion has no minimap references for them.

Every page is available in 3D. Some floor shapes come from the dungeon's collision geometry, some use registered native minimap terrain, and a few use the original artwork to restore missing passages. The build keeps a full parchment page when the available cutout would hide part of a route or an entrance. The vertical spacing of the layers is illustrative.

Wailing Caverns includes the eastern Winding Chasm in 3D. Its 2D view shows Blizzard's parchment. Scholomance uses Blizzard's original layout tiles. Check **Route** tooltips for floors that need more in-game verification.

The companion can also track the six surveyed floors in Sunken Temple. Its standalone map preview shows the original parchment.

## Replace a floor plan

Add a floor entry to [MapOverrides.lua](MapOverrides.lua). A replacement can refer to an available Blizzard FileDataID or an addon-local BLP or TGA texture. Supply the visible width and height to keep the artwork's aspect ratio. Use `texCoord = { left, right, top, bottom }` if the image needs cropping. Existing boss pins and live positions use the same registration.

```lua
atlas.overrides[43] = {
    [1] = {
        texture = "Interface\\AddOns\\DungeonMapPositionTracker\\Media\\WailingCaverns.tga",
        width = 1024,
        height = 768,
        anchors = {
            { 0.16, 0.21, 0.18, 0.22 },
            { 0.72, 0.32, 0.71, 0.34 },
            { 0.42, 0.83, 0.45, 0.81 },
        },
    },
}
```

The sample values illustrate the format. Each row gives the X and Y of a landmark on the reference floor followed by the X and Y of the same landmark on the new artwork. Coordinates run from 0 to 1 across and down. Use three landmarks spread across the floor, then check an independent room or corridor. Rebuild the 3D floor texture after replacing the artwork. A floor override can also supply `bosses = { ["Boss name"] = { x, y } }` in reference-floor coordinates. Use `false` to remove an outdated pin.

## Artwork and data credits

The map footer credits the artwork on each floor. Santiago Reyes created the hand-painted maps for *Atlas de Azeroth: Forever* and made them available to addon projects under his published terms. Blizzard owns the underlying game artwork. The bundled OpenMap data tables are used under their included MIT license. [Santiago Reyes's artwork and usage terms](https://sreyesmaps.com/post/proyecto-atlas-de-azeroth-forever) · [OpenMap license](Data/LICENSE-OpenMap.txt)

The two new raid maps use Santiago Reyes's paintings from the installed Forever Dungeon Journal. The journal provided encounter landmarks and map references. The 3D cutouts and suggested routes were built for this addon.

Routes, transition data and minimap placements were adapted from Forever Dungeon Routes under its included MIT license. The Hall of Thanes route was checked against the dungeon walkthrough and aligned to the game terrain. [Forever Dungeon Routes](https://github.com/Checkov23/ForeverDungeonRoutes), [MIT license](Data/LICENSE-ForeverDungeonRoutes.txt), [Hall of Thanes walkthrough](https://wowforeverinfo.com/guides/hall-of-thanes/#the-route)
