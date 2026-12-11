# Elysium: Ringbearers — Roblox prototype

Milestone 1 from the game design doc: a duel-arena combat prototype.

| File | Goes in Studio at |
| --- | --- |
| `src/server/CombatServer.server.lua` | ServerScriptService (Script) |
| `src/client/CombatClient.client.lua` | StarterPlayer > StarterPlayerScripts (LocalScript) |
| `src/shared/WeaponData.lua` | ReplicatedStorage, named WeaponData (ModuleScript) |
| `src/shared/WeaponAnims.lua` | ReplicatedStorage, named WeaponAnims (ModuleScript) |

The file suffixes follow Rojo's conventions, so the folder can later be synced with Rojo.

## Controls

- 1-4: switch weapon (Dagger, Sword, Spear, Greataxe).
- Left click: light combo, 4 hits (dagger 5). Clicks during a swing are buffered.
  The last hit is a finisher that pushes the target back and stuns it, which ends the combo.
  A blocked finisher still pushes; it can be parried, dodged, but not feinted.
- Right click early in a light wind-up: feint.
- R: heavy attack (hyper-armor, breaks more poise, executes downed enemies).
- F: hold to block. Pressing F within 0.2 s of a hit parries it.
- Q: dodge (0.3 s of invulnerability, 1.5 s cooldown).

Colored outlines are the attack tells: yellow light, red heavy, blue block, purple staggered, white parry.

## Systems in this prototype

Health, Poise (guard break at 0) and Resolve (stamina for dodge, feint, heavy).
Downed state at 0 health (20 s), executed by a heavy, which cracks the ring (5 cracks = shattered; not persisted yet).
A training dummy spawns near the spawn point and attacks the nearest player.
All numbers live in the `CFG` table at the top of the server script.

## Animations

Swings are procedural: `WeaponAnims` holds a guard stance per weapon and three
keyframes per swing (wind, hit, follow) for arms, waist, hips, knees and root, in degrees.
The client eases between them on top of the walk animation by writing `Joint.Transform`,
so nothing needs uploading. The attacker lunges forward a little on each hit.

Each weapon has its own set, modelled on how it was really fought: dagger as
knife fighting (crouch, checking left hand, thrusts, teep kick), sword as German
school cuts (vom Tag, Oberhau, Unterhau, Mittelhau, pommel strike, Zornhau), spear
as a two-handed infantry spear (bladed stance, jabs, beat, butt-spike strike, lunge),
greataxe as a Dane axe (shoulder carry, figure-eight cuts, sweep, haft jab, overhead split).
Two-handed weapons keep the left hand on the shaft with two-bone IK (`WeaponAnims.leftArmIK`).
