# Flicker recorder (2 January 2027)
Finds what flashes in and out while the player moves. It changes nothing in the file; it is gone when Play stops. Tried outside Studio only: it found every flash planted there.

1. Play, past the title menu, standing in the world (no dialogue open). Close F2 and the map.
2. `1_server.lua` on the SERVER: answers "ready".
3. `2_client.lua` on the CLIENT: answers at once, then works by itself for about 3.5 minutes: 13 places (five woods and meadows, War Road, Vessina's harbour, coast, open sea out and in, underground sea, Rope Harbour), walking 16, running 28, riding 60, sailing 40 studs a second, looking left, right and once round. Touch nothing meanwhile; the window must be visible.
4. `3_read.lua` on the CLIENT: the table, or which place it is at. Longer than one answer: PART = 2.
Save the whole answer as `table-<time>.txt` in this folder.

Then once with a real ship or horse: set `MODE = "watch"` (and WATCH = seconds) at the top of part 2 and play by hand.

**Two more runs for the speed (2 January, afternoon).** The table now begins with the time: per place frames a second, the scripts' part, the recorder's own part, the engine's counts; then the 40 slowest frames with what arrived in them; then a summary per kind and owner, then at most 8 rows of each.
- `MODE = "plain"` in part 2: the same route, looking at nothing but the time. Beside a "route" run it shows what the recorder costs.
- `4_cost.lua` on the CLIENT, after part 1, not together with part 2: about 6 minutes, 5 places. It takes ten layers away one by one (grass, far trees, painted land, sea, clouds, mist, shadows, the sky script's writing, screen effects, the screen's own pictures) and measures each beside the full picture. Read it with the same file and `MODE = "read"`. A layer that saves nothing at 16.7 ms says nothing: the screen then already ran at its full 60; look at the engine's counts.

Only some places: `ONLY = { "Golden Wood" }`.

**Reading it.** FLASH = gone and back within a second. TREES MISSING = the map knows a tree within 420 studs but nothing at all is drawn for it. "On the lines" counts while moving, "while arriving" the 6 seconds after a jump, where land coming in is normal. "In sight" = within the view.
**It can't see:** a mesh or picture that is in the world but not yet loaded by Roblox, shimmer of far detail, two surfaces fighting. For those a video of ten seconds.

"Switched on or faded" = the recorder looked last more than an eighth of a second earlier: a quick fade looks the same to it.

## Memory (`5_memory.lua`, looks only, one answer each)
Write down every answer whole, in this order: 1 EDIT mode before Play. 2 Play, standing at the start: SERVER, then CLIENT. 3 CLIENT at Ruby's doorway (-6192, 222, 3861), ten seconds after arriving. 4 CLIENT in the Golden Wood. 5 CLIENT after the route run (part 2), back at the place of point 2: what is higher than at 2 has not been given back. Then stop Play. 6 EDIT again.
In Studio the edit window, the server and the client share one program. A player's machine holds only the client's share; the only true reading of that is F9, Memory, in the published game.
