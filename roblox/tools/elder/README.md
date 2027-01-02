# elder: the Elder Mind's movements, offline

- `python3 ../keeper/hinges.py` with `CREATURE=elder_walker` writes the walking rig from `ElderWalker.json`. The resting form needs no more than `ElderRest.json`.
- `shelling.py ElderRest.json` writes `src/shared/ElderShelling.lua` (the closing steps). Run it again when the resting model changes.
- `run.py LUAU ElderRest.json ElderWalkerRIG.json SCENE [from to step]` plays both forms and prints frames for the film. Scenes: `rest`, `shell`, `hatch`, `still`, `walk`, `fight`, `hunt` (one shot: stalks, bursts forward, four lances, steps round its prey, stamps); `cost` prints the time a frame takes.
- `SCENE check` prints numbers instead: largest turn a frame, standing feet that slide or hang, the deepest point under the ground. In `hatch` the forelegs count as standing while they are lifted over the rim; that is meant.
- Plates: `CREATURE=elder_walker GROUP=1 python3 ../keeper/plates.py CREATURES_DIR SCENE.json` (`GROUP`: which of the scene's models, from 0).
- Film: `../keeper/film.cjs` with both geometries, comma between. For `hunt`: `prey` (0 to 1) keeps the picture between the creature and whoever it hunts, `side` is the camera's angle to the line between them, `trail` draws the path of a part, `afterIn` says which model the camera follows. `ceiling` is the height of the rock above; `shines` names the meshes that glow by `state.shine`.
