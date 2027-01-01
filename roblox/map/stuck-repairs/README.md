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
