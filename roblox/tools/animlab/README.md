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
- `run.py LUAU SRC scenes.luau duel WEAPON FOE_WEAPON "Light1:hit Light2:block Heavy:parry" [GAP]` records two fighters: each blow and what the other one does, with the game's hit-stop. Film it with `"cam":1` (the attacker's own camera) or `"cam":-1` (the defender's).
- `run.py LUAU SRC fights.luau WEAPON chain|heavy|crit|fail|poses Sword [check]` records the proposed styles, one per weapon (Dagger, Katana, Greatsword, Sword, Spear). A film only: the game reads none of it. `choreo.luau` turns fist, blade and foot goals into joints; its first lines list the fields. The first mark says MISSED when a blow does not touch (expected in `poses`, where the foe has been pushed away); `check` prints hands off the hilt and fast joints.
- Readable wind-ups: `BIG` in `fights.luau` holds the pose the defender has to read, one corner of the picture per blow; `sway` steps the attacker out beside the line (choreo.luau), `early` lets the pose of an opening blow stand sooner. Judge them with the defender's camera (`cam:-1`), never from the side alone.
- Free hand of one-handed weapons: it has weight (`Choreo:hang`, numbers in `SOFT`): a soft spring draws it, so it trails the body, swings past and settles. `FREE` in `fights.luau` only says where it would like to be, few and small; no row = the arm of the poses. `asis` with `--warm` keeps the recorded body and works out only this arm (seconds). Judge it frame by frame, attacker alone from the left (`alone:1, az:-50`).
- `c.unwind` (sword so far): the body turns in order, hips first, then chest, arm, blade last, instead of all in the same two frames. `LEAD` in `choreo.luau` = frames each part starts before the hit, `THROUGH` = frames it flows on after it. Longer leads move the first contact: check it with the film scripts.
- `fights.luau ... --warm x.json` goes on from the arms of an earlier record (after a small change of a pose), `legs` as the fourth argument solves legs and trunk only (a second instead of minutes), `polish` with `--warm` only takes out trembling and contact.
- The frames of those blows (pause, cut, recovery) and the width of their hitbox come from `combat/HitboxData.lua`; the records carry the server's box of every contact frame. Scene `spam`: a light spammer lands the first string, is parried at the blow after the pause and struck back. A blow with `link = true` runs on from the one before without going back to the guard. Film options: `strip` draws the chain as a time line with the pause in gold, `boxes` draws the hitbox and the body it is measured against, `parry` marks the frames in which a parry catches the blow, `fps` + `outfps` slow a film down.
- `limb_test.py LUAU` runs the rules of limb wounds (`LimbData`, `LimbService`): who can be wounded by what, how often, what it costs, when it closes.
- `spam_test.py LUAU [Weapon ...]` clicks as fast as a finger can, dashes, feints, swaps and starts again on the real server code, and fails when a light blow of any weapon comes sooner than `HitboxData.Strings` allows. `answers` lets a defender hold the guard and press at every moment against each blow. `strings_table.py OUTDIR` draws the table of all weapons.
- `spike.py x.json` lists single frames in which a joint jerks there and back.
- `leap.py x.json` lists arms that get somewhere in a single frame between two blows.
- `belt` keys in a move of `fights.luau` turn and lift the scabbard with the left hand: `{ frame, hilt to the right, hilt up, right, up, forward }`.
- Extra film options: `track` lets the defender's camera turn with an attacker who leaves its middle, `alone` hides the defender, `ahead` shifts the side camera, `holds` prints "held pause", `names`/`namesize` label stills, `nomarks` and `markrow` place the move names.
- A move may name `pause` (frames the wind-up pose is held before the blow) and `rest` (frames the finished pose stays); without them it moves as it always did.
- `node render.cjs out.mp4 '{"files":["before.json","after.json"], ...}'` films scenes side by side (needs THREE_DIR, and MODELS from `models.luau`). `reach` (studs of blade) draws the arc of the blade, `swing` only while the blow is on its way.

SRC is a `roblox` folder: a git worktree of an older commit gives the "before".
