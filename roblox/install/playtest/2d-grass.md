# Step 2d: grass where it belongs, and a smooth fast ride (REPLACES step 2c)

Answers the user's two playtest notes of Dec 24. Contains round 2 (2c) too. Goes on top of step 2b, only in a file with "playtest" in its name.

| File (in this folder) | Bytes | What it does |
|---|---|---|
| `2d-install-grass.lua` | 48,474 | changes five grass scripts, and adds the round 2 models if they were imported |
| `2d-undo-grass.lua` | 1,120 | back to the grass of step 2b |
| `grass-from-above.png` | | which land has grass in the playtest, and which will |

## Install
Stop Play, save under a new name, run the whole text with `execute_luau` in Edit. No import is needed.
Answer: `step 2d in, scripts only, models of round 1 kept: GrassMeadow 19366, GrassRings 28377, GrassSystem 122852, GrassTouch 21002`

With the round 2 `grass_meadow.fbx` (639,532 bytes) imported into Workspace first, or later and then this script again, the new models come along. Do NOT run 2c as well. If 2c is in, this script refuses: run `2c-undo-grass-round-2.lua` first. Running `2b-install-grass.lua` afterwards would bring the old grass back.

## What changes
- Woods: trees no longer count as a roof, so their floors grow grass.
- The new look's repaint hid all ground without a label: the new land, road verges, the timber river. Green now grows, brown and tan new land grows as earth and sand, grey rock stays bare.
- Houlgate's green grows. Roads, squares, city floors, ploughed fields, rock, snow and river beds stay bare. These are rules, not a list of places.
- Ground marked Grass grows whatever its colour. The playtest already did this, so Vessina's brown land was not bare because of its colour: trees and unlabelled ground caused it. It already gets the dry causse grass.
- Land that streams in is handled a little per frame. Old grass stands until the new grass is ready, new grass rises in 0.45 s, and the field is built a little ahead of you.

## Two-minute check (Play)
1. Ride or sprint fast across open grass, then toward land you have not seen: no bare fields ahead, no blinking near you.
2. Walk into a wood: grass between the trees, none on the paths.
3. A road verge and the new coast: grass beside the road, none on it.
4. Lowest: look at the frame rate first, it draws grass to 320 studs now. No red errors that name Grass.

## Checked and not checked
- On a stand-in: install, twice, with and without import, undo (every text exactly as before), and every refusal.
- The full grass test on exactly these scripts: 14 parts, 0 failed.
- Test ride at 70 studs/s with land arriving late (130 studs ahead). Bare ground 110 to 240 studs away: about 30% before, about 1.5% now. Work in the moment land arrives: up to 4.6 ms before, 0.3 now. The normal work per frame is about 0.5 ms HIGHER (2.6 against 2.15, estimated engine cost).
- The picture is worked out from the playtest file in squares of 8 studs, with a block round each whole tree. In the woods the new grass is therefore an upper estimate.
- Not checked: anything in Studio, real frame rates, a phone.
- Not changed: the grass in these woods uses the meadow mix, not the forest mix with ferns. That is a possible next step.
