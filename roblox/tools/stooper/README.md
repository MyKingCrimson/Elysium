# stooper: the Stooper's movements, offline

- `run.py LUAU RIG.json SCENE [seconds]` plays `src/shared/StooperMotion.lua` over its three sleepers. Scenes: `feed`, `notice` (someone comes near), `check` (largest turns and jerks; whether feet, head and pads stay where they are), `cost`.
- RIG.json: `CREATURE=stooper python3 ../keeper/hinges.py CREATURES_DIR Stooper.json RIG.json`. The film's mesh: `MODEL=Stooper node ../keeper/geo.cjs MODEL_DIR GEO.json Body Front`. Film it with `../keeper/film.cjs` and `"big":2`.
- Each outer sleeper is turned to face the pad on its brow; the sign of `seats.turn` in Stooper.json (Dec 23) is the other way round.
