# Race tools

Sources for the ten playable peoples' looks (Dec 14 2026, owner's pick):

- `races.js`: the one source of race scales, palettes (skin, eyes, brows/fur, markings, part dyes) and face settings.
- `faces.js`: draws the face layers (Shade, MarksUnder, Brows, Whites, Iris, Shine, Mouth, MarksOver) for the standard Roblox head. Dyed layers are drawn in white so `Decal.Color3` colours them. Style: flat ink drawing like Deepwoken's decal faces (tapered solid brows, one lash shape, flat irises, two-stroke nose, one-line mouth); no painted nose, lip or cheek shading, which looks uncanny on the plastic head (owner, Dec 14). `FACE_STYLES` holds the nineteen rolled face styles (eye shape, lids, brows, mouth, lines, special eyes) with their grades, and `GRADE_WEIGHTS` the roll chances; every people shares them; Shade and the markings belong to each people. Add a style there and export again.
- `parts.js`: the race part meshes (ears, horns, tusks, tails, antler graft, leaf growths, beard), tagged by colour channel.
- `export.html` + `export.cjs`: writes `roblox/assets/races/faces/*.png`, `roblox/assets/races/parts/*.obj`, `roblox/src/shared/RaceLookData.lua` and `RaceAssetIds.lua` (ids already filled in are kept). The faces and parts folders are cleared first, so removed layers do not linger. Each people's default face (`look.face`) must be a Common style.

```
cd roblox/tools/races
npm install
node export.cjs            # --crop 720: width of the face square, in wrap pixels
python3 ../../install/build_install_races.py
```

Then in Studio: run `install_races.lua` (edit mode), import the OBJ files into `ReplicatedStorage.RaceParts`
(one MeshPart per file, keep the file name), upload the face PNGs and put their ids in `RaceAssetIds`.

Open checks for the first Studio turn: how big the face square sits on the standard head (re-export
with another `--crop` if needed), that imported meshes keep the exported axes (front = -Z), and the
head part's height (`RaceBodies.CFG.HeadRefHeight`, 1.2).
