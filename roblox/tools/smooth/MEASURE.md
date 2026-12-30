# To measure in Studio, in this order

Playtest file first. Studio in front, no other Studio window open, quality High. Frame times: `roblox/tools/bugfix/perf.lua`
(standing) and `move_core.lua` (riding). Compare old and new in one session, old-new-old-new, because fps drifts down over time.

0. Old map (the owner said yes on Dec 30, with a backup): save a full backup file and check that it opens. Search every script
   of the open file for `OldElysiumMap`; if one names it, stop. Then delete only `ServerStorage.OldElysiumMap`, play, visit
   Hearthholm and one city, and only then save. Playtest file first, then the main file.
1. Save a copy, read it with `place_check.py`, make fresh `layers_fix.py` installers from it, run them. Look at Lumengard and
   Auramvale from a hill about 600 and 1,500 studs away, before and after. If it still shimmers from afar, raise `APART`.
2. Long ride: 25 minutes Hearthholm, Brewham, Auramvale, Vessina and back. Every minute: fps, `Stats.InstanceCount`, memory.
   Once as it is, once after `stream_out.lua`. Watch for holes in the land, far trees, NPCs and city gates on the way back.
3. `install_smooth_scripts.lua`: visit Vessina, leave, wait 3.5 minutes over 700 studs away, read the server's frame times
   (`srv.lua`) while the city is taken away. Before: one long frame expected. Then go in again: it must load.
   Also walk in while it is being taken away: the inner gate must open once the new copy is there.
4. Movement update 5 (`1g-movement-update-5.lua`, then `1f-measure-run.lua`, movement thread): camera jumps while running, old and new.
5. Arriving at Brewham and at Hearthholm on a fast horse: frames over 35 ms (22,000 objects came in 4 seconds on Dec 24).
6. Grass, new sea and ships together: fps on High and on Lowest.
7. River banks: the map's `Ground.R_*` models arrive whole, about 1,060 parts in one go. Ride along the River of Wine and
   note long frames; if they fall on these models, cut them into smaller ones.
8. MicroProfiler picture of the worst frame of 5 to 7. Then a phone and two real players.
9. No loading screens: the five questions at the end of `SEAMLESS.md` (objects a second, distance downward, extra focus, twin
   jump, moving platform). Correct the 1,800 objects a second in its part 2 with what comes out.
10. Passage: `install_passage.lua`, then one lift (Hearthholm Delve) and one bare bend of 185 studs with two players chasing each
    other: does either vanish, does the camera jump, does a dash through the change get thrown back.
