# The sea: what it costs and what happens to the old water

Counted offline on Dec 24 from the code and from the water saved in the main file of 03:11. Nothing here has run in Studio yet: frame time, draw calls and memory are still to be measured there, on a copy.

## In short
- The old open sea leaves the terrain: 32.8 of its 39.1 million surface cells (84%).
- The new sea draws at most about 33,000 triangles in all on High and 13,000 on Lowest, waves, foam and horizon together, against about 1.5 million for the old water seen from Brewham.
- What still weighs: the Sunless Sea. It was to be left alone, so its old water stays: 5.1 million cells, a quarter of what Brewham sees. By the same measure that is about 360,000 triangles (an estimate).

## How it is drawn
1. **Waves** up to 2,048 studs around the camera: five rings, each twice as coarse as the one inside it, in five meshes: the clear water round the camera and four closed ones. The last fifth lies down to still water.
2. **Twelve flat pieces** of 2,048 studs travel with the waves and close the gap to the fixed ones.
3. **816 flat pieces** lie fixed over the whole world, 30,720 studs from the middle each way. They sink and rise with the tide and carry the colour of their own sea and depth. Pieces under land and in the Sunless Sea are left out.

They lie 3 and 4 studs under the still water, so no hole shows at the joint. In the drawing from 600 studs up the joint is a faint line at most.

## Looking into the water
- Within 256 studs of the camera (128 on the two lowest levels) the water lets the eye through where you look down into it, at most 54 percent: its own colour comes first, life below is a hint. It closes at a flat angle, under foam, in storms, sooner over the open deep (`Sea.open`), and murkier patches drift through it (`SeaClear.opacity`, `Config.Clear`). The mesh of those rings has painted transparency; the rest stays closed, so most of the sea costs what it did.
- Behind it lies a dark floor at y -230 in the deep colour of that sea, hidden for swimmers. The clear water's colour is worked out so that over the empty deep the picture is the same as the closed painted water (tested).
- The engine puts no fog inside the water: whatever lives there takes its colour from `SeaClear.tone`, in three steps: tinted, a bare dark shape, nothing.
- Further away, and as a soft shine at night, `SeaRender.below(owner, spots)` paints bodies and lights into the water's own colours. The reefs' coral glows there by itself at night.
- Drawing order: the engine sorts see-through parts by their middles, so the clear water's middle hangs 400 studs down and foam and spray come after it. Inside the mesh far triangles come first. UNPROVEN until Studio.

## Leviathans in the water
- `SeaBeast` turns one short list of places (sent only when it changes) into the hump over her back, the dark calm road, the hole or dome where she passes the surface, the ring wave and the long wake. All of it is in `Sea.height`: hulls, swimmers and the picture get the same water.
- At most two at once. Counted offline: about 1.5 millionths of a second for each corner within her reach, nothing outside it. The falling sheets and bursts in the film are not in the game yet.
- Tested: no jump of more than two studs in a frame, no slope that would tear, small boats keep their decks above water over a diving Lotan.

## Light and foam
- The engine gives a mesh with painted corners no reflections, so `SeaLight` works the light out for each corner: sky at a low angle, the sun's road, light through a crest, cloud shadows. No extra triangles and no extra lights.
- Shallow water and the reefs keep their own turquoise: there the mirrored sky and sun are mostly left out (`Config.Light.Clear`). Coral heads: `Config.Reef`.
- Under the sun lies a broken path of light (`Config.Light.Path`), pale mist in far troughs (`Mist`). Being lit like the rest of the water, the path can't be brighter than the hour allows. If it is too dim in Studio at sunset, the next step is a thin glowing sheet of its own.
- Ripples and foam are pictures that lie on the sea, not on the grid: at each jump of the grid their corners move on by as much (`slidePicture`). Before this check the pattern would have hopped every 51 studs. From the third ring on they double in size, because painted pictures get no smaller copies for far away and would glitter.
- Foam is a mesh with a picture and painted transparency, without a `SurfaceAppearance`: that one ignores painted transparency, by other developers' measurements. To be seen in Studio.
- Each flat piece carries one `Texture` of long swell lines, about 830 in the whole world, all the same picture.
- A bow throws water from two pooled emitters, for 1 ship on Lowest and 4 on High, within 500 studs.

**Work per frame, counted offline** (one core of a cloud machine, waves and light together, 60 fps): about 0.2 ms on Lowest and 0.9 to 1.6 ms on High, clear water included, of which the light is about 0.2 ms at most. A player's machine will differ; sending the corners to the engine comes on top and is only known in Studio.

**Aboard at Hearthholm's wharf** (Jan 1, the whole client step on High in the stand-in with native vectors): 5.1 ms before, 2.1 to 2.5 ms now with one ship at (-5983, 5214), 5.5 to 2.7 ms with three; values handed to the engine 14,500 to 5,800 a frame. Sailing, a jump of the grid took 25 to 37 ms and now 7 to 17. The surface itself is the same to the last digit. What did it: parts by ring and direction, only what the eye sees moves (`Look.Show`, `Look.Sectors`), the next stand of the grid is made ready ahead (`SeaSurface.ahead`, `shift`), collars read the drawn water. A diver 20 studs under at the Drowned Street: 2.8 ms, with `Diver` set 0.9 to 1.5 ms, next to nothing when deeper than they can see. To be confirmed in the game.

## Triangles

