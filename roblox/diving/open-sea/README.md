# The open sea: ground and life wherever you go in

- `../DiveGround.lua`: the land (`y`) and what stands on it (`scene`, `strewn`). Pure: the same square holds the same things for everybody. `Sea.bed` is never changed.
- `surf.py`: surfaces. `S(name, colour, ...)` wears one of the land's own painted surfaces (ids: project folder world-surfaces/shared/IDS.md), laid by box projection in the piece's own axes, times corner colour, as Roblox does it. `rich()` paints what the land has no picture for (coral, rust, clay, bone).
- `sand.py OUTDIR`: paints the three ground pictures sand, silt, grit (colour and normal). `sand.py OUTDIR two`: the second sand and silt, without lines, for a tile of 34 studs (not uploaded).
- `kit.py`: the pieces (`python3 kit.py OUT.png [names]`). Budget: about 10,000 triangles for the largest.
- `spot.py X Z`: what the game's own code puts at a spot (needs the sea's shared modules in SEA and luau in LUAU).
- `scout.py KIND REGION [n] [back]`: where a kind stands in a region, with a viewpoint for `view.py`.
- `view.py OUT.jpg X Z YAW DEPTH [scale] [beast:...] [ship:...]`: a diver's view. A DEPTH under 30 is studs over the ground. `ALONE=1` leaves the stand-in diver out. Ground, pieces and places are the game's; the animal and the moored hull are placed by hand.
- `raw.py OUT.npz X Z YAW DEPTH [scale]`: the same view without any water, with its distances. `water.py IN.npz OUT.jpg old|new`: lays the game's own water over it. For both: SURF = folder of surfaces, GROUND = studs a tile.
- `../small_step.py COMMIT OUT.lua "comment" Module...`: a small installer out of the difference to a commit, tried on the spot.
- `bake.py OUTDIR [names]`: packs the pieces into `Sea_1.glb` to `Sea_3.glb` (one picture a file) and writes `1-place-pieces.lua` from `place_pieces.lua.txt` (MODE check / place / undo, all or nothing).
- `packed.py DIR OUT.png [names]`: the packed models beside the drawn ones. `../offline-tests/pieces_test.py <luau> DIR`: the place script against a stand-in Studio.
- `keep_scripts.lua`: a copy of what the installer touches, to take this one step back.
- Steps in Studio: project folder diving/open-sea/import/IMPORT.md.
