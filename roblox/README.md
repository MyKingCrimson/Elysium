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
| `src/client/ControlsClient.client.lua` | StarterPlayerScripts (LocalScript): touch buttons and gamepad combat bindings |
| `src/shared/RaceData.lua` | ReplicatedStorage, named RaceData (ModuleScript): the playable peoples |

`install/install_ui.lua` installs the UI files in one go: paste it into
Studio's command bar. It patches the combat scripts in place rather than
replacing them (Fists in WeaponData and WeaponAnims, the CombatEquip hook and
carry slow in CombatServer, the CombatAction hook in CombatClient), so other
changes in those scripts are kept. Running it twice is safe.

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

## Menu, characters, HUD and inventory

- **Title menu:** Wake opens the character list (3 slots). An empty slot opens
  character creation: a name (filtered by Roblox) and one of the four MVP
  peoples (Human, Dwarf, Vampire, Werewolf; their passives are shown and saved,
  not yet applied). Play spawns that character. M opens the pause menu:
  Resume, Characters (back to the list, refused mid-fight), Controls, Settings.
- **Saving:** DataStore `ElysiumProfiles_v1`, autosave every 60 s and on leave.
  It only works once the place is published and Studio API access is on;
  otherwise the menu says saving is off and characters last for the session.
- **Death:** some of the pack (each stack 35%) drops in a pouch anyone can loot
  for 2 minutes; the hotbar is kept. When the ring shatters the character is
  marked Shattered and the player returns to the character list. Restoring a
  shattered ring (beat a hard boss and survive its timer) is planned, not built.
