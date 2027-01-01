# Large ship parts and small upgrades: what goes up, and in which order

The user's yes: Jan 1 2027, 21:27 Brussels, card "May the large ship parts and the small upgrades be uploaded into the playtest file?", "Yes, upload both". For the PLAYTEST file only. Never run in Studio so far.

## Uploads: 24 files, 696 meshes, no pictures

Two files for each of the twelve ships: `<Ship>Parts.glb` (25 meshes, the twelve large parts) and `<Ship>Works.glb` (33 meshes, ten small upgrades of three steps). Together 785,314 triangles and 59 MB. The largest mesh has 17,888 triangles. Their pictures lie on the ships already in the file. Nothing red of blood, no open flesh, no signs on sails.

## Order in Studio (after the coordinator's GO)

1. The crews and the two great ships must be in (`great-ships/`). Backup of the file as it stands then, and fps at Siren's End with two bare Jaegers side by side.
2. File > Import 3D, the 24 files: in studs, scale 1, up and front axes untouched, "anchored" on, into the workspace, no rig, no merging of meshes, file names as names.
3. `1_setup_ship_parts.lua` with MODE "check": names whatever is missing, doubled, turned or of a wrong size. Then MODE "build".
4. `2_install_ship_parts.lua` with MODE "check", then "install": 69 small patches in 13 scripts. Either all fit or nothing is written. Lines of other installers stay. It fits before and after the rigging, card, gear and whale oil installers (dry run on "after-mine-joins 1jan 2043").
5. Play, F2, tab Ship: fit one large part and press "Small works" four times on a skiff and on a Jaeger. Look at the page Works in the ship's book, drop her mast (streamer and blocks go with it), sail 250 studs away (third steps stay in sight).
6. Fps again with two fully fitted Jaegers side by side, near and at 300 studs, and client memory. Save only when the loss is within 3 fps and 60 fps hold.

Way back: `2_install_ship_parts.lua` with MODE "undo", then `1_setup_ship_parts.lua` with MODE "undo".

The water round the ships has its own small installer (ships/water/install_ship_water.lua, no uploads): before or after this one. Without it the Wave-board keeps less water off the deck to the eye only.
