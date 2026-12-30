# Race parts, second version

Horns, ears, tails, fur and grafts for the playable peoples, built in code. All ten peoples were approved by the owner on
Dec 22 2026. `export.py` writes the meshes (`assets/races/parts/race_parts.fbx`) and their places
(`tools/races/race-parts.json`). Beards (`NOT_EXPORTED`) are made and shipped with the hair.

- `race_shape.py`: the shapes underneath (horn, ear, tuft, plate, band, stud) with painted vertex colours.
- `race_parts.py`: `SHAPES` (one function per part) and `PEOPLES` (slot, anchor, shapes; new entries go at the end).
- `preview.py <out> <People> [new|old] views=25,205 tag=name Slot=Shape`: a picture of a people with face, hair and
  clothes. It needs `bpy` and `scipy`, the hair branch checked out at `/tmp/hairwt` and the armour branch at `/tmp/armwt`. `PREVIEW_ARMOUR=Steel` puts a set on.

- `light_sheet.py <out.png> <People> [close] [Slot=Shape]`: male and female in Lumengard's evening light, same needs as `preview.py`.
- `body_shape.py`: the female torso (studs, with the classic clothing layout); `export_body.py` writes it to
  `assets/races/bodies/female_torso.fbx`. `PREVIEW_BODY=female` shows it in `preview.py`.

Rules shared with the armour: body sizes do not change, and a race part is hidden when a worn piece covers its R15
part. Tails leave the body 2.7 studs above the ground and stay under 2.85, below the bedroll of the Copper set (3.02).
