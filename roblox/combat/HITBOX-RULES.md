# Hitboxes and pauses: one way for every attack

Two rules of the user (30 December 2026): "every attack gets an invisible hitbox that makes sense with the attack", and "clear pauses between light attacks to allow a parry timer against light spamming". The numbers stand in `combat/HitboxData.lua` and nowhere else. Offline so far, nothing here is in the game file.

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

## Pauses between light attacks
All in frames of 1/60 s.
- **Seen (`Sight`), at least 18:** from the moment the raised pose is reached and held until the blow lands. A person needs about 15 to react, 3 are to spare. A parry's window is open for 8 frames from the press, and the server takes off up to 0.15 s of the defender's lag.
- **Between two contacts (`Gap`), at least 38:** 18 of them the struck one is flinching, then there is time to act. Each weapon has its own rhythm above that: dagger 40, katana 43, greatsword 52.
- **The server keeps it.** Clicking faster, a click made early, a dash, a jump, a feint or another weapon never bring the next light blow sooner. It waits and then starts by itself.
- **The pause loads.** The body winds further, the fist draws back, the hips sink a little. It is never a dead stop.
- **The rhythm is always the same**, so whoever only clicks becomes easier to read. A parry stops the attacker for 0.6 s: time for one sure blow back.

| Weapon | Light blows: held pause | Between two contacts | Seconds |
|---|---|---|---|
| Dagger | 17, 17, 17, 18 | 42, 40, 44 | 0.67 to 0.73 |
| Katana | 18, 18, 18, 18, 20 | 46, 44, 44, 51 | 0.73 to 0.85 |
| Greatsword | 20, 20, 20, 22 | 59, 53, 60 | 0.88 to 1.0 |

(The first proposal held dagger and katana for 6 to 10 frames. That was too short to answer on sight.) The stop on contact adds 3 frames to each.

Today's weapons: the server keeps the 38 frames for all of them. Two light blows were as close as 26 frames before. Their raised pose is still short, that changes weapon by weapon when each gets its own style.

## To see the boxes
F2, Tools, "Hitboxes": the server then sends that admin, and nobody else, every box it sweeps within 120 studs. They are drawn red for a third of a second. F6 adds edge and tip path. Every attack film for the user gets one short pass with the box.

## Adding an attack
1. Add its row in `HitboxData.Weapons`: travel, pause, active, recovery, `src` when a limb strikes.
2. Check that `sight(row)` is at least 18 and `gap(row, next)` at least 38.
3. Film it with `"boxes":1` (`tools/animlab/render.cjs`) and see that the red lies on the blade.
4. Run `python3 tools/animlab/spam_test.py LUAU`.

## Tested
- `spam_test.py` runs the real CombatServer: 21 weapons that only click, dash, feint or swap for 8 seconds. No two light contacts closer than 38 frames, and the second blow of all three weapons can be parried.
- Not tested: real players with real lag, and the drawn boxes in Studio.
