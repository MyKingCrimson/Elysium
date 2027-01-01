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

## Second round, 1 January: the owner's bug list

Saved 06:10 Brussels, 73,364,084 bytes. Old ship sources: `ServerStorage.ShipsBackup1jan`. This folder holds the scripts as they stand in that file.

| Part | Fault | Repair |
|---|---|---|
| Ships (`ReplicatedStorage.Ships.*`, `ShipService`, `MusterService`, `ShipBoot`) | plain stand-ins, old code | PR 70 (8c5dac6a) merged three ways over the file's own version; ten hulls in `ReplicatedStorage.ShipMeshes` (full, Fits, Far, Wreck). The hull meshes are not solid: unseen `WalkFloor`, `WalkRamp`, `WalkSide` parts carry people |
| `ShipClient`, `ShipStation` | an open menu kept the mouse for good | reads `MenuOpen`, takes the mouse back |
| `CityGates`, `CityGatesClient` | copies made by count, hop lost the height, streets waited for with an old gatehouse | copying by time, prestream 150 behind the gate, hop keeps the height, gatehouse looked up again |
| Map (no script) | Vessina Gate6 and Kairos Gate2 led onto a drop | `CityShells["Vessina Sangrata"].Gate6Bridge`, `CityShells["The City of Kairos"].Gate2Terrace` |
| `MineConfig`, `MineView`, `MineWorks` | Delve too light, blocked ways, holes, flat Amethyst | `Light.Sites`, `Mends`, `Tints`; `MineWorks.meant` |
| `InnerWater` (new), `DiveClient`, `DiveScene`, `DiveService` | the mines' water was not the sea's | the same strokes and breath in inner water |
| `CraftAnim`, `CraftClient`, `WeaponAnims` | swing hid the rock and pushed forward | both hands on the shaft, no step, view past the shoulder |
| `SkySystem`, `LensFX` | suns, moon and stars through leaves | collision groups `SkyShade` / `SkyRay` and `TREES` by name; hidden trees of a drawn clump still count |
| `ProgressionClient` | "Place points" lay over the ship and mining plates | moved left, above the character plate |

Measured in Studio, High, one reading each: sailing 27 to 33 fps before, 57 to 60 after. Seven mines 60 (worst frame 21 to 50 ms). Outside, seven places walked, 52 to 60.
Gates: fifteen walked in, 42 to 59 fps; one (Vessina Gate4) walked out. Worst single frame at a hop 115 to 514 ms, **over the budget in Vessina**.
Not tested: two players, Lowest, battles and wrecks with the new models, seven of the ten hulls under sail, climbing out of the Delve's water. `EditableMesh` memory budget is reached in the mines (a warning, ground meshes come smaller).

## Third round, 1 January, 06:30 to 08:00: the whole game checked

Nothing new went in. Four repairs, file 73,364,593 bytes.

| Script | Wrong | Now |
|---|---|---|
| `CityGates` | `RequestStreamAroundAsync` put 8,000 to 12,000 instances into one frame, again every 8 s near a gate | a second replication focus (`AddReplicationFocus`) on the far courtyard within 400 studs, taken away beyond 550 |
| `DiveClient` | over stones just under the surface it dived and surfaced for ever | the dive is not entered where the ground is shallower than `Leave` |
| `SeaRender` | the sea ran at full pace while the player was deep in a mine | deep in a mine (60 studs from its mouth) it runs at the slow pace |
| `RecipeConfig` | `SteelmawPants` is no item, the craft failed | `SteelmawGreaves` |

| Measured in Studio | Before | After |
|---|---|---|
| Vessina Gate1, worst frame | 503 ms, repeated every 8 s, 48 fps | 149 ms once, 56 fps |
| Other gates, worst frame | 115 to 514 ms | 120 to 219 ms |
| Sapphire's hall, High | 41 fps | 60 fps |

Passed, High: 89 places in four directions (84 hold 56 to 60, the other five dip while they load: 34 to 54), ten ships under sail 57 to 60, a battle to the sinking, out of the Delve's water, riding, menus, a fight with two bandits. Lowest: six places 60, Vessina Gate2 53 for a moment. Crafts: 402 recipes checked, self test 33 of 33. Two players: same deck under sail (3.6 studs apart throughout), through a gate together, a hit counts; two games and a server on one PC gave 37 to 60 fps.

Over the budget or not tested: 0.1 to 0.2 s at a city gate (the engine placing city parts), F2's first opening 0.4 s, a phone, a real mouse at the wheel, Roblox's own lowest graphics level. Studio's process grew from 14.3 to 15.3 GB over the tour; instances always fell back.

## Ready for the next Studio turn (offline, 1 January 17:30, NOT in the playtest file yet)

**F2's first opening.** `AdminClient` built every row of every tab in one frame (390 ms). Now:
- The window opens as soon as the server's list is there; the tabs fill themselves with at most 3 ms of building per frame (`BUILD.Slice`).
- Items and Crafting are long lists where only the rows in sight exist (`longList`). Tested outside Studio with 1,000 rows: 13 exist at a time, scrolling and searching show the right ones.
- No tab, row or button was taken out. `_G.AdminMenu.open(true)` now returns before the tabs are finished; `.tab(name)` waits for its tab.
- To install: replace `StarterPlayer.StarterPlayerScripts.AdminClient`. Check: worst frame while opening, all tabs there, search, Give in Items and Crafting, F2 twice quickly.

**Pictures that fail to load.** The two ids on record, 93333627630811 and 86272871374997, are no pictures of ours. They are texture packs Studio made itself for `MaterialService.WS_rock_sea_a` and `WS_rock_sea_b`; all six pictures in those two are set. No new pictures and no other pictures are needed, the packs must be made again:
1. After a start, take the failing ids from the Output (the night check counted 13; only these two were written down).
2. `python3 roblox/tools/smooth/asset_users.py <place.rbxl> <ids>` names who uses them.
3. For packs: run `repack.lua` on those surfaces in Edit, save, start again, compare the Output. Not tried in Studio yet.
