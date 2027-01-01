# Repairs made in `Elysium Playtest 24dec.rbxl`, 1 January

The `.lua` files are the changed scripts as they now stand in the playtest file, named by their path. The main file does not have them.
The old sources lie in that file under `ServerStorage.DebugPassBackup`. Whoever owns a script takes the change into their own version.
`sea.py` and `lod.py` hold the exact edits (`gen.py` turns them into a Studio patch).

| Script | Fault | Repair |
|---|---|---|
| `Arrivals` (new) | seven scripts each listened to every arriving instance | one listener, work queued at 1.5 ms a frame |
| `ForestLOD` (`lod.py`) | made and destroyed far trees while riding | pools, slices, no repeated writes |
| `MeadowGround` | 2,000 studs of ground meshes at once, mesh budget ran out | nearest first, 1,300 studs, 2 ms slices, retries smaller |
| `Sea`, `SeaSurface`, `SeaRender`, `SeaLight`, `SeaField`, `SeaClear` | every corner worked out what never changes at its spot, each frame | kept per corner; the offline comparison of 128,315 values gives 0 difference |
| `DiveClient` | islands under the continent counted as 1,000 studs under water until the camera arrived | the sea ends at -1,500, as on the server |
| `AbilityService.slotOf` | Blade and Word broke with an empty second slot | an empty slot is nil |
| `ShipCrew` | `Vector3 expected, got nil` | the field is filled before `by` is cleared |
| `Workspace.StreamOutBehavior` | visited land was never let go | Opportunistic |

Layers: `../../layers_studio.lua` is `layers_fix.py` rewritten to run inside Studio (edit mode): `load({folder})`, `run(5)`, `apply()`, `undo()`.

## Measured, High, same places, Studio

| | before | after |
|---|---|---|
| Hearthholm after the full tour | 31.5 fps, 415,236 instances | 60 fps, 192,278 |
| ride at 100 studs/s, 31 s | 40 to 43 fps, 26 to 27 frames over 60 ms | 52 to 54 fps, 4 to 8 |
| layers in one plane, world / cities | 10,236 / about 10,000 | 1,942 / 544 |

Sea scripts (Sea, SeaSurface, SeaRender, SeaLight, SeaField), ms of each second:

| | before | after |
|---|---|---|
| coast, clear | 344 (60 fps) | 273 (60 fps) |
| aboard in a storm | 403 (59.0) | 361 (59.7) |
| two ships, camera aboard | 402 (59.3) | 398 (59.9), no real gain |
| dive, Drowned Street | 369 (58.2) | 257 (60.1) |

Lowest at the coast before: 36 ms a second, 60 fps. Under the continent the sea now rests: 60 fps. Not in this file, so not measured: the great whirlpool.
One reading each; two or three percent is noise.
