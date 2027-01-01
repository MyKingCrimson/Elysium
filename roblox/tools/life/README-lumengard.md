# Studio turn: Lumengard's 37 people (about 40 minutes; 22 on the square, 15 in the High Hall)

The user said yes on Jan 1, 20:25 Brussels to importing 6 model files = 129 models: 90 clothes, 14 of those clothes cut for bent legs, 25 tools. Their pictures are inside the files. No new drawn shirts or trousers.
Edit mode, newest playtest file, backup first. Fps in Play on the muster square before and after.
The square's people work without round 3. The hall's 15 need round 3 standing.

1. Import, scale and rotation untouched: pack_lumengard_clothes_1 (25), _2 (26), _3 (19), _4 (20), pack_lumengard_props (25), pack_lumengard_cuts (14, no pictures: right, step 2 gives them theirs).
2. install_town_clothes.lua: cuts without a picture 0. "Pieces missing" may name only Axholm's 30 (NpcAx..., NpcMenderBelt, NpcMenderCap, NpcPriestRobe_Sit: not imported yet). If it says NOTHING WRITTEN, stop: the data script is full.
3. place_life_props.lua: files the 25 tools (Axholm's may be missing).
4. install_town_people.lua. STOPPED = it changed nothing, rebuild it with `python3 tools/build_install_people.py towns` against the live script it names. Fitted to the playtest file saved Jan 1, 19:45 Brussels (its 60 people of the new places and the moved pier are kept). Must run BEFORE the sailing crews: they add to NpcService, after that this one stops.
5. place_lumengard_props.lua (HALL = true only with round 3): nothing MISSING. Look at the kitchen: the ladle must be in the map's own pot.
6. people_for_lumengard.lua, LAST. First as it is (CHECK = true): lists every spot and lane point more than 0.25 studs off the real floor. The square's 41 spots and all its ways were measured in the playtest file on Jan 1: all on the floor; the one way that touched the camp fire was moved. The hall's are only drawn: correct them in lore/life-maps/extra/lumengard_hall.json, rebuild maps + step 4. Then CHECK = false (HALL = true with round 3). Without this step nobody appears.

"The eleventh day": QUEST = true only in the turn in which the old inner city goes to storage. Pell stands at (-2212, 235.2, 5152), beside the shrine, because the shrine itself is used all day. Nothing stands yet at the Wall marker, third reservoir (-3180, 214, 7900).

Look at, from the front: all 37 through F2 (the list finds them by itself); hands on the chisel, name slab, paint cup, lime tub, ash hook, wheel, bell rope, pestle, vessel; the three steep stairs (door_6, hall_door_2, hall_door_4); the council in its seats; a morning, noon and evening. 60 fps, High and Lowest. Save, stills to the critic, then the user.

Undo: BACK = true in people_for_lumengard.lua (marker gone, all vanish); delete what step 5 placed.

Cost: 1,200 to 4,100 triangles of clothes per person, 2,300 on average; about 50,000 on the whole square, 35,000 in the hall. They move only near a player and stand still further out. Not measured in Studio.
