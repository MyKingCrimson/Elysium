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

Lotan alive (Jan 1 2027, offline, NOT uploaded, needs the user's yes): new FBX of Lotan only (166 joints, from `model/lowpoly/rig2.py`, written by `SRC=/tmp/g/out2 fbx.py`; 27 files in the project folder `leviathans/lotan-alive/upload/`), then the attribute `Living` = true on `ReplicatedStorage.LeviathanMeshes.Lotan`. Without that attribute she plays the old clips.
