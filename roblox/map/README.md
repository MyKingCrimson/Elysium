# Elysium: low-poly world map

The whole continent of Aster Eve, built from `static/aster-eve-map.jpg` as a faceted
low-poly world: about 16,400 x 12,300 studs (the Gilded Path from Astorre City to
Lumengard is about 5,000 studs, roughly five minutes on foot).

## Use it

| File | What it is |
| --- | --- |
| `build/ElysiumMap.rbxl` | A whole place: map, lighting (Future, atmosphere, bloom), streaming on, spawn at Hearthholm. Open it with File > Open from File. |
| `build/ElysiumMap.rbxm` | Only the `ElysiumMap` model, to add to another place (such as the combat prototype): drag it into Studio, or right-click Workspace > Insert from File. |

The combat scripts (`roblox/src`, other branch) go into the map place the same way as before.

## What is in it

- Terrain: 18,900 triangles made of WedgePart pairs (four-stud-thick slabs), coloured
  per biome, with rock on steep faces and snow above about 470 studs. Flat ground is
  merged into bigger facets (a quadtree of 2, 4 and 8 cells of 48 studs), so the hills
  keep their detail and the plains stay cheap.
- Regions: the Orchard (grass, woods, the red wine fields and the River of Wine), Beleth
  (snow pine forest), the Asthopholes Colum (snowy ridge), the volcanic east with lava
  pockets, the Valley of Amaria (ring of mountains, pink bloom) behind the Wall of Light,
  the Sunless Wastes (ash and dead trees), Kairos's green coast, the Desert of Glass and
  the Neck, the Bound Isle, StormWall's rock, the islets east of the Cradle.
- The sea (glass tiles at y = 0 over a sea floor plate), and the Sunless Sea: black
  water under a roof of ash clouds at about 600 studs.
- 19 places with their own low-poly recipe: Auramvale (walls, dark palace and spire, the
  Arena), Astorre City (the Gilded Path's gate), Vessina Sangrata (ten vampire houses
  with towers), Lumengard (square fortress), Arrendell (white spires, glass dome),
  Hearthholm (the warm inn, a fire, the Carriage, a spawn), Brewham and the PC Settlement
  (farms), Siren's End (giant rib arches), AshenFell and Onsrun (basalt, a ship on its
  slipway), the Beleth towns (longhouses and palisades), Yaegnte (tents), StormWall
  (tower in a ring of storm), the Bound Isle (golems), Kairos (obsidian spire), plus
  the Wall of Light.
- Roads: the Gilded Path (gold, with lantern posts) and ten dirt roads between towns.
- About 9,400 trees, vines, rocks, glass shards and dead trees, by biome.

## Hooks for the game

- `ElysiumMap.Locations`: one invisible marker per place, with attributes `Kind`,
  `Style` and `Radius` (studs). Use them for spawns, fast travel or region names.
- `ElysiumMap.SafeZones`: invisible boxes along the Gilded Path, tagged `NoPvP`
  (CollectionService) with attribute `Zone`. The combat scripts can check them.
- `HearthholmSpawn`: the SpawnLocation where new Ringbearers arrive.
- The sea is not solid: below it is the sea floor plate at y = -40. The world has
  invisible walls at the edge.

## Performance

About 73,000 parts, all anchored with `CanTouch` off. `Workspace.StreamingEnabled` is on
(target radius 1,024 studs), so a player's client only holds the area around them: a few
thousand parts. Lava, lanterns and the Wall's light are Neon; only Hearthholm's inn and
campfires have PointLights.

## Rebuild it

The map is generated, so change the generator rather than the parts:

1. `python3 roblox/map/tools/prep_map.py` (needs numpy, scipy, Pillow) reads the map image
   and writes `src/MapData.lua`: biomes per 48-stud cell, heights per vertex, and the
   towns, roads, rivers and the Wall with their positions. Town positions, roads and
   region shapes are set near the top of that script.
2. `lune run roblox/map/tools/build_place.luau roblox/map/build` builds the place with
   [Lune](https://github.com/lune-org/lune) 0.10 and writes the two files.

`src/MapBuilder.lua` (terrain, sea, roads, trees, lighting) and `src/MapTowns.lua` (one
recipe per town style) also run inside Studio: put them and `MapData` in ServerStorage
as ModuleScripts and call `Builder.build(Data, { env = {...}, towns = Towns, parent = workspace })`
(see the header of `MapBuilder.lua`).

`tools/dump_parts.luau` and `tools/render_preview.py` render rough preview pictures
without Studio.
