# keeper: the FieldKeeper's movements, offline

- `run.py LUAU RIG.json SCENE [feeding seconds] > scene.json` plays `src/shared/KeeperMotion.lua` on a stock sleeper. RIG.json = FieldKeeper.json. Scenes: feed, hark, speak, fight, letgo, all, cost. `reach` prints the arms as the server counts them, `hits` whom each attack strikes and how far drawn and counted arms differ, `client` runs `KeeperClient` itself on stand-in bodies (`client_test.luau`). `worst` in the output is the largest turn of a piece in one frame.
- `rig.py RIG.json "source" > src/shared/KeeperRig.lua` makes the piece table for the game. Rerun it, then `hits` and `client`, whenever the model changes, and rebuild the installers (`loot/build_install.py --set keeper`, `combat/build.js`).
- `clip.py scene.json GEO.json` lists what goes into the sleeper, worst first.
- `node film.cjs OUT.mp4|OUT.jpg scene.json GEO.json '{...}'` films it (needs THREE_DIR, and MODEL_DIR = the folder with the model's FBX files and maps).
- `node geo.cjs MODEL_DIR GEO.json RIG.json` reads the real model: GEO.json for `film.cjs` and `clip.py`, RIG.json (pieces and skin bones) for `run.py` and `rig.py`.

Pieces that only this motion needs (each may be missing): the skin bones `Swell7`..`Swell2` + `Right` / `Left` / `Under` in Crown, Neck and Trunk (the swallow; the same bones on both sides of a seam), and `LidUpper` / `LidLower` (parent Head, pivot at the middle of the eye, mostly open at rest; +X turn opens the upper one).
