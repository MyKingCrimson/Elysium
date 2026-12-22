# Race tools

Sources for the ten playable peoples' looks (Dec 14 2026, owner's pick):

- `races.js`: the one source of race scales, palettes (skin, eyes, brows/fur, markings, part dyes) and face settings.
- `faces-v2/faces2.js`: draws the faces (see `faces-v2/README.md`): `FACES` and `GRADES` hold the twenty-eight rolled faces, `PEOPLE` and `MARKS` what each people changes, `EXTRAS` the picked extras. The first look (`faces.js`, up to nine decals per head) is in the git history before Dec 22 2026.
- `race-parts.json`: the race part meshes (ears, horns, tusks, tails, fur, grafts, branches), written by `models/races/export.py` together with `assets/races/parts/race_parts.fbx`. The first meshes (`parts.js`, OBJ files) are in the git history before Dec 22 2026.
- `export.html` + `export.cjs`: writes `roblox/assets/races/faces/*.png` (each picture once; names that draw the same picture are aliases), `roblox/src/shared/RaceLookData.lua` and `RaceAssetIds.lua` (ids already filled in are kept). The faces folder is cleared first. Stops when a people's default face (`look.face`) is not Common, or when two peoples draw different pictures under one name.

```
python roblox/models/races/export.py       # only after changing a race part (needs bpy)
cd roblox/tools/races
node export.cjs
python3 ../test_races.py /path/to/luau
python3 ../../install/build_install_races.py
```

Uploading the faces: `pack_faces.py <batches> <out>` packs the pictures into `faces-<n>.bin`, and `upload_faces.lua`
(command bar, Edit mode) uploads one such file per run and keeps the ids in `ServerStorage.RaceFaceIds`. Look for a
moderation notice after each run; the script stops at the first refused picture and never sends it twice.

Then import `race_parts.fbx` and run `install_races.lua` in edit mode. It takes the ids from `RaceFaceIds` and stops
before changing any script while a picture id or a mesh is missing. Copy the ids into `RaceAssetIds.lua` afterwards.
