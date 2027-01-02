# boulder: the six boulder crabs, from the film to the game

Six kinds on the creature base (`../creatures`), mind `Boulder`. They sleep as rocks at six places, wake, walk into the sea and leave a pit. Models, film, pictures: project files, `creatures/rock-crabs/`. 1 unit of the film is 2 studs.

- `run.py LUAU MAP [life:<Site> | look | menu | cost | shots:<Site>:-1:30]` runs them offline on the real ground with the installer's patches in place. `life`: from waking to gone, how far feet slide or hang. `shots`: where every bone is, for pictures. `check.py`: the game's poses against the film's.
- `run.py LUAU MAP alive:<Site>` tests BoulderLiving: nothing stands still, neither feet nor a claw that is down slide.
- `claws.py` finds the lowest point of each claw for `BoulderData.Look.Claws` (from `shots` of the standing crabs).
- `shots` and `../creatures/still.py` draw it.
- `husk.py MODELS OUT turf.json` first: cuts the film's crust into uneven stones, says where they fall, adds the torn ring of earth. mkclips.py and body.py read OUT.
- `reach.py OUT` after every change of a movement: writes `src/server/BoulderReach.lua`, the unseen hitboxes of claws, stones and feet. `run.py ... hits:<Site>` checks them: they lie on what is drawn, whoever stands in one is hurt once, whoever stands beside it or dodges is not.
- `mkclips.py` writes BoulderRig, BoulderClips, BoulderText<Crab>. `sites.py` writes BoulderSites (roads that keep off houses, water, steep sides).
- `dig.py` (with `old.json`, the five old pits) writes `install/install_boulder_ground.lua`. Run it again when the ground at one of the places changes. `outline.json` is the foot of each rock, for the plants and stones round it. `test_ground.py LUAU MAP` tests the installer. It leaves alone, and names, a pit whose ground is not as it was.
- `body.py MODELS OUT` writes the 49 FBX files, `build_body.py` the installer `install/install_boulder_bodies.lua`, `test_body.py LUAU` tests it.
- Scripts: `boulder/patches.py`, `python3 roblox/loot/build_install.py --set boulder`.

Order in Studio (creature base installed): import the FBX files, `install_boulder_bodies.lua`, `install_boulder.lua`, `install_boulder_ground.lua`. Before or after the Drake and the kobolds makes no difference. Nothing has been run or measured in Studio yet.
