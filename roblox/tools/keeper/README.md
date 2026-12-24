# keeper: the FieldKeeper's movements, offline

- `run.py LUAU RIG.json SCENE [feeding seconds] > scene.json` plays `src/shared/KeeperMotion.lua` on a stock sleeper. RIG.json comes from `hinges.py`. Scenes: feed, hark, speak, fight, letgo, all, cost, jerk; a third number = pictures a second (240 played at 60 is slow motion). `reach` prints the arms as the server counts them, `hits` whom each attack strikes and how far drawn and counted arms differ, `client` runs `KeeperClient` itself on stand-in bodies (`client_test.luau`), `server` runs `CombatServer` itself with a Keeper in it (`server_test.luau`): reach, block, parry, dodge, armour, hunting, 0 health, cost of eight. `worst` in the output is the largest turn of a piece in one frame.
- `run.py LUAU RIG.json crawl SCENE [check]` plays `src/shared/KeeperCrawl.lua` (without a sleeper, `crawl.luau`): rest, crawl, turn, notice, fight, flow (the three attacks one out of the other), cost; `check` prints the largest turns and how far a standing foot slips. `ground.py SCENE.json GEO.json`: how near each part comes to the ground.
- `rig.py RIG.json "source" [Clinger] > src/shared/KeeperRig.lua` makes the piece table for the game. Rerun it, then `hits`, `client` and `server`, whenever the model changes, and rebuild the installers (`loot/build_install.py --set keeper`, `combat/build.js`).
- `clip.py scene.json GEO.json` lists what goes into the sleeper, worst first.
- `node film.cjs OUT.mp4|OUT.jpg scene.json GEO.json '{...}'` films it (needs THREE_DIR, and MODEL_DIR = the folder with the model's FBX files and maps).
- `node geo.cjs MODEL_DIR GEO.json [Body Head]` reads the skinned meshes (or BodyMid HeadMid, BodyFar HeadFar): GEO.json for `film.cjs`, `clip.py`, `arms.py` and `collar.py`.
- `hinges.py CREATURES_DIR FieldKeeper.json RIG.json` adds the axis each plate opens about. CREATURES_DIR = `roblox/models/creatures` of the models work.
- `plates.py CREATURES_DIR SCENE.json [STEP]`: does a plate cut another? `gaps.py CREATURES_DIR SCENE.json [STEP]`: does a plate stand so far open that you see inside? Both fail above their LIMIT.
- `collar.py SCENE.json GEO.json`: does the sleeper's head show through the folds? `arms.py SCENE.json GEO.json`: do the long arms go through its own head or trunk?

When the model changes: geo.cjs, hinges.py, rig.py, all scenes, the four checks, `hits`, `client` and `server`, then the installers.

Bones that only this motion needs (each may be missing): the skin bones `Swell7`..`Swell2` + `Right` / `Left` / `Under` in Crown, Neck and Trunk (the swallow).

The head: `parts.py` writes what stands in the JSON under `eyes` and `head` onto the pieces it belongs to (eyes and lights for `EyeCluster`, `shut` for the folds, `axis` and `open` for the two halves). `run.py`, `rig.py` and the run.py of the other castes read their model through it. The lights only show in a film with `"shines":["Head"]` (other castes: model and mesh, `"StooperFront"`).
- Film options for large scenes: `ceiling` (height of a rock roof), `shines` (meshes that glow through their emissive map as much as the scene says), `shineBy` (how strongly). `plates.py` takes `GROUP=n` for the nth model of a scene.
