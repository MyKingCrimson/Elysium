# animlab: the animations, offline

Runs the game's own animation modules in the Luau command line tool, so motion can be made,
measured and filmed without Studio. LUAU is a `luau` binary (github.com/luau-lang/luau, 0.6+).

- `bank.py LUAU [Moveset...]` makes the finished motion of every move (`combat/clipbank`). Run it after changing a moveset, then `node combat/build.js`.
- `bank.py LUAU --adept` and `--master` make the versions for higher weapon levels; `master.luau` says what they do and holds the techniques (key poses, steps, scabbard, free hand) of the great moves.
- `audit.sh LUAU SRC OUT.tsv [GRADE]` measures all 182 moves; `compare.py OLD.tsv NEW.tsv` shows what changed. The first line must say that the server hits stayed the same.
- `run.py LUAU SRC scenes.luau SCENE WEAPON > x.json` records a scene (gait, walk, combo, react, ...); `feet.py x.json` measures sliding feet.
- `node render.cjs out.mp4 '{"files":["before.json","after.json"], ...}'` films scenes side by side (needs THREE_DIR, and MODELS from `models.luau`).

SRC is a `roblox` folder: a git worktree of an older commit gives the "before".
