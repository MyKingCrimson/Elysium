# Hitboxes and pauses: one way for every attack

Two rules of the user (30 December 2026): "every attack gets an invisible hitbox that makes sense with the attack", "clear pauses between light attacks to allow a parry timer against light spamming". The numbers stand in `combat/HitboxData.lua` and nowhere else. Offline so far, nothing here is in the game file.

## Hitbox
1. **It is what you see.** The box runs along the blade or the limb and moves with the animation. It is as wide as the weapon looks (`radius` = half its width).
2. **On only in the contact frames** (`HitStart` to `HitEnd`). Off in the wind-up, the pause and the recovery.
3. **Once per blow.** Each opponent is hit at most once, unless the move is made to hit twice (`rehit`).
4. **The server decides.** It works out the pose itself and never asks a client, and it never uses `Touched`. It checks eight times a frame, and also the way of the point between two checks, so a fast blade cannot skip through anybody. Lag is taken off on both sides, as before.
5. **Only the blade or the limb wounds.** The effect of a strike hurts nobody (the user's choice, 30 December). An effect may not look as if it reaches further than the blade.

| Attack | Shape |
|---|---|
| Cut | the striking part of the blade, swept along the cut |
| Thrust | long and narrow: everything ahead of the hand |
| Kick, fist, knee, elbow, shoulder | the last half of the limb, 0.4 studs to each side |
| Slam (creatures, leviathans) | a flat disc on the ground where it lands, on for 2 to 4 frames |
| Jet or breath | a straight tube, no wider than the picture, no longer than its bright part, stopped by walls |
| Tail, tentacle, neck | several short pieces along it, each as thick as it looks |

Creatures already do this in `CreatureStrikes.touch` and `KeeperAttacks.touch`: pieces along the limb, tested by CombatServer at the frames of the motion. Leviathans do the same with their own pieces. Nobody writes a second system.

## The body that is struck
One shape for every attack, `HitboxData.Body`, tested with `HitboxData.bodyGap`. It turns with whoever is struck and grows with their size. Arms, weapon, hair and cloak do not count.

| Part | Where (person of ordinary size, 5.1 studs) | Half width |
|---|---|---|
| Head | round the face | 0.6 |
| Chest and hips | from shoulder to shoulder | 0.75 |
| Legs | both together, down to the ankles | 0.8 |

- **Room for lag: 0.2 studs all round** (`HitboxData.Margin`), about the width of a hand. Positions arrive about 20 times a second, so the true place of somebody who walks aside is always uncertain by a few tenths of a stud. The server already takes the rest of the lag off. It was 0.35, on one wide capsule that stood 1.4 studs above the crown.
- **Low dash:** only the legs. **Lying:** one flat shape, because the server does not know which way somebody fell.
- Creatures and leviathans keep their own bodies, and their arms and jaws meet a person as one slim capsule of the same height and width.

## Light attacks: strings and the pause
The user, 30 December 2026: "it should go 1-2 string into a parryable pause timing into another 3-4 ending the light chain", "with variable strings depending on weapon type and weapon itself", "a parry pause somewhere in between". In frames of 1/60 s, counted from one contact to the next. The table is `HitboxData.Strings`.

- **Inside a string** the blows follow quickly (22 to 38 frames). Whoever holds the guard blocks them all. A parry inside a string is possible, but only for a defender who knows the beat and presses on it: it cannot be done on sight.
- **The pause** (`Pause`, at least 48, most weapons 52 to 64) stands before the first blow of the next string. The blow after it is raised and held where the defender sees it for at least 18 frames (`Sight`). A person needs about 15 to react. The parry's window is open for 10 frames from the press (`AnimConfig.Parry.Window`), and the server takes off up to 0.15 s of the defender's lag. A press within 12 frames after a hit has let go gets only the old 8 (`StringWindow`, `StringFrames`), so holding the guard inside a string never parries by itself.
- **A parry earns one sure blow.** The parried attacker is held until the defender's own first light blow has landed, plus 10 frames (`RiposteSpare`), however slow that weapon is.
- **Holding a blow back is a perk.** The user, 31 December 2026: "Only as perks can u do holding off attacks". Without one the button held down does nothing. With one the raised weapon stays up for at most 15 frames more, in sight; the swing after it keeps its time, the shortest gaps between blows still hold, and it counts as a blow after a pause (window 10, times `HeavyWindowMul` for a heavy). Not built yet: it comes with the perk system.
- **Too early is a block.** Against a heavy blow the window is narrower (`HeavyWindowMul`); a press too early for it blocks, it never lets the blow through.
- **The end** (`Ending`, at least 66) follows the last blow. Then the defender has the turn. The attacker stands open, weapon low, for about half a second. The last light blow pushes back or staggers; only the heaviest weapons (the greatsword's overhead) knock down, so the defender can answer on their feet.
- **Every wind-up after a pause looks different** from the weapon's other blows, and the weapon is out where the defender sees it.
- **The server keeps it.** Only the next blow of the same string may come quickly. Everything else owes the pause: a dash, a jump, a feint, another weapon, or starting the chain again. After the last blow all of them owe the end. An early click waits and then starts by itself.
- **The pause loads.** The body winds further, the fist draws back, the hips sink a little. It is never a dead stop.
- Whoever only clicks is parried at the blow after the pause. That stops them for 0.6 s: time for one sure blow back.

### Every weapon (PROPOSAL; dagger, katana and greatsword are filmed, the others wait for the user's yes)
| Weapon | Strings | Inside a string | Pause | End | Its own turn |
|---|---|---|---|---|---|
| Dagger | 1-2-3, pause, 4-5 | 22 | 52 (0.87 s) | 66 (1.10 s) | three stabs, then a long stab from a deep crouch and a kick |
| Karambit | 1-2, pause, 3-4-5 | 22 | 50 (0.83 s) | 66 (1.10 s) | two hooks to open, three to finish |
| Sword | 1-2, pause, 3-4 | 25 | 54 (0.90 s) | 72 (1.20 s) | plain and even: the one to learn on |
| Katana | 1-2, pause, 3-4 | 22 | 58 (0.97 s) | 74 (1.23 s) | a long first cut that comes back like lightning |
| Gladius | 1-2, pause, 3-4 | 22 | 48 (0.80 s) | 66 (1.10 s) | as the sword, but tighter and closer |
| Sabre | 1, pause, 2-3-4 | 24 | 52 (0.87 s) | 72 (1.20 s) | one bait, then three flowing cuts |
| Rapier | 1-2-3, pause, 4 | 23 | 54 (0.90 s) | 70 (1.17 s) | three quick thrusts, then the long lunge |
| Longsword | 1-2, pause, 3-4, pause, 5 | 27 | 56 (0.93 s) | 78 (1.30 s) | two, two, and a parting blow |
| Greatsword | 1, pause, 2-3 | 37 | 64 (1.07 s) | 92 (1.53 s) | one sweep, then return and overhead fall |
| Twinsun | 1-2, pause, 3-4 | 34 | 64 (1.07 s) | 90 (1.50 s) | two and two, on the greatsword's slow beat |
| Spear | 1-2, pause, 3 | 34 | 62 (1.03 s) | 78 (1.30 s) | two long, slow thrusts, then the shove |
| Qiang | 1-2, pause, 3-4 | 25 | 54 (0.90 s) | 74 (1.23 s) | two and two, whipping |
| Hoplite | 1, pause, 2-3-4 | 26 | 54 (0.90 s) | 74 (1.23 s) | one thrust over the shield, then three |
| Moonglaive | 1-2-3, pause, 4 | 30 | 60 (1.00 s) | 82 (1.37 s) | three turning cuts, then the great one |
| Bo staff | 1-2-3, pause, 4-5 | 24 | 54 (0.90 s) | 74 (1.23 s) | three taps, then two sweeps |
| Viking axe | 1-2, pause, 3-4 | 28 | 56 (0.93 s) | 78 (1.30 s) | two and two |
| Battleaxe | 1, pause, 2-3-4 | 33 | 62 (1.03 s) | 88 (1.47 s) | one threat, then a frenzy of three |
| Greataxe | 1, pause, 2, pause, 3-4 | 38 | 64 (1.07 s) | 94 (1.57 s) | one, one, then two: the most warning of all |
| Mace | 1, pause, 2-3, pause, 4 | 32 | 60 (1.00 s) | 84 (1.40 s) | one, two, then the crown blow |
| Kali | 1-2-3-4, pause, 5 | 22 | 54 (0.90 s) | 70 (1.17 s) | a drum roll of four, then the spin |
| Twin blades | 1-2, pause, 3-4-5-6 | 22 | 56 (0.93 s) | 76 (1.27 s) | two to open, then four, left and right |
| Fists | 1-2-3, pause, 4 | 22 | 50 (0.83 s) | 66 (1.10 s) | three punches, then the big one |

The game's own chains of today keep their number of blows until a weapon gets its new style. Where that number differs from the table, the strings are cut to a plain pattern with a pause in it.

## To see the boxes
F2, Tools, "Hitboxes": the server then sends that admin, and nobody else, every box it sweeps within 120 studs. They are drawn red for a third of a second. F6 adds edge and tip path. Every attack film for the user gets one short pass with the box.

## Adding an attack
1. Add its row in `HitboxData.Weapons`: travel, pause, active, recovery, `src` when a limb strikes.
2. Give the weapon its line in `HitboxData.Strings`. The blow that opens a string needs `sight(row)` of at least 18, and its distance to the blow before it must cover the pause. Inside a string the wind-up may be short.
3. Film it with `"boxes":1` (`tools/animlab/render.cjs`) and see that the red lies on the blade.
4. Run `python3 tools/animlab/spam_test.py LUAU [Weapon ...]`.
5. After the user's yes: `styles_bake.py RECORDS Weapon` puts the film into the game's format (`combat/weaponstyles`), then `styles_test.py` and `styles_hits.py`. A blow of two strikes gets `windows`; each strike does its share of the damage, and only the last one throws down or wounds a limb.

## Tested
- `spam_test.py` runs the real CombatServer for all 22 weapons that only click, dash, feint, swap or start again: no blow comes sooner than its string, pause or end allows.
- The same test lets a defender answer every blow of all 21 weapons: holding the guard stops it, and a press at the right moment parries it, also inside a string. Seven of today's old swings only meet somebody after a side step and were not measured there (Longsword 4, Katana 4, Spear 2, Hoplite 2, Bo 5, Battleaxe 4, Twin blades 5).
- `styles_hits.py`: all 48 blows of the eight finished styles reach somebody who stands 2.4 to 5 studs away, in CombatServer itself, with the steps the server lets them take. All of them can be parried, also the ones from a side step.
- Not tested: real players with real lag, and the drawn boxes in Studio.
