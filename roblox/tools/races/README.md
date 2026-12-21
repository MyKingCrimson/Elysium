# Race tools

Sources for the ten playable peoples' looks (Dec 14 2026, owner's pick):

- `races.js`: the one source of race scales, palettes (skin, eyes, brows/fur, markings, part dyes) and face settings.
- `faces-v2/faces2.js`: draws the faces (see `faces-v2/README.md`): `FACES` and `GRADES` hold the twenty-eight rolled faces, `PEOPLE` and `MARKS` what each people changes, `EXTRAS` the picked extras. The first look (`faces.js`, up to nine decals per head) is in the git history before Dec 22 2026.
- `parts.js`: the race part meshes (ears, horns, tusks, tails, antler graft, leaf growths, beard), tagged by colour channel.
- `export.html` + `export.cjs`: writes `roblox/assets/races/faces/*.png` (each picture once; names that draw the same picture are aliases), `roblox/assets/races/parts/*.obj`, `roblox/src/shared/RaceLookData.lua` and `RaceAssetIds.lua` (ids already filled in are kept). The faces and parts folders are cleared first. Stops when a people's default face (`look.face`) is not Common, or when two peoples draw different pictures under one name.

```
cd roblox/tools/races
npm install
node export.cjs
python3 ../test_race_faces.py /path/to/luau
python3 ../../install/build_install_races.py
```

Then in Studio: upload the face PNGs (one sheet at a time, stop at any moderation notice), put their ids in
`RaceAssetIds.lua` and rebuild the installer, import new OBJ files into `ReplicatedStorage.RaceParts` (one
MeshPart per file, keep the file name), and run `install_races.lua` in edit mode. It stops without changing
anything while a picture has no id.
