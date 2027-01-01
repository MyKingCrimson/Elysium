# The five leviathans: what to do in Studio (about 40 minutes)
ALLOWED Dec 30 15:04 Brussels for the PLAYTEST file only, not main. Back up the file first.

1. `install_leviathans.lua` (rules, territories, boons, hitboxes), also when an older one is in: it replaces its own scripts. Over 200,000 characters, so bring it in as a file (PromptImportFile + loadstring), not through the command bar. Report: ServerStorage.LeviathansInstallReport.
2. Import the 148 `Lev_*.fbx` from the project folder `leviathans/game-models/import/`. Leave size, turn and names as they come; the pictures are inside. They are big (up to 1,900 studs), so import a long way from the map.
3. Command bar, edit mode: `install_leviathan_bodies.lua`. Every leviathan must be reported whole; what is missing is named.
4. `install_leviathan_moves.lua` (940 KB; as a ModuleScript if the command bar refuses it).
5. Play, stand on a ship in deep water, F2, Sea tab, call each one ("Mark me" or "Hunt") and step through its stages with "Next" in the row "The hunt":
   - it rises out of the water, stands, and its own blow lands where the ring on the water was told
   - no hole or blink when it changes to a lighter body (about 2,600 and 6,500 studs away)
   - the faces live: Lotan's brows and gills before a strike, Nuru's lids blink, Labbu's throat swallows
   - what glows, glows; output window without red lines
   - "Boxes" in the row "The hunt": the red shapes lie on the claw, head, arms that strike, only while the blow lands; a ship beside them is not hit, one under them is, once; the same for somebody swimming
6. Measure one of each close by: fps, frame time, memory, before and after. Goal 60. Photos for the user.

Undo: the backup of the file, or delete ReplicatedStorage.LeviathanMeshes: then only the plain parts show again.
Checked offline: every joint lies where the baked movement puts it, however the importer turned the mesh (`offline-tests/body_test.py`, `motion_test.py`). Never run in Studio.

## Lotan alive (Jan 1 2027; the user's yes for the upload Jan 1 19:52 Brussels, playtest file only)
DONE Jan 1 21:12 Brussels: in "Elysium Playtest 24dec.rbxl" (74,565,034 bytes, backup "after-lotan-alive 1jan"). Never import her again. Seen in Play: rises head first in 3 s, ram 102 studs from the told middle at the blow (ring 120), lighter body without an empty frame, 16.7 to 18.7 ms a picture with her and 16.6 to 18.3 without on High, 16.7 and 16.6 on Lowest. Test trap: keep the camera near the ship, else the client takes the deck away and the captain falls into the sea.
1. Back up the file. Start from the playtest file as it is; Shaqum's throat on S01 is already inside `install_leviathan_moves.lua`.
2. Import the 23 `Lev_Lotan_*.fbx` from the project folder `leviathans/lotan-alive/upload/`, 8 at a time, camera over empty sky.
3. `install_leviathans.lua`, `install_leviathan_moves.lua` (both by PromptImportFile + loadstring), then `install_leviathan_living_lotan.lua`. It is all or nothing and ends with "Lotan lives: 23 pieces".
4. Play on a ship: rises head first, looks at the ship, head first in a turn, warning held with arms spread, ram lands in the ring, no tears in the skin at joints, a lighter body far away without a blink, Shaqum's throat still closed, frame rate before and after.
Undo: the backup, or take the attribute `Living` off ReplicatedStorage.LeviathanMeshes.Lotan (old film movement; the old clips fit only the old pieces, so use the backup if she looks wrong).

## Shaqum alive (Jan 1 2027; ALLOWED by the user 21:20 Brussels, playtest file only)
Goes in together with the outline through the haze (LeviathanBody, in install_leviathan_moves.lua). 12 files: nine FBX and three installers. Check also: the outline shows nothing under water, the eyes stay bright, frame time with and without (Shape's Highlight). AdminServer and AdminClient need no patch: put `planned = {}` before step 2 of install_leviathans.lua.
1. Backup. 2. Import the nine `Lev_Shaqum_*.fbx` from `leviathans/shaqum-alive/upload/`. 3. `install_leviathans.lua`, `install_leviathan_moves.lua`, then `install_leviathan_living_shaqum.lua` ("Shaqum lives: 9 pieces").
4. Play: feelers first, he bursts up head first, stands still, warning with open sickles, all three blows land in the ring, he comes up in a new hole afterwards, no Throat part (the dark of the mouth is modelled now), frames a second before and after.

## Kishar alive (Jan 1 2027; no upload; scripts only, in the same turn as Shaqum)
After Shaqum's three installers, run `install_leviathan_living_kishar.lua` (prints "Kishar lives: N pieces", or changes nothing and says why). Play: face first, then one claw, then the other; walks sideways, eight feet on uneven sea floor; before the claw both tips of the pincer stand in sight from the deck; before the stamp a leg lifts high; three blows land in the ring, each with one burst of water (wall of water up, low foam running out in a ring: if the foam goes up instead of out, swap the two numbers of `WATER.Foam.spread` in LeviathanBody); knees and claw can be shot where they are seen; frame time before and after.

## Nuru alive (Jan 1 2027; no upload; scripts only)
Needs the newest `install_leviathans.lua` and `install_leviathan_moves.lua`, then `install_leviathan_living_nuru.lua` (prints "Nuru lives: N pieces", or changes nothing and says why). Play: stage "measure" shows two lights only; stage "hunt" raises the face, then the arms; three different warnings (two arms wide apart with dim lights, one lantern far back, every light out and arms flat); the lanterns are green-blue with their ribs to be seen, never white discs, and really dim and go out; arms, lantern and the great fall land in the ring with one burst each; the lantern can be shot where it is seen; the lights go out before the fall; frame time before and after.

## Labbu alive (Jan 1 2027; no upload; scripts only)
Needs the newest `install_leviathans.lua` and `install_leviathan_moves.lua`, then `install_leviathan_living_labbu.lua` (prints "Labbu lives: N pieces", or changes nothing and says why). Play: stage "measure" shows eight rocks that come up one after another and no mouth at first; the rim comes up near the end of the 30 seconds; stage "hunt" three different warnings (stones thrown wide, a crown of sixteen legs, two legs over the rim); stones and legs strike where they are seen, one burst each; sail away: she goes down and comes up ahead, never slides; frame time before and after.
