# The open sea: ground and life wherever you go in

- `../DiveGround.lua`: the land (`y`) and what stands on it (`scene`, `strewn`). Pure: the same square holds the same things for everybody. `Sea.bed` is never changed.
- `kit.py`: the thirty pieces (`python3 kit.py OUT.png [names]`), none over about 5,400 triangles.
- `spot.py X Z`: what the game's own code puts at a spot (needs the sea's shared modules in SEA and luau in LUAU).
- `view.py OUT.jpg X Z YAW DEPTH [scale] [beast:name:ahead:side:up:yaw] [ship:ahead:side:yaw]`: a diver's view of it. Ground, pieces and their places are the game's; the shoals, the animal and the moored hull are placed by hand.
