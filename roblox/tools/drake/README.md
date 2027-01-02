# drake: the feral Drake, from the film to the game

He is one more kind on the creature base (`../creatures`). Source of the model and the film: project files, `creatures/dragons/opus-1/rig`.

- `run.py LUAU [fight | look | sides | map | bite | marks | alive | moments]` runs him offline on CombatServer, CreatureService and CreatureClient, with the installer's patches in place. `map` draws where each attack hurts, seen from above; `bite` whom the bite reaches, `marks` whether the snow shivers only where his tail comes down.
- `DRAKE_RIG=film folder DRAKE_OUT=folder python3 mkclips.py`, then `mkreach.py`, then `mklua.py`: the film's movements become DrakeClips, DrakeRig and DrakeReach. Then `run.py LUAU look > look.txt` and `check.py look.txt OUT/clips_ref.npz bones.json`: how far the game is from the film (under 1 stud at the farthest tip).
- `body.py MODEL OUT` writes the 27 FBX files and `Drake.json`; `build_body.py OUT/Drake.json` the installer `install/install_drake_body.lua`; `test_body.py LUAU` tests it.
- `look.py FOLDER OUT.jpg [PICTURES] [Mid | Far]` draws the very FBX files that go to Studio. Do it before every import: the first set had its pictures upside down (V counted from the other end), and `stills.py`, which draws the film's model, could not show it. `install/repair_drake_pictures.lua` mends the set that is in the playtest file, `test_repair.py LUAU` tests it.
- Installer of the scripts: `python3 roblox/loot/build_install.py --set drake`.

Order in Studio: the creature base (`install_creatures.lua`, `install_creature_life.lua`) is there already; import the FBX files, run `install_drake_body.lua`, then `install_drake.lua`; then the effects thread's breath installer (after the magic strikes): without it his breath wounds but is not seen. Spawn him from F2, NPCs tab.

The film comes in two halves, `a` and `b` (`.bin` every joint, `.npz` where he stands), with the walk (`wk.bin`) and the endless loop of the living tails (`lp.bin`): project files, `creatures/dragons/opus-1/rig/fight6/game-input`. `calm.py SET` takes the jumps out of the toes' first joints; run it on a film before `mkclips.py`.

`run.py LUAU alive` tests DrakeLiving, what he does between his blows by himself: nothing repeats, no joint too fast, the paws hold the ground. `run.py LUAU moments > M.txt` and `stills.py MODEL M.txt OUT LABEL W H SAMPLES [front / side / behind / near / face] [bare] [light]` draw it; `bare` leaves out head and upper neck, to see whether the body alone says what he wants.

His tail arches 13 to 18 studs high in the middle of both sweeps: whoever stands there is not touched, the snow does not shiver there, and he does not sweep at them.

Open: Green and Ochre don't lead yet; nothing has been measured in Studio.
