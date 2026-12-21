# animlab: the animations, offline

Runs the game's own animation modules in the Luau command line tool, so motion can be made,
measured and filmed without Studio. LUAU is a `luau` binary (github.com/luau-lang/luau, 0.6+).

- `bank.py LUAU [Moveset...]` makes the finished motion of every move (`combat/clipbank`). Run it after changing a moveset, then `node combat/build.js`.
- `flair.luau` holds what fighters do for show around a blow (poses, whole turns of the weapon). Edit it, then run `bank.py`.
- `audit.sh LUAU SRC OUT.tsv` measures all 182 moves; `compare.py OLD.tsv NEW.tsv` shows what changed. The first line must say that the server hits stayed the same.
- `run.py LUAU SRC scenes.luau SCENE WEAPON > x.json` records a scene (gait, walk, combo, react, ...); `feet.py x.json` measures sliding feet.
- `node render.cjs out.mp4 '{"files":["before.json","after.json"], ...}'` films scenes side by side (needs THREE_DIR, and MODELS from `models.luau`).

SRC is a `roblox` folder: a git worktree of an older commit gives the "before".
