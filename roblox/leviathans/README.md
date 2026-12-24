# Leviathans and the sea goddess's favour

Start with "Leviathans" in `../SYSTEMS.md`. For other systems: `CONTRACT.md`.

- `LeviathanHunt.lua`, `SeaFavour.lua`, `LeviathanData.lua`, `LeviathanConfig.lua`, `LeviathanItems.lua`: rules and numbers, no Roblox calls in the first four.
- `LeviathanService.lua`, `SeaFavourService.lua`: the server shell. `LeviathanClient.lua`: words, warnings on the water, favour panel (key U).
- Tests: from this folder `luau offline-tests/hunt_test.lua`; from the repo root `python3 roblox/leviathans/offline-tests/service_test.py luau` (the real server code against stand-ins).
- `model/`: the sculpt scripts and the picture engine behind the sheets and the film (Python with numpy, numba, scikit-image, fast_simplification; three.js). They write to `/tmp/L/out`.

## Not there yet
1. Nothing has run in Studio. Not measured: frame time, memory, network.
2. The bodies are plain parts for now. Mesh import (at most 20,000 triangles a mesh, four bones a point, no weight on a root bone), the client that moves the bones, and the five animation sets come after the owner's yes to the look.
3. Climbers' blades do not reach the heart zone yet: the combat server only looks for humanoids. It has to call `LeviathanService.hit(id, zone, amount, "blade", nil, player)` for parts tagged `LeviathanZone`.
4. Fitting a great part to a ship (`LeviathanItems.Fittings`) belongs to the ships and is not built there yet.
5. Labbu's sleeping ring (scenery) belongs at `SeaConfig.SleepingRing`; the model and the reef floor there are not built yet. A taken ship's goods wash ashore through the sea's own listener on `LeviathanService.Ended`.
6. Who can be a witness needs the player attribute `House`. No system sets it yet.
7. Strike, asked by the critic: a dark, ever wilder patch of water where the head will land, a second smaller roll of the ship after the first, a thick sheet of water that falls back in streaks. The roll goes through the ships' own motion, great waves through the sea.
8. Goddess's game model (after the owner's yes), from the design critic: muscle strands where the front arm begins, fewer teeth along the neck's pale line, a slight turn of the chest against the waist, about six ship heights tall, and a light model. She is only ever built for the blessing: head out of the dark, coils and eyes behind her, the swimmer small in front (scene `blessing` in `model/scenes.js`, bodies in `model/deep.py`). Until then `LeviathanClient` darkens the sea and lets the words carry it.
9. Movement in the game follows `creatures/MOVEMENT-RULES.md`: whole poses with rest between them (`K`, `W`, `br` in `model/scenes.js` hold the times), each joint a little after the one before it, eyes before head before neck, planted feet solved (`plant`). `model/clip.py` measures which limb goes into which.

## Install order in Studio
Sea, ships, then `install/install_leviathans.lua` (built by `python3 roblox/loot/build_install.py --set leviathans`).
