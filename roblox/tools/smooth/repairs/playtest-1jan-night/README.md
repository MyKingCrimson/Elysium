# Night of Jan 1 2027: what went into the playtest file after Lotan

Saved 21:54 Brussels, 74,578,922 bytes. Copy: project folder `smooth/backups/Elysium Playtest 24dec.after-safety-net 1jan 2154.rbxl`.

- Seven small repairs: `../playtest-1jan-evening/install_small_repairs.lua` (CreatureService, AdminServer, CaveLook, GameServer, ItemData, ControlsData, AdminClient).
- Safety net: `roblox/safety/` (ServerScriptService.FallRescue replaced, ServerScriptService.StuckPlaces new, old FallRescue in ServerStorage.SafetyInstallBackup) and 665 unseen landings in `Workspace.ElysiumMap.StuckMends`.
- `WaterSystem.lua`, `MeadowGround.lua` (here, whole): a growing editable mesh reserves the largest size. The painted land took all room, so rivers near Vessina did not get their moving water and both asked again about once a second ("Failed to create empty EditableMesh", 182 in 197 s). Rivers now keep a mesh of fixed size; the land leaves room for one more and waits 10 s when nothing is left to put away. After: 3.

Who writes one of these scripts whole takes the change in.

Measured on High, one player: Vessina harbour on foot 59 fps, F2 44 ms, Lumengard 59, mines Lead 60, Ruby 59, Emerald 60, Sapphire 56, Amethyst 55; woods 57 to 60, VineWood 48; meadow (-7700,-3200) clear and fog 60; four bandits 53, worst frame 167 ms. Aboard at Hearthholm's wharf 35 (SeaClient about 7 ms a frame): with the sea thread.
Not tested: gear duplication (gear is not in yet), two players.
