# cradle: her movements, offline

- `python3 ../keeper/hinges.py` writes the rig from `Cradle.json`; `walks.py` adds the lines the crawlers follow and the pockets the brood comes out of.
- `run.py LUAU RIG.json Clinger.json SCENE [from to step]` plays `src/shared/CradleMotion.lua` and prints frames for the film. Scenes: `feed`, `near`, `fight`, `waves` (four falls that overlap, then the low swing, with somebody standing where they come down), `end`; `cost` prints the time a frame takes.
- `SCENE check` prints numbers instead: largest turn a frame, how far a feeler stretches, pads off their brow, and everything closer than 0.2 studs. A feeler that lies on the floor at her end may have a sleeper on it.
- `inside.py SCENE.json GEO.json [STEP]`: hood, body and unborn against the clear skin.
- Plates: `CREATURE=cradle python3 ../keeper/plates.py CREATURES_DIR SCENE.json`.
- Film: `../keeper/film.cjs` with the geometry of Cradle, CradleFeeler and Clinger, commas between; `torch` and `torchLight` place the warm light of a dark shot.

`rig.py WALKED.json CradleFeeler.json > ../../src/shared/CradleRig.lua` makes the game's list of her pieces; run `../creatures/reach.py` after it, and whenever a strike changes.
