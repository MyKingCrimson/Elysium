# Elysium: Ringbearers — Roblox prototype

Milestone 1 from the game design doc: a duel-arena combat prototype.

| File | Goes in Studio at |
| --- | --- |
| `src/server/CombatServer.server.lua` | ServerScriptService (Script) |
| `src/client/CombatClient.client.lua` | StarterPlayer > StarterPlayerScripts (LocalScript) |
| `src/shared/WeaponData.lua` | ReplicatedStorage, named WeaponData (ModuleScript) |
| `src/shared/WeaponAnims.lua` | ReplicatedStorage, named WeaponAnims (ModuleScript) |
| `src/shared/Locomotion.lua` | ReplicatedStorage, named Locomotion (ModuleScript) |
| (empty LocalScript named `Animate`) | StarterPlayer > StarterCharacterScripts, turns off Roblox's stock walk/idle |

The file suffixes follow Rojo's conventions, so the folder can later be synced with Rojo.

## Controls

- 1-4: switch weapon (Dagger, Sword, Spear, Greataxe).
- Left click: light combo, 4 hits (dagger 5). Clicks during a swing are buffered.
  The last hit is a finisher that pushes the target back and stuns it, which ends the combo.
  A blocked finisher still pushes; it can be parried, dodged, but not feinted.
- Right click early in a light wind-up: feint.
- R: heavy attack (hyper-armor, breaks more poise, executes downed enemies).
- F: hold to block. Pressing F just before a hit parries it: within 0.24 s with a dagger,
  0.21 s sword, 0.2 s spear, 0.17 s greataxe (`ParryWindow` in WeaponData).
- Q: dash in the direction you are moving (0.3 s of invulnerability, 1.5 s cooldown).
  Dashing or jumping during a wind-up or recovery cancels the attack (10 extra resolve;
  a finisher's wind-up is committed).
  A burst that eases out, with afterimages and a camera kick.
- Double-tap W, or Left Ctrl to toggle: sprint (+9 speed). Attacking, blocking,
  getting hit or stopping ends it.

Colored outlines are the attack tells: yellow light, red heavy, blue block, purple staggered, white parry.

## Systems in this prototype

Health, Poise (guard break at 0) and Resolve (stamina for dodge, feint, heavy).
Downed state at 0 health (20 s), executed by a heavy, which cracks the ring (5 cracks = shattered; not persisted yet).
A training dummy stands 25 studs from the spawn point. It only fights a player who swings at it, and it goes back to its post after 20 seconds without being swung at or once that player is 40 studs away.
All numbers live in the `CFG` table at the top of the server script.

## Animations

Swings are procedural: `WeaponAnims` holds a guard stance per weapon and three
keyframes per swing (wind, hit, follow) for arms, waist, hips, knees and root, in degrees.
The client eases between them on top of the movement layer by writing `Joint.Transform`,
so nothing needs uploading. The attacker lunges forward a little on each hit.
Swings are exaggerated at play time: the wind-up coils past the authored pose and
hangs for a beat, the strike whips in, a short hit-stop holds the impact, and the
follow-through overshoots before settling into guard. Effects sell the speed:
smear frames (bright copies of the weapon along its arc), a swing trail, air
streaks dragging off the tip, a shockwave disc on heavies and finishers, and a
small camera shake for the attacker.

Out of combat each weapon has a relaxed stance (`WeaponAnims.Idle`): dagger low at
the side, sword resting on the shoulder, spear upright, greataxe hanging head-down.
The character eases into it 6 s after the last swing, hit, block or tell, and snaps
back to the guard when a fight starts. The idle adds slow weight shifts, torso sway
and the head looking around. Strikes also pulse a motion blur for the attacker and
smear the striking arm along with the weapon.

Each weapon has its own set, modelled on how it was really fought: dagger as
knife fighting (crouch, checking left hand, thrusts, teep kick), sword as German
school cuts (vom Tag, Oberhau, Unterhau, Mittelhau, pommel strike, Zornhau), spear
as a two-handed infantry spear (bladed stance, jabs, beat, butt-spike strike, lunge),
greataxe as a Dane axe (shoulder carry, figure-eight cuts, sweep, haft jab, overhead split).
Two-handed weapons keep the left hand on the shaft with two-bone IK (`WeaponAnims.leftArmIK`).

## Movement

Roblox's stock animations are off; `Locomotion` animates every character from its
velocity each frame: idle breathing, walk, run/sprint (longer stride, lean, pumping
arms), strafing, a jump tuck, a landing squash and a dash pose that leans into the
dash direction. The stride follows distance travelled so feet don't skate. While
moving, the guard's stance gives way to the stride and the arms keep the guard;
when sprinting, one-handed weapons drop into a low carry. Swings play over the
movement layer, so you can attack on the move.
