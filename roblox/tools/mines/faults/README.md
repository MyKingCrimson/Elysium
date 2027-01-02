# Finding what one falls into, gets stuck on or stands on without seeing it

A walking body (quarter-stud squares; steps, jumps, ladders, climbs) goes through a mine on the collision shapes Roblox really stored in the saved file, and lists every place it can reach and not leave.
`mine.py <first|last> [mines]` builds and walks (`FIX=1` with the repairs, `first` / `last` = how the works stand), `mwalk.cpp` is the walker, `e2.sh` lists the finds, `seal.py`, `wedges.py` and `fixes.py` make the repairs, `air.py` finds solid floors where nothing is seen.
Working tools, not a product: they expect their data in `/tmp/sc` and the file reader `tools/smooth/rbx.py` (PR 77).
Outcome: `roblox/mines/faults.json`, built into `roblox/install/mine_faults.lua` by `roblox/mines/build_faults.py`.

False alarms to know: regions cut at their border, the top of a ladder that ends at a floor (Bucket Well), ground outside that belongs to others.
