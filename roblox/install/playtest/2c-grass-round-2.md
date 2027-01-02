**REPLACED by step 2d (`2d-grass.md`), which contains this. Do not install 2c.**

# Step 2c: round 2 of the grass (for LATER, after the user's playtest)

Goes on top of step 2b, in the playtest file or a copy of it with "playtest" in the name. Not for the real game. Nobody runs it while the user is playing.

| File (in this folder) | Bytes | What it does |
|---|---|---|
| `2c-install-grass-round-2.lua` | 18,355 | five grass scripts from round 1 to round 2, and the new models if they have been imported |
| `2c-undo-grass-round-2.lua` | 1,120 | back to the grass of step 2b, models too |

## Two ways, same script
Stop Play, save under a new name, run the whole text with `execute_luau` in Edit.

**A. Without an import (one step).** The models stay as they are. New: solid dark soil under burns, short blades where bright bare patches were, distance fading paler into the mist, shorter lawns, and grass to 320 studs on Lowest instead of a visible line at 96.
Answer: `step 2c in, scripts only, models of round 1 kept: GrassMeadow 19366, GrassRings 22564, GrassSystem 115400, GrassTouch 21002`

**B. With the new models (import first, needs full screen).** Import `roblox/assets/grass_meadow.fbx` (639,532 bytes, on the PC in `studio-drop\grass\`) into Workspace, then run the script. Also new: thin ragged seed heads, yellow flower spikes as columns, poppies on visible stems, denser lawns. It clears the import out of Workspace by itself.
Answer: `step 2c in, with 33 new models: GrassMeadow 19366, GrassMeadowMeshes 5049, GrassRings 22564, GrassSystem 115400, GrassTouch 21002`

A first and B later works: import and run the same script again.

It answers "stopped, nothing changed: ..." when step 2b is missing, a script is neither round 1 nor round 2, the import is incomplete, or the old fbx was imported.

## Fits the playtest's order
No other step changes these five scripts, so it can go in after sea, strikes and diving. Afterwards, `2b-install-grass.lua` would bring round 1 back, and `2b-models-only.lua` would mix the two rounds. If either happened, run `2c-undo-grass-round-2.lua` and then 2c again.
The look in the playtest does not darken the ground yet, so the lawn brightness stays 1.8. If the style thread's darker ground goes in, the grass thread retunes it.

## Two-minute check (Play)
1. High, open grass by day: no bright bare patches, far edge fades into the mist.
2. One sword swing: blades bend and come back, no bare patch. One fire strike: a solid dark spot that fades.
3. Lowest: no line where the grass stops. Look at the frame rate here first: this level draws the most extra grass.
4. Hearthholm at night: lawn dark green, not black. No red errors that name Grass.

If the frame rate drops, run the undo script.

## Checked and not checked
- Outside Studio, on a stand-in: both ways, A then B, running twice, undo (every text exactly as before), and every refusal above.
- Outside Studio: the full grass test (fire, cuts, horses, crowds, travelling, all quality levels) on way A, 0 failed; way B passed the same test earlier today.
- Not checked: anything in Studio. Round 2 has never been seen in the game and its frame rate is not measured.
