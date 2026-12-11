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
| `src/shared/ElysiumUI.lua` | ReplicatedStorage, named ElysiumUI (ModuleScript): the UI design system |
| `src/shared/ItemData.lua` | ReplicatedStorage, named ItemData (ModuleScript): items and the starter kit |
| `src/server/GameServer.server.lua` | ServerScriptService (Script): menu-to-spawn flow and inventory |
| `src/client/MenuClient.client.lua` | StarterPlayerScripts (LocalScript): title screen and pause menu |
| `src/client/HUDClient.client.lua` | StarterPlayerScripts (LocalScript): vitals, call-outs, hints, place titles |
| `src/client/InventoryClient.client.lua` | StarterPlayerScripts (LocalScript): hotbar and inventory |

`install/install_ui.lua` installs the six UI files in one go: paste it into
Studio's command bar. It also adds the CombatEquip hook to CombatServer.

The file suffixes follow Rojo's conventions, so the folder can later be synced with Rojo.

## Controls

- 1-9: hotbar. A weapon slot holds that weapon, an item slot uses it.
  The starter hotbar is Dagger, Sword, Spear, Greataxe, Bandages.
- ` (backquote) or B: inventory. Drag to move, right-click to use or hold, Sort tidies the pack.
- M: menu (Resume, Controls, Settings). H: show or hide control hints.
- Left click: light combo, 4 hits (dagger 5). Clicks during a swing are buffered.
  The last hit is a finisher that pushes the target back and stuns it, which ends the combo.
  A blocked finisher still pushes; it can be parried, dodged, but not feinted.
- Right click early in a light wind-up: feint.
- R: heavy attack (hyper-armor, breaks more poise, executes downed enemies).
- F: hold to block. Pressing F within 0.2 s of a hit parries it.
- Q: dash in the direction you are moving (0.3 s of invulnerability, 1.5 s cooldown).
  A burst that eases out, with afterimages and a camera kick.
- Double-tap W, or Left Ctrl to toggle: sprint (+9 speed). Attacking, blocking,
  getting hit or stopping ends it.

Colored outlines are the attack tells: yellow light, red heavy, blue block, purple staggered, white parry.

## Systems in this prototype

Health, Poise (guard break at 0) and Resolve (stamina for dodge, feint, heavy).
Downed state at 0 health (20 s), executed by a heavy, which cracks the ring (5 cracks = shattered; not persisted yet).
A training dummy spawns near the spawn point and attacks the nearest player.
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

## Menu, HUD and inventory

Characters no longer load on join: a title screen drifts around Hearthholm
and "Wake" spawns you. The HUD (vitals, ring cracks, call-outs, control hints,
"entering" title cards for map places, notices) replaces the old debug HUD,
which is hidden rather than deleted. The inventory is server-owned
(GameServer): a 24-slot pack and a 9-slot hotbar. Weapons equip through
`ServerStorage.CombatEquip`, so you can only hold weapons you carry; with the
inventory installed, CombatServer ignores the old direct "Equip" request.
Other server scripts can give items with `ServerStorage.GiveItem:Invoke(player, id, count)`.
The inventory is not saved between sessions yet. The look is defined in
`ui/DESIGN.md`.