| | Lowest (0) | 1 | 2 | High (3) |
|---|---|---|---|---|
| Waves | 2,176 | 4,800 | 8,448 | 13,120 |
| Foam on them | 512 | 2,064 | 5,248 | 8,160 |
| Foam round stones and hulls, at most | 448 | 896 | 1,344 | 1,792 |
| Flat pieces, whole world | 9,936 | 9,936 | 9,936 | 9,936 |
| **All of it, also behind the camera** | **13,072** | **17,696** | **24,976** | **33,008** |

From Brewham looking east about 335 flat pieces are in view: 4,000 triangles. The waves around the camera are worked out there too, but lie under the land.

The horizon is the same on every quality level, so nobody sees further by turning the quality down.

## One water everywhere (Jan 1 2027)
- The Sunless Sea (81.8 million square studs of engine water), Siren's End's harbour and the plates at the River of Wine's mouth are this sea now. Rivers, lakes and ponds keep the engine's water (about 1.13 million surface cells).
- Below the continent lie two more bodies of the same water (`Sea.under`, `Sea.core`): no tide, waves of 1.2 studs at most, all south. The same meshes go over to whichever water the camera is in, so nothing is drawn or worked out twice.
- Counted offline, script time in a slow interpreter: a frame below costs about half of one above (5.1 against 11.0 ms on High, 0.6 against 1.6 on Lowest). In the game these numbers are far smaller; only the ratio counts.
- The lamps' light on the water is the underground sea's `BelowAir`; the installer lifts it from 0.55 to 1.3 studs so that it lies on the waves.

- The lights of the cave's roof mirror in the water (`SeaMirror`, `SeaVault`): up to 44 lights at the best quality and 12 at the lowest, each a streak of eight soft flecks straight below its light, in one mesh of at most 2,112 triangles. They answer the roof 1.3 seconds late. The wide soft glows (`soft = true`) have no mesh: up to 48 of them are painted into the water's own colour, where the slope of each wave throws the line of sight back at them (`SeaConfig.Sheen`): broad bands with dark gaps that drift south. Both wait for `BelowRoof.lights` and `BelowRoof.glow`.

## What keeps working
- **Swimming:** Terrain no longer carries swimmers in the open sea, `SeaSwim` does. Rivers keep the engine's own swimming.
- **Horses:** `SeaFloat.horse` lifts them, `HorseGait` lets the legs paddle, both through `SeaFloat`.
- **Rivers and falls:** untouched, still `WaterSystem`. The sea now keeps its full height exactly where each river meets it. Before this check the sea would have sunk away up to 27 studs beside two mouths.
- **Mouth of the River of Wine:** the river's water ends 3.8 studs above the sea. The sea rises to it over 420 studs (slope 0.017 at most), inside the river's bed only. The wine runs out in one tongue that bends with the current, splits into threads and is gone after about 340 studs; a low line of foam and eddies marks where the two waters meet (`SeaConfig.Mouths`, `SeaField.stain`). The installer also sets the river's own colours in `WaterSystem` and `WineWater`, so that both sides match.
- **No memory for editable meshes:** the sea lies flat and dark and tries again every 5 seconds; collars, glints, mirror and coast shapes wait 30.
- **Edge of the Sunless Sea:** the tide fades out before it. Before this check there would have been a wall of water up to 14 studs high.
- **Harbours:** Siren's End and Hearthholm keep about two thirds of their depth at low tide.
- **Digging for plants, hunting, puddles and mist** ask the sea where water is (`install/patches.py`).

## To check in Studio, on a copy
1. `Stats.SceneTriangleCount` from (-6680, 165.5, -3135) looking east, before and after, High and Lowest.
2. Whether the engine still draws the flat pieces far away on the lowest graphics.
3. The joint from a hill and from the golden road, by day and at dusk.
4. Swimming and riding from the sea into a river and back, and at both harbours.
5. Water under Siren's End: does any of it show at low tide?
6. Frame time while sailing at full speed; phone.
7. Foam: is it lace with holes, does it fade out at its edge, does it sort rightly against the water?
8. The swell lines on the flat pieces: do they read as long swell and do they repeat too plainly from a hill?
9. Light at 7:00, 12:00, 16:00, 17:50, midnight and in a storm; too much or too little is `Config.Light` (`Sky`, `RoadWide`, `RoadCore`, `Through`).
10. Bow water at full sail and off a crest.
11. Sail or fly straight ahead and watch the ripples: they must not hop when the grid jumps.
12. Look up from below the surface.
13. The three steps of colour (`Config.Light.Steps`): soft but visible borders, no staircase of triangles along them close by; crests blue-green, troughs dark. Foam with clear edges, no grey haze (`Look.FoamFrom`, `FoamGain`).
14. Strokes of light (`SeaGlint`) at 17:50 and 16:00: pointed, lying on the water, in one line from you to the sun, no glow around them (Neon with the place's Bloom; else SmoothPlastic); fps with and without them (`Config.Glint.Count`).

15. Clear water: the ground, a hull and any part under the surface show through near the camera; no far wave shows through a near one; no gaps or doubled water at the edge of the clear part (256 studs); foam, spray and collars lie on top of it. If the order is wrong, change `Config.Clear.Drop`; if fps suffer, `Config.Clear.Rings` (0 rings are not allowed, 1 is the smallest).
16. Fps with the camera straight above the water, where the clear part fills the screen: the worst case, High and Lowest.

`sh test/start_test.sh <luau> <exported scripts>` starts the real client and server scripts in a strict stand-in for the engine: picture sizes, theme colours, scripts that arrive late, meshes that keep growing, the finds through a whole day of tides. Run it before every hand-over: the five faults of the first playtest (Dec 24) are all in it.
`sh test/run.sh <luau>` checks the height of the sea at every mouth, that flat sea lies everywhere, and the triangle count of the flat pieces.
