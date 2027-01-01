# Studio turn: the mines' unseen floors, blocks and pits, and the 42 fps view

About 20 minutes, playtest file only. No uploads, no screen needed. Built and tried offline on the saved file of 1 January (74,263,355 bytes). Not yet run in Studio.

## Steps
1. Backup. `mine_faults.lua` in Edit with MODE "check": it must say `ready: 9 texts to change, 504 lids, 993 triangles of floor` (fewer texts when the sea's update already went in). Anything else: nothing was changed, read what it says.
2. MODE "install". It may run again; "undo" puts everything back.
3. Play. Walk: the grass round the mouth of Hearthholm's mine, the Lead Cave's daylight shaft (fall through it, climb back out of the grassy bowl), the Coal Cave's galleries over the drop, round the giant mushrooms, Emerald's hall floor and up a root, between Amethyst's crystals, the foot of the Coal Cave's lift shaft (three seconds, then one stands on the Black Steps).
4. Put the character at (-5428, 205, 4901), wait 15 seconds, run `mine_fps_probe.lua` on the client. It compares the view with the sea moving and at rest, then without sun shadows, land outside and lamps.
5. Save.

## What was wrong
| Where | What one met | Repair |
|---|---|---|
| Hearthholm's mine, grass round the mouth | eight holes into the hollow hill, one 11 studs deep | 55 lids |
| Lead Cave, daylight shaft | an unseen floor across the shaft | seen triangles carry instead |
| Coal Cave galleries, Sapphire's hall | unseen floors over openings | the same |
| Coal, Lead, Needle Lake, Root Water | giant mushrooms and lead bars inside one big unseen block | solid as they are seen |
| Emerald's hall floor | no way back up | eight roots and eight rocks can be climbed |
| Lead Cave's bowl before the roof falls | no way out | five rocks can be climbed |
| Emerald, Lead, Ruby | slits in the floor | lids |
| Amethyst | about fifty narrow pits between crystals | 378 small lids |
| Coal Cave, foot of the lift shaft | no way out | the player is set on the Black Steps after three seconds |

## The view at 42 fps
The camera in Amethyst's hall looks through the second way out over open country, and the hidden sea goes on working out its waves. The sea now rests while a mine hides it. How much that brings is not measured; the probe tells.

## Together with others
The sea's `update_sea_playtest.lua` compares `SeaRender` with a sum: 367411194 before this installer, 105688738 after it. The sea thread was asked to accept both.

## Left open
The Coal Cave's lift stop "the Old Workings" is boarded shut: six planks are part of one model piece, so nobody can step out there. It needs that one piece remade, which is an upload and needs the owner's yes.
