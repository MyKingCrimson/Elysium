# wolfform: the werewolves' wolf form, from the design to the game

His and hers, ready for animation. Not in the place yet, and nothing in the game turns a player into it: the perk that does comes later (owner, Dec 30). The design is approved (owner, Dec 30, sketch 8). Model, poses and film: project files, `races/wolf-form/code/rig` (MODELS below).

- `body.py MODELS OUT` writes `Wolf_His` and `Wolf_Hers`, each near, mid (from 32 studs) and far (from 75), and `Wolves.json`.
- `build_body.py OUT/Wolves.json` writes `install/install_wolf_form.lua`; `test_body.py LUAU SHIM` tests it on stand-ins.
- `range.py MODELS` bends every bone of both to its limits, measures the skin and writes `src/shared/WolfRig.lua`.

| | triangles | bones (with Root) |
|---|---|---|
| near | 17,981 his, 18,681 hers | 74 |
| mid | 6,600 | 49 |
| far | 2,200 | 27 |

One 1024 picture and one roughness picture each; four bones a point at most.

## The skeleton

- 67 bones have the same name and parent in both, so one animation plays on both. Only his: `BeardA`, `BeardB` (on the jaw). Only hers: `BraidB`, `BraidC`. An animation skips bones a body does not have.
- Root > Hips > Waist > Chest > Neck1 > Neck2 > Head > Jaw > Tongue. On the head: Lip, Brow, Lid, Ear (L and R). Chest: `Ribs` breathes, `Hackles` raises the fur between the shoulders.
- Arms: Clav > Arm > Fore > Hand, four fingers and a thumb of two bones each. `ArmTw` and `ForeTw` carry the skin between two joints: give `ForeTw` about half the roll of the hand and `ArmTw` half the roll of the arm back, so the skin does not wring. Nothing does this by itself yet.
- Legs: Thigh > Shin > Foot > Toe. The Foot is the long raised hind foot, its joint is the hock.
- Tail T1 to T6. Braids hang: turn their first bone back against the tilt of the head (`move.py`, `pose`).
- Every bone rests unturned. The mouth rests open: `WolfRig.Stand` closes it and lets the arms hang.
- `WolfRig.Points`: grips, claws, bite, mouth, nose, eyes, heart, back, soles, tip of the tail, for weapons, hits, effects and the light in the eyes.
- `WolfRig.Range` is the tested range. A strong bend forward lifts the hackles; turn `Hackles` back by about half of it, or leave it for anger.

Order in Studio: import the FBX files, run `install_wolf_form.lua`, look at both under `ReplicatedStorage.Creatures`. Then the F2 menu, with the first movements. Not measured in Studio yet.

## Movements and the game (Jan 1)

Needs the creature base and the kobolds (PR 73), which the playtest file has. Eight movements, 60 pictures a second: idle 12 s, walk (his 3.3 studs/s, short and rolling; hers 5, long and low), run on all fours (18.4 and 20), howl, rake (front foot, hips, claws; the right hand wounds in pictures 70 to 82), bite (a lunge; the jaws wound as they shut, 69 to 74), hit, die. He may begin something else at picture 166, she at 124 (`FREE` in mkclips.py).

- `anim.py` (needs MODELS: `make.py`'s files; `move.py` is the skeleton) makes the clips. Hips begin, the rest follows late; tail, ears, braids and hackles hang on springs; hands and body are set on the ground by the skin. `check.py` measures sliding feet, sinking in, jumps.
- `mkclips.py MODELS BASE` packs them: `WolfClips`, `WolfTextHis`, `WolfTextHers`, and `WolfReach`, where claws and jaws are while they strike (the unseen hitbox, server side).
- `src/shared/WolfData.lua` rows (numbers are proposals), `WolfPoses.lua` plays them, `roblox/wolfform/patches.py` plugs them in.
- `run.py LUAU SCRIPTS BASE [fight | crowd | look]` fights offline on the place's own creature scripts. `test_install.py` runs the installer on them.
- `install/build_install_werewolves.py [SCRIPTS]` writes `install/install_werewolves.lua`: people, face guard, face bake and wolf form in one.
