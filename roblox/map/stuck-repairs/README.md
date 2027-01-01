# Repairs against getting stuck: Vessina and Lumengard

Edit mode, playtest file only. No uploads. Every installer has MODE "check" (changes nothing), "build" and "undo"; tested offline with Lune on the saved file of Jan 1 2027, 21:54.

Order in one Studio turn:
1. `roblox/safety/install_ground.lua` (smoothness thread) must be in already.
2. Put `VessinaRepairData1..3` and `LumengardRepairData1` as ModuleScripts into ServerStorage.
3. `install_vessina_repair.lua`: 1,603 parts changed, 3,209 new, 108 landings of `ElysiumMap.StuckMends` put into `ServerStorage.VessinaLandingsAway`.
4. `drop_places.lua`: takes (-5468, 122, 2525) and (-5253, 158, 2530) out of `ServerScriptService.StuckPlaces`; they are good ground after step 3. Undo puts the old script source back.
5. `install_lumengard_repair.lua`: 1,074 new, no existing part changed. Fits with round 2 alone and with rounds 3 and 4.

Changed parts keep their old state in attributes (`VR_*`), new parts lie in folders `VessinaRepair` and `LumengardRepair`.
After the turn the data modules can leave ServerStorage; undo does not need them.

`hollows-after-repair.txt`: the known hollows of Vessina after the repair, walked offline.

## Siren's End, Aurumvale, River of Wine (each for a later turn, independent of each other)

- `install_sirens_end_repair.lua` + `SirensEndRepairData1`: 197 unseen boxes cut down to the eaves or switched off, 249 meshes carry (roofs as hulls; skull, giant, ribs, rocks, hall as drawn). No new parts.
- `install_aurumvale_repair.lua` + `AurumvaleRepairData1..3`: 1,611 house boxes fitted, 967 meshes carry, 1,690 unseen wedges under the roofs.
- `install_river_repair.lua` + `RiverRepairData1`: 1,349 new parts (ground over 19 pits, floors and blocks under the terraces), 34 meshes carry. Only after Vessina's repair.

Meshes that carry get their new collision through `AssetService:CreateMeshPartAsync` from their own mesh id and `ApplyMesh`; nothing is uploaded, undo sets the old fidelity. That step cannot be tested offline: try one mesh first and compare `CollisionFidelity` and a raycast with what is drawn.

## Small spots (`install_spots_repair.lua` + `SpotsRepairData1`, 257 new parts, no existing part changed)

- two pits beside the gold mine's mouth, about (1405, -6266) and (1464, -6302): mountainside laid over them, 254 wedges
- pocket under the fishing bay at (324, -2586): one unseen block
- trough between the last house and Vessina's town wall at (-5991, 1121): two pieces of ground; only after Vessina's repair
- (-5430, 4895) is the second mouth of the amethyst mine and stays open; do not lay ground there
- after it, a walk of 800 x 800 studs round the mine finds 803 places of 648,096 without a way out on foot, all small steep slopes climbing solves; the closed pocket at (1473, 329, -6301) is no longer reached

## Places of Amaria's corrupted (`install_amaria_places.lua`)

Markers `amaria.back`, `amaria.held`, `amaria.seen`; `amaria.known` and `amaria.inquisition` wait for round 3 of Lumengard (run it again then), `amaria.rest` comes with round 4. The two in Hearthholm lie inside the village's SafeZone.
