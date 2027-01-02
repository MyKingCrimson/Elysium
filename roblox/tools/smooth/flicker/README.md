# Flicker recorder (2 January 2027)
Finds what flashes in and out while the player moves. It changes nothing in the file; it is gone when Play stops. Tried outside Studio only: it found every flash planted there.

1. Play, past the title menu, standing in the world (no dialogue open). Close F2 and the map.
2. `1_server.lua` on the SERVER: answers "ready".
3. `2_client.lua` on the CLIENT: answers at once, then works by itself for about 3.5 minutes: 13 places (five woods and meadows, War Road, Vessina's harbour, coast, open sea out and in, underground sea, Rope Harbour), walking 16, running 28, riding 60, sailing 40 studs a second, looking left, right and once round. Touch nothing meanwhile; the window must be visible.
4. `3_read.lua` on the CLIENT: the table, or which place it is at. Longer than one answer: PART = 2.
Save the whole answer as `table-<time>.txt` in this folder.

Then once with a real ship or horse: set `MODE = "watch"` (and WATCH = seconds) at the top of part 2 and play by hand.

Only some places: `ONLY = { "Golden Wood" }`.

**Reading it.** FLASH = gone and back within a second. TREES MISSING = the map knows a tree within 420 studs but nothing at all is drawn for it. "On the lines" counts while moving, "while arriving" the 6 seconds after a jump, where land coming in is normal. "In sight" = within the view.
**It can't see:** a mesh or picture that is in the world but not yet loaded by Roblox, shimmer of far detail, two surfaces fighting. For those a video of ten seconds.
