# Daily life: turn on, look, measure

## What runs where
| Part | Today's place | Waits for the new land |
|---|---|---|
| People look up, nod to a player, wave, stop work for a talk | yes | |
| People change what they do by the hour where they stand (`LifeData.standing`: sweep, read, pray, trade, fold their arms) | yes | |
| Quest people, barks, journal, standing | yes | |
| Day plans of Hearthholm: walking, errands, evening at the hearth, stall, forge sparks, sheep, dogs, smoke | | marker `hearthholm.graveyard` |
| First quest through the rooms | | marker `hearthholm.crypt_door` |
| Travellers, drovers and ox wagons on the golden road | | marker `gilded_path.vessina_road` |
| Press yard before Vessina: vine workers, cooper, guard, chimney smoke | | the redrawn yard, then marker `vessina.vineyard` |
| Vessina's street: seller, servant, the couple at dusk | | the redrawn street in `CityInstances/Vessina Sangrata`, then marker `vessina.street` in `ElysiumMap.Locations` |
| Keepers and crews of the other waystations and works | | their markers (`lore/road-waystations-note.md`) |
| Fisher and wharf | | marker `hearthholm.wharf_path` |
| Siren's End: quay, slipway, pier | | the new harbour, then marker `sirens_end.quay` |
| Brewham: hop harvest, market (plan written) | | its `brewham-life.json` and marker: `spots-next-towns.md` |
| Riverside and Astorre walking about | | their `<town>-life.json` (spots and lanes) |
| Tools in hands, baskets, broom, book | after the upload of the models into `ReplicatedStorage.LifePropModels` | |

Nothing has to be switched on by hand: set the marker together with its village and the plans start. Without a marker the
plans stay asleep and cost nothing but one check a second.

What the map must bring with the new village: tag `LifeMover` + attribute `LifeId` on sheep, cows, hens, dogs, oxen and wagons
(ids in `lore/life-maps/animals/life-movers.json` and `LifeData`); tag `HearthholmBedroll` on the bedrolls; tag `HearthholmPyreFire` on
the pyre's fire and light, burning in the map as built (each player sees it only between lighting it and bringing the people home); an anvil whose top is 2.5 studs up and whose
middle is at (-7035.3, 4919.5), 2 studs from the smith (the bar lies there); no grass inside the forge.

## Install
1. `install_races`, `install_hair`, `install_face`, then `install_lore.lua`, `install_creator` last.
2. Read `ServerStorage.LoreInstallReport`: no `missing` line.
3. Play once: no red text, and in the server bar `print(game.ReplicatedStorage:GetAttribute("Life_hearthholm"))` is `nil` in the old
   village, `true` in the new one.
4. F2 menu, NPCs tab: spawn one townsperson, one keeper, one child.

### If daily life has to wait
Run `life_switch.lua` straight after `install_lore.lua` (EDIT mode; `ON = false` is how it is saved): nobody walks, works, looks up or waves,
and there is no smoke or spark; quest people, talk, barks and the journal stay. Leave out steps that need the tools in hands and the
measuring below. To wake it later: set `ON = true` and run it again. Installing `install_lore.lua` again wakes it too.

## Measure
Focused window, one Studio open, wait 30 s after the first Play. Server bar: `game.ServerStorage.SetClock:Invoke(9)`. Client bar:
`_G.LIFE_LABEL = "stall 9h"` and then the text of `measure.lua`.

| Label | Hour | Where | What it tests |
|---|---|---|---|
| empty field | 9 | far from any town | the floor of this PC |
| old green 9h | 9 | the green of today's village | what the first install costs |
| stall 9h | 9 | behind the well, looking at the stall | most errands at once |
| forge 9h | 9 | in front of the forge | sparks |
| hearth 19.5h | 19.5 | at the hearth, looking at the keep | 13 people seated, light, smoke: the worst case |
| road wagon | 10 | beside an ox wagon | animals and travellers |
| rain 12h | 12 | the green, weather set to rain | everybody running at once |

Each on High, then `hearth 19.5h` once more on the lowest level.

Pass: 60 fps and p99 under 20 ms in every row; people at most 3.0 ms a frame at the hearth, walking and tools at most 0.5 ms;
network not more than 1 KB/s above the empty field; memory back to its value after leaving the town. Per system: MicroProfiler
(Ctrl+F6), labels `LifeShow` (client) and `LifeService` (server).

Over budget, in this order: fewer posed people far away (`LoreUiConfig.Idle.Range`, 90), posing beyond 40 studs every second
frame, fewer chimneys (`SmokeMax`), lighter bodies at a distance. No person and no act is taken out.

## Look at
Feet on the ground and on slopes; broom, rake and hammer touching floor, straw and bar; nobody standing in a bench; two who pass
each other nod; the smith looks up; talk to somebody on their way: they stop, turn, and catch up afterwards; go away 200 studs and
come back: no jump; the pail reaches the tavern; after the first quest the bedrolls are gone and six more chimneys smoke.
