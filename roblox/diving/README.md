# Swimming and diving
The user's words (24 December): "a proper swimming and diving mechanic that lets players be in the water at their own risk explore the depths and find sunken treasures and resources", and "Lock some dive sites behind the leviathans that control that part of the sea".

**The law of the dive**, from the sailors' petition: I will not take more than is given, I will not waste what is taken, I will return your dead to your waters with proper words. Four finds a dive are given. Every one after that pulls down and chills.

- Four waters: the Green (0), the Blue (30), the Dim (90), the Black (160 studs).
- What kills: breath, cold (by sea and hour), pressure past 70 studs, weight of armour and pack, a breaking crest (duck under it), streams, reef eels.
- What helps: diving stone, oil lamp, hook, lift bladder, air bladder, goose grease, lungwort, salt-drake skins, deepwalker's skins, the goddess's boons.
- Everything is open: "i want you to be able to dive wherever you want at your own risk" (user, 30 December; it replaces the wall of 24 December). Eight places in `DiveSites.lua`; once the seventeen new models are in the game, sixteen, with what `DivePlaceFinds.lua` lays in them (written from the models by `game-places/lay_finds.py`; `game-places/chart.py` draws each place from above with its heights).
- Five places have a leviathan: Kishar the Drowned Press, Lotan the Toll Fleet, Shaqum the White Grave, Nuru the Offering Floor, Labbu the Pearl Gardens. She hears strokes, strong strokes more, a burning lamp and every find taken, and forgets whoever lies still or breathes under a roof. At 0.4 the diver reads that she listens, at 0.75 that she has heard them, at 1 she comes: 2.6 seconds, the spot chosen 0.9 seconds before, 60 percent of full health within 13 studs of it, and thrown outward. Strong strokes get clear. All numbers in `Config.Guard`. Answer her question and she leaves everyone aboard alone for two hours; kill her and the place is quiet for the whole server for 40 minutes. Without `LeviathanService` nothing comes.

## Build and test
- `python3 roblox/loot/build_install.py --set diving` writes `roblox/install/install_diving.lua`. Order: movement, sea, diving. Ships, leviathans and the goddess's favour (`ShipService`, `LeviathanService`, `SeaFavourService`) may be missing: then nobody boards and no leviathan comes. They join by themselves once they stand in the place (`offline-tests/alone_test.luau`).
- The same command writes `undo_diving.lua` (`UNDO` in `patches.py`): it takes every one of diving's lines out again and puts the sea's `SeaSwim` back. If another thread changed a line inside one of ours, it stops before it touches anything. `python3 roblox/diving/offline-tests/install_test.py <luau> [folder of exported scripts]` proves both ways.
- `python3 roblox/diving/offline-tests/run.py <luau> <roblox/sea/src/shared>`: the rules, then a server and a client on the sea's real water.
- `python3 roblox/diving/film/run.py <luau> <roblox folder with the movement rework> <scene>`: the swimmer's frames for pictures. Scenes: `dive`, `swim`, `pearl`, `eel`.
- `film/scenes/`: the pages that draw those frames (three.js, headless; `shoot.cjs`, then `join.sh`). `surf.js` runs inside the sea's own viewer (`sea/viewer/`). Working paths are at the top of each file.
- `model/arrange.py MODELS OUT` writes `arrange_models.lua` (puts the 210 imported meshes in place, dressed, and stops if the import changed size or direction) and the brightened pictures for Roblox. Studio plan: project file `diving/STUDIO-TURN.md`.
- `model/build.py OUT [site]`: the ruins and finds as glb, `model/textures.py OUT`: their pictures. Needs numpy, scipy and bpy. Finished files: project files `diving/models/`.

## On the swell
A swimmer moves with the speed of the water below and swims only on top of it (`state.rise`), so nobody hangs over a trough. Lying in the crawl the body rides higher than upright (`FloatLying`, `Float`). Somebody who leaps in gets the character attribute `SeaDive` before `SeaSwim`: the crew then hears of a dive, not of a man overboard.

