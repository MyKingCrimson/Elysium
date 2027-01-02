# Movement code: state for the recheck of the base animations

Jan 1 2027. Written for the thread that leads the recheck. Numbers are read from the playtest file
"part-1-done 1jan 1945". Nothing here was felt in Studio tonight; the weak spots marked (read) come from
reading the code only.

## Which module does what

| Module | Does | Owner |
|---|---|---|
| `Locomotion` | Builds the pose of every frame: idle, walk, jog, run, sprint, strafe, backwards, jump, landing, dash, parkour, and how a weapon is carried | movement |
| `AnimConfig.Loco` | All numbers of it: gaits, feet, weight springs, jump, armour load, STR / DEX / MAG | movement |
| `Footwork` | Feet that keep their spot on the ground, steps on the spot, the springs for lean, hips and knees | movement |
| `Kinematics` | Two-bone legs and arms | movement |
| `MoveBank` | Dashes and parkour moves as finished samples (made by `tools/animlab/moveplan.luau`) | movement |
| `Parkour` | Numbers of wall run, climb, air dash, slide, vault, roll; `Parkour.Local` is the interface to other systems | movement |
| `ParkourClient` / `ParkourServer` | Moves the body / checks and publishes the move to the others | movement |
| `TravelCam`, `ClearView` | Camera while travelling | movement |
| `DeckLegs`, `DeckStand`, `WaterEdge`, `Rigging`, `RigClimb`, `BoardLeap` | Ship decks, out of the water, shrouds, leap to another ship | movement |
| `CombatClient` | Blends it all: clip, stance, carry, legs | combat; movement has marked lines in it |
| `WeaponAnims`, stances, clips | Guard and blows | combat |
| `CombatServer` | Walking speed, sprint, dodge | combat |

Order of one frame in CombatClient: Locomotion pose, then carry (upper body), then stance or clip, then legs by
`legW`, then hands on the weapon.

## Speeds (studs per second) and blends

- Walk 16 (`WalkSpeed`), sprint 25 (`SprintBonus` 9). Gait samples lie at 8, 14, 19 and 26.
- Sprint ends by itself after 0.15 s without direction. View widens over 0.5 s.
- Blend rates in CombatClient, as `1 - exp(-rate * dt)`; 90 % is there after 2.3 / rate: whole body move 22 (0.10 s),
  legs 16 (0.14 s), hands on the weapon 14 (0.16 s), **carry 9 (0.26 s)**. In MoveBank arms 42 (0.05 s).
- Springs (`Loco.Weight`): lean 13, hips trail 12, knees 12.5, hips turn 17, chest 25, head 45.
- Jump leaves and lands at 50. From 9 on it is a leap off one leg. Landing hurts from a fall of 64. Jump buffer 0.13 s,
  edge grace 0.12 s.
- Step on the spot 0.2 s; starts when a foot is 0.42 studs or 0.7 rad off.
- Air dash 38, pose 0.35 s, holds height 0.3 s. Slide +5, ends below 9. Landing roll 0.45 s from a fall of 55.
- Vault: only from a sprint and from 10 studs/s. Edge 1.2 to 2.1 step over, to 3.6 one hand (from 20 studs/s), to 4.8 two
  hands. Lasts as long as the run across it (0.14 to 0.5 s). From the air: edge up to 3.4 above the body's middle, 0.26 s.

## Known weak spots

1. **Carry is the slowest blend** (0.26 s). Leaving guard into a sprint, the arms arrive after the legs (read).
2. **Vault poses know four arms only**: empty, armed, and a shield on the left. There is no own version for two-handed
   weapons, polearms, bow, staff or two blades: a greatsword or a spear goes over with a one-handed arm (read, please look
   at it first; `armR[false/true]`, `armL[false/true/shield]` in `MOVES`).
3. **No vault from a walk or a jog**, the run simply stops at a wall 2 studs high. I am changing that, see below.
4. Eight carry classes; katana, rapier, longsword, mace, sabre, Dane axe and bo staff borrow one. Whether each new weapon
   runs clear of body and ground was only measured for the eight classes.
5. Strafe has one stride number (0.5) for all speeds. At a sprint sideways the steps get fast and short (read).
6. Ladders (TrussParts, used in the mines): no pose, the body hangs in the falling pose. I am making it.
7. Never checked: a phone, a gamepad in the hand, two players with real lag.

## What I am changing right now

Branch `claude/project-thread-w180jv`, PR 75.

- `ParkourClient` and `Parkour.Config.Climb / Vault / WallMaxTilt`: climbing rough and tilted faces, finding edges with more
  than one ray, pulling up without a sprint, getting out when wedged. **Please leave these two files to me until I say
  it is finished.**
- New: a climbing pose for rock and ladders. Its own module, called from one marked place in CombatClient.
- `Rigging`, `RigClimb`, `BoardLeap`, `DeckStand`: the design critic's repairs.
- I am not touching `Locomotion`, `Footwork`, `AnimConfig.Loco`, `MoveBank` or the carry poses. They are free for
  proposals.

## How to hand something over

- Numbers in `AnimConfig.Loco` or `L.Carry`, or samples in `MoveBank`: a patch with the old and the new text, one
  sentence why, and a picture. I put it into the newest sources.
- Checks that must stay good: `tools/animlab/feet.py` (feet slip), `clear_climb.py` and `touch.py` (body and blade against
  wall and ground), `leap.py` (jumps between frames), `limb_test.py`.
- A change of speeds, dash, immunity or reach must be reported to the user separately.
