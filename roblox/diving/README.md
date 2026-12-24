# Swimming and diving
The user's words (24 December): "a proper swimming and diving mechanic that lets players be in the water at their own risk explore the depths and find sunken treasures and resources", and "Lock some dive sites behind the leviathans that control that part of the sea".

**The law of the dive**, from the sailors' petition: I will not take more than is given, I will not waste what is taken, I will return your dead to your waters with proper words. Four finds a dive are given. Every one after that pulls down and chills.

- Four waters: the Green (0), the Blue (30), the Dim (90), the Black (160 studs).
- What kills: breath, cold (by sea and hour), pressure past 70 studs, weight of armour and pack, a breaking crest (duck under it), streams, reef eels.
- What helps: diving stone, oil lamp, hook, lift bladder, air bladder, goose grease, lungwort, salt-drake skins, deepwalker's skins, the goddess's boons.
- Eight places in `DiveSites.lua`. Three are open. Five are held: Kishar the Drowned Press, Lotan the Toll Fleet, Shaqum the White Grave, Nuru the Offering Floor, Labbu the Pearl Gardens. The water streams out of a held place faster than anyone swims, and nothing there can be taken. Answer her question and she lets everyone aboard pass for two hours; kill her and the place stands open to the whole server for 40 minutes.

## Build and test
- `python3 roblox/loot/build_install.py --set diving` writes `roblox/install/install_diving.lua`. Order: movement, sea, ships, leviathans, diving.
- `python3 roblox/diving/offline-tests/run.py <luau> <roblox/sea/src/shared>`: the rules, then a server and a client on the sea's real water.
- `python3 roblox/diving/film/run.py <luau> <roblox folder with the movement rework> <scene>`: the swimmer's frames for pictures.

## Not done
- Never run in Studio. Unproven there: the sky's Atmosphere taken away under water in favour of plain fog, the editable meshes of the floor, drag and turning force on the real body, touch buttons, frame rate.
- The eel is a chain of parts and cannot be killed. Its real body belongs on the shared creature base.
- A pass is saved once SeaFavourService.pass exists (leviathans, PR 72); before that it lasts for the visit.
- No sounds of its own, except that everything is muffled under water.
