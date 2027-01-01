# amaria: the sixteen corrupted people, from the model to the game

Four wishes (to be known, to be seen, to have her back, to be held) in four stages each, on the creature base (`../creatures`), all with the mind `Hunter`. The Blender models they start from: project files, `amaria-corruption/corrupted/models` (`game/` is GAME below; the finished files are in `studio-turn/`).

- `motion.py`, `motion2.py`, `motion3.py`: the movements (stage 4 of each wish, then all stages); `poses.py`, `arms.py`, `through.py` are their helpers, `rigs.json` the skeletons.
- `mkclips.py` writes AmariaRig, AmariaClips, AmariaText<Wish><Stage> and AmariaReach (what strikes, out of the same movements).
- `AMARIA_GAME=GAME python3 pack.py PACK Known_1 ...` (the module bpy) writes the FBX files and one json per wish and stage; `pack_look.py` draws them. `build_body.py PACK` writes `install/install_amaria_bodies.lua`, `test_body.py LUAU` tests it.
- `run.py LUAU [fight | parry | strands | rest | crowd | look]` runs them offline on CombatServer, CreatureService and CreatureClient with the installer's patches in place. `PLACE=FOLDER` before it uses the scripts of a saved place (`tools/rbxl_scripts.py`) instead of the repo's: do that before every Studio turn. `check.py LOOK.txt`: how far the game's joints are from the movement's.
- Installer of the scripts: `python3 roblox/loot/build_install.py --set amaria`.

Order in Studio (creature base installed): import the FBX files, run `install_amaria_bodies.lua`, then `install_amaria.lua`. Spawn them from F2, NPCs tab (each hostile and calm). Before or after the kobolds, the boulder crab and the Drake makes no difference.

Rules for changing them: a coat always closes before the blow and never opens towards a player; the child of "to be known" is out of sight while it strikes and nothing ever touches it; no body is left lying; no straight raised arm; a strand of "to be seen" never goes into anybody, nor round them (`strands` tests it). Nothing has been measured in Studio yet.