## Taking a find
The edge of the water is `DiveEdge` with `WaterEdge` (the movement thread's sums, the same file in both installers): Space at an edge hauls out with both hands on it and a foot over it, on a moving deck too; in the shallows the crawler gets up while running on; an edge left at a sprint over deep water becomes a flat dive. The server decides nothing new there, except slower wading (`WadeMul`).

Holding the prompt brings the diver to the find, always at the same arm's length (`DiveMove.facing`, `DiveMove.take`, pose `take` in `SwimPose`): the head stays over the rim, only a hand goes in, lifts it out and holds it for a second. Chests and clams are taken from the side they open to (`hand`, `front` in `DiveSites.Kinds`). Swimming on lets go at once. Numbers: `Config.Move.Take`; `film/reach.py` measures the gaps. The server knows nothing of it: what is given is still decided by `DiveService`.

## Triangles of the models
Street 60,472, Barge 59,481, Jaeger 61,930, Gardens 129,600 (26 meshes, thinned by `thin` in `model/kit.py`), Gardens_Low 100,400 (24 meshes, quality levels 0 and 1, `Look.LightUpTo`), Press 31,664, TollFleet 57,967, Grave 22,438, Offering 82,784 all 16 finds together 23,286. Only one site is ever in sight. A piece of a shoal (eight fish) 280, a jellyfish 464, the moray 3,538 near and 1,618 far.

## Life
`DiveLife`: the same squares of the sea hold the same shoals and jellyfish for everybody, worked out on each client, nothing sent. By quality level at most 12 / 30 / 50 / 72 pieces of eight fish and 4 / 8 / 14 / 20 jellyfish, moved with one BulkMoveTo; beyond 120 studs every fourth frame. Shoals part before a diver. What swims high goes down with the tide (`Life.ride`); without 18 studs of water nothing is there. In the gardens six stands of thin branching coral shine as a whole (`stand`, `stands` in `model/sites.py`), each exactly under one of the lights a ship sees. A jellyfish is three bells in one, a dark rim and a bright middle, because Neon has no shade; the two largest over a reef carry a small light. From a ship the colours are `ElysiumTheme.Sea.Glow`. One coral in five glows, in two colours (`model/sites.py`, `polyps`); `DiveSites.glow` says where the few real lights go.
From a ship everything takes on the water's colour by the sea's rule (`SeaClear.tone`), glowing things deeper down go to `SeaRender.below` as six lights at most, each exactly on its own group of corals, with dark rock between them, a rose shine becomes violet or blue-green (it read as blood), and finds do not show at all.
`DiveBeasts`: turtles that row a few strokes and glide, rays whose beat runs out to the wing tips, heavy sea bass over the ground. Like the shoals they are the same for everybody without a word sent: one square of 230 studs holds one or none, and each open water of a dive site has its own (`Beasts.Sites`). At most 1 / 3 / 5 / 7 at once by quality level, three to five meshes each (`model/life.py`, `Beasts.glb`, 7,199 triangles for all three), beyond 130 studs every third frame. They make room for a diver and quicken their strokes. Until `Beasts.glb` is in the place nothing is drawn. `python3 model/life.py` prints the table of pieces and hinges for `DiveConfig`.
On the new sea (`SeaRender.hearts`) every jellyfish has a bright soft heart that follows it and every coral group a glow at its foot; on an older sea the two largest jellyfish keep their broad shine.
`DiveEel`: the moray, moved by `ReplicatedStorage.MorayMotion` (from PR 53, unchanged; needs MotionMath, StrikeFlow, BoneRig). The server judges the bite when the mouth arrives.

## The water's look
After the user's words of 24 December (Abzû, Sea of Thieves; subtle, never quite clear): near things clear, then the water thickens to one flat colour (`Bands.clear`, `Bands.sight`), few but broad bands of light, a strong colour for each of the four waters (`ElysiumTheme.Dive.Bands`).

## Not done (as of Dec 24; the true state is in the project file handover/diving.md and in SYSTEMS.md)
- The models are not imported yet; until then the places stand as plain shapes.
- Never run in Studio. Unproven there: the sky's Atmosphere taken away under water in favour of plain fog, the editable meshes of the floor, drag and turning force on the real body, touch buttons, frame rate.
- The moray cannot be killed.
- The colours a ship sees are set on the parts and their SurfaceAppearance; whether that tints the imported pictures must be seen in Studio.
- A pass is saved once SeaFavourService.pass exists (leviathans, PR 72); before that it lasts for the visit.
- No sounds of its own, except that everything is muffled under water.

## The seventeen places and nine animals (Dec 30)
`game-animals/all.sh`, `game-places/all.sh` bake them; `out_luau.py` writes `DivePlaces.lua` and `SeaAnimalMoves.lua`; `pack.py OUT` writes the 26 .glb files and glow pictures; `arrange.py OUT` writes the arranger and `UPLOADS.md`. Tests: `offline-tests/run.py` (whole film), `motion_fixture.py`, `arrange_test.py`. Studio: `game-places/STUDIO-TURN.md`.
