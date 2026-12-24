# WorldTouch: how a move touches the grass (24 December, final form)

Module `roblox/src/shared/WorldTouch.lua`, branch `claude/grass-carpet-1797899000` (PR 56), goes to `ReplicatedStorage.WorldTouch`.
Owner: grass thread. Runs on each player's own machine: call it from client code, never over the network just for grass.
Look it up with `FindFirstChild`, so your code also works before it is in the game.

`WorldTouch.send(kind, position, { Size, Strength, Direction, Length, Spread, Seconds, Id })`

| Field | Meaning |
|---|---|
| position | on the ground, at the feet, not at the hips |
| Size | radius in studs; half the width when Length is given |
| Strength | 0 to 1. **Below 0.7: a normal hit**, grass bends, a few blades nicked or singed. **0.7 and up: a power move**, grass is cut, scorched or laid flat |
| Direction, Length | a line instead of a circle (wave, gust, breath, slash) |
| Spread | with Length: half the width at the far end, for a cone. Size is then the half width at the mouth |
| Seconds | how long it takes to spread; for Warn and Press, how long it stays (60 at most) |
| Id | the same kind with the Id of a touch that still lives widens or prolongs it |

| Kind | Use it for | Normal | Power |
|---|---|---|---|
| Cut | blades, claws, tail with spikes | sways half a second, 3 or 4 blades fly | mown to stubble, grows back |
| Burn | fire, drake's breath (with Length) | a few blades singed | spreads, embers, black stubble |
| Bolt | lightning | foot-sized scorch, gone in 2 s | black star, rays to nearly twice Size, a few glowing blades, gone in 10 s |
| Water | waves | bends, a little wet | laid down and wet for some seconds |
| Blast | landings, slams, tail sweeps, wing beats | small ring | wide ring, flat in the middle |
| Wind | dashes, gusts, wings | bends along it | lies down along it |
| Bless | healing, holy light | flowers open | flowers open, burnt grass grows back |
| Charge | static before a bolt | blades stand up | the same |
| Press | a heavy foot, a body lying or standing there | grass leans away, up again in seconds | flat for Seconds, then rises slowly |
| Frost, Wither | cold or withering breath | a few blades take the colour | white and stiff, or brown and limp, then recovers |
| Warn | a warning drawn on the ground | grass lies low there for Seconds, on every quality level | the same |

Walking, running and hooves need nothing: every model with a Humanoid, and any part tagged `GrassPusher`, already bends the grass.
A swing or a dash through `CombatRemote` already sways it too. Send only what those do not know: power, fire, landings, warnings.
## Limits
- About 20 calls a second per player's machine is fine. Calls further than 160 studs from the camera (50 on Lowest) are dropped at once and cost nothing.
- At most 32 touches live at a time (8 on Lowest); the oldest goes first. So send a print per large foot, not per frame.
- Something that stays for long (the Cradle and her sleepers): `Press` with an Id and Seconds 8, sent again every 5 seconds while she stands there. Players who arrive later then see it too, and the grass rises by itself when you stop. One circle of up to 40 studs is one call.

## Examples
- Large creature's foot: `send("Press", footOnGround, { Size = 4, Strength = 0.8, Seconds = 2 })`
- Drake's tail: `send("Wind", tailRoot, { Direction = dir, Length = 14, Size = 2.5, Strength = 0.8 })` once per swing; tag the low tail parts `GrassPusher` for the dragging.
- Wing beat: `send("Blast", below, { Size = 30, Strength = 0.6 })`
- Breath: `send("Burn" or "Frost" or "Wither", mouthOnGround, { Direction = dir, Length = 40, Size = 2, Spread = 9, Strength = 1, Seconds = 1.2, Id = breathId })`
- Elder Mind's stamp: `send("Blast", foot, { Size = 36, Strength = 1, Seconds = 1.3 })`

For the eye only. Damage stays on the server.
