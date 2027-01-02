# Step 2b: the new grass (meadow to the horizon, round 1)

No import and no full screen needed. The base is a copy of the real game (main save of 12:21) with "playtest" in its file name; the scripts stop in any other file.

| File (in this folder) | Bytes | What it does |
|---|---|---|
| `2b-install-grass.lua` | 198,331 | builds 33 blade models from the ids already uploaded for the look-test copy, then sets seven scripts |
| `2b-models-only.lua` | 5,726 | short version: the models and the one line in the look, for when one installer already carries the seven scripts over |
| `2b-undo-grass.lua` | 1,208 | puts the old grass back |

## Order
Look (step 0) first, then sky (step 2), then this. Strikes (step 4) may go in before or after: they find `ReplicatedStorage.WorldTouch` by themselves.
If the look is installed again later, run this script again: the look's repaint has to leave the blades alone, and this script takes care of that. Running it twice does no harm.

## Install
Stop Play. Run the whole text of `2b-install-grass.lua` with `execute_luau` in Edit. It loads every model first and changes nothing if one is missing.

Expected answer:
`step 2b in: 33 models, GrassMeadow 18760, GrassMeadowMeshes 5050, GrassReactions 5108, GrassRings 22287, GrassSystem 115273, GrassTouch 16808, WorldTouch 8953; mist look: blades taken out of its repaint`

The end may also read "mist look: nothing to change" (fine) or "no mist look in this file" (then the look is not in yet: install it and run this again).

If the seven scripts are carried over from the look-test save by one joint installer, run `2b-models-only.lua` instead, after it. The answer must show the same seven sizes and never "MISSING". The undo script stops by itself in that case, because the scripts have no backup; the quick way back below always works.

## What it touches
- New: folder `ReplicatedStorage.GrassMeadowParts` (33 MeshParts), modules WorldTouch, GrassMeadowMeshes, GrassMeadow, GrassRings, GrassTouch.
- Replaced: GrassSystem, GrassReactions. One line shorter: MistAweExtra (part of the look).
- Backup: `ServerStorage.GrassBefore2b`.
- Nothing in workspace. Apart from that one `Lean` folder, `workspace.ClientGrass` is made while playing: never copy it. Never copy `zGrassProbe` or `GrassProbe` (test tools).

## Two-minute check (Play, graphics on High)
1. Stand in open grass by day: green matt blades to the horizon, no white blades, no bare ring round you.
2. Swing the sword once in tall grass: the blades bend away and sway back in about half a second. No bare patch.
3. Graphics to Lowest, wait five seconds, back to High: the grass comes back both times.
4. Hearthholm at night: grass dark green but not black, none through the bedrolls.
5. No red errors that name Grass or WorldTouch. Stop Play and save.

## If the frame rate drops
1. First, thinner grass on High (6,560 parts instead of 8,898). To try it, in Play on the client: `workspace.ClientGrass:SetAttribute("Lean", true)`. To keep it, in Edit: `local f = Instance.new("Folder") f.Name = "ClientGrass" f:SetAttribute("Lean", true) f.Parent = workspace` (the grass uses that folder when it finds it; this way of keeping it was read in the code, not tried).
2. Old grass back, quick: rename `ReplicatedStorage.GrassMeadowParts` to anything else, then start Play.
3. Old grass back, fully: run `2b-undo-grass.lua` in Edit. It works after the full install script; after the short one it stops without a change.

## Checked and not checked
- Checked in Studio, in the look-test copy: these same seven scripts and models ran at 60 fps on High and Lowest, with nine fighters nearby (their swings were not counted).
- Checked in Studio: loading three of the 33 models by id gives the right shapes.
- Checked outside Studio, on a stand-in: installing, installing twice, refusing a wrong file, refusing during Play, stopping without a change when a model is wrong, and undoing.
- Not checked: this installer as a whole in Studio, the grass on the main save of 12:21, real sword strikes, horses, creatures, two players, a phone.

## Not now
Round 2 (thinner ears, solid scorch marks, denser lawns) needs a new model import and has never been in Studio. Leave it out of the playtest.
