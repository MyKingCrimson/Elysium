# No loading screens: how the world loads while the player does something

The owner's rule (Dec 30): "all loadings screens should be changed with elevators or interactive changes", with Dark Souls'
Firelink Shrine as the model for places in layers. This page is for every thread that builds a lift, stair, gate, cave or sea road.

**What is measured and what is not.** The list was read from the scripts in the main file of Dec 24 and from the open pull
requests on Dec 30. Object counts come from that same file. Ride times are calculated. Nothing here has run in Studio yet.

## 1. What cuts the world today

| # | Where | What the player sees now | What goes in its place |
|---|---|---|---|
| 1 | Entering and leaving a cave (`MiningService.enterCave/leaveCave`, `CraftClient` "CaveFade") | Black screen with the cave's name, about 2 seconds. The player is moved to a cave thousands of studs away and nothing is loaded ahead. | The lift of the mine (mines and map threads). The worst one, so first. |
| 2 | Title screen into the world (`MenuClient.wake`) | Black screen with "You wake in the Carriage of Appointment...", at least 2.7 seconds, up to 15. It ends when the body exists, not when the world does. | Proposal: really wake in the Carriage. The book has it already moving, with the black box in the middle. It stops when Hearthholm is there, and the player opens the door. |
| 3 | Death (`GameServer`, `RespawnTime` 5) | No fade. After 5 seconds the body stands at Hearthholm at once, whether or not Hearthholm is loaded. | Load Hearthholm during those 5 seconds and stand the body up only when it is there. How waking up looks is the owner's choice. |
| 4 | Ring shatters, back to the title (`MenuClient` "Shattered", "ToMenu") | Fade to 85 percent dark, then the title screen | A story moment, not loading. May stay unless the owner says otherwise. |
| 5 | City gates (`CityGates`, `CityGatesClient`) | No black screen: the courtyard exists twice and the jump between the two cannot be seen. If the city is late, the inner gate stays shut with "The inner gate is opening". | Already the right idea. Later it uses the shared service. Two leftovers: the unused `fadeOut` part, and `serverMove`, which freezes the player for 0.35 seconds. |
| 6 | Any place reached before it is loaded (`StreamingIntegrityMode` = PauseOutsideLoadedArea) | Roblox stops the player and shows its own "gameplay paused" box | Load ahead (part 3). The setting itself stays: without it people fall through the ground. |
| 7 | Joining the game | Roblox's own join screen | Cannot be removed. The title screen follows it. |
| 8 | F2 menu teleports | Instant jump | For testers only, may stay. |

Ships, diving and the whirlpools have no fade or teleport in their code so far.

### One plan that breaks the rule
`UNDERGROUND-SEA-PLAN.md` puts the sea below in **its own Roblox place, reached by teleport**. Going to another place always
disconnects and joins again, with a loading screen, and no lift can hide that. The sea below has to be in the same place file.

- Advice: keep it at the same x and z, far below the land (water near Y -3,000, to be fixed by the map thread). The dark part of
  each way down hides most of that depth with a twin (part 3). The distance has to be larger than the loading radius of 1,280,
  or the towns above load along with the sea.
- `Workspace.FallenPartsDestroyHeight` is -500: everything below that is destroyed, players too. The Coal Cave's lowest floor
  is drawn 470 studs under Axholm, about Y -360, so the mine just fits and the sea does not. It must be lowered first, and
  people who fall out of the world above then need their own check.
- It also removes the hardest part of the old plan: handing a player and a ship from one server to another.

## 2. How long a ride lasts

**Shortest ride in seconds = 1.5 x (2 + objects to load / 1,800).**

- Measured on the owner's PC on Dec 24: 22,000 objects in 4 seconds, about 5,500 a second.
- A weak PC is taken as one third of that, 1,800 a second. This is an assumption until the Studio turn, and a phone is unknown.
- 2 seconds for the request and for meshes and textures that follow, half as much again for safety.

| Ride | Objects it can load | Use it for |
|---|---|---|
| 8 s | 6,000 | a closed room, a cave floor, a small village behind a corner |
| 12 s | 10,800 | a village in open view |
| 15 s | 14,400 | a harbour or a city quarter |
| 20 s | 20,400 | a whole city in view |

Count **320 studs** round the arrival if the door opens on a room or a street, **640** if it opens on a view.

