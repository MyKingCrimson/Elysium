# The strict stand-in: the whole game played offline

Starts every script of a saved place (after the installers) in a small engine written in Luau: server, one player and that player's client, with a simulated clock. It refuses what Roblox refuses, with Roblox's own kind of message, so a fault shows here instead of in a Studio turn. It found the crew's `BulkMoveTo` fault again with the old file, and the hunt's missing prints before anybody had run them.

## What it refuses
- `BulkMoveTo` with something that is no BasePart, lists of unequal length, holes in a list, no CFrame.
- Unknown properties, methods, classes and enum items (table made from the published types, plugin-only ones cannot be written), read-only properties, wrong types in an assignment, wrong arguments to Vector3, CFrame and the rest.
- Mixed or unsafe tables over a remote, tables a data store cannot keep, EditableMesh ids that do not exist.
- It notes: numbers that are none (NaN), errors a `pcall` swallowed, `WaitForChild` that waits for ever, scripts that hold a frame for long, globals that do not exist.

## Run it
```
python3 make_api.py <@rbxts/types>/include WORK/api.luau                 # once: npm pack @rbxts/types
python3 -I make_tree.py place.rbxl OUT/final WORK/api.luau WORK/tree.luau  # after installers_dry.py --out OUT
python3 make_extras.py WORK/extras.luau 4-01_install_amaria_bodies.lua 4-08_install_drake_body.lua
LUAU=luau ./run.sh WORK play_all.luau "" "" "^creature:"                  # F2 menu: a pattern, "misc", or everything
LUAU=luau ./run.sh WORK play_ships.luau "" "" late                        # "late": figures arrive piece by piece
LUAU=luau ./run.sh WORK play_homes.luau "" "" kobolds                     # or amaria, drake, hunt, cloak
```
One round takes one to five minutes on one core; run several side by side. Read `ERROR`, `NAN` and `CAUGHT` first, then `COVER`: functions that never ran are not tested.

## Write a round for your own system
`local P = require("./player")`, then `P.start()`. `P.admin(...)` asks the F2 menu, `P.tap("F")` presses a key, `P.click("text")` a button, `P.go(v)` moves the player, `P.E.play(seconds)` lets time pass, `P.E.report()` prints what was refused, `P.E.unused("Name")` what never ran. `P.E.late(seconds, pattern)` takes meshes, pictures and bones out of the shared storage and hands them back bit by bit, as they come to a player's machine.

## What it cannot tell
No drawing, pictures or sound. Hardly any physics: a Humanoid walks where it is sent and AlignOrientation turns, nothing falls and nothing collides. The ground is flat at height 0 (`E.deep` is a mine's floor). The built world is left out, so places without a marker stay empty. One player. `GAP` lines name calls that answer nothing real: an error near one may be the stand-in's own.

## Rule it taught
Never read the parts of a model by their place in `GetDescendants()`. On a player's machine what hangs in a part arrives later and moves every place behind it. Give each part an attribute and read that.
