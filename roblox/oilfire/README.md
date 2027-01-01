# Burning whale oil

One cask is a flare, several are a wall of fire. Rules and API: `roblox/SYSTEMS.md`, section "Burning whale oil".

- `src/` the modules, `patches.py` what the installer changes, `../install/install_oilfire.lua` the installer (built by `python3 roblox/loot/build_install.py --set oilfire`; run in Edit mode; also needs the sea and the ships for drift and damage, works without them).
- `test/` offline tests of the sums and of server and screen against a stand-in engine.
- `textures/` the pictures (own gas simulation): `oil_great1..3` the great fire, `oil_film` the burning oil on the water, `oil_lick` and `oil_lick2` low flames, each life in sixteen moments (particle flipbooks), `oil_glow` the flare; `make_great.py`, `make_film.py`, `make_flames.py` make them. After uploading, write the ids into `OilConfig.Sheets` (great.image, image2, image3, film.image, lick.image, lick.image2, glow.image).

Owed in Studio: whether Neon shows a picture times corner colours (else `oil_film` needs another way); the low flames thrown by `Emit` keep to the moving water; fps High and Lowest with twelve fires, storm and four ships; flame pictures' order against foam and spray; the sea's red light (`SeaRender.shine`).

## Turn in Studio (playtest file, about 45 minutes)

The ships' part (casks, `OilDropped`, `watchFire`) is in the playtest file already and is not touched; the crew installer may run before or after. Run the sea's `install_sea.lua` (commit f3c2c728 or newer) first: it brings `SeaRender.shine` (red light on the water) and `Sea.ride`. Without it the oil burns too, the water stays dark and the film asks the sea more.

1. Needs the owner's yes first: upload of the seven pictures in `textures/`. Write their ids into `OilConfig.Sheets`, build the installer again.
2. Back up, run `install_oilfire.lua` in Edit, save a copy. Way back: `undo_oilfire.lua`.
3. Play, F2, Tools, "Burning whale oil", Drop on open water by night and by day; then roll casks from a ship (every 6 s: they close into a wall), sail through, swim in it.
4. Look at: the film of oil (does Neon show its picture times the corners' colours?), low flames staying with the water, flames before foam and rain, lights on hull and sails, nothing flickering.
5. Measure fps before and after, High and Lowest: twelve casks, two ships, storm. Budget 60. MicroProfiler for OilClient and SeaRender.

## Fair fire (Jan 1, after the effects critic)

`OilConfig.Sheet.Safe`: the last stretch to every edge of the oil shines but does not hurt. `Look.SheetBright`, `SheetInner` and `SheetMend` let the drawn net shine right up to its edge and close narrow tears that a coarse net would show as black. `test/fair.luau` measures it: of the water that hurts about 2% looks black on every quality (before: 27% on the lowest, 21% on the highest). Low flames stand only on film that is drawn (`row.film`). Price: a row of casks laid at 30 studs a second keeps torn seams of up to 8 studs in which a swimmer is spared; no hull fits through.
