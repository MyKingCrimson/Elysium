# Burning whale oil

One cask is a flare, several are a wall of fire. Rules and API: `roblox/SYSTEMS.md`, section "Burning whale oil".

- `src/` the modules, `patches.py` what the installer changes, `../install/install_oilfire.lua` the installer (built by `python3 roblox/loot/build_install.py --set oilfire`; run in Edit mode; also needs the sea and the ships for drift and damage, works without them).
- `test/` offline tests of the sums and of server and screen against a stand-in engine.
- `textures/` the flame pictures (own gas simulation) and the script that packs them. After uploading, write the ids into `OilConfig.Sheets`.

Owed in Studio: fps High and Lowest with twelve fires, storm and four ships; flame pictures' order against foam and spray; the sea's red light (`SeaRender.shine`).
