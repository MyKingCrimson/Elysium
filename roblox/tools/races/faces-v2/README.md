# Faces, second look (Dec 21 2026)

`faces2.js` draws every face in four images per head (Marks, Brows, Iris, Face; the old look used up to
nine decals) as flat, tapered ink shapes that match the modelled hair. `../export.cjs` turns them into the
game's pictures and data. The other files here only make the preview sheets.

`node draw.cjs` writes `new/*.png` from `jobs.json`; `shots.py` renders them on the head with the pilot
hairstyles of PR 49 (paths at the top are local to the machine it was written on); `sheet.py` lays out the sheets.

## Second round (Dec 22)

- `jobs.json` now draws each human face in two tones. `fair` and `deep` are the same drawing; `deep` has near-black warm lines and a lighter stroke under the lip, for dark skins. A head still loads one Face image, so the budget stays at 4 images plus 2 extras.
- Lashes come in three types (`lashType`): plain, soft and wing. The wing is for about a third of the faces, and never for orcs or werewolves (`PEOPLE.fix`).
- A brow whose dye is too close to the skin has to be darkened until it shows (contrast 1.45). `jobs.json` holds the darkened values; the game needs the same rule when these faces go in.
- The orc tusks in `checks.py` are a new shape at the corners of the mouth. `Tusks_Curved` in `../parts.js` still has the old one and must be rebuilt and imported with the faces.
- `checks.py <case>` renders one check (skin, fringe, helmet; no argument lists them), and `checks_sheet.py` lays out the two sheets. Both expect the working copy in /tmp/f2 and the hair branch in /tmp/hairwt.

## Full set (Dec 22)

- All 28 faces, ten peoples and twelve extras; approved by the owner on `faces-05` to `faces-08` (project files, `faces/`).
- Rules: no two faces of a grade share eye shape and mouth; the wing lash on about a third; no blood, open wounds or red paint in any picture (uploads are moderated), so scars are pale and closed and all paint is white and dyed in game.
- `jobs.py` + `full.py` + `full_sheets.py` render the whole set, `changed.py` + `sheet_changed.py` the faces changed after the design check.
