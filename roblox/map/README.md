# Elysium: low-poly world map

The whole continent of Aster Eve, built from `static/aster-eve-map.jpg` as a faceted
low-poly world: 32,768 x 24,576 studs (64-stud cells). The Gilded Path from Astorre
City to Lumengard is about 10,000 studs, roughly ten minutes on foot, and the big cities
are big enough to fight through: Auramvale is about 1,240 studs across.

## Use it

| File | What it is |
| --- | --- |
| `build/ElysiumMap.rbxl` | A whole place: map, lighting (Future, atmosphere, bloom), streaming on, spawn at Hearthholm. Open it with File > Open from File. |
| `build/ElysiumMap.rbxm` | Only the `ElysiumMap` model, to add to another place (such as the combat prototype): drag it into Studio, or right-click Workspace > Insert from File. |

The combat scripts (`roblox/src`, other branch) go into the map place the same way as before.

## What is in it

- Terrain: about 45,000 triangles made of WedgePart pairs (four-stud-thick slabs). Each
  vertex blends two biome colours with noise, steep faces turn to rock and high ground
  fades to snow above about 560 studs. Flat ground is merged into bigger facets (a
  quadtree of 2, 4 and 8 cells); towns and roads always keep full 64-stud detail.
- The coastline, the Sunless Sea, the mountain ranges and the region borders are traced
  from the colours of the map image, so the shapes follow the drawn map.
- Regions: the Orchard (grass, woods, fields and fruit orchards, the red wine fields and
  the River of Wine), Beleth (snow pine forest), the Asthopholes Colum (a tall snowy
  ridge), the volcanic east with lava, the Valley of Amaria (ring of mountains, pink
  bloom) behind the Wall of Light, the Sunless Wastes, Kairos's coast, the Desert of
  Glass and the Neck, the Bound Isle, StormWall's rock, the Cradle islands.
- Map features: the Colum Falls and its river, Ameria's Passage (a pass with a gate),
  River's Fortune, the Neck, the ferry route to the Ferry Isle (buoys with lights), the
  Ash Pyramid in the Wastes.
