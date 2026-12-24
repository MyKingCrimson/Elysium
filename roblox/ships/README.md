# Ships

Sailing and ship combat for Elysium. Start with "Ships" in `../SYSTEMS.md`.

- `Ship*.lua`: the game code. Everything marked "pure" there runs in the plain Luau tool.
- `offline-tests/`: from this folder, `luau offline-tests/sim_test.lua`, `fight_test.lua`, `world_test.lua`, `camera_test.lua`.
- `model/jaeger.py <out folder>`: builds the Jaeger (glb, textures, numbers); add `oak` for the Onsrun white-oak, all timber, because bone means Siren's End. Needs `numpy`, `pillow`, `bpy`.
- `film/`: the test films. `run_sail.lua` and `run_fight.lua` print what the game code does on the sea thread's waves; `film.js` draws it. Copy the sea code to `film/sea/` first (ignored by git). The films are drawings, not Roblox.

## Install order in Studio (not done yet)
1. The sea thread's `ReplicatedStorage.Sea`.
2. The Jaeger's meshes, grouped as `ReplicatedStorage.ShipMeshes.Jaeger` in ship space; `OpensFrom` / `OpensTo` on the sails from `jaeger.json`; `Falls` = true on every mesh its `mast.falls` names, sails included. The white-oak (`ShipMeshes.WhiteOak`) is built on the Jaeger's lines: scale it by 0.84.
3. `install/install_ships.lua`.

## Check first in Studio
String requires (`require("./ShipConfig")`), `BulkMoveTo` on collidable hull meshes with a character on deck, the camera at the wheel on touch and gamepad, two players on one deck, fps on High and Lowest, water showing inside the hull, the mast falling (F2, Mast), smoke and flames on Lowest.

- `offline-tests/big_sea_test.lua`: every hull on the sea thread's real waves and one great wave (needs `film/sea/`).
