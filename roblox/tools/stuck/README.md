# Where does a player get stuck? (offline, from a saved .rbxl)

Reads the REAL collision shapes of the saved file (MeshPart.PhysicalConfigData: convex hulls and, for precise meshes, triangles; parts and wedges
are exact; terrain holds water only) and lets a body walk over all of it, in columns of half a stud.

1. `python3 scene.py file.rbxl` writes `scene.pkl` (every part of the workspace); `python3 terr.py file.rbxl` writes `terr.pkl` (water). Both beside each other.
2. `g++ -O3 -march=native -fopenmp -o <folder of scene.pkl>/walk walk.cpp`
3. `python3 sweep.py scene.pkl outdir [x0 z0 x1 z1]`: the land in tiles of 1,000 studs, one json per tile; a finished tile is skipped, so it goes on after a stop.
4. One region: `collide.py scene.pkl out.bin x0 z0 x1 z1 sx sy sz` (start point), `walk out.bin res.bin`, `spots.py scene.pkl out.bin res.bin picture.png <least square studs>`.
5. `at.py scene.pkl x z ...`: everything that stands over and under a point, solid or AIR.

The body (agreed with the movement thread): radius 0.9, free from 1.6 to 5.0 above the feet; walks a step of 1.2 on ground up to 60 degrees; pulls itself up to 6.4
onto a top flatter than 45 degrees within 2 studs; falls any height; swims. STUCK = reached, but no way back. VOID = no floor at all.
Not in it: climbing faces steeper than 45 degrees (up to 11 studs in the game). A shaft with one such face at least 2 wide and 2.5 studs of room is no fault.
"hang" 1.0 = the place is only a slope too steep to stand on: in the game one slides off, look at those last.
"cut" = it runs on over the tile's border even with the wider look: check by hand.

Repair and comparison (need numpy, scipy):
- `mend.py scene.pkl out.json x0 z0 x1 z1 sx sy sz [slots]`: lays unseen solid landings over openings, walks again, up to 3 rounds. `slots` = one turned piece per narrow gap between houses. Result goes into `roblox/safety/build_install.py`.
- `seen.py scene.pkl out.json x0 z0 x1 z1 kit.glb ...`: drawn stone a free body walks through. `solid.py` makes those meshes solid and shows what that closes off.
- Climbing of Jan 1: `PULL=300 ONLY=-6_2,-7_2 python3 sweep.py scene.pkl swc` (PULL above 20 = every steep face is climbed; ONLY = these tiles).
- `fit.py scene.pkl out.json kit.glb ...` (env PLACES=a,b): per place, drawn surface with nothing solid within 2 studs, and unseen solid surface with nothing drawn within 3.
Kits are the glb files the map was uploaded from; a glb import turns shapes half round.

## Holes in the ground
- `ground_raster.py`: every column of 4 studs over the whole land without anything solid above the sea, as a list of holes (about 50 s).
- `ground_holes.py scene.pkl holes.json out.json 9`: the missing triangles, from the corners round each hole. Mouths of mines and built places are left open.
- `build_ground.py ../../safety/install_ground.lua a.json b.json`: the installer (check / install / undo).

## Trying a map repair before Studio
- `try_repair.py vl scene_r.pkl <roblox/map/stuck-repairs>`: the map's data files put into the scene with the installers' own search rules; says what is not found. `g` gives the scene before it (`scene_b.pkl`).
- `reach.py -6 2`: where one could stand before and not now, and where no standing place is left at all. Then `sweep.py` on both.
- Jan 1 2027, commit c8cf42b8 (Vessina, Lumengard): 299 places in 27 town tiles, 13 with climbing, 6 with climbing and the repairs.
