import json
M={e['step']:e for e in json.load(open('/tmp/pack/manifest.json'))}
# step: (good answer, if it refuses / needs)
A={
'1-01':('"done: 0 patched, 19 written"','First: park_imports SET "leviathans" MODE "back" ("brought back 9 imports"). The file already holds `planned = {}`. Refused: skip 1-02 to 1-06'),
'1-02':('"done: 1 patched, 21 written"','Refused: skip 1-03 to 1-06'),
'1-03':('"Shaqum lives: 9 pieces"','"nothing changed" = send that line to the leviathans thread, go on'),
'1-04':('"Kishar lives: N pieces"','the same'),'1-05':('"Nuru lives: N pieces"','the same'),'1-06':('"Labbu lives: N pieces"','the same. Afterwards no Lev_Shaqum_ left in Workspace'),
'1-07':('"filed now 56; wrong 0; missing 0"','First move the three models of ServerStorage.UndergroundSeaImports into Workspace. Wrong or missing: skip 1-08 to 1-10, still try 1-11'),
'1-08':('9 shapes Rope Harbour, 12 Halfway Rock, 270 unseen boxes','Refused: skip 1-09, 1-10'),
'1-09':('"winch hall: 77 shapes"','Refused = it touched nothing: skip 1-10'),
'1-10':('0 troubles (reads only)','Note what it names, go on'),
'1-11':('"shapes filed now 119, wrong 0, missing 0", "living roof laid: 7 scripts"','Nothing depends on it. Afterwards no Scene or Below_Vault1 in Workspace'),
'1-12':('"12 sea scripts are new", it also names WaterSystem and WineWater','Never install_sea.lua. Refused: nothing else is held up'),
'1-13':('"done: 1 patched, 33 written"','Refused: 2-03 then finds 23 places instead of 21, fine; skip 1-15'),
'1-14':('"done: 8 patched, 6 written"','Nothing depends on it'),
'1-16':('4 places to change, 0 already done, 0 don\'t fit; then "installed and read back"','Any time after 1-12, also after the later groups: only WaterSystem, nothing else touches it. Takes away the straight-edged wine patch over the sea at the river mouth. Then take the two stills of point 5 again, standing there, and one from (-9640, 16, 130) towards (-9740, 2, 330)'),
'1-17':('3 places to change, 0 already done, 0 don\'t fit; red bed wedges about 120; plate: in the sea; water cells to take out above 0; then "installed and read back"','After 1-12 and 1-16, before or after any later group. Takes the grey sheet off the sea at the river mouth, one old water plate, the red of the sea bed and the river water under the sea; a copy stays in ServerStorage.WineMouthBefore. Same still from (-9640, 16, 130).'),
'1-18':('"roof: 3 scripts and 2 lines of Below written (0 were there already)", lights, rocks and shelf above 0, "one vault laid"','Only after 1-11, any time. Is already in the playtest file since Jan 2 (Bright set to 2.4 by hand there): no need to run it again there. Says NOTHING CHANGED and names a script: leave it out and tell me. Look: underground-sea/studio-turn/19-ONE-VAULT.md; fps there is not measured, please measure. Undo (1-19 first; only with this file, never an older copy), before 1-11: `_G.BelowUndo = true`, then the same file'),
'1-19':('"mist over the rim: written; Haze.Bright is 2.4", "5 rocks hung in the arch", "rim and arch done"','Only after 1-18, any time, no uploads. NOTHING CHANGED: leave it out and tell me. Look in Play as in underground-sea/studio-turn/20-RIM-AND-ARCH.md: beach, looking up, stair; fps at the beach before and after. Also sail from 3,400 to 2,500 studs from the first field (x -5598, z 10024): the mist thins out slowly, no jump. Undo before 1-18'),
'1-20':('a: "12 places to change, 0 already done, 0 don’t fit"; b: the same, "installed and read back"','After 1-12 and 1-17, any time, no uploads. Look: jump the camera far over the open sea and back, no slate blue triangles; the glow of the roof on the underground sea is still there. More in sea/mirror-and-triangles/README.md.'),
'1-21':('"lamp path: written"','Only after 1-12 (the sea raises the lamp beams there), no uploads. NOTHING CHANGED: leave it out and tell me. Look: lamps over the underground sea lie in uneven clumps of light; fps once where many lamps are in view.'),
'1-22':('a: "5 places to change, 0 already done, 0 don\'t fit"; b: the same, "installed and read back"','After 1-12, 1-14, 1-17 and 1-20; to undo 1-20 or 1-12, undo this first (MODE = "undo" in the same file). No uploads. Stills from the three cameras in sea/mouth-murk/README.md: no lines through the water at the river mouth. Upright bands still there: switch off the emitters in the MistBox parts once to see if it is the mist.'),
'1-23':('a: "code pieces out" eleven times, 13 rocks, 13 one-sided, 0 new rocks; b: "BUILT"','World, no uploads. After 1-18 and 1-19; if 1-18 or 1-19 ever runs again, this one follows again. Undo it before undoing those (MODE = "undo"). Stills BelowBeach and BelowUp: no straight cuts, no blue chips, and no light that blinks while you walk. May also run over its version 2. Too dark: the same file with MODE = "lift" and LIFT = 1.08, also in Play, never over 1.1; or Below.Roof.Own.Left from 0.1 to 0.3.'),
'1-24':('a: 8 places to change, 0 already done, "everything fits"; b: "installed and read back"','Sea, no uploads. AFTER 1-22; undo it BEFORE 1-22. Replaces the cheaper sea, which brought nothing and is withdrawn. Only Studio can prove the cure. Look: 1) camera of w-wine-mouth-3, a minute below, back once by moving the player and once by the own way of the game; 2) down and up through the Sunless Sea; 3) in and out of a mine by the sea; 4) each time: near water there, foam there, white water round stones (Collar) there? The near water may be closed for an eighth of a second after a jump, not longer. Still missing: Look.Fresh in SeaConfig to 30 and tell Master 3.'),
'1-15':('"done: 9 animals, 3 pictures for the water"','Needs 1-13. The 21 numbers are already filled in; the copy on the PC has none, use this one. Nothing depends on it. Undo: BACK = true at its top'),
'2-01':('152 places in 17 scripts, 2 already done, 0 don\'t fit','Needs climbing. Refused: skip 2-02, 2-03, 2-07, 2-08, 2-10'),
'2-02':('24 places in 13 scripts, 0 wrong','Needs twelve-weapons.glb and camp-set.glb in the file, each in its own model. Missing: skip, run later'),
'2-03':('23 places in 10 scripts, 2 already done; then "9 scripts changed"','Nothing depends on it. Once it is in, never run 2-01 again without undoing this'),
'2-04':('"done: 10 patched, 17 written"','Refused: skip 2-05, 2-06, 2-07, 2-10'),
'2-05':('"done: 15 patched, 8 written"','Refused: nothing else is held up'),
'2-06':('"done: 12 patched, 32 written"','Refused: skip 2-07 and 2-10; 2-08 still fits'),
'2-07':('32 places in 7 scripts, 0 don\'t fit','Needs climbing, 2-01, 2-06. Refused: skip 2-10; 2-08 still fits'),
'2-08':('34 places in 10 scripts, 0 don\'t fit','Nothing depends on it'),
'2-09':('"done: 3 patched, 21 written"','Nothing depends on it'),
'2-10':('"LowStances installed (22477 characters)"','Never before 2-07'),
'2-11':('34 places in 3 scripts, 0 don\'t fit','Needs climbing. Nothing depends on it'),
'2-12':('"63 ids written, 0 were there already, 0 still empty"','Needs 2-09 and the 63 uploaded strike pictures: fill their numbers in at the top first. Not uploaded yet: leave it for later. Run it again after every new run of 2-09'),
'2-13':('2 places to change in 1 scripts, 0 already done, 0 don\'t fit; then "installed and read back"','Any time after 2-01, also after all groups. The arming sword and the cavalry sabre hang low by the leg at rest. Then in Play, weapon drawn, nobody near: combat-weapons/install-3/check_resting_sword.lua (client, reads only, 15 s): "up" between -0.4 and -0.7, standing and walking; one still of each'),
'2-14':('a: "4 places to change in 2 scripts, 0 already done, 0 don’t fit"; b: the same, "installed and read back"','Any time after 2-01 (tried after 2-11 and after everything else, hunting too), no uploads. Then in Play on the SERVER, sword drawn, flat empty ground: combat-weapons/install-4/check_blows_land.lua, 40 seconds: every "strikes" line above 0, "behind" 0, the guarded blow about a fifth.'),
'3-01':('"daily life is on", no STOPPED','MUST be before 3-02. Needs neither the High Hall nor the six model packs: it only brings scripts and the list of places. Refused: stop group 3 and tell me'),
'3-02':('"done: 1 patched, 14 written"','NEW FILE Jan 2 (345,889 bytes: the wheel, the book and the ropes repaired). Afterwards in Play on a ship: after 20 s the crew is dressed and on deck, no red BulkMoveTo line, also far from the middle of the map. At a post: the book opens and shuts with its key, E at the ropes takes the ropes only. Measure fps with four ships; stills with ships/line/deck_camera.lua. Refused: skip 3-03 to 3-07'),
'3-03':('"all N pieces there", then "done: the Sovereign\'s bulwark and the Deepmaw are in ShipMeshes"','Only if the 8 great ship models are in; finds them in Workspace, ServerStorage or ReplicatedStorage. Missing: skip, run later'),
'3-04':('"all N pieces there", then "done"','Only if the 24 part models are in; same places. Missing: skip this and 3-05'),
'3-05':('68 pieces in 12 scripts, then "done"','Nothing depends on it'),
'3-06':('15 pieces in 3 scripts, 3 to add, then "done"','Keep it only if fps stays within 3; otherwise MODE "undo"'),
'3-07':('28 places in 10 scripts, 0 don\'t fit, 5 modules','Needs climbing and 3-02. 3-08 comes right after it'),
'3-08':('a: "check: 91 to do, 0 already done, 0 don\'t fit"; b: the same and "done"','NEW FILE Jan 2, 11:46 Brussels (187,196 bytes, 282a4d97: joined bodies, closed hulls, cheaper crews). If an older 3-08 is in the file, first run the undo that belongs to it (158 KB: ships/rework/undo_OLD_3-08_158kb.lua; 176 KB: smooth/line/undo_OLD_3-08_176kb.lua). Right after 3-07, never before it. Afterwards 3-07 refuses to run again and changes nothing; to redo one of 3-02 to 3-07, first run ships/rework/undo_ship_rework.lua. No uploads. Then in Play: fps with the same four ships at the same spot; walk the deck under way; a strike on deck, a hook at the hull; mast down, cut loose, mended; far off and back. Walk aft along the main deck of the Ironside under the raised deck: nobody falls through; jump once off the bow: the sea, not back on deck.'),
'3-09':('36 to do, 0 already done, 0 don’t fit','Right after 3-08, only on the new 3-08 (282a4d97). Undo (ships/rework/undo_ship_lighter.lua) goes BEFORE the undo of 3-08. No uploads. Little gain in fps expected. Then in Play: sail two ships, steer, hit a wave, nothing may jump'),
'4-01':('twenty lines, every one "filed"','First park_imports SET "amaria" MODE "back". Not all filed: skip 4-02 to 4-04. Without her six map markers (`handover/amaria.md` part 7, World master) the installers run all the same, but nobody lives in the houses yet; test with F2'),
'4-02':('"done: 5 patched, 26 written"','Refused: skip 4-03'),
'4-03':('"done: 5 patched, 4 written"','Then `workspace:SetAttribute("AmariaCloak", true)`'),
'4-04':('every sign listed without "it lies elsewhere" or "no picture"','The signs came back with the set "amaria" at 4-01. Nothing depends on it'),
'4-05':('"3 scripts changed", "sideburns: picture 93317820548275", no "NO BODY YET"','First park_imports SET "wolves" MODE "back". The hair picture\'s number is filled in already; use only this file'),
'4-06':('"KoboldCorner: 7 shapes filed"','First park_imports SET "koboldcorner" MODE "back". Model missing: skip only this one'),
'4-07':('"done: 5 patched, 8 written"','Never install_kobolds.lua'),
'4-08':('"Drake: ..." with all 27 filed','First park_imports SET "drake" MODE "back". Not all there: skip 4-09. Only this file (its size tolerance is 0.06), the older copy on the PC refuses one glow piece'),
'4-09':('"done: 5 patched, 15 written"','Nothing depends on it'),
'4-10':('"done: 0 patched, 5 written"','Free place'),
'4-11':('six lines "Bear: filed" and so on, none NOT FILED; then 4-11c: six lines, none with WRONG or NO PICTURE','Only with the 13 models in. First park_imports SET "hunting" MODE "back". After it run 4-11c_check_hunt_pictures.lua (looks only), then 4-13. The old file 52d0302a refused every animal for its picture: use this one. An animal NOT FILED: tell me its line, skip 4-13'),
'4-12':('"in: GrassCover, GrassTrail"','Free place; hunting reads it'),
'4-13':('"done: 10 patched, 16 written"','Nothing depends on it'),
'4-14':('"done: 3 patched, 11 written"','Runs without its seven pictures too. When they are uploaded: numbers into 4-16_set_picture_ids.lua and run that; again after every new run of 4-14'),
'4-17':('eight times "fits", "CHECK ONLY"','Only if the 13 creature models (set "wetskin") are in. Changes nothing. Refused, or models missing: skip 4-18 and 4-19'),
'4-18':('"FieldKeeper: filed", "the filed body stays" for the others, no PICTURE MISSING, no NO PICTURES ON','First park_imports SET "wetskin" MODE "back". 4-18 and 4-19 go in together or not at all: if this goes wrong, back to the backup'),
'4-19':('eight times "updated"; a second run: "already up to date"','Straight after 4-18. Never the old install_creature_update.lua. Refused: take 4-18 out too (backup)'),
'4-20':('16 places to change, 0 don\'t fit; then "installed and read back"','Against the "memory budget" errors. After 1-12 and 4-14; may run now if 4-14 is not in yet ("not in this file: ReplicatedStorage.OilFire.OilView", 13 places), then once more after it. Run `mesh_count.lua` (Play, client) at Vessina before and after. Undo: MODE "undo", or only switched off: workspace attribute StillMesh = 0'),
'4-21':('as it is: nine lines of what the drake wears, "only looked, nothing changed"; with the six numbers: "turned on 9 meshes"','Any time after 4-08. The six pictures wait for the USER\'S UPLOAD YES: without it run only the look. Then upload creatures/dragons/studio-turn-drake-jan1/repair-2jan/*_turned.png, write the IMAGE ids (never decal ids) at the top, run again. If 4-08 is ever run again with fresh models, run this again too. Undo: UNDO = true'),
'4-22':('check: "fits, nothing changed"; install: "install: done"','Any time, alone, needs nothing: only PlaceLook, no other step touches it. First a still and sky-town-edge/probe_sky.lua (client, reads only) at the woken crab at Hearthholm, then this, then the same still: no evening sky over land in daylight'),
'4-23':('a: "CreatureMeshes: 8 of 8 places to change", "AdminServer: 1 of 1", "15 meshes show their inner side", "check ok"; b: the same, "9 dark pieces inside ElderRest", "install ok"','After 4-05, 4-18 and 4-19; run b again if one of those three ever runs again. Any FAULT: nothing was changed. Then two stills: the resting Elder Mind by day from the front (dark behind the eyes, no sky), WolfHis through its creature entry (no bare figure in its legs); fps near the Elder Mind. F2 dummy list shows only FieldKeeper'),
'4-24':('a: jaw found, 3 kettle fires, 16 of 49 black lanterns; b: "jaw darkened, 3 kettle fires weaker, 16 lanterns lit"','World, no uploads, stands alone. One still of the quay by night.'),
'4-25':('a: 1384 of 1372 spikes found, 19 ground meshes, 255 lawn pieces, 116 black pieces; b: "1384 spikes out of sight", 510 pieces of lawn, 290 on the tracks','World, no uploads, stands alone. The ground beneath carries everywhere (19,000 spots tried offline). Look once at the lawn near (-5684, 126, 3128): if brown ground shows through it, tell World. Walk one terrace from top to bottom.'),
'4-26':('a: 216 slope pieces, about 6 brown slabs, 192 plants and stones; b: 432 slope pieces, 192 plants and stones','World, no uploads, before or after 1-17: they touch different wedges. One still of the bank from a boat.'),
'4-27':('a: 720 awnings, 844 white plates, cloth found; b: "720 awnings covered, 844 doorsteps, 2284 pieces"','World, no uploads. Read fps in the market street BEFORE and AFTER, High and Lowest, same spot. Under 60 only after it: run it with MODE undo and tell me, then far pieces get a distance. Look at the cloth over the old awnings for flicker while you walk by.'),
'4-28':('a: 4, 4, 2 and 18 places to change, "check ok"; b: the same, "install ok"','Beside 4-23, any order. No uploads, no screen. Undo: MODE = "undo" in the same file. One still of the resting Elder Mind: a small cold light in every eye. Too bright or dull: EyesAtRest in ElderRestMotion (0.42). Then stills_creatures.lua.'),
'4-29':('"9 of 9 places to change", "check ok"; b: "install ok"','After 4-28. No uploads. Undo: MODE = "undo". The resting Elder Mind at dusk and at night (hour 18.3): soft round lights, no flat discs; fps once standing close to it.'),
'4-30':('a: summer house white, old stone there, vines to hang 16 of 16, grapes to hide 32 of 32, missing 0; b: "built. before: ..." with the same numbers','World, no uploads, stands alone; needs the new vine wood (group 5). Undo: MODE = "undo", before any undo or new build of the vine wood itself. Camera Vine, hour 15.5: stone on the white ruin and on its leaves, no grapes hanging loose.'),
'4-31':('a: 654 of 654 hill pieces found, 320 pieces of land beyond, 38 wall tints, 48 vines to plant from 10 of 10 kinds, not built yet; b: 654 out of sight, 640 pieces of land, 48 vines planted','World, no uploads. AFTER 4-25; undo it BEFORE 4-25. Read fps at the WineTerraces camera before and after. Walk beside the walls near (-5313, 147, 2596) and (-5864, 159, 3094): nothing unseen may stop you.'),
'1-25':('a: "check: 21 places to change, 0 already done, 0 don\u2019t fit"; b: the same, then installed','Against the wonky swimming: even strokes, a calm camera, no sinking like a stone. After 1-13, any time. Three minutes in the water: points 1 to 6 in diving/steady-swimming/README.md.'),
'1-26':('a: "check: 28 places to change, 0 already done, 0 don\u2019t fit"; b: the same, "installed and read back"','Against flashing of water, sun and sky: the camera keeps to one side of the waterline (every wave switched the whole air before), the sun comes back softly behind trees, the sea is drawn anew only when it really returns. After 1-13, 1-14, 1-24 and 1-25. Look: a minute of swimming on the open sea with a level view; then the sun through the Golden Wood while walking.'),
'1-27':('a: "check: 5 places to change, 0 already done, 0 don\u2019t fit"; b: the same, "installed and read back"','STAYS IN ONLY ON PROOF. Cheaper foam round hulls, after 1-26. Save the file before it. Then install 1-27c (measuring copy, never save with it in), Play, two or more ships in view, hands off, run 1-27d on the client (40 s); two stills of a waterline with the workspace attribute FoamTest (client) = before, then now. End Play, undo 1-27c (MODE undo). Keep 1-27 only if the slowest NOW is clearly under the fastest BEFORE and the stills look alike; otherwise undo 1-27 too. Save.'),
'4-33':('a: "check: 18 places to change, 0 already done, 0 don\u2019t fit"; b: the same, "installed and read back"','Against flashing: a tree keeps a far shape until its own trunk and leaves have come (woods stood empty and then filled all at once), painted land is changed under the old one, crystals at cave mouths fade, the sea in a mine mouth does not switch to and fro. After 4-20. Look: F2, Travel to the Golden Wood twice: no bare wood on arrival; ride out and back.'),
'4-34':('a: "check: 20 places to change, 0 already done, 0 don\u2019t fit"; b: the same, "installed and read back"','Against flashing, second part, after 1-26, 3-08, 4-20 and 4-33: the eye gets used to light without jumps of the whole screen, a river has its colours before it is shown and the old one goes after it, walls and land are painted as they arrive, the first painting of a piece of land comes up over 0.8 s, trees change over 1.2 s, the water round a ship stays when the sea has no answer for a moment. Look: ride along the wine river, sail out for a minute.'),
'4-35':('a: "TravelService fits, spots not in yet", 11 of 11 slabs found; b: "BUILT: ... 11 slabs away"','World, no uploads, after 4-32 (either side of 4-36). 45 better landings for F2 Travel, eleven old earth slabs in Vessina\u2019s gates out of sight. Undo: the same file with MODE "undo". In Play: F2, Travel, Lumengard South gate, Aurumvale West gate, Vessina gate 1, the Wall of Light.'),
'4-36':('a: "ready: 8 texts to change, 414 lids"; b: "install done, 414 lids"','Mines, no uploads, about 10 minutes. Closes the holes at the cave doors with unseen lids, and F2 Travel sets one down before the real door of every cave. Gives the same TravelService before or after 4-32 and 4-35. New: a mine loads as one and stays loaded within 260 studs of it, and what that costs is not measured: BEFORE 4-36b stand ten seconds at Ruby\u2019s doorway (-6192, 222, 3861, facing the mouth) and at Amethyst\u2019s (-5126, 207, 4753), write down frames a second and client memory, and do the same after. Then the test list in mines/cave-doors-2jan/README.md (walk in at Ruby along both walls, Amethyst, Sapphire, Platinum, and the four new ones); Output must show no FallRescue line near a cave.'),
'4-37':('a: "check: 14 places to change, 0 already done, 0 don\u2019t fit" and NO "not in this file"; b: the same, "installed and read back"','Master 3, no uploads, after 1-26 and 3-06; undo it before those. The water round a long ship no longer goes with every turn of the camera, and the sand seen from the shore comes and goes in 0.6 s. COSTS MORE for the two great ships: they now get water they never had. Before 4-37b and after it: captain of the Bulwark or the Deepmaw, at the wheel, frames a second over thirty seconds, turning the camera. If she drops below 60 and was above, undo it and tell Master 3. Then run along Hearthholm\u2019s coast.'),
'4-38':('a: "45 places to change in 3 scripts, 0 already done, 0 don\u2019t fit, 1 modules of its own"; b: the same, "installed and read back"','Combat answers at the press (the owner: "the combat feels wonky and unresponsive"). No uploads, no screen. After 2-14 and after EVERY step that touches CombatServer, CombatClient or AnimConfig; if group 2 comes later than this, undo it first and put it back last. Then `4-38c_check_first_word.lua` in Play on the CLIENT, sword drawn, open ground, hands off for 20 s: every "shown" 1 to 3 frames, also with Incoming Replication Lag 0.06 (put it back to 0). Then points 3 to 5 of combat-weapons/install-5/README.md, two players included.'),
'4-39':('a: "3 places to change in 2 scripts, 0 already done, 0 don\u2019t fit"; b: "installed and read back"','The first light blow of a chain lands a quarter sooner (the owner chose it on a card). After 4-38; from now on 4-38 itself says "DOES NOT FIT" if run again, that is right, and to undo 4-38 undo 4-40 and 4-39 first. Look: one blow with sword, dagger and greatsword. Then the 22 second check: `4-39c_check_answer_server.lua` on the SERVER, at once `4-39c_check_answer_client.lua` on the CLIENT; its answer goes to Master 2.'),
'4-40':('a: "7 places to change in 2 scripts, 0 already done, 0 don\u2019t fit"; b: "installed and read back"','Staggers and falls are worked out before the fight, not inside one frame of it. After 4-39. Measure: fight a Bandit for 20 s and get thrown down once, the longest frame (it was 87 and 105 ms). One short and one long stagger must end standing.'),
'4-41':('"in: GrassRings 33647, GrassSystem 131663"; a second time "it is in already"','Grass comes up and sinks away in 0.3 s instead of popping. No uploads, no screen, no change of look. There is no check mode: it starts only from the grass scripts of 1 Jan 21:54, else it stops and says so. The grass code works longer while one moves, so measure BEFORE and AFTER: F2 a horse, ride thirty seconds across Vessina\u2019s meadow and thirty towards Lumengard on War Road, frames a second and the slowest frame; the same on foot. Numbers to the grass thread. Undo: `4-41u_undo_grass_flash.lua`.'),
'4-42':('a: "ready: 6 texts to change"; b: "install done" and the number of rocks no longer climbed','Mines, no uploads, after 4-36. The way into the Platinum Cave stands at the front of its crack, with a key "Go in"; the camera looks at the opening after F2 Travel at Ruby, Amethyst and Platinum. Look: F2, Travel, Platinum, 15 studs ahead, once by walking and once with the key; come out again and make sure one is not drawn straight back in; write down the line it says and the Mining level. Then Ruby, Amethyst and the key at Diamond. Table: mines/cave-doors-2jan/README-2.md.'),
'4-43':('a: "107 to do, 0 already done, 0 don\u2019t fit"; b: "done: install"','Ships (their step 3-10), no uploads. A berth deep enough at every harbour, and ships below at their real height. Look: launch from the book at Hearthholm (small ship and Bulwark), one landing below, the mooring posts at Dalbry and Ferry Isle, F2 Bulwark and Deepmaw at the spot where they were refused. Frames a second at Hearthholm\u2019s coast and below. Undo: `4-43u_undo_ship_harbours.lua`, before 3-09\u2019s.'),
'4-44':('a: "5 places to change, 0 already done, 0 don\u2019t fit"; b: "installed and read back"','Master 3, no uploads, either side of 4-43. The sea\u2019s own map takes the land as it really stands: Siren\u2019s End has water to the quay, six beaches that were never built are no longer shallow. Look: the quay at low tide, the Bulwark out at low tide, the Tables (14500, -5300) from the sea, no pale patch.'),
'4-32':('a: "fits, not in yet"; b: "BUILT: six woods, one arrives at their heart"','World, no uploads, stands alone, may go in the same turn as 3-09. Changes TravelService only. Undo: the same file with MODE "undo". In Play: F2, Travel, each of the six woods once; the Golden Wood sets one down 5 studs beside the given spot (a trunk stands there), the others on it'),
'4-15':('"Horses step on the ground: HorseStep in, HorseGait and RidingAnim changed"','After the sea (1-12). "HorseGait has been changed by someone" = it touched nothing, note it. To take the sea out later, take this out first'),
}
T={
'1':('''Before: fps High and Lowest at Halfway Rock, the Tether, Rope Harbour (wait 12 s after each jump) and aboard the Ironside at the wharf (-5983, 23, 5214), High (was 52 to 60).
1. 20 s after PLAY: `T.errors()` must say "clean". F2 opens under 60 ms.
2. The same four fps places again. 3 fps lower = read again once; still lower = note it.
3. Leviathans: F2, call Lotan, then Shaqum, 60 s each. Every one moves, nothing breaks through a body, no dark outline through water or masts. 50 fps or more.
4. Ceiling and winch: F2, tab Below, "Winch hall over the Rope Harbour", send the floor down and up once. Rock dark between its lights, nothing pops while you turn.
5. Sea: two stills of the River of Wine, from (-9730, 13, 120) towards (-9640, 2, 290) and from (-9960, 26, 120) towards (-9620, 2, 270). Violet wine, blue water beside it, no straight edge. One still of the roof in the water from (700, -2972, -2330) towards (1010, -2915, -2462).
6. Diving: dive at the wharf for a minute. Water visible, no drowning on dry land afterwards. F2, Diving: the nine animals' skins sit right, the cobbleshark's bite throws sand, the salt drake steps on the ground. The Drowned Street 58 fps or more (`diving/drowned-street/dive_cost.lua`).
7. Black sky: set the Lighting attribute AshRoof to 1 (black), look from Hearthholm and from a ship, then 0. Remove the attribute before saving. Leave SeaConfig.Dark.On alone.'''),
'2':('''Before: fps in the fight of step 2, and at the War Road (-2406, 5340) (59 to 60).
1. `T.errors()` "clean"; every F2 tab once, each new thing listed once.
2. Four bandits, 60 s with the sabre: light chain to its end, heavy, parry, block, dodge. 57 fps, each blow lands where it is seen. Then half a minute each with the Dane axe, staff and a greatsword.
3. Strikes: fire, then storm, 30 s each, 55 fps.
4. Wounds: wolf bites until a limb is marked; cut the same limb with a sword, then a mace: the cut stays.
5. Camp: set up a camp, cook one dish, eat it, sleep or sit. Stamina and hunger bars move.
6. Crouch, walk crouched, sit, lie down, stand up. Climb one wall: now it costs stamina. Nothing floats or sinks.
7. New weapon models (if 2-02 ran): hold three of them, grip in the hand.'''),
'3':('''Before: fps aboard the Ironside at the wharf and under sail, and at Lumengard's muster square (-2330, 208, 5300).
1. `T.errors()` "clean"; every F2 tab once.
2. Those three places again, with a full crew. Within 3 fps; if only the fast water is to blame (`ShipSpray.spent()`), undo 3-06.
3. Crew: sail 60 s, turn hard once. The crew stands on the deck, works, nobody in the air or in the sea.
4. Parts: F2, fit two parts on one ship; they are seen on her and her numbers change. Great ships (if in): put the Bulwark and the Deepmaw under your feet, walk the deck.
5. Rigging: storm cutter, prompt "Climb" beside the mainmast, up, rest, slide down by jumping. F2, "Ship lashed alongside": run at the rail and jump over.
6. Spray at the bow in rough water: torn ends and streaks, no white discs, no flicker.
7. Lumengard, one walk over the square by day and one look at night: people walk, nobody hangs in a wall.'''),
'4':('''Before: fps at the Coal Cave, beside a crab at Hearthholm, in the Valley, on horseback through Hearthholm.
1. `T.errors()` "clean"; every F2 tab once, each new creature listed once.
2. Those four places again, 55 fps or more beside the creatures.
3. Amaria: F2, one of each of her corrupted; each moves and strikes, its blow lands where it is seen.
4. Werewolves: WolfHis and WolfHers from F2, and the character creator's Werewolf.
5. Kobolds: F2, "Kobold home: go there", wait a minute, walk to the lift and back, strike one.
6. Drake: calm first, then hostile, until its death. Crab: `ServerStorage.WakeBoulder:Invoke("Hearthholm")`, feet don't slide.
7. Hunting: follow one track, stalk, take one hide. Whale oil: burn one cask on the sea, fps within 3.
8. Creatures (if 4-18 ran): Stooper, Cradle, the resting Elder Mind by day and in rain; the Keeper's three blows.
9. Mesh room (4-20): at Vessina the painted ground keeps its colours (not white, not grey), no new "memory budget" line in ten minutes, fps before and after: more painted ground is drawn now.
10. Horse: walk, trot, canter, gallop on flat ground, a steep hill, stairs. Hooves on the ground, the rider sits well on the hill. Fps with many horses near; too dear: lower `rays` (70) in HorseStep.'''),
}
G={'1':('Sea and the deep','before-group-1'),'2':('Fighting and camp','before-group-2'),'3':('Ships and Lumengard\'s people','before-group-3'),'4':('Creatures, hunting, oil, horses','before-group-4')}
o=[]
w=o.append
w('''# Run sheet: all script installers in four Studio turns
Version of 2 January 2027, 01:20 Brussels. For the PC thread "Build mining, smithing and market". Playtest file only; main and the test copies stay as they are.

**Get the files:** `smooth/line/line-package.zip` in the project folder. It holds every file below, already numbered, with the mode lines already set. Use ONLY these. The folders `installers\\\\sea`, `installers\\\\strikes`, `installers\\\\progression`, `installers\\\\ropes`, `hunting` and `hunting-boar-wolf` in studio-drop hold older versions.
`manifest.json` in it lists size and md5 per file. Compare both before the first group, then not again.

**Must be in the file first:** climbing (commit 3551f29b, 83,550 bytes) and the map's Vessina repairs. Models: see "First" in the tables; `park_imports.lua` is in the zip (set MODE and SET at its top). Bring back ONE set at a time and run its installer straight away.

**Models in the file** (save of 01:12, 86,310,867 bytes, all parked in ServerStorage): weapons, camp, great ships, ship parts, wolf form, kobold corner, drake, wet creature skins, Amaria's 229 and her five house signs, Shaqum, ceiling and winch hall, the grass plants. Every step can run except:
- Hunting, 4-11 and 4-13: its 13 animals are not in. Leave both out until they are; nothing waits for them.
- Strikes' and whale oil's numbers, 2-12 and 4-16: only once their pictures are uploaded.

**Each group**
1. Measure the "before" places (Play), stop Play. Backup copy with the name given.
2. Edit mode, run the files from top to bottom without Play and without saving in between. A file ending in `a ... .check` runs first; only if it says what the table says, run its `b` file.
3. An installer refuses, or says something else: do not repair it. Skip it, write down its whole answer, skip what the last column names, go on.
4. One look at the output in Edit: no red lines. One Play for the combined test below (20 to 30 minutes, `test-round.lua`).
5. Clean: save once. Not clean: find the installer by the script's name in the red line, take that one out (`MODE "undo"` in its `a` file, otherwise go back to the backup and run the group without it), test that point again, save.
6. Send me the answers that differed, the fps numbers and the stills in ONE message.

Undo files in the zip: undo_sea_playtest (1-12), undo_ashroof (1-14), undo_horse_movement (4-15), undo_oilfire (4-14), undo_ship_crews (3-02; take 3-07, 3-05 and 3-03 out first). The underground sea: `_G.BelowUndo = true`, then the same file, in the order 1-18, 1-11, 1-09, 1-08, 1-07.
Longer steps per feature, only if something is unclear: the project folder `handover\\\\`.

If 3 fps are lost somewhere for good, keep the group and tell me the place. More than 5: take out the one that causes it.
The order was run outside Studio (and twelve more times with one installer left out each time, to know what a refusal holds up) on the newest scripts we have: everything fits, 825 scripts, no rings. Models, pictures, speed and everything marked "First" could NOT be tried there.
''')
for g in '1234':
    t,b=G[g]
    w(f'## Group {g}: {t}\nBackup: `{b}`\n')
    w('| Step | File | Commit | Bytes | Good answer | First / if it refuses |\n|---|---|---|---|---|---|')
    for s,e in M.items():
        if s[0]!=g: continue
        a,r=A[s]; rs=e['runs']
        f=rs[0]['file'] if len(rs)==1 else f"{rs[0]['file']}, then {rs[1]['file'].split('_')[0]}"
        by=f"{rs[0]['bytes']:,}" if len(rs)==1 else f"{rs[0]['bytes']:,} / {rs[1]['bytes']:,}"
        w(f"| {s} | `{f}` | {e['commit']} | {by} | {a} | {r} |")
    w(f'\n**Combined test, group {g}**\n{T[g]}\n')
