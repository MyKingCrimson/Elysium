# Sprint and ground numbers for the grass and movement threads, 24 December 2026
Playtest file, Studio in front, one run each, no fixes made.
- **Glide through a meadow (-2000, z 3800 to 6200; the body is moved by a script, so the run code is left out):** standing, 32 studs/s, back, 60 studs/s: 60 fps each time, 99% of frames under 18 ms, worst 21 ms. Same with grass off: worst 24 ms.
- **Real keys (W and Shift) from (-6750, 4560), 24 s, grass OFF after the runs above:** 60 fps, 99% under 22.5 ms, worst 39 ms, 6 frames over 25 ms. In 165 of 1,007 moving frames the body's speed changed by more than 25% from one frame to the next, and the camera's too. The body moves unevenly although the pictures come evenly: that points to the movement or the ground facets, not the grass.
- **Not tested:** real keys with grass on, riding a horse, loading after a jump across the map.
- **Streaming:** on, 320 / 1,280 studs. The client held about 54,750 instances.
- **Grass that fails today's colour rule:** about 4,640 land pieces marked Ground = Grass are browner than hue 48, roughly 4.25 million square studs, nearly all between x -9040 and -3454, z -1118 and 4378 (Vessina's country). They stay bare. Either let the Grass mark decide, or lower the hue limit to about 28 for pieces with that mark.
- `world-ground-kinds.json`: 536 kinds of ground with place, colour, count, whether today's rule lets grass grow, and whether it should. The verdicts are mine, by rule, not checked one by one.
