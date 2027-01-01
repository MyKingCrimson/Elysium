# The Sovereign's bulwark and the Deepmaw: what goes up, and in which order

The user's yes: Jan 1 2027, card "Monsters and great ships", for the PLAYTEST file only. The main file stays untouched. Never run in Studio so far.

## Uploads: eight files, 162 meshes, three new pictures

| File | Meshes | Triangles | New pictures in it |
| --- | --- | --- | --- |
| Bulwark.glb | 36 | 50,572 | none |
| BulwarkFits.glb (upgrades one can see) | 18 | 3,792 | none |
| BulwarkFar.glb (from afar) | 6 | 355 | none |
| BulwarkWreck.glb | 12 | 13,074 | none |
| Deepmaw.glb | 51 | 66,302 | finskin, eelskin, oldbone |
| DeepmawFits.glb | 18 | 3,792 | none |
| DeepmawFar.glb | 6 | 475 | finskin, eelskin |
| DeepmawWreck.glb | 15 | 23,577 | eelskin |

- The pictures are hide, fin skin and old bone, 512 x 512, grey-green and ochre. Six copies go up, because three files hold them. Nothing red, no blood, no open flesh, no signs on sails.
- No mesh over 20,000 triangles, none over 2,048 studs.
- All other timber, iron, rope and cloth is taken from the ten ships in the file. NEVER import those ten again.

## Order in Studio (after the coordinator's GO)

1. Backup of the playtest file as it stands. Fps at Siren's End before anything.
2. File > Import 3D, the eight files: in studs, scale 1, up and front axes untouched, "anchored" on, into the workspace, no rig, no merging of meshes. Keep the file names as names.
3. `1_install_ship_crews.lua`, Edit mode. It stops by itself when a ship script has changed since "part-1-done 1jan 1945". NEVER `install_ships.lua`.
4. `2_setup_great_ships.lua` with MODE "check": it names every piece that is missing, doubled, turned or of a wrong size, and changes nothing. Then MODE "build". It moves the ships into `ShipMeshes`, lays their floors, stairs and rails, and puts both on sale and into F2.
5. Play: rows 17 and 19 of STUDIO-TURN.md.

Way back: `2_setup_great_ships.lua` with MODE "undo" FIRST, then `undo_ship_crews.lua`.
