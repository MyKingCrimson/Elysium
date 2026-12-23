# stooper: the Stooper's movements, offline

- `run.py LUAU RIG.json SCENE [seconds] [check]` plays `src/shared/StooperMotion.lua` over its three sleepers. Scenes: `feed`, `notice` (someone comes near), `fight` (one arm becomes the lash and strikes while the other holds, then the sickle, the grab, its posture breaks, all three again, takes them up), `letgo` (beaten), `walk`; `cost` measures one frame.
- With `check` it prints numbers instead of a scene: largest turns and jerks, whether feet, head and pads stay where they belong, and which limbs come closer than 0.15 studs to another limb or a sleeper (below 0 = through it).
- RIG.json: `CREATURE=stooper python3 ../keeper/hinges.py CREATURES_DIR Stooper.json RIG.json`. The film's mesh: `MODEL=Stooper node ../keeper/geo.cjs MODEL_DIR GEO.json Body Front`. Film it with `../keeper/film.cjs` and `"big":2`. Plates: `CREATURE=stooper python3 ../keeper/plates.py CREATURES_DIR SCENE.json STEP`, and again with `CREATURE=stooper.BROW_PLATES`.
- `lay.py OUT.lua` makes `src/shared/StooperFalls.lua`: how each sleeper goes down. The poses are keyed in it; it rests them on the floor, keeps what touches from sliding and arms and legs out of the body, and prints what it measured (under the floor, in the body, one sleeper in another, where each lies). Then every scene with `check` again: the legs walk around where they lie.
- `arms_data.py Stooper.json ../../src/shared/StooperArms.lua`: how each arm becomes its weapon. Run it again whenever the model's `fight` block changes.
- `arms.py SCENE.json GEO.json [STEP]`: how close the skin of an arm comes to the first leg and the head.
- When the model changes: hinges.py, geo.cjs, arms_data.py, every scene with `check`, both plate checks, then the film.
