# keeper: the FieldKeeper's movements, offline

- `run.py LUAU RIG.json SCENE [feeding seconds] > scene.json` plays `src/shared/KeeperMotion.lua` on a stock sleeper. RIG.json = FieldKeeper.json. Scenes: feed, hark, speak, fight, letgo, all, cost. `worst` in the output is the largest turn of a piece in one frame.
- `clip.py scene.json GEO.json` lists what goes into the sleeper, worst first.
- `node film.cjs OUT.mp4|OUT.jpg scene.json GEO.json '{...}'` films it (needs THREE_DIR). GEO.json: name -> { v: corners from the pivot, c: colours, i: triangles }.

Until the final model exists the preview uses a stand-in made from the model builder's surfaces.

Pieces that only this motion needs (each may be missing): `SwallowRight` / `SwallowLeft` (parent Trunk, two soft lumps in flesh colour, hidden inside the head at rest) and `LidUpper` / `LidLower` (parent Head, pivot at the middle of the eye, half open at rest; +X turn opens the upper one).
