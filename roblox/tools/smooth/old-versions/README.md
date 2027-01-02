# Stored old versions in ServerStorage, and how close the file is to the limit

Smoothness thread, Jan 2 2027. Counted in the saved file of Jan 1, 21:54 (74.6 MB). The file on the PC is newer: run `S-1_old_versions.lua` with MODE "check" there, it says where a count differs.

## Nothing needs these 31 folders
No game script and no script of the package names them. Nothing in the world points into them. They hold about 12,000 pointers to the world, which is why the script labels them first.

| folder | things | own data in the file, KB | what |
|---|---|---|---|
| GrownBefore | 24,196 | 191 | Arrendell, vines, cypress before Dec 31; undo of install-grown.lua |
| Auramvale_Old | 8,353 | 168 | the earlier Aurumvale |
| SirensEnd_Old | 7,614 | 156 | earlier Siren's End |
| Land_Wine_Before | 7,388 | 139 | earlier state of that place |
| LumengardCity_Old | 6,909 | 138 | earlier Lumengard |
| Land_Pass_Before | 6,772 | 244 | earlier state of that place |
| VHQ_Removed | 6,069 | 167 | pieces taken out of Vessina |
| Land_Bridge_Before | 4,794 | 125 | earlier state of that place |
| WindingWaysOld | 4,702 | 41 | earlier lanes |
| Land_Aurumvale_Before | 3,946 | 90 | earlier state of that place |
| CoinRoadOld | 3,791 | 62 | earlier state of that place |
| BridgeLand_Old | 2,040 | 74 | earlier state of that place |
| SouthSquareOld | 1,933 | 30 | earlier state of that place |
| Land_Siren_Before | 1,730 | 62 | earlier state of that place |
| Land_Ridge_Before | 1,371 | 49 | earlier state of that place |
| SirensEndOld | 930 | 25 | earlier state of that place |
| WoodRepairOut | 722 | 32 | pieces taken out of the woods |
| LumengardGateBefore | 718 | 14 | earlier state of that place |
| GreatFiveOld | 466 | 4 | earlier landmarks |
| GateCorridorRemoved | 418 | 8 | earlier state of that place |
| PT21_Removed | 389 | 4 | earlier state of that place |
| HearthholmBefore | 248 | 11 | earlier state of that place |
| WineRiver_Old | 246 | 14 | earlier state of that place |
| TallVessinaOld | 190 | 3 | earlier state of that place |
| StreetLeftovers_Old | 185 | 6 | earlier state of that place |
| WallTestBefore | 121 | 4 | the Wall test |
| TallGateOld | 104 | 2 | earlier state of that place |
| OldBridge_Old | 75 | 1 | earlier state of that place |
| TreesBefore | 35 | 2 | earlier state of that place |
| LumengardCity2_Old | 30 | 0 | earlier state of that place |
| WoodRepairOld | 14 | 0 | earlier state of that place |
| **together** | **96,499** | **1881** | plus about 320 KB of shapes only they use |

## Stays, something still names it
OldVillagers (people_for_figures.lua puts them back from it), ArmourMeshesBefore, MineJoinUndo, MineGroundBackup, BoulderGroundBefore, GrassBefore2d, WoundPiecesBefore, OldWeapons, every newer undo folder of Jan 2, all script backups. Building sets (*_Kit, 4.8 MB of shapes) belong to World. MineImport (4.6 MB, 1,653 things) is still named by the mines' tools: World and the mines decide once the caves are finished.

## How it comes out and back
1. MODE "check". 2. "label", save. 3. File, Save a copy as "Elysium old versions 2jan.rbxl": a whole copy of the place. 4. MODE "out" with ARCHIVE = that name, save.
Back: open that copy, copy the folder, paste it into ServerStorage, MODE "relink". A pointer whose piece has moved or is gone stays empty, never wrong. Tried in a stand-in only, not in Studio. Waits for the owner's yes.

## Forecast of the file's size
Limit: 104.86 MB (104,857,600 bytes, Roblox's documentation). Now, after 4-46: 88.83 MB. Room: 16.0 MB.
Measured price of things: a placed mesh about 65 bytes, a ground wedge 36, a part 14 (1,000 placed meshes = 0.065 MB). One new shape with its full collision shape about 5 KB, as a plain box almost nothing.

| what | plants laid by rule | every plant stored as a piece |
|---|---|---|
| sea floor, 87 meshes and scripts | 0.4 to 1.5 | same |
| new grass, 21 shapes as boxes | 0.1 | same |
| Diamond Cave as a true cave (guess from the other caves) | 0.5 to 1 | same |
| new shapes of six woods, 72 to 92 each, at 5 KB | 2.5 to 3 | same |
| Elven Wood, placed | 0.3 | 4 to 16 |
| Vine Wood, placed | 0.3 | 4 to 12 |
| Old War Wood, placed (counts from battle-zones.json) | 0.3 | 0.3 to 0.5 |
| Golden, Hollow, Working, placed (not drawn out yet) | 0.9 | 3 to 15 |
| **file at the end** | **94 to 96** | **104 to 138, over the limit** |

The wide span on the right: the lower number is a quarter of the density in the approved pictures, the upper one the full density over a whole wood of about 850 studs across. The Elven picture has about 4,250 meshes on 100 x 100 studs.

**So:** small plants, blossoms and mushrooms must not be stored one by one. They go the way the wood floors already go (GrassWoodFloor: laid by rule near the player, same look, same place every time). Big single things, ruins, banners and wagons stay real pieces. That is also the only way for the frame rate.

**Where room can be won, without any loss to the eye:** collision shapes are the largest part, 32 MB of the 74.6. 3.6 MB of them belong to meshes nobody can touch and no ray asks for: as boxes they cost nothing. MineImport 4.6 MB once the caves are done. Old versions about 2.2 MB. New imports: everything nobody stands on comes in with CollisionFidelity Box.
