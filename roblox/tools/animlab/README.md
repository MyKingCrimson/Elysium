# animlab: the animations, offline

Runs the game's own animation modules in the Luau command line tool, so motion can be made,
measured and filmed without Studio. LUAU is a `luau` binary (github.com/luau-lang/luau, 0.6+).

- `bank.py LUAU [Moveset...]` makes the finished motion of every move (`combat/clipbank`). Run it after changing a moveset, then `node combat/build.js`.
- `bank.py LUAU --adept` and `--master` make the versions for higher weapon levels; `master.luau` says what they do and holds the techniques (key poses, steps, scabbard, free hand) of the great moves.
- `moves_bake.py LUAU ROBLOX_DIR [move ...]` makes the dashes and parkour moves (`src/shared/MoveBank.lua`) from the keys in `moveplan.luau`: feet and hands are solved onto the ground, the wall and the edge, weapons kept clear. Scenes `dashes` and `traverse` in `scenes.luau` show them. The installers must be rebuilt after it.
- `stances.py LUAU` clears the arms of the guards (`combat/StancePoses.lua`). Order after a stance change: stances, `bank.py`, then `--adept` and `--master` (they are built on the beginner's clips).
- `unclip.luau` keeps arms, shields and weapons out of the body, the left hand on the hilt and the point of a stab on its line. `techniques.luau` holds the great moves of the weapons that are not in `master.luau`.
- `run.py LUAU SRC moves.luau WEAPON GRADE [FIST_STYLE] > x.json` records every move of a weapon. On those records: `clip.py` (`clip.py MODELS.json x.json -t 0.25 -v`: what passes through what) and `aim.py x.json` (is the edge first in a cut, the point first in a stab).
- `audit.sh LUAU SRC OUT.tsv [GRADE]` measures all 182 moves; `compare.py OLD.tsv NEW.tsv` shows what changed. The first line must say that the server hits stayed the same.
- `run.py LUAU SRC follow.luau GRADE` prints how many degrees each shown weapon is off the path it hits along, worst first.
- `touch.py LUAU` tests where your own blow stops on your own screen (TouchGuess), for every weapon and move at three pings.
- `run.py LUAU SRC scenes.luau SCENE WEAPON > x.json` records a scene (gait, walk, combo, react, ...); `feet.py x.json` measures sliding feet.
- `node render.cjs out.mp4 '{"files":["before.json","after.json"], ...}'` films scenes side by side (needs THREE_DIR, and MODELS from `models.luau`).
- `run.py LUAU SRC travelcam.luau` walks the roaming camera through a made-up trip; `room.luau` puts the fight view beside walls, in a passage and under a low ceiling.
- `run.py LUAU SRC evenrun.luau` sprints over folded ground with the engine's whole physics steps and a wobbling clock: in how many pictures body and view jump, bare and with TravelCam's `steady`.
- `run.py LUAU SRC deckwalk.luau` walks a sailor over a heeling ship (needs the sailing branch's ship modules, see its header), `aboard.luau` holds the ship under them; `slip.luau` (with `water.py`) checks the slide rule as the game asks it: rail, cabin, bracing, posts, the switch; `holds.py` reads the rails and shrouds for `DeckStand.HOLDS` from the ship models.
- `run.py LUAU SRC shore.luau` = swim, climb out, run, flat dive (needs the diving modules): the reference for how DiveClient uses `WaterEdge`; `climbout.luau` is the climb alone, `bay.luau` places it in the bay for the film.

SRC is a `roblox` folder: a git worktree of an older commit gives the "before".