- 22 places, each a real town: a landmark at the centre (palace, arena, cathedral,
  keep, dome, rib arches, great hall...), main streets out to the gates, ring streets,
  stone walls with towers and gatehouses (or palisades), and 2,239 houses on lots along
  the streets, plus lamp posts, fields and fences. Styles: grand (Auramvale, with the
  Arena and the market), gothic (Vessina Sangrata, ten vampire manors), fortress
  (Lumengard), elven (Arrendell), hearth (Hearthholm, the inn and the Carriage), bones
  (Siren's End), basalt, nordic, camp, storm, golem, obsidian, fort and village.
  "Orchard Watchfort", "East Orchard Hamlet" and "Riverside Hamlet" are placeholders
  for the MVP and can be renamed.
- Roads: the Gilded Path (gold, with lantern posts) and 13 other roads and passes.
- Nature (about 82,000 trees and props): forests grow from a slow noise, thicker in valleys
  and on lower hillsides and thinning at their edges, with oak, birch and pine mixed by
  height (dark pines in Beleth, frosted pines on the snow, blooming trees in Amaria). Tree
  crowns are two cubes stood on a corner (a faceted ball); pines are crossed wedge cones.
  Under the trees: bushes, berry bushes, ferns, mushrooms, stumps, fallen logs and boulders.
  Open ground gets grass clumps, tall grass and flower patches (thicker along roads and
  around towns); shores and river banks get reeds and stones, the fresh river lily pads.
- Farmland in the Orchard: patchwork fields with crop rows, hay bales, scarecrows, a few
  windmills, and fruit orchards in rows. Rare standing-stone circles in the grassland.
- 70 clouds, and a low ash ceiling of flat round slabs over the Sunless Sea.

## The eight cities and their gates

Auramvale, Vessina Sangrata, Lumengard, Astorre City, Arrendell, Siren's End, StormWall
and the City of Kairos each have a full city of their own (about 11,000 to 19,000 parts),
built away from the continent at x = 30,000 and kept in `ServerStorage.CityInstances`.
On the continent each one is a lighter shell: its landmark, its walls and its gates.

- Walk into a gate on the continent (an invisible `CityGateEntry` trigger) and the screen
  fades. You stand in that city's gatehouse with the doors shut while the server copies
  the city into `Workspace.LiveCities` and streams it to you; the doors swing open after
  at least 2.5 seconds. Walking back out of the gatehouse (`CityGateExit`) puts you at
  the same gate on the continent. A city nobody has been in for 3 minutes is unloaded.
- Everything stays on one server, so PvP carries on through the gates. The doors are
  local to each player, so one player waiting does not block another.
- Each city has its own lighting tint, and a short banner names each point of interest
  the first time you walk up to it (markers in the city's `PointsOfInterest` folder,
  attributes `Radius`, `Blurb`, `Kind`).
- Auramvale and Vessina Sangrata follow the owner's Dungeondraft battlemaps
  (`Aurumvale.map.png`, `Vessina Sangrata.jpg`). Auramvale: a walled grid city split by
  the Watch corridor, the arena with its ring road on the east road, the Guild Hall and
  Grand Bazaar by the Crossroads, the Gilded Octagon, and the temple quarter in the south
  (Temple of the First Harvest, Observatory, Bathhouse, Orchard Garden, the Fey Stair),
  with fields, woods and a pond outside the walls. Vessina Sangrata: an oval city cut by
  the River of Wine, wine canals with towpaths and bridges draining into the Great Vat,
  the Palazzo Sanguinius over its basin, the Gilded Path running gate to gate, the Opera
  House, the Crimson Arena, the Blood Cathedral and the Piazza of the Masks. Their specs in
  `src/MapCities.lua` are written in battlemap pixels, so they are easy to adjust against
  the picture.
- Every building, prop and street piece claims its exact footprint (an oriented rectangle
  or circle in a spatial hash) before it is placed, so houses, doorsteps, lamps, trees,
  stalls and yard clutter never overlap each other, the streets or the walls. Street pieces
  meet end to end with round joints at bends, and a smaller street that runs into a bigger
  one stops under it instead of painting over it.
- Life in the streets: little squares (well, fountain, shade tree or market cross, with
  stalls, benches and a lamp), washing lines across narrow lanes, bunting over the main
  roads, door steps, shutters, potted plants, sacks, woodpiles, back yards (vegetable beds,
  washing, sheds, carts, fences, hedges) and rowboats moored along the water.
- Scripts: `runtime/CityGates.server.lua` (Script in ServerScriptService) and
  `runtime/CityGates.client.lua` (LocalScript in StarterPlayerScripts); `build_place.luau`
  puts both into the place.

To test in Studio: open `build/ElysiumMap.rbxl`, press Play, and walk (or teleport) into
one of a city's gates on the continent.

## Hooks for the game

- `ElysiumMap.Locations`: one invisible marker per place, with attributes `Kind`,
  `Style` and `Radius` (studs). Use them for spawns, fast travel or region names.
- `ElysiumMap.SafeZones`: invisible boxes along the Gilded Path, tagged `NoPvP`
  (CollectionService) with attribute `Zone`. The combat scripts can check them.
- `HearthholmSpawn`: the SpawnLocation where new Ringbearers arrive.
- The sea is not solid: below it is the sea floor plate at y = -40. The world has
  invisible walls at the edge.

## Performance

About 385,000 parts on the continent (terrain, roads and water; towns, city shells and
landmarks; 265k nature) plus about 164,000 in the eight city instances, which only load
when someone walks into a gate. All anchored with `CanTouch` off. `Workspace.StreamingEnabled` is on
(minimum radius 256, target 1,280 studs), so a player's client only holds the area around them: a few thousand parts. Grass,
flowers, reeds and other small props have `CanCollide`, `CanQuery` and `CastShadow` off. In
Studio's edit mode the whole map is loaded at once, so expect Studio itself to be slower
than the game. Lava, lanterns and the Wall's light are Neon; only Hearthholm's inn and
campfires have PointLights.

## Rebuild it

The map is generated, so change the generator rather than the parts:

1. `python3 roblox/map/tools/prep_map.py` (needs numpy, scipy, Pillow) reads the map image
   and writes `src/MapData.lua`: biomes per 64-stud cell, heights per vertex, and the
   towns, roads, rivers and the Wall with their positions. Town positions, roads and
   region shapes are set near the top of that script.
2. `lune run roblox/map/tools/build_place.luau roblox/map/build` builds the place with
   [Lune](https://github.com/lune-org/lune) 0.10 and writes the two files.

`src/MapBuilder.lua` (terrain, sea, roads, trees, lighting) and `src/MapTowns.lua` (one
recipe per town style) also run inside Studio: put them and `MapData` in ServerStorage
as ModuleScripts and call `Builder.build(Data, { env = {...}, towns = Towns, parent = workspace })`
(see the header of `MapBuilder.lua`).

Preview pictures without Studio: `lune run tools/dump_parts.luau` dumps the parts, then
`tools/render_blender.py` renders them in Blender (Cycles, real light and shadows; views
are given as `name:cx,cy,cz:tx,ty,tz:lens` in Roblox coordinates). `tools/render_preview.py`
is the older, rougher renderer.
