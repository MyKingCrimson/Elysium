# creatures: the creatures of CreatureData, offline

- `run.py LUAU [clinger | large | sides | crowd]` runs CombatServer, CreatureService and CreatureClient together on stand-ins for the engine (`../animlab/engine.luau`): they notice, hunt, use every attack, wound, are blocked, parried, dodged, struck from all sides, die, and nothing is left; what a player sees never jumps. Without a name: all four parts at once, 15 seconds.
- `reach.py LUAU > ../../src/server/CreatureReach.lua` works out where the striking parts of the large ones are. Run it again whenever a motion or a rig changes, then `run.py`. `reach.py LUAU look` prints where their joints are as they fight (for `bodies` in CreatureData).
- Installer: `python3 roblox/loot/build_install.py --set creatures` (after `install_creatures.lua` and `install_keeper.lua`).
- `moray.py LUAU SCENE > scene.json` plays `MorayMotion` (rest, strike, up, behind, lamp, all; `check` prints the sharpest bend, the worst jerk and how far the mouth misses, over many aims). Film it with `../keeper/film.cjs`.
