# Room for the meshes that move (2 January 2027)

"Failed to create empty EditableMesh ... memory budget": a screen has room for about eight growing editable meshes (20,000 triangles each; a finished one of fixed size takes less). Roblox gives no official number; eight is what developers report. All sizes below are worked out from the code and the saved file, not read in Studio.

| who (client) | keeps | size at High | moves? |
|---|---|---|---|
| MeadowGround, painted land | one or two per 360 stud piece within 1,300 studs, 41 pieces at Vessina, Astorre and Aurumvale | Vessina 303,000 triangles, Astorre 281,000, Lumengard 238,000, Aurumvale 211,000, Arrendell 170,000: 9 to 15 rooms | no |
| SeaRender | the water round the eye | about 13,000 triangles, 1 room | yes |
| SeaCoast | rough shore beyond the loaded land, about 20 tiles of 512 triangles and blocks | under 1 | no |
| SeaCollar 8, SeaGlint 1, SeaVault 1, rivers 2 and falls, DiveScene 2, fish and sack | small | about 1 together | most |
| ShipSpray | five per ship | under 1 per ship, fixed | yes |
| MineView | every recoloured crystal and mended rock, for as long as one plays | their models | no |
| OilView (new tonight) | strokes 1, films | 1 whole room EACH: it looks for the sea's helper by its old name SeaMesh and keeps growing meshes | yes |

Painted land takes the whole budget. When it is full the land gives up pieces and keeps asking; its test for spare room (added by this thread on Jan 1) opens a second growing mesh each time and adds lines to the console.

**Repair:** what never changes again becomes plain content (`CreateDataModelContentAsync`, module `StillMesh`) and the editable mesh is thrown away: land, rough coast, crystals. The whale oil's meshes get a fixed size. Refused, or switched off (`workspace` attribute `StillMesh` = 0): everything goes on as before.

**Tried outside Studio** (`test.py`, Vessina's real ground, 8 rooms): before 1 refusal, 99,612 triangles painted, up to 8 rooms used; after none, 303,884 painted, no room used when finished. Installer: 16 places in 5 scripts on the whole line of installers, second run changes nothing, undo is exact.
**Not known:** whether the engine keeps vertex colours in plain content (look at the land first), and fps: three times as much painted land is drawn round Vessina now. Too dear: lower `Reach` (1300) in MeadowGround.

Order: after the sea and after the whale oil. If one of them is installed again, run this again after it. The sea's NEXT update will refuse until this is undone (MODE "undo") or the sea's source has the lines.

## Bare land in the stills of 2 January

`whyground.lua` (Play, client, 20 s, only reads) says why no painted ground or grass is drawn where you stand. `jump_server.lua` (Play, SERVER) jumps so that the land follows: a jump of an anchored character on the client never reaches the server, which then goes on sending the land of the old place.
All 1,472 `Ground.G_/R_` models have LevelOfDetail = StreamingMesh: until the real land comes the engine shows a smooth stand-in, on which nothing can be painted or grow. None of tonight's installers changed a script of the grass or the painted ground except GrassReactions (one word) and 4-20.
Tested with a stand-in for three cases (no land, all there, land without paint); the cause itself is not proven until `whyground.lua` has run at Vessina and the War Road.
