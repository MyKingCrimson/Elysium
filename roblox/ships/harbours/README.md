# Places for ships at every harbour

`HarbourBerths.lua` and `BelowRocks.lua` are made here, never edited by hand.

1. `solid.py`: reads the solid shapes of a saved place (`scene.pkl`, made by `roblox/tools/stuck` of PR 77).
2. `plan.py`: harbours under the sky. Needs `seagrid.txt`: bed, lowest level and shore distance from the game's own `Sea`, every 20 studs round each desk.
3. `below.py`: rock and piers of the seas below, and the places at each landing. Needs the game's `Below` module.
4. `gen.py`: writes the two modules.

The scripts look for their files in `/tmp/rw`; change the path at the top when you run them elsewhere. Try the result with `line/play_harbours.luau` (does she float, lie still, sail out) and `line/play_book.luau` (the book, "Tie her up", F2), both for the lowest and the highest tide.
