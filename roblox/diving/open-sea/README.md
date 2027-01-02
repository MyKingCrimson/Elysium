# The open sea: ground and life wherever you go in

- `../DiveGround.lua`: the land (`y`) and what stands on it (`scene`, `strewn`). Pure: the same square holds the same things for everybody. `Sea.bed` is never changed.
- `surf.py`: surfaces. `S(name, colour, ...)` wears one of the land's own painted surfaces (ids: project folder world-surfaces/shared/IDS.md), laid by box projection in the piece's own axes, times corner colour, as Roblox does it. `rich()` paints what the land has no picture for (coral, rust, clay, bone).
- `sand.py OUTDIR`: paints the three ground pictures sand, silt, grit (colour and normal).
- `kit.py`: the pieces (`python3 kit.py OUT.png [names]`). Budget: about 10,000 triangles for the largest.
- `spot.py X Z`: what the game's own code puts at a spot (needs the sea's shared modules in SEA and luau in LUAU).
- `scout.py KIND REGION [n] [back]`: where a kind stands in a region, with a viewpoint for `view.py`.
- `view.py OUT.jpg X Z YAW DEPTH [scale] [beast:...] [ship:...]`: a diver's view. A DEPTH under 30 is studs over the ground. `ALONE=1` leaves the stand-in diver out. Ground, pieces and places are the game's; the animal and the moored hull are placed by hand.
