# Notes for agents working on this repo

- Read `roblox/SYSTEMS.md` first: it is the registry of every game service, its owner module and its API. Update it when you add a service or change an API.
- Standing rule from the owner: every new item, craftable, horse, mount, NPC, pet or currency must appear in the F2 admin menu (`roblox/src/server/AdminServer.server.lua`). See "Admin menu (F2)" in `roblox/SYSTEMS.md` for what it picks up by itself and what needs code. A feature is not done until you have spawned it from the menu in Play.
- Visuals come from the Elysium Game design system through `ElysiumTheme` (`roblox/src/shared/ElysiumTheme.lua`). When you restyle code, keep its logic: the horse spawn crash of Dec 14 came from a restyle that deleted a variable still in use.
- Standing rule from the owner (Dec 30): optimise regularly; the game runs without stutters and without flickering layers. Before you call work finished, run the smooth check on it (`roblox/tools/smooth/README.md`) and repair every `FIX`.
