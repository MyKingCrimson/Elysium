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
  fades to snow above about 670 studs. Flat ground is merged into bigger facets (a
  quadtree of 2, 4 and 8 cells); towns and roads always keep full cell detail (96 studs
  since the overworld was stretched 1.5x).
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
  stone walls with towers and gatehouses (or palisades), and houses on lots along
  the streets (8,277 in all, counting the city instances), plus lamp posts, fields and fences. Styles: grand (Auramvale, with the
  Arena and the market), gothic (Vessina Sangrata, ten vampire manors), fortress
  (Lumengard), elven (Arrendell), hearth (Hearthholm, the inn and the Carriage), bones
  (Siren's End), basalt, nordic, camp, storm, golem, obsidian, fort and village.
  "Orchard Watchfort", "East Orchard Hamlet" and "Riverside Hamlet" are placeholders
  for the MVP and can be renamed.
- Roads: the Gilded Path (gold, with lantern posts) and 13 other roads and passes.
- Nature (about 96,000 trees and props): see Forests below. Tree crowns are two cubes
  stood on a corner (a faceted ball); spruces are crossed wedge cones. Open ground gets
  flower patches and a few grass clumps around towns and roads; shores and river banks get
  reeds and stones, the fresh river lily pads.
- Farmland in the Orchard: patchwork fields with crop rows, hay bales, scarecrows, a few
  windmills, and fruit orchards in rows. Rare standing-stone circles in the grassland.
- 70 clouds, and a low ash ceiling of flat round slabs over the Sunless Sea.

## World scale standard

Every size in the world comes from one table, `Towns.SCALE` at the top of `src/MapTowns.lua`
(the cities read it through `ctx.towns.SCALE`, the overworld roads through `opts.towns`).
A player is about 5.5 studs tall (1.8 m), so 1 m is about 3 studs; places people move
through use "gameplay scale", about 1.25x real:

| Thing | Studs |
|---|---|
| House door | 5 wide x 8 tall (inns, halls, public buildings 7 x 11) |
| City and barbican gates | 12 wide x 14 tall |
| Storey | ground floor 12-14 outside, upper floors 12 (13 floor to ceiling inside) |
| Windows | 3 x 4, sill 3.5 above the floor |
| Main roads / Gilded Path | 22 / 24 (city avenues 20-26) |
| City streets | 12-18 |
| Alleys and lanes | 8 |
| Country paths | 10 |
| Stairs | rise about 0.6, run about 1 per step |
| Seats | 1.6 |

What changed in the audit: house doors were 3.6 x 7 and are now 5 x 8 with a frame; storeys
were 8-13 studs and are now at least 12 (style sizes in both modules were raised to match);
windows grew from 2.4 x 2.6 to 3 x 4; every flight of steps is rebuilt at 0.6 x 1 over the
same height (`kit.steps`); benches went from 2.0 to 1.6 seat height; Vessina's main avenue
went to 20; overworld roads were 14 (22 on the Gilded Path) and are now 22 between cities,
24 on the Gilded Path and 10 for lanes. Trees are true scale now (see Forests). Street
widths in the cities already matched (avenues 20-26, rings 14, grid streets 12, lanes 8).

## Overworld layout

- Objects are true scale; distances are compressed. The source map is stretched by
  `CFG.worldScale = 1.5` (heights by 1.2) so that neighbouring settlements are 3-8 minutes
  apart on foot at 16 studs/s: the median nearest neighbour is 4 minutes, which reads as
  about 1:5 against real distances. See [DISTANCES.md](DISTANCES.md) for every location,
  its coordinates and walking times.
- The world is centred on the origin: x -24,576..24,576, z -18,432..18,432. The eight city
  spaces sit in a row just south of it (z = 23,500, x -17,500..17,500), so nothing is more
  than about 30,000 studs out. `Workspace.StreamingEnabled` is on.

## The eight cities and their gates

Auramvale, Vessina Sangrata, Lumengard, Astorre City, Arrendell, Siren's End, StormWall
and the City of Kairos each have a full city of their own (about 11,000 to 23,000 parts),
built in their own space and kept in `ServerStorage.CityInstances`.

- **Outside and inside match.** The overworld city is a copy of the real one, made from
  the same build (`Cities.shell`): its walls, gate towers, barbicans, streets, paving and
  landmarks, with every house as a plain block and roof. The site is flattened to fit the
  city's footprint (`Cities.footprint`), and the overworld roads are rerouted to end at the
  real gates, going round the walls if they must. A road that runs through a city leaves
  again from the gate on the far side.
- **Barbicans.** Every gate has one: outer gate (shut, portcullis down) -> a walled
  courtyard 40 studs long with torches, banners, guards, a trough, barrels and a weapon
  rack -> the inner gate with its own portcullis and doors. Sizes are in
  `Cities.BARBICAN`. New players still spawn in Hearthholm square (the owner's choice).
- Walk up to a city's outer gate in the overworld (an invisible `CityGateEntry` trigger)
  and the screen fades. You stand in the courtyard of the same barbican in the city's own
  space, inner gate shut, while the server copies the city into `Workspace.LiveCities` and
  streams it to you; after at least 2.5 seconds the portcullis lifts and the doors swing
  open on the street. Walking back to the outer gate (`CityGateExit`) puts you outside the
  same gate in the overworld. A city nobody has been in for 3 minutes is unloaded.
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
- While a city's own light preset is on, the client sets `Lighting` attribute
  `SkyOverride` so the day/night sky leaves the light alone, and clears it on the way out.
- Scripts: `runtime/CityGates.server.lua` (Script in ServerScriptService),
  `runtime/CityGates.client.lua` and `runtime/ForestLife.client.lua` (LocalScripts in
  StarterPlayerScripts); `build_place.luau` puts them into the place.

## Forests

- Six temperate species, each grown at the age it rolls (sapling, young, mature, old) with
  +-20% size on top and a random turn: oak (~40 studs, old ones get extra limbs and root
  flare), beech (~46, some copper), birch (~40, white bark), Scots pine (~55, bare trunk and
  flat crowns), spruce (~54, one or two cones), willow (~32, on river banks), plus standing
  dead snags. The darkwoods, northern pines, snow pines, bloom, corrupt and jungle woods
  keep their own trees.
- Woods have dense cores, thin edges and clearings (a noise field), and a species noise
  makes stands rather than an even mix. Undergrowth in layers: bushes, ferns, berry
  bushes, saplings, fallen logs, stumps, mossy stones, mushrooms and boulders; clearings
  get flowers and tall grass.
- Every tree is a Model tagged `WindTree` with its pivot at the foot of the trunk
  (PrimaryPart = the trunk, PivotOffset down) for the weather's sway; leaves are parts
  named `Crown` with collisions, queries and touches off; only trunks collide.
- Nature is grouped in chunk models with `LevelOfDetail = StreamingMesh`, so woods out of
  streaming range are drawn as Roblox's low-detail meshes.
- Life: birds over the canopy by day and fireflies between the trunks at night
  (`ForestLife.client.lua`, client only, driven by `Lighting.ClockTime`). Owl calls and
  birdsong play only once sound ids are set in its `CONFIG` (the game has no sound yet).
- The plains' grass is the client grass system's job; the map keeps only a few clumps
  around towns and roads.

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

About 497,000 parts in the overworld (terrain, roads and water ~105k; towns, landmarks and
the eight city copies ~56k + 47k; nature ~337k) plus about 152,000 in the eight city
instances, which only load when someone walks into a gate. All anchored with `CanTouch` off.
`Workspace.StreamingEnabled` is on (minimum radius 256, target 1,280 studs), so a player's
client only holds the area around them, and distant woods are low-detail meshes. Grass,
flowers, reeds, leaves and other small props have `CanCollide` and `CanQuery` off. In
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

## Quality check

`lune run roblox/map/tools/audit.luau report.txt` builds the map in memory and checks it:
parts Studio would clamp (over 2,048 studs) or that are unanchored; groups of parts that
touch nothing that reaches the ground (floating); road segments the terrain pokes through
or that hang over it; trees that float. It prints a summary and writes each finding, with
coordinates, to the report. `tools/audit_dump.luau parts.tsv` dumps every part (path,
CFrame, size, collision, material) as a table for other checks. Expected leftovers: boats,
buoys and the Swampborn wharf (they float on water), lit windows on domes, and the Fey
Stair (it goes down into the ground on purpose).

What the first run found and what changed (Dec 12, 2026):

| Found | Before | After |
|---|---|---|
| Road segments the terrain pokes through | 479 of 3,394 (worst 28.8 studs) | 3 (worst 1.0) |
| Road segments hanging over the ground by more than a stud | 601 (worst 62.9) | 36, as low embankments (worst 4.1) |
| Road segments steeper than 0.35 (19°) | 83 (worst 2.5, i.e. 68°) | 23 (worst 0.48, 26°) |
| Astorre City | in a 550-stud pit, cliffs at 76° behind the walls | slopes of ~0.45 back up to the plateau |
| Floating parts (not counting things on water) | 1,222 | 897, almost all boats, buoys and the wharf |

- **Road grading** (`MapBuilder`, before the terrain is cut into triangles): every road
  gets a height profile that never climbs more than `CFG.roadGrade` (0.3). It is mostly a
  cutting (`roadCut` 0.7), with at most `roadMaxFill` (6) studs of embankment, and the
  terrain along the road is cut and filled to it, level across the road, with banks of
  `roadSideSlope` back to the land. City sites, towns and landmarks, river banks and the
  sea are left alone. Road segments now sit on the highest ground across their width and
  reach down to the lowest, so nothing shows through them.
- **City sites** blend back into the land over a distance that grows with the height
  difference (`CFG.siteSlope` 0.45, at most `siteBlendMax` 1,100 studs) instead of a fixed
  200 studs.
- **Bridge**: the Wine Road crosses the River of Wine on a stone bridge with ramps and
  piers (any road that crosses a river gets one); before, the road ran under the wine.
- **Cities**: the Rib Way's ribs are unbroken chains of bone (they were loose blocks with
  gaps); bunting ropes sag with their flags (the middle flags hung a stud below a straight
  rope); the Opera House and Theatre of Masks have a cupola on the stage house (their dome
  hung in mid-air over the open auditorium); statue heads sit on the shoulders; in the
  overworld copy of a city, houses that stand on terraces reach down to the ground.
- **Props** on slopes stand on the lowest ground under them, so rocks and flowers no
  longer hang over the downhill side.
- **City gates** (`runtime/CityGates.server.lua`): a player waiting in a gatehouse now
  counts as inside the city, so a city that had stood empty for almost three minutes can
  no longer be unloaded while its doors open for them. Players who joined before the
  script started are watched too.
- Mountain passes take their width from `Towns.SCALE.road.pass` (14) like every other road.
