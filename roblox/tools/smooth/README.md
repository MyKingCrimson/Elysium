# Smooth check: no stutters, no flickering layers

Run outside Studio, before you call work finished. A finding is a likely cause, not a measurement.

## 1. Scripts (needs only python3, takes seconds)

    git fetch origin claude/project-thread-120z4f
    git show origin/claude/project-thread-120z4f:roblox/tools/smooth/code_check.py > /tmp/code_check.py   # until it is in the default branch
    python3 /tmp/code_check.py roblox/<your folder>
    python3 /tmp/code_check.py --changed origin/claude/elysium-world-database-ysdxud    # only what your branch changed

- `FIX`: repair it. `LOOK`: read it and decide. The exit code is 1 while a `FIX` is left.
- Accept a finding on purpose with a comment on that line or the one above: `-- smooth: ok <reason>`.
- It follows calls inside one file, four deep. It does not see work passed to another module, so read those calls yourself.
- Tests, films, tools and installers are skipped; `--all` reads them too.

## 2. Places and models (needs `pip install numpy lz4 zstandard`, about half a minute)

    python3 roblox/tools/smooth/place_check.py "game.rbxl" --under Workspace.ElysiumMap.RemakeVillages --pairs pairs.csv

Lists layers that lie in one plane and look different, with their positions. It reads blocks and wedges. It does NOT see
MeshParts, terrain, decals, cylinders, or cloth on a body: look at those in Studio while the camera moves.

    python3 roblox/tools/smooth/layers_fix.py "game.rbxl" --under Workspace --out fix.lua
    python3 roblox/tools/smooth/tests/layers_test.py fix.lua luau

Pulls them apart by about 0.06 studs, scans again, and writes an installer with an undo. Always make it from the NEWEST
saved file: a part that has moved since is left alone.

## 3. Installers, before their Studio turn (needs the `luau` program, about a minute)

    python3 roblox/tools/smooth/installers_dry.py --place "<newest saved file>.rbxl" --out /tmp/after first.lua second.lua yours.lua

Runs them in order on the saved file's scripts and lists what is new, changed or gone. The result of each stands in `/tmp/after`; compare
the scripts you replace whole with the file's own: a repair made there since your copy is lost otherwise. Models are not in it, so an
installer that wants imported pieces says they are missing. Then
`python3 roblox/tools/smooth/require_loops.py /tmp/after/final`: modules that wait for each other while they load. In Studio: `TEST-ROUND.md`.

## 4. The whole game, played offline

`engine/README.md`: starts every script after the installers in a strict stand-in of the engine, with a player who spawns, fights, sails and kills through the F2 menu. It refuses what Roblox refuses (wrong types, unknown properties, `BulkMoveTo` with something that is no part). Run the round that touches your system before its Studio turn.

## 5. By hand

- Two layers: at least 0.06 studs apart, more for large ones seen from afar. One see-through layer over another: avoid it.
- Anything that switches with distance: two distances (far 420, back 370) or a fade, never one edge.
- Things that come and go: a pool. Many things at once: a few per frame.
- Every loop per frame: only over what is near the player.

Tests: `python3 roblox/tools/smooth/tests/check_test.py`.
`stream_out.lua` and `install_smooth_scripts.lua` are explained in `MEASURE.md`.

`repairs/`: small patches to other systems found while measuring. The owner of the system takes them over into its own source. `sea_jump.lua` = the sea catches up in slices after a camera jump.

- `asset_users.py <place.rbxl> <id> ...`: who uses an asset id that Studio cannot load. `repack.lua`: has Studio make a surface's own texture pack again.

## Models first, installers later

Most installers look for their imported models only in the workspace. When the imports of several threads go in first, park them with `park_imports.lua`: MODE "check", then "park" (workspace to ServerStorage, SET = one set or "all"), save, and in the later turn MODE "back" for one set just before its installer. Never put several imports together in one folder: the installers throw the emptied import away, and the folder would go with everything in it.
Weapons + camp, the trees, Arrendell and the two great ships find their models in ServerStorage by themselves.
