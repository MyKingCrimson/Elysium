# Studio turn: the mines' unseen floors, blocks and pits, and the 42 fps view

About 20 minutes, playtest file only. No uploads, no screen needed. Built and tried offline on the saved file of 1 January; the script texts also on the newer one of 21:54 (74,578,922 bytes). **Done in the playtest file on 1 January, 23:35 Brussels (75,131,148 bytes).**

## Steps
1. Backup. `mine_faults.lua` in Edit with MODE "check": it must say `ready: 8 texts to change, 504 lids, 993 triangles of floor` (7 when the sea's update already went in). Anything else: nothing was changed, read what it says.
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
The sea's `update_sea_playtest.lua` accepts `SeaRender` before and after this installer (367411194 and 105688738) and brings the same line itself (PR 71, c78dd739). Either order works.

## The lift stop "the Old Workings"
A part of its own with one upload, `mines/lift-stop/`: see the README there. It runs after this installer.

## Done on 1 January, and what the walk found
Both installers ran and answered with nothing left to change. Four repairs were then made by hand in Studio; the sources here have them, `mine_faults.lua` does not:
| Script | Change |
|---|---|
| `MineView` (function `light`) | on foot into the underground sea the water stayed unseen and the mine's grade stayed on |
| `CraftClient` (the `InCave` handler) | wrote an old cave's near-black light over the sea's |
| `MineWorks` (`addRide`) | "Call it" on G / pad Y: on E it and the pump or the door bar hid each other |
| `Data/CoalCave` | one coal vein stood in the lift's shaft and stopped the cage 5 studs too high |

Measured: 20 points of grass round Hearthholm's mouth without a hole; lift Down 8 s, Up 8 s and 13 s, no drift; outside to the shore in about two and a half minutes with the pump, health 100, no errors; 60 fps swimming off the beach (Studio, desktop).
Not done: Amethyst's hall (probe), Emerald's roots, the Lead shaft's fall, the rescue at the foot of Coal's shaft, two players, touch, gamepad.

## 2 January 2027: falling out of the caves (owner's playtest)
Yesterday's walker was 1.8 studs wide and started at the mine's own mouth. A body 1 stud wide that starts outside finds more: behind the entrance rocks of Ruby a gap ran between the mine's shell and the hill, and from there into the void (3,248 cells of half a stud; now 0). Master 7 fell through the same gap in Studio at -6245, 3857.
- `close.py <rounds> <mine>`: walks, finds where one leaves safe ground for a place without a way back, puts unseen lids and plugs there, walks again. `SK=3 MARGIN=150` for a mine with an old entrance piece (first the gaps open to the sky), `SK=0 MARGIN=60` for the others. `prune.py` drops what nobody touches, `plug.py` adds a block by hand (Ruby: one wall behind the entrance rocks closed most of it).
- `enter.py mwalk13 <mine>`: a body of full width (2.6 studs), no climbing, from the travel spot to every point of the mine's ways. All seven pass; the Coal Cave stops at its coal walls, as meant.
- Terrain is not in the walker: voids in the open over rivers and sea mean nothing.

## Second part, 2 January (after the walk in Studio)
- Platinum never answered: its way in stood 24 studs down a crack where a body has 2 to 4 studs of width and at places no spare height (measured on the save's solid shapes, z -6294 to -6306). Moved to the front of the crack, answers to touch and to a key.
- The door also stayed silent for anyone whose `InCave` was still set from an earlier cave. Which of the two causes the tester met is not proven.
- Ruby: Travel looked at the wall left of the opening (z 3862); the opening lies at z 3866 to 3886. The slope beside it is the open hillside and stays walkable.
- Amethyst: Travel now lands past the lantern post.
