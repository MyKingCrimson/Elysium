# Ships

Sailing and ship combat for Elysium. Start with "Ships" in `../SYSTEMS.md`.

- `Ship*.lua`: the game code. Everything marked "pure" there runs in the plain Luau tool.
- `offline-tests/`: from this folder, `luau offline-tests/sim_test.lua`, `fight_test.lua`, `world_test.lua`, `camera_test.lua`.
- `model/jaeger.py <out folder>`: builds the Jaeger (glb, textures, numbers); add `oak` for the Onsrun white-oak, all timber, because bone means Siren's End. Needs `numpy`, `pillow`, `bpy`.
- `ui-lab/`: the ship's book and the HUD without Studio. `python3 ui-lab/run.py ui-lab/tour.luau <out> --ship <picture of the ship>` presses the buttons and writes every page as a picture; `helm.luau` tests the wheel, `--clear 1` leaves the ground see-through.
- `offline-tests/run_service.py`: the real CompanyService, ShipService and F2 handler on a stand-in server: a voyage from buying to sinking.
- `film/night/`: scenes drawn with the sea thread's tool (project files `sea/viewer/`): `shots.js`, `voyage_scenes.js`, `voyage.js`, cut by `cut.py`.
- `film/`: the test films. `run_sail.lua` and `run_fight.lua` print what the game code does on the sea thread's waves; `film.js` draws it. Copy the sea code to `film/sea/` first (ignored by git). The films are drawings, not Roblox.

- `Muster.lua`, `MusterService.lua`, `ShipStation.lua`, `MusterClient.lua`: players as crew. `offline-tests/crew_test.luau` runs five fake players on the real services, `ui-lab/crew.luau` the client side.
- `STUDIO-TURN.md`: what to test with two real players.

## Install order in Studio (not done yet)
1. The sea thread's `ReplicatedStorage.Sea`.
2. The Jaeger's meshes, grouped as `ReplicatedStorage.ShipMeshes.Jaeger` in ship space; `OpensFrom` / `OpensTo` on the sails from `jaeger.json`; `Falls` = true on every mesh its `mast.falls` names, sails included. The white-oak (`ShipMeshes.WhiteOak`) is built on the Jaeger's lines: scale it by 0.84.
3. The parts one can fit: `jaeger-fits.glb` and `whiteoak-fits.glb` as `ShipMeshes.JaegerFits` and `ShipMeshes.WhiteOakFits`, names kept (`Fit_...`), same scale as the hull. A SurfaceAppearance `ShipMeshes.Pale` (pale cloth picture) for dyed sails.
4. `install/install_ships.lua` (it also patches GameServer, ItemData, Admin and the F1 key list).

## Check first in Studio
String requires (`require("./ShipConfig")`), `BulkMoveTo` on collidable hull meshes with a character on deck, the camera at the wheel on touch and gamepad, two players on one deck, fps on High and Lowest, water showing inside the hull, the mast falling (F2, Mast), smoke and flames on Lowest.

- `offline-tests/big_sea_test.lua`: every hull on the sea thread's real waves and one great wave (needs `film/sea/`).
