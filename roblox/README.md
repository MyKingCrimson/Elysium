# Elysium: Ringbearers — Roblox prototype

Milestone 1 from the game design doc: a duel-arena combat prototype.

| File | Goes in Studio at |
| --- | --- |
| `src/server/CombatServer.server.lua` | ServerScriptService (Script) |
| `src/client/CombatClient.client.lua` | StarterPlayer > StarterPlayerScripts (LocalScript) |

The file suffixes follow Rojo's conventions, so the folder can later be synced with Rojo.

## Controls

- Left click: light attack (chain of 4). Right click early in a light wind-up: feint.
- R: heavy attack (hyper-armor, breaks more poise, executes downed enemies).
- F: hold to block. Pressing F within 0.2 s of a hit parries it.
- Q: dodge (0.3 s of invulnerability, 1.5 s cooldown).

Colored outlines are the attack tells: yellow light, red heavy, blue block, purple staggered, white parry.

## Systems in this prototype

Health, Poise (guard break at 0) and Resolve (stamina for dodge, feint, heavy).
Downed state at 0 health (20 s), executed by a heavy, which cracks the ring (5 cracks = shattered; not persisted yet).
A training dummy spawns near the spawn point and attacks the nearest player.
All numbers live in the `CFG` table at the top of the server script.