- **Carry limit:** 40 + 3 per Strength point + 1 per Vigor point, plus the best
  bag carried (Traveler's Satchel +15, Bag of Holding +45). Over the limit you
  lose 4 speed, over 150% you lose 8. Attributes start at 0 until levelling exists.
- **Fist style:** pressing the held weapon's key again holsters it and you fight
  barehanded (jab, cross, hook, two-hand shove finisher, uppercut heavy), but only
  with the Fist proficiency. In Studio new characters start with it so it can be
  tested; live servers don't. `ServerStorage.SetProficiency:Invoke(player, "Fist", true)`
  grants it.
- **HUD:** numbers on the bars only while hovering the health bar or in combat.
- **Phone and controller:** the UI scales to the screen and every menu works
  with a gamepad (gilt selection ring) and touch (tap to pick, tap to place).
  Phones get on-screen Strike, Heavy, Feint, Block, Dash and Run buttons and
  Bag / Menu buttons; the vitals move to the top left. Gamepad: RB light,
  RT heavy, LT feint, LB block/parry, B dash, L3 sprint, DPad left/right weapon,
  DPad up holster, X use item, Y inventory, DPad down menu.

Hooks for later systems: `ServerStorage.GiveItem:Invoke(player, id, count)`,
`ServerStorage.SetProficiency`, `ServerStorage.SetAttributePoints(player, "Strength", n)`.
The look is defined in `ui/DESIGN.md`.

## Grass

Client-side grass that sways in the wind and parts around anyone walking
through it (`src/shared/GrassSystem.lua` as `ReplicatedStorage.GrassSystem`,
started by `src/client/GrassClient.client.lua` in StarterPlayerScripts). Install
with `install/install_grass.lua` (paste into the command bar, Ctrl+Enter).

- **Where it grows:** on Grass / LeafyGrass material and on green, flat-ish
  parts (the map's terrain wedges), never on roads, walls, roofs, characters or
  anything tagged or attributed `NoGrass`. Each player only builds the grass in
  a circle around their own character (or the menu camera), in 16-stud chunks.
- **Wind:** follows `workspace.GlobalWind` (falls back to a soft westerly):
  a steady lean, rolling gusts that travel across the field, and a flutter.
- **Walking through it:** players, NPCs, horses and any part tagged
  `GrassPusher` fold the blades away from them; blades spring back over about
  a second, leaving a short wake.
- **Cost:** one `BulkMoveTo` per frame for every blade. Far chunks thin out and
  shorten (no hard edge), near chunks animate every frame, middle ones every
  other frame, far ones settle. Quality follows the player's graphics level
  (Low 56 / Medium 76 / High 96 studs). Measured in Studio on Medium: about
  2,400 blades at 1.2 ms a frame (up to about 2.5 ms while new chunks grow).
- **Tuning:** every number is in `CFG` / `QUALITY` at the top of the module;
  `Grass.setQuality("Low")` switches at runtime (hook for a Settings option).

Approaches looked at first: SkinnedGrass (bone-driven skinned meshes, needs a
rigged mesh made outside Studio, no license stated), boatbomber's WindShake (MIT,
but only sways existing parts, no footsteps) and EditableMesh batching (new and
memory-capped per client). Built from scratch instead, with no uploaded assets.

## Water

Sea with rolling waves and tides, rivers that flow, a falling waterfall
(`src/shared/WaterSystem.lua` as `ReplicatedStorage.WaterSystem`, started by
`src/client/WaterClient.client.lua`). Install with `install/install_water.lua`.
Client only; it reads the map's own `ElysiumMap.Water` parts, so the map build
is unchanged.

- **Sea:** an EditableMesh grid (about 440 studs across) follows the camera and
  is moved every frame by four Gerstner waves that travel with the wind
  (`workspace.GlobalWind`, or `CFG.WaveDir`). Waves shrink in shallow water, the
  colour runs from turquoise shallows to deep blue, crests catch the light and
  foam, and a surf line pulses where the sea meets the shore. Past the grid the
  map's flat sea plates carry on; the grid's rim bends down to meet them.
- **Tides:** the sea rises and falls 1.6 studs over 20 minutes, timed by the
  server clock so every player sees the same tide (`Water.tide()`).
- **Rivers:** every river near the camera becomes a smooth ribbon whose streaks
  and foam drift downstream, faster on slopes; banks froth and steep stretches
  break into white water. The Wine river keeps its wine colours. The Colum Falls
  gets a falling sheet and mist. The old ribbon pieces are hidden only where a
  mesh replaces them.
- **Wading:** over the sea you stand chest deep on an invisible shelf, and if you
  fall in from a height you float back up instead of sinking to the sea floor
  (real swimming comes with seafaring). River currents push you downstream.
- **Cost:** measured in Studio on Medium: about 1.7 ms a frame for the sea, about
  2.7 ms with a river and the waterfall in view. Wave phases are kept as sin/cos
  pairs and rotated per frame, so there is no trigonometry per vertex. Quality
  follows the player's graphics level (Low 44x44, Medium 56x56, High 66x66).
- **Needs:** EditableMesh. It works in Studio; for a published game Roblox may ask
  for the Editable APIs to be allowed in the experience settings (and an
  ID-verified owner). Without it the sea falls back to the flat plates, still tidal.

## Day and night, dawn fog, weather

Install with `install/install_world.lua` (paste into the command bar, Ctrl+Enter).
It installs the modules below and the updated grass. Rebuild the installers
after editing `src` with `python3 roblox/install/make_installers.py`.

| File | Goes in Studio at |
| --- | --- |
| `src/shared/WorldTime.lua` | ReplicatedStorage.WorldTime (ModuleScript): the clock, moon phases, events |
| `src/shared/WeatherData.lua` | ReplicatedStorage.WeatherData (ModuleScript): weather states and blending |
| `src/shared/SkySystem.lua` | ReplicatedStorage.SkySystem (ModuleScript, client): suns, moon, lighting, clouds |
| `src/shared/DawnFog.lua` | ReplicatedStorage.DawnFog (ModuleScript, client): low dawn fog |
| `src/shared/WeatherFX.lua` | ReplicatedStorage.WeatherFX (ModuleScript, client): wind, rain, lightning, puddles, tree sway |
| `src/server/WeatherService.lua` | ServerScriptService.WeatherService (ModuleScript): weather state machine |
| `src/server/WorldServer.server.lua` | ServerScriptService.WorldServer (Script): starts clock and weather, test hooks |
| `src/client/WorldClient.client.lua` | StarterPlayerScripts.WorldClient (LocalScript): starts the client side |

- **Clock:** one cycle is 75 real minutes. Day (06:00-18:00) takes 45 minutes,
  night (18:00-06:00) 30. The server publishes only a start time and a speed
  (`WT_Epoch`, `WT_Scale` attributes on ReplicatedStorage); every client
  works out the same time from the server clock, so nothing is sent per frame.
  `WorldTime.clock()`, `WorldTime.state()`, `WorldTime.on("FullMoon", fn)`
  (also `DayStarted`, `NightStarted`, `FullMoonEnded`, `HourChanged`,
  `PhaseChanged`); `ReplicatedStorage.WorldEvents.FullMoon` is a BindableEvent
  for scripts that don't require the module.
- **Directions:** north is -Z, east is +X (the map image's top is north).
  `Lighting.GeographicLatitude` is 23. At start the client measures Roblox's
  own sun path, prints where it rises, and nudges `Lighting.ClockTime` so the
  sun meets the horizon at exactly 06:00 and 18:00 game time.
- **Suns:** the red giant is the Roblox sun (light, shadows) with a large
  orange-red disc drawn over it; light is warm, softer and a little dimmer.
  The blue dwarf is a small, very bright billboard on a tilted orbit that rises
  20 game minutes before the red giant and sets 20 after it; while it is up
  alone the light turns blue.
- **Moon:** larger than normal, four nights: crescent, half, gibbous, full.
  Night light grows with the phase. The phases are drawn on an EditableImage
  (same permission as the water). Without it the Sky moon is used, and
  `SkySystem.CFG.Moon.Textures` can hold four uploaded phase textures.
- **Dawn fog (05:00-07:30):** atmosphere haze plus a capped pool of slow
  particle boxes lying on the ground around the player, waist high at most,
  thicker in valleys and near water, thicker after a rainy day, lifting as the
  suns climb.
- **Weather:** Clear, Cloudy, Overcast, Rain, Storm, Fog, each lasting a few
  minutes and blending over 2.5-5 minutes. Each drives `workspace.GlobalWind`
  (grass, clouds, particles and trees move together), cloud cover and colour,
  light, atmosphere, rain amount and lightning. Rain falls only around the
  camera and stops at roofs; above 670 studs or over snowy ground it snows. The ground gets wet
  (darker terrain, more sheen, puddles in flat low spots) and dries over time.
  Storms throw lightning: a sky flash, a bolt when near, thunder delayed by
  distance.
- **Trees:** models tagged `WindTree` sway with the wind near the player. Put
  the model's pivot at the trunk base; parts with attribute `Foliage = true`
  (or named Leaves/Crown/Canopy/Foliage) sway further.
- **Cities:** set `Lighting:SetAttribute("SkyOverride", true)` on the client
  to keep a city's own light; the sky leaves Lighting alone until it is cleared.
- **Sound:** hooks only (`WeatherFX.CFG.Sounds`), off until sound ids are set.
- **Grass:** `GlobalWind` now comes from the weather. Grass strength is 1 at
  16 studs/s and up to 2 in storms. About 4.5% of blades carry a flower head.
  Terrain grass decoration is turned on as the cheap base layer.

Testing from the command bar (Server view during Play):
`game.ServerStorage.SetClock:Invoke(5)`, `SetTimeScale:Invoke(30)`,
`SetMoonPhase:Invoke(4)`, `SetWeather:Invoke("Storm")` (add `, true` to switch
at once), `SetWetness:Invoke(1)`.
