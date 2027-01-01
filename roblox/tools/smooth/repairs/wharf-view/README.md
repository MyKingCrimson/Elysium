# The slow view at Hearthholm's wharf: far trees the haze hides

Offline finding on the file of Jan 1 21:54 (74,578,922 bytes). Not run in Studio yet. No uploads, one script (`ForestLOD`).

**Cause.** `ForestLOD` keeps the far shape of every tree a player has ever come near ("a tree that streams out keeps its far shape standing"), at any distance. After a tour through the woods up to 8,500 of these loose parts stand in the view towards the land, most of them 3,000 to 16,000 studs away in full haze. Out to sea there are almost none.

| Camera turned (degrees) | 0 | 45 | 90 | 135 | 180 | 225 | 270 | 315 |
|---|---|---|---|---|---|---|---|---|
| fps measured Jan 1 | 36 | 40 | 48 | 55 | 54 | 49 | 45 | 35 |
| far tree parts, whole tour behind one | 8,540 | 5,580 | 1,803 | 64 | 8 | 144 | 2,959 | 6,931 |
| with the repair | 3,095 | 2,920 | 1,345 | 58 | 8 | 64 | 1,090 | 2,128 |

Frame time and number of parts go together (correlation 0.97, about 1.15 ms per 1,000 parts). That is a strong hint, no proof: which woods were loaded in that test is worked out, not counted.
What is not the cause: land loaded from the file within 1,280 studs holds under 0.5 million vertices in any direction; the Ironside is 12,282 triangles.

**Repair.** A grove lets go at 5,500 studs, trees share one crown from 3,000 studs (was 3,800), trunks go at 2,200 (was 3,000). Everything fades as before.
In the haze measured by the leviathans' thread (two thirds at 1,000 to 1,700 studs) under 1 part in 100 of a tree's own colour reaches the eye at 5,500 studs, about 7 at 3,000.

**Expected** at the wharf: about 6 ms less a frame towards the land; with the fast sea (4 ms less) near 60 fps.

**Steps.** `install_far_trees.lua`: MODE "check" says `6 of 6 texts to change`, then "install"; "undo" takes it back. Then Play, High: ride or jump through Golden, Vine, Old War and Elven Wood first, go aboard at (-5983, 23, 5214), look at yaw 0 and 315 for 20 s each. Compare without leaving Play: on the client set `Lighting.TreeGone` = 0 and `Lighting.TreeGrove` = 3800 (almost as before), then nil for both.
**Look at:** the same picture with both settings from the wharf, from a mountain and on the clearest day. If a wood's edge is missing at 5,500, set CONFIG.gone to 7000: more parts, still far fewer than now.

`test.py` runs old and new outside Roblox (made-up trees, a camera that leaves and comes back): new 0 parts left at 7,600 studs (old 631), all trees back on return.
