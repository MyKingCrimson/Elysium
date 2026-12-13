# Overworld distance table

Generated from `src/MapData.lua` with the overworld stretched by `CFG.worldScale = 1.5` (see `MapBuilder.lua`).

- Walk speed 16 studs/s. Times are straight-line; following the roads adds roughly 15-30%.
- Scale: objects are true scale (1 m = 3 studs). Distances are compressed about 1:5, so the "real" column is studs / 3 x 5.
- The world is centred on the origin: the overworld spans x -24,576..24,576 and z -18,432..18,432. The eight city spaces sit in a row at z = 23,500 (x -17,500..17,500), so nothing in the game is more than ~30,000 studs from the origin.

## Locations

| Location | Kind | x | z | Nearest neighbour | Walk |
|---|---|---:|---:|---|---:|
| Auramvale | city | -4,915 | -1,622 | Orchard Watchfort | 3.9 min |
| Astorre City | city | -6,537 | -8,663 | Brewham | 5.3 min |
| Vessina Sangrata | city | -7,766 | 2,064 | PC Settlement | 4.0 min |
| Lumengard | city | -3,293 | 6,156 | Hearthholm | 3.9 min |
| Arrendell | city | 1,917 | 8,073 | Lumengard | 5.8 min |
| Hearthholm | settlement | -3,637 | 2,396 | Orchard Watchfort | 1.3 min |
| PC Settlement | settlement | -8,602 | 5,861 | Vessina Sangrata | 4.0 min |
| Brewham | town | -8,208 | -3,834 | Auramvale | 4.1 min |
| Siren's End | city | 5,112 | -4,313 | East Orchard Hamlet | 3.5 min |
| AshenFell | town | 3,588 | -12,829 | Onsrun | 2.4 min |
| Houlgate | town | -15,090 | -11,981 | Dalbry | 4.5 min |
| Dalbry | town | -16,466 | -7,852 | Axholm | 3.4 min |
| Axholm | town | -15,139 | -4,903 | Dalbry | 3.4 min |
| Coppmansthorpe | stronghold | -9,339 | -15,852 | Houlgate | 7.2 min |
| Yaegnte | camps | -1,966 | -14,561 | Onsrun | 5.7 min |
| Onsrun | town | 3,441 | -15,114 | AshenFell | 2.4 min |
| StormWall | city | -21,529 | -6,082 | Dalbry | 5.6 min |
| The Bound Isle | island | -18,432 | 8,405 | PC Settlement | 10.6 min |
| The City of Kairos | city | 14,942 | 10,027 | Arrendell | 13.7 min |
| Orchard Watchfort | fort | -2,752 | 1,474 | Hearthholm | 1.3 min |
| East Orchard Hamlet | hamlet | 1,917 | -3,428 | Siren's End | 3.5 min |
| Riverside Hamlet | hamlet | -541 | -405 | Orchard Watchfort | 3.0 min |

## Landmarks

| Landmark | x | z |
|---|---:|---:|
| The Colum Falls | 1,671 | -8,479 |
| The Ash Pyramid | 7,373 | 12,718 |
| The Neck | -1,966 | 16,589 |
| River's Fortune | -1,229 | 12,902 |
| Ameria's Passage Gate | -14,991 | 12,718 |
| Ferry Isle | 19,022 | -5,087 |

## The Orchard and its neighbours (the MVP region)

Walking minutes (straight line), with the compressed real-world distance in km below the diagonal.

| | Auramvale | Vessina Sangrata | Lumengard | Hearthholm | Siren's End | Orchard Watchfort | East Orchard Hamlet | Riverside Hamlet |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Auramvale | - | 4.9 | 8.3 | 4.4 | 10.8 | 3.9 | 7.4 | 4.7 |
| Vessina Sangrata | 8 km | - | 6.3 | 4.3 | 15.0 | 5.3 | 11.6 | 8.0 |
| Lumengard | 13 km | 10 km | - | 3.9 | 14.0 | 4.9 | 11.4 | 7.4 |
| Hearthholm | 7 km | 7 km | 6 km | - | 11.5 | 1.3 | 8.4 | 4.3 |
| Siren's End | 17 km | 24 km | 22 km | 18 km | - | 10.2 | 3.5 | 7.2 |
| Orchard Watchfort | 6 km | 8 km | 8 km | 2 km | 16 km | - | 7.1 | 3.0 |
| East Orchard Hamlet | 12 km | 19 km | 18 km | 13 km | 6 km | 11 km | - | 4.1 |
| Riverside Hamlet | 8 km | 13 km | 12 km | 7 km | 11 km | 5 km | 6 km | - |

## The eight major cities

Walking minutes (straight line), with the compressed real-world distance in km below the diagonal.

| | Auramvale | Astorre City | Vessina Sangrata | Lumengard | Arrendell | Siren's End | StormWall | The City of Kairos |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Auramvale | - | 7.5 | 4.9 | 8.3 | 12.4 | 10.8 | 17.9 | 24.0 |
| Astorre City | 12 km | - | 11.2 | 15.8 | 19.5 | 13.0 | 15.8 | 29.7 |
| Vessina Sangrata | 8 km | 18 km | - | 6.3 | 11.9 | 15.0 | 16.7 | 25.1 |
| Lumengard | 13 km | 25 km | 10 km | - | 5.8 | 14.0 | 22.9 | 19.4 |
| Arrendell | 20 km | 31 km | 19 km | 9 km | - | 13.3 | 28.5 | 13.7 |
| Siren's End | 17 km | 21 km | 24 km | 22 km | 21 km | - | 27.8 | 18.1 |
| StormWall | 29 km | 25 km | 27 km | 37 km | 46 km | 44 km | - | 41.5 |
| The City of Kairos | 38 km | 47 km | 40 km | 31 km | 22 km | 29 km | 66 km | - |

## Check against the 3-8 minute target

Nearest-neighbour walks: median 4.0 min, range 1.3-13.7 min.

Under 3 minutes: Hearthholm (1.3), AshenFell (2.4), Onsrun (2.4), Orchard Watchfort (1.3). These are an outpost and a pair of twin villages: the Watchfort is Hearthholm's guard fort just up the lane, and Onsrun and AshenFell are neighbouring basalt towns. Every other place is 3 minutes or more from its nearest neighbour.

Over 8 minutes: The Bound Isle (10.6), The City of Kairos (13.7). Kairos is across the eastern water and the Bound Isle is an island: both are endgame or need the planned mount, boat or fast travel.
