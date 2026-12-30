# Burning whale oil

One cask is a flare, several are a wall of fire. Rules and API: `roblox/SYSTEMS.md`, section "Burning whale oil".

- `src/` the modules, `patches.py` what the installer changes, `../install/install_oilfire.lua` the installer (built by `python3 roblox/loot/build_install.py --set oilfire`; run in Edit mode; also needs the sea and the ships for drift and damage, works without them).
- `test/` offline tests of the sums and of server and screen against a stand-in engine.
- `textures/` the pictures (own gas simulation): `oil_great1..3` the great fire, `oil_film` the burning oil on the water, `oil_lick` and `oil_lick2` low flames, each life in sixteen moments (particle flipbooks), `oil_glow` the flare; `make_great.py`, `make_film.py`, `make_flames.py` make them. After uploading, write the ids into `OilConfig.Sheets` (great.image, image2, image3, film.image, lick.image, lick.image2, glow.image).

Owed in Studio: whether Neon shows a picture times corner colours (else `oil_film` needs another way); the low flames thrown by `Emit` keep to the moving water; fps High and Lowest with twelve fires, storm and four ships; flame pictures' order against foam and spray; the sea's red light (`SeaRender.shine`).