| Arrival | Objects in 320 | in 640 | Shortest, closed | Shortest, open view |
|---|---|---|---|---|
| Hearthholm | 5,700 | 9,900 | 8 s | 12 s |
| Brewham | 5,600 | 7,600 | 8 s | 10 s |
| Axholm | 2,400 | 2,800 | 5 s | 6 s |
| Vessina | 4,100 | 16,700 | 7 s | 17 s |
| Lumengard | 1,400 | 6,900 | 5 s | 9 s |
| Auramvale | 1,400 | 5,400 | 5 s | 8 s |
| Siren's End | 2,600 | 7,700 | 6 s | 10 s |
| Arrendell | 3,500 | 9,200 | 6 s | 11 s |
| Coal Cave floor, new sea, Rope Harbour | not built | | give it a budget of 6,000 in 320 | 12,000 in 640: 13 s |

Places being rebuilt now (Vessina's harbour, Lumengard) will be heavier: count again from the newest file.

**What this means for the ways down**
- A lift between floors less than 320 studs apart needs no waiting: the next floor is already loaded. The first four floors of
  the Coal Cave are such floors, once the caves stand under their entrances.
- Lift speed 16 studs a second. Axholm's yard to the Winch Head, 470 studs, is then 29 seconds: enough.
- The long gallery of 1,700 studs is 68 seconds at a sprint (25 a second). It loads by itself.
- Winch down to the Rope Harbour: 20 seconds or more, 13 needed. Long stair: walking is far slower than loading.
- Smugglers' rope: the only quick one. At least 13 seconds of sliding.
- Whirlpool with a ship: at least 15 seconds inside the throat, where mist hides both ends.

## 3. How a place is loaded ahead

1. **Ask early.** When the player pulls the lever, or comes within 100 studs of a stair, the server puts an anchored, invisible
   part at the arrival and calls `Player:AddReplicationFocus(part)`. That keeps the area coming for as long as it is needed.
   `RequestStreamAroundAsync` alone is not enough for a ride: it sends the smallest radius once, may give up at its timeout, and
   Roblox does not promise that everything arrived.
2. **At most one extra focus for each player**, removed 3 seconds after arrival. Each one costs the server about as much as
   another player.
3. **What must be there before a door opens**, checked on the player's own machine:
   - the arrival room, one model set to Atomic, so it comes whole or not at all (keep it under 300 parts: big ones cause a hitch)
   - ground under every spot where a player can stand (a ray downward)
   - 95 percent of the parts the server counts within the needed radius
   - light, fog and sky already changed, during the ride and slowly, never at the door
4. **The twin.** If start and arrival are far apart, the lift cabin exists twice, exactly the same. In a closed piece of shaft
   the player, camera and speed are moved by the same step from one to the other, as the city gates do. Conditions: no opening to
   the outside, the same light and the same fog in both, and everybody in the cabin goes in the same moment.
5. **The cabin stands still and the shaft slides past.** That is the advice for closed shafts: players do not have to be carried,
   so nobody shakes, and the ride can last as long as it needs. A ride with a view (the winch over the harbour) has to move
   for real. That kind is to be tried first in Studio, for shaking.

## 4. When loading is slower
Never a black screen, never a loading text, never a frozen player.
1. The lift slows gently, from 16 down to 6 studs a second. That makes it up to 2.7 times longer.
2. In a closed shaft the shaft goes on sliding past: more rings, more lamps. Something may happen: a jolt, water, voices from a floor.
3. Stairs and tunnels have a real door at the end, with something to do: a bar to lift, a wheel to turn. It gives way when the
   place is ready. The player's own work hides the wait.
4. After 45 seconds the lift stops at a side landing and rides back up on request. This is a fault: it is logged.
5. With several players, the ride goes by the slowest for at most 10 more seconds. Then the door opens for those who are ready.
   For the slow one it opens a little later.

## 5. When a player turns round halfway
- The place they came from **stays loaded** until the door at the other end has opened and they are 100 studs away from it.
  Turning round is therefore never a wait.
- A lift has a lever inside. Pulled halfway, it slows, stops and goes back, and takes as long back as it came.
- On stairs nothing happens at the turn itself: both ends are held between the first and the last step. Asking starts at 100 studs
  from a stair, letting go at 200, so walking to and fro does not switch it on and off.
- Whoever leaves the game or dies during a ride belongs to the start.

## 6. One shared service, not one per place
**Do not write your own loading, fade or teleport.** The module is `Passage`: `roblox/passage/`, installer
`roblox/install/install_passage.lua`. It is tested outside Studio and, on Dec 30, in the playtest file
(alone and with two players, see part 7); no place uses it yet.

### What the map builds
`Workspace.Passages.<id>` (a Folder), with two **equal** models `A` (above) and `B` (below), each with streaming mode Atomic, at
most 300 parts, and the PrimaryPart at the same spot in both. Inside each:

| Part | What for |
|---|---|
| `Path` with parts `1`, `2`, `3` ... | bend only: the middle line, first part at A's way out |
| `Door` | stays shut on each player's own screen until the place behind it is loaded |
| `Lever` (ProximityPrompt) | starts a lift, or turns it round if you are inside |
| `Rings` with models 12 studs apart | the shaft that slides past a lift |

Three kinds (settings and planned places in `PassageConfig`): **Bend** (walked, exists twice), **Cabin** (closed lift, exists
twice; its PrimaryPart is the box of the cabin), **Open** (a floor that really moves, for the winch and the Wall).

### How a bend must be built
- At least **185 studs of way, all of it twice**: 45, then a core of more than 90, then 45.
- **No sight line longer than 45 studs** anywhere in it, so three or more turns, and from the core neither way out may be seen.
- In A the far end is a wall or a shut door, and in B the near end is.
- Same light, fog and sounds in both. Light that changes along the way follows `PassageView.along()`, which gives the same number
  in both copies. A sound with the same name and parent in both runs on by itself.

### Two players in a chase
People closer than 90 studs along the way are always brought into the same copy, in the same moment, keeping speed, direction and
camera. Until somebody else's move has come over the net, your machine hides them and draws a likeness (`PassageStandIn`) where they belong. Whoever leaves at A's end is
in A, at B's end in B. Things and foes with the tag `PassageCarry` go along. A long row that reaches out at both ends is cut once,
at its widest gap: more than about 90 studs of people in one bend is the one case where somebody can lose sight of somebody.

### For other systems
```lua
PassageService.ride(id)   PassageService.turnBack(id)   PassageService.setGuard(id, function(player) return true end)
PassageService.prepare(player, place, radius, timeout)  -- waits until a place is loaded: waking after death, the Carriage
PassageService.samePlace(a, b)       -- where a stands seen from b: for blows and aims between two people
PassageService.onShifted(function(mover, delta, id) end)         -- server
PassageView.onShift(function(delta, id) end)                     -- player's machine
PassageView.drawnAt(root)            -- CFrame where that body is DRAWN now: for aiming, name plates, effects on others
PassageService.onRide(function(id, what, to) end)                -- "departed", "arrived", "turned", "fault"
```
**Whoever remembers a place in the world must move it by `delta`** when somebody changes copies. Known cases:
- `CombatServer` keeps where a dash began (`f.dash.from`) and pulls the body back if it went too far. A dash through the change
  would be thrown back to the other copy. City gates have the same fault today.
- `TravelCam` smooths the camera's own past places.

The city gates and the caves move over to this later. `CaveFade` then goes.

## 7. What Studio showed (Dec 30, playtest file, rig `roblox/passage/tests/studio/rig.lua`)
- Bend, one player: position 0.27 studs off its own path at the change, camera angle 0, speed lost for one physics step.
- Lift, one player: 130 studs in 10 to 11.2 s, step 0 at the change, doors right, brakes gently at the end.
- Two players, 80 ms delay each, one behind the other and head-on: nobody drawn in the wrong place.
- A client that writes the CFrame of a body it does not own stops receiving that body until about 0.2 s after the last write. That is
  why others are covered with a likeness and never moved.
- Making a likeness costs about 6 ms, so one per frame, before the change.
- The change's long frame (56 to 69 ms) was the sea catching up after a camera jump: `repairs/sea_jump.lua`, now 25 ms at worst.
- Lever prompts need `RequiresLineOfSight = false` (the service sets it): the cabin's wall hid them.
- Not tried: a dash through the change, riders and horses, carried things, a slow PC.

### Still to measure
1. Objects a second at Hearthholm, Brewham and Vessina, on the owner's PC, and with the network held back.
2. Whether distance downward counts like distance sideways for the loading radius (needed for the depth of the sea below).
3. Whether an extra focus keeps start and arrival both loaded, and what it costs the server and the memory.
4. The twin jump inside a closed cabin, alone and with two players: visible or not.
5. A moving open platform with two players on it: shaking or not.

Sources: Roblox documentation on [streaming](https://create.roblox.com/docs/workspace/streaming), its
[techniques](https://create.roblox.com/docs/workspace/streaming/techniques), the
[integrity modes](https://create.roblox.com/docs/reference/engine/enums/StreamingIntegrityMode.md), and the announcement of
[several replication foci](https://devforum.roblox.com/t/new-instance-streaming-feature-multiple-replication-foci/3848736).
