# Hunting

Follow three signs, stalk the animal, loose the hunting bow, cut the seam, see the count. Rules and numbers: `shared/HuntConfig.lua`. Registry: `../SYSTEMS.md`, "Hunting".

    python3 roblox/hunting/build_install.py --dry <folder with the live scripts> --out <folder>   # does every patch still fit?
    LUAU=<luau> python3 roblox/hunting/tests/run.py rules        # the rules and the experience curve
    LUAU=<luau> python3 roblox/hunting/tests/run.py server <out folder> <live folder>   # whole hunts through the patched scripts
    LUAU=<luau> python3 roblox/hunting/tests/run.py syntax
    python3 roblox/hunting/build_install.py                     # writes install/install_hunt.lua and install/undo_hunt.lua

Before an install: read the live scripts out of the place again and run the dry run, other threads change HuntingService, SkillService, GameServer and AdminServer too. The rules need no uploads.

## The dull minutes

    LUAU=<luau> python3 roblox/hunting/tests/run.py play         # whole hunts in numbers: seconds per part, and how many ask nothing of you

Measured Jan 1, before and after. Nothing to do: 17 of 33 s becomes 12 of 30 (new player, hare), 13 of 29 becomes 8 of 25 (deer), 12 of 43 becomes 7 of 40 (bear).

1. The empty walk between two hunts: half as long, and two trails show at once. The other one is another animal (half the time the one you are asked for) or an older, deeper print: one more sign, a heavier animal.
2. After a miss you only followed: now you race. Its fresh prints reached within 3 s, it stands out of breath, nearer and slower to look up.
3. The rarest coat came by luck alone, a white stag after about 610 deer: now hunters speak of it, its tracks are found, it is seen, and then its "strange prints" show at its hour. First after about 14 deer, each one found makes the next longer. Lost, it keeps away for a few hunts.

Also: each species has its own rhythm in the seam, and only the animal you stalk can stop your shot, not every other one that looks up.

## The animals' bodies

    python3 animals/sculpt.py NAME OUT                # deer, boar, wolf, hare, grouse or bear: name.npz, <Name>Rig.lua (copy that one here when it changed)
    python3 animals/export.py NAME OUT/name.npz FILES  # Hunt_<Name>.fbx (near, one picture inside), Hunt_<Name>Far.fbx, Animals.json
    python3 animals/check_files.py FILES              # no piece may face inward: Roblox draws only the outside
    python3 animals/build_animals.py FILES/Animals.json   # writes install/install_hunt_animals.lua
    python3 animals/test_animals.py <luau> [shim]; python3 animals/test_beast.py <luau> <roblox folder with the creature base>

In Studio: creature base first (PR 82), import the FBX files, run `install_hunt_animals.lua`, then `install_hunt.lua`. Check in Play that the coat's colour shows through the picture (AlphaMode Overlay).
Before or after: the grass thread's `GrassCover` and `GrassTrail` (without them no grass bends round a print, and low grass may hide it), the progression thread's stances (without them nobody crouches).

An animal not imported keeps its blocks. The Moonmarked Wolf wears the wolf's body in its own colour and size, with a mane of its own (`Hunt_WolfMane.fbx`, a piece with attribute `Shape`; BeastView takes it off every other wolf). A blow starts when the server sets `CombatState` to windup and lands after the `Windup` of SkillConfig; the strike itself is still decided by the server as before.

Temper (`HuntService.temper`, numbers in `HuntConfig.Temper`): a boar stands and warns for 0.7 s, comes straight, runs past you and needs a moment to turn. A wolf circles and springs when you look away or after a wait. The server sets the attribute `Temper` on the model (warn, charge, turn, circle, spring). The 0.7 s comes before the charge; the blow's own wind-up is unchanged, so a boar strikes less often than it did.

Not checked outside Studio: bow in the hand, place of the ring, sounds, phone, gamepad, two players, frame rate, memory and network.

## How they move

`BeastMotion` works the body out every frame from numbers (one table per animal in `Kinds`), there are no recorded clips. Each hoof holds its place on the ground; hips and shoulders follow their own feet and the back (Hips, Loin, Spine, Chest, Neck, Nape, Neck2, Head) passes it on. Small habits are in `ACTS` and `HABITS`, blows in `blow`, falls in the block "its death". `BirdMotion` does the same for the grouse: it gathers and bursts off, flies and glides, lands on its legs, preens and ruffles; its jerks are a bird's and trip the jolt limits of smooth.py on purpose.

    python3 animals/film/smooth.py <luau> <roblox folder with the creature base> [Deer Boar Wolf Hare Grouse Bear]   # jolts, stops, still spells, sliding feet, knees and elbows that bend the wrong way, and how far hips, chest and head travel against each other, the measures of tools/animlab/smooth_check.luau
    python3 animals/film/rows.py Deer OUT.jpg    # a page of stills, every few frames (needs three.js and playwright in /tmp/live3d)

## The bear
Its own body (`animals/bear.py`), on the same movement as the others, with what only it does: it stands up on its hind legs (`tall` in `BeastMotion.Kinds.Bear`), to look about when nothing is wrong, and to roar before it comes. Every blow rears for the whole wind-up (0.8 s, unchanged), a paw beside its head.
`HuntConfig.Temper.Bear`: Warn 1.2 s, Drop 0.45 s (back onto all fours), From 24 studs, Chase 8 s: as long as it reaches you it does not stop to threaten again. No roar is heard yet: there is no sound for it.
