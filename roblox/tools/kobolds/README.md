# kobolds: the six kobolds, from the film to the game

Six more kinds on the creature base (`../creatures`), all with the mind `Hunter`. Models, films and the scripts that made them: project files, `creatures/kobolds/code` (`rig/models`, `rig/clips` are MODELS below; `die.py` makes the falls).

- `run.py LUAU alive` tests KoboldLiving, what they do over their clips; `../creatures/still.py` draws a moment of it.
- `run.py LUAU [fight | crowd | look]` runs them offline on CombatServer, CreatureService and CreatureClient with the installer's patches in place. `check.py LOOK.txt MODELS`: how far the game's poses are from the film's (under 0.1 stud at the tip of the tail).
- `mkclips.py MODELS` writes KoboldRig, KoboldClips, KoboldText<Kobold> and KoboldReach.
- `body.py MODELS OUT` writes the 23 FBX files and `Kobolds.json`; `build_body.py OUT/Kobolds.json` the installer `install/install_kobold_bodies.lua`; `test_body.py LUAU` tests it; `look.py MODELS OUT PAGE.jpg` draws near, mid and far side by side.
- Installer of the scripts: `python3 roblox/loot/build_install.py --set kobolds`.

Order in Studio (creature base installed): import the FBX files, run `install_kobold_bodies.lua`, then `install_kobolds.lua`. Spawn them from F2, NPCs tab (each hostile and calm). Before or after the Drake makes no difference.

The film counts texture rows from the top and Blender from the bottom: `body.py` turns V over. Nothing has been measured in Studio yet.

## Their home (Coal Cave, Old Workings)
`python3 home.py LUAU` runs KoboldHome, KoboldMind and KoboldDen on the creature base, with the gallery's real way laid flat (no walls: the test measures how far from the middle each one gets, how wide the way past them stays, and how far their hands are from what they hold). Installer: `python3 roblox/loot/build_install.py --set kobold-home`.

`python3 nest.py COALCAVE.glb OUT.glb` builds the seven shapes of their corner for the spots in `KoboldDen.CFG.Corner`, prints their places (they go into CORNER of KoboldHome) and writes `install/install_kobold_corner.lua`. Change a spot, run it again.

In Studio, after `install_kobolds` and the mines: import `KoboldCorner.glb`, run `install_kobold_corner.lua` (it says so if the importer turned or scaled it in a way it does not understand), then `install_kobold_home.lua`. F2, Entities: "Kobold home ...". Look at: hands on the sack, nobody stuck, frames at the corner.

Left free for the mines: the foot of the stair and 30 studs before the Needle Lake doorway (the way begins at 14), twelve studs round the lift (it ends at 74).