w('''## Not in these turns, each needs its own thread
- **Lumengard's people, the rest** (lore thread): six model packs by screen, install_town_clothes, place_life_props, place_lumengard_props and people_for_lumengard. Somebody must judge the spots. May come any time after 3-01, also after the crews: these scripts only read what 3-01 brought. The council (HALL = true) waits for the High Hall of round 3; without it HALL stays false. The clothes were tried both before and after everything else, same result.
- **The strikes' 63 pictures and whale oil's seven**: upload by screen, numbers by hand (the user's yes is given for both).
- **The owners' own look afterwards**, short: leviathans (outline, foam ring, two at once), underground sea (ride with two players), great ships and parts.
- **Group 5** stays with the map and style threads: Lumengard round 3, remaining repairs, grass, Arrendell, the woods. The grass plants are parked as ServerStorage.grass_ground_in_use: move them straight into Workspace just before their installer. The wood floors are repaired (2b67cbde, `grass-carpet/wood-floors/1-install-wood-floor.lua`, md5 3ee532a5): after ground-in-use-v3, before or after the trees; steps in `handover/grass.md` section 3. All independent of the four groups. The woods refuse if their own `0-park-imports.lua` did not run first.

## Measurements: NOT steps of the line, nothing of them stays
- **Memory** (smoothness thread, Jan 2): `M-2_memory.lua`, looks only. Six readings, the order is in smooth/flicker/README.md under Memory. In Studio the edit window, server and client share one program, so its total says nothing about a player\u2019s machine.
- **The sea script** (Master 3, Jan 2; needs the new 1-24 in the file; about five minutes, no uploads). Files in the zip: `M-1_install_sea_test.lua` (9cc08d01), `M-1_run_sea_test.lua` (cacdd439). Save the playtest file BEFORE it, then don't save again until it is out. 1: Edit mode, MODE "check" must say "14 places to change, 0 already done, 0 don't fit", then "install". 2: Play, at the sail spot with four ships, hands off, camera still, Studio in front, wait half a minute. 3: the run file on the CLIENT, about 60 s, returns the table; then once more. 4: end Play, MODE "undo" must say "14 places to change"; or close without saving. Read script ms. The first line of each table names the held pace: compare only tables with the same pace. A gain smaller than the spread of the three "everything runs" lines is no gain. Water that stands still or looks wrong during the run is meant to.

## Between groups
Groups 1 and 2 may change places. Group 3 comes after climbing. Group 4 may go before group 3. Inside a group keep the order.
''')
s='\n'.join(o).replace('\\\\','\\')
open('/tmp/pack/RUN-SHEET.md','w').write(s); print(len(s))
