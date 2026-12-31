# Skills: Strength, Dexterity, Magic Attunement, Hunting

| File | Goes in Studio at |
| --- | --- |
| `SkillConfig.lua` | ReplicatedStorage.Skills (ModuleScript): every number (curves, XP rates, tags, gates, spells, creatures, loot, zones) |
| `SkillData.lua` | ReplicatedStorage.Skills (ModuleScript): formulas shared by server and client, hunting items |
| `CreatureModels.lua` | ReplicatedStorage.Skills (ModuleScript): placeholder creature bodies and their client animation |
| `SkillService.lua` | ServerScriptService (ModuleScript): XP, saving, bonuses, gates, the damage ledger |
| `HuntingService.lua` | ServerScriptService (ModuleScript): creature zones, AI, kill credit, corpses, skinning |
| `SpellService.lua` | ServerScriptService (ModuleScript): mana and the three placeholder spells |
| `SkillTests.lua` | ServerScriptService (ModuleScript): rule and exploit tests, XP/hour model |
| `SkillServer.lua` | ServerScriptService (Script): remotes and the `ServerStorage.SkillDebug` hook |
| `SkillsClient.lua` | StarterPlayerScripts (LocalScript): mana bar, spells (Z/X/V), skinning bar, creature animation |

Install: run `../install/install_skills.lua` in Studio's command bar (Edit mode) after the combat,
UI, equipment, fighting and craft installers. It writes the files above and patches CombatServer,
GameServer, EquipmentService, ItemData, EquipmentClient, ElysiumUI, CraftConfig and CraftData in
place (each patch once, marked `[ElysiumSkills]`). Rerun it after anything reinstalls CombatServer
or GameServer. Edit the sources here and rebuild with `build.ps1`; don't edit the installer.

Test in Play with a character slot playing:
`ServerStorage.SkillDebug:Invoke("selftest")`, `("rates")`, `("setlevel", player, "Strength", 40)`,
`("spawn", "Wolf", position)`, `("zones")`.

The full write-up (curves, XP rates, XP/hour, tests, creatures, open questions) is in `SKILLS-REPORT.md`.

Since Dec 31 the fighting stats, Combat Rating and the window on key J live in `roblox/progression/`.
