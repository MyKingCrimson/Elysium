# Places the next towns need for daily life

The day plans of Brewham, Vessina and Siren's End are written and tested (`lore/shared/LifeData.lua`). They sleep until the map sends
`<town>-life.json` in the same form as Hearthholm's (`spots` with id, x, y, z, facing, seat; `lanes`; optional `smoke`, `fire`) and sets the marker.
Then: `python3 roblox/tools/build_life_map.py brewham=<file>`, `python3 roblox/tools/build_install_lore.py`, run `life_test`.

Rules: y is the ground; facing in degrees, 0 looks along -Z; seat = height of the seat above y (about 2). Every spot within a few studs of a lane.
Spots two people use at the same time lie 3 studs apart or more. Lanes 4 studs wide, free of posts, awnings and wagons, no steeper than 25 degrees.
All of a town's spots within about 220 studs, so nobody spends the day walking. Animals: `brewham_dog` and `sirens_end_dog` (tag LifeMover, attribute LifeId).

## Brewham

Marker `brewham.market`, set last: the middle of the brewery square.

| Spot | Where | What happens there |
|---|---|---|
| `bench_1` | bench at the edge of the hop garden (seat) | sits |
| `bench_2` | second bench there, or 3 studs along the same one (seat) | sits |
| `bench_3` | bench or low cask by the cooperage (seat) | sits |
| `cooperage` | in front of a standing cask, its top 3 studs up, the face 1.8 studs from the spot | hammers |
| `door_1` | house door | goes in |
| `door_2` | house door | goes in |
| `door_3` | house door | goes in |
| `door_4` | house door | goes in |
| `door_5` | house door | goes in |
| `gate_talk_1` | two people facing each other, 4.4 studs apart, on the square | talks |
| `gate_talk_2` | the other one of the two | watches, arms folded, talks |
| `hop_1` | facing a hop row, 1.6 studs from the bines | picks |
| `hop_2` | the same, another row | picks |
| `hop_3` | the same, a third row | picks |
| `hop_bin` | beside the picking bin | stands |
| `hop_floor` | open floor with spread hops, by the oast house | rakes |
| `malt_door` | door of the maltings | watches, arms folded, goes in |
| `malt_floor` | open floor with spread barley, 6 studs free ahead | rakes |
| `play_1` | 10 studs of free paving, away from the oxen | plays |
| `play_2` | 2.5 studs from play_1 | plays |
| `stall_front` | customer side of one stall, facing it | buys or sells |
| `stall_keeper` | behind the same stall, facing the customer | stands, buys or sells |
| `table_1` | seat at a table outside the Barley Mow | drinks |
| `table_2` | seat | drinks |
| `table_3` | seat | drinks |
| `table_4` | seat | drinks |
| `table_5` | seat | drinks |
| `tavern_in` | door of the Barley Mow | goes in |
| `well` | at the well, facing it, 1.8 studs from the rope | draws water |
| `yard` | brewery yard by the loaded wagon | talks |

## Vessina

Marker `vessina.vineyard`, set last: the press yard on the wine road. One net of lanes: vineyard, yard, wine gate, the street behind it, the river.

| Spot | Where | What happens there |
|---|---|---|
| `bench_1` | bench in the press yard (seat) | sits and talks |
| `bench_2` | bench facing or beside it (seat) | sits and talks |
| `casks` | in front of a standing cask, its top 3 studs up, the face 1.8 studs from the spot | hammers |
| `door_1` | workers' house door | goes in |
| `door_2` | workers' house door | goes in |
| `door_3` | house door in the street | goes in |
| `fountain_1` | seat on the rim of the fountain | sits and talks |
| `fountain_2` | the same, 3 studs along (seat) | sits and talks |
| `fountain_draw` | standing at the fountain, facing the water | draws water |
| `gate_door` | a servants' door by the wine gate | goes in |
| `gate_steps` | the steps at the wine gate, 6 studs free ahead | sweeps |
| `house_mark` | beside the pillar with the house mark | watches, arms folded, stands |
| `palace_door` | a palazzo door | goes in |
| `press_in` | beside the press or the vat, on the basket side | stands |
| `river_rail_1` | at the railing over the river, facing west to the sunset | stands, talks |
| `river_rail_2` | 3.5 studs along the same railing | stands |
| `street_keeper` | behind a street stall, facing the customer | stands, buys or sells |
| `street_stall` | customer side of the same stall | buys or sells |
| `vat` | inside the treading vat, on the grapes (y = where the feet stand); the lane ends at its rim | treads grapes |
| `vine_1` | facing a vine row, 1.6 studs from it | picks |
| `vine_2` | the same, another row | picks |
| `vine_3` | the same, a third row | picks |
| `yard` | middle of the press yard, clear of the wagon | watches, arms folded, talks |
| `yard_gate` | at the entrance of the yard | watches, arms folded, stands |

## Siren's End

Marker `sirens_end.quay`, set last: the middle of the quay. Only with the harbour on the real sea.

| Spot | Where | What happens there |
|---|---|---|
| `bollard_1` | a bollard to sit on, back to the houses (seat) | sits |
| `bollard_2` | another one (seat) | sits |
| `crane` | at the rope of a hoist or a second ship, facing the rope | hauls a rope |
| `door_1` | house door on the quay | goes in |
| `door_2` | house door | goes in |
| `door_3` | house door | goes in |
| `fish_front` | customer side of the fish stall | buys or sells |
| `fish_keeper` | behind the fish stall | buys or sells |
| `mooring` | at a mooring rope, facing the ship; the rope comes in 3.5 studs up | hauls a rope |
| `nets_1` | low seat beside the net rack | mends nets |
| `nets_2` | a second one (seat) | mends nets |
| `pier_boat` | on the pier beside a fishing boat | stands |
| `pier_end` | end of the pier, facing the open sea | calls out to sea |
| `pier_seat` | a crate or bollard near the end of the pier (seat) | sits |
| `play_1` | 10 studs of free paving, 12 studs or more from the edge of the water | plays |
| `play_2` | 2.5 studs from play_1 | plays |
| `slip_1` | at a rib of the half-built Jaeger, 1.8 studs from it | hammers |
| `slip_2` | another rib, on the other side of the slip | hammers |
| `slip_door` | the shipwrights' shed door | watches, arms folded, goes in |
| `store_door` | storehouse door | goes in |
| `table_1` | seat at a table outside the quay tavern | drinks |
| `table_2` | seat | drinks |
| `table_3` | seat | drinks |
