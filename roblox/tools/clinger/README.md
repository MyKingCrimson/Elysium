# clinger: the smallest mindflayer's movements, offline

- `run.py LUAU Clinger.json SCENE [check]` plays `src/shared/ClingerMotion.lua`. Scenes: `rest`, `skitter` (three of them), `notice`, `fight` (leap, hold, shaken off, unroll), `hold`, `climb`, `feed`, `letgo`, `cost`. `check` prints numbers instead of frames: largest turn a frame, how far a standing foot slides, how far a leg slides out from under the shell, and the radians the thrown ball rolls (`ROLLED` in `clinger.luau` must equal it, so the ball ends the right way up).
- `clip.py SCENE.json GEO.json`: what goes into the person or the floor, worst first. Legs and feelers grip, so they may go in by about their own thickness.
- Film: `MODEL=Clinger node ../keeper/geo.cjs MODEL_DIR GEO.json Body Rolled`, then `../keeper/film.cjs`. A scene may hold several creatures (`copies`); `show` says for each whether the rolled mesh shows and how large. `follow` keeps the camera with the person.
