# Mining, Smithing and The Trade Ledger

Source for the crafting systems: Mining and Smithing skills (1 to 99), static and active ore veins, carved Terrain cave systems, tiered pickaxe models, the HEAT/HAMMER/QUENCH forging minigame with grades, and the cross-server player market (The Trade Ledger) with escrow and session-locked saves.

- `CraftConfig.lua` holds every number. Values marked proposed are defaults.
- `build.ps1` builds `../install/install_craft.lua`. Paste that into Studio's command bar to install. It writes the modules and patches ItemData, GameServer, CharacterLayers, ElysiumUI, WaterSystem and WeatherFX once (marker `[ElysiumCraft]`).
- `CRAFT-REPORT.md` is the full report: what was built, proposed values, art needed, gold and XP rates, exploit tests, open questions.
- In Play, `ServerStorage.CraftDebug:Invoke("selftest")` runs the 33 tests.
