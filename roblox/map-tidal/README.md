# Tidal beaches: building plan (24 December 2026)

Drawn and counted offline. Nothing is built, in the playtest or in the main file. The owner has not yet said yes to these beaches.

## The problem
The sea draws back up to 30 studs twice a game day. Today's shore drops off steeply after 200 to 300 studs, so low tide uncovers a strip of brown slope and then the plain floor. Six beaches need a wide floor of sand and reef. High water stays exactly on today's shoreline and no dry land changes.

## The six, in building order
Triangles are counted from the sea thread's heights (`sea/tidal-ground/heights.json`, version 2), within half a stud of its numbers at every cell.

| # | Beach | Middle x, z | Lowest water | Bared at low tide | Triangles | Why here in the order |
|---|---|---|---|---|---|---|
| 1 | The Wine Sands | -9300, 2800 | -27 | about 800 | 4,898 | no river, nothing built within 1,800 studs: the test beach |
| 2 | The Long Strand | -10050, -1500 | -27 | about 1,000 | 7,032 | arch, wreck and whale stand here; two river mouths |
| 3 | The Silent Shore | 6800, 12200 | -14 | about 700 | 5,816 | free; no birds and no people |
| 4 | The Beleth Skerries | -2600, -13900 | -18 | about 620 | 4,364 | free, but a rough rim |
| 5 | The Dalbry Flats | -13350, -7600 | -30 | about 620 | 3,591 | ship channel; the village is 146 studs away |
| 6 | The Tables | 14500, -5300 | -24 | about 800 | 7,933 | ship channel, cliffs, the sleeping ring |

All six: 33,634 triangles. (My answer of this morning guessed 22,600. This count is the real one, with the rim included.)

## How the floor is built
- **Meshes, not wedges.** Large facets where the sand is flat, small ones where it bends, cut into tiles of 480 studs. That gives 182 tiles. With one mesh per colour it is 417 meshes, so I colour by corner if Studio keeps those colours on import, and otherwise use one mesh per colour. Try this on beach 1 first.
- **Collision** is the open question. A tile must be walkable to within about half a stud. If Studio's precise collision is too rough or too heavy, thin wedges carry the walking, only above low water. Measure on beach 1 before the others.
- **Where it lives:** `ElysiumMap.Ground`, a folder per beach, attribute `Ground` = `Sand`, CanCollide and CanQuery on. Each beach has its own installer with check, build and undo.
- **The rim.** Against the export of 22 December, the new floor and today's ground differ by more than 2 studs at part of the rim: about 15% on the Wine Sands, 19% on the Long Strand, 23% on the Silent Shore, 46% at Dalbry, 60% at the Skerries and 62% at The Tables. Drawn from above it shows as thin dark slits. Each needs a strip of rim facets that runs into the old ground. Take a fresh export first, because that one is older than the new land. At The Tables part of this is simply cliff.
- **Steep spots:** 82 facets at The Tables, 8 at Dalbry, 6 at the Skerries and 5 on the Long Strand are too steep to walk up. The first are cliff foot and stay. The rest get softened if the sea thread agrees, because its heights must match.

## How it should look
The drawing shows that a floor alone is not enough: from a player's eye it is one empty tan plain. So each beach also gets:
- **Four bands:** pale dry sand at the top, damp sand, dark wet sand near the low line, grey-green reef. All stay outside the grass colours, so no grass grows on them. In the drawing the bands are too close together. Make the wet one clearly darker.
- **Pools and creeks.** The heights already have creeks. Still pools lie in the lowest hollows, as flat water without waves. Ask the sea thread who draws them.
- **Rock heads** standing up from the reef. In the heights the reef is almost flat, so it reads as a stain. Low clusters of 3 to 8 studs, set where the reef already is, each sent to the sea thread for its foam.
- **Wrack lines:** weed, shells and driftwood along the last high water, following the shoreline.
- **One tall thing per beach** to walk towards, for the sense of scale the owner asked for.

## What lies there, and why
| Beach | Landmark | Reason |
|---|---|---|
| Wine Sands | ribs of a wine barge with its casks | the River of Wine reaches the sea just north of here |
| Long Strand | drowned arch with its sunken street, two wrecks, the whale | already drawn by the sea thread, positions in its README |
| Silent Shore | half-buried columns, footprints that stop | near the Ash Pyramid; no birds, no people |
| Beleth Skerries | a row of tall stones that only low tide connects | the highlands' stone rings, carried on into the sea |
| Dalbry Flats | mooring posts, a longship on its side, drying racks | the village's own landing |
| The Tables | the sleeping ring, reef steps | already placed at 13650, -5070 |

The arch, wrecks, whale and ring exist as drawings by other threads. The rest is my proposal. No writing on anything, no loot on offerings.

## Rules to keep
- The channels at Dalbry (110 wide, y -43) and Ferry Isle (110 wide, y -37) stay clear, with rock heads at least 60 studs away.
- River mouths keep their full water, and Siren's End and Hearthholm keep about two thirds of their depth. The Hearthholm wharf leg near -6597, 5321 goes down to y -14 and the moss strip at Siren's End goes lower.
- The five extra reef rocks near the Eastern Reefs go in with The Tables: 19905,-60 (8), 19860,-20 (13), 19790,-150 (19), 19740,-105 (9), 19930,-190 (7).
- The Sunless Sea is untouched. Diving sites are checked against the floor before each beach is built.
- Finds: 7 per beach, placed by the sea's own code between 35% and 95% of the way out.

## Steps per beach
1. Fresh export of the shore, then rim facets, then the heights checked against the sea thread's file.
2. Drawing with bands, pools, rocks and landmark, first to the critic, then to the owner.
3. After the owner's yes: upload, install on a copy, walk it at high, half and low tide.
4. Frame rate with Studio in front, on normal and Lowest, at low tide looking along the beach. It must hold 60.
5. Main file, photos, next beach.

Beach 1 goes through all five steps before beach 2 starts.

## Not known yet
- Frame rate, collision and how the new water meets the sand: needs Studio.
- Whether creatures and horses can walk on it.

Files: `mesh.js` (heights to facets, `node mesh.js`), `draw.js` (drawings), `seam.js` (rim check).

## Answers from the sea thread (24 December, 18:35 Brussels)
- **Still pools: the sea draws them.** The map only leaves the hollows open; build no water there. I take the hollows from `sea/tidal-ground/heights.json`, lay flat water in them while the tide is out, and take it away when the waves are back. They have no waves and no collision. If a tile must differ from those heights inside a hollow, tell me the place.
- **Steep spots: yes, soften them** (8 facets at Dalbry, 6 at the Skerries, 5 on the Long Strand). Stay within 3 studs of my heights, touch neither the ship channels nor the river mouths, and lower rather than raise. My water needs no change for that. The cliff foot at The Tables stays.
- **Rock heads:** send x, z and radius of each at the water line, and I add them to `SeaConfig.Stones`, so that foam lies round them.
- **Wrack, weed and shells:** leave a few wide patches of bare sand per beach. The sea's own finds lie between 35% and 95% of the way out.

## Version 2: the six beaches drawn (24 December)
Sheets: `tidal-beaches-low-tide-from-the-sand-v2.png` and `tidal-beaches-low-tide-from-above-v2.png`. Drawn at the lowest water, not from the game, and not yet approved.
- `beach.js` lays the bands, pools, rock heads and wrack on the floor from `mesh.js`; `places.js` holds the landmark of each beach.
- Pools in the drawing are worked out from the hollows, to show the look. In the game the sea draws them.
- Rock heads: `tidal-rock-heads-v2.json` (x, z, radius, top) for the sea's foam. None stands within 60 studs of the edge of a ship channel. Smaller stones round each head are not in the list.
- Placed in the drawing: wine barge (-9390, 2770), arch (-10440, -1365), columns (6530, 12390), stone row from (-2470, -13770) to the low water, longship (-13430, -7370), ring (13650, -5070).
- The arch street and the ring are stand-ins for what the sea and leviathan threads already drew. People are stand-ins for scale.
- Everything on top of the floor comes to roughly 13,000 to 23,000 triangles per beach as drawn. Weed and driftwood should become a few repeated meshes, and appear only near the player.
- To do: soften the 19 steep spots by lowering at most 3 studs, rim facets on a fresh export, wide patches without wrack for the sea's finds.

## Version 3: life on the sea floor (24 December)
Sheet: `tidal-beaches-low-tide-from-the-sand-v3.png`. Drawing only, not approved.
- **Wet sand:** a clear dark band with a wavy, thin film of water that mirrors the sky at a flat angle, and low ripples. In the game: a darker floor colour with a smooth, slightly reflective material in patches. Try on the Wine Sands.
- **Reef:** patches of low heads, branch coral, fans and weed on the reef ground of every beach, thickest on the Tables and the Wine Sands, sparse on the Silent Shore.
- **Stranded creatures, whole and unharmed, beside or in a pool:** Wine Sands a ray, crabs, starfish. Long Strand a turtle, crabs, starfish, a dolphin, and the whale at (-9752, -1474). Skerries two dolphins. Dalbry four fish and crabs. Tables a turtle, crab and starfish. Silent Shore none.
- **Half-buried finds:** Wine Sands a wine jar, Long Strand a stone hand, Skerries a shield, Dalbry an anchor, Tables a giant shell.
- **Skerries:** the stone row ends at two gate stones and a small rocky islet in the water.
- **Tables:** the ring's stones are uneven and lean inwards.
- `sealife.js` holds these models. As drawn a beach has about 50,000 to 95,000 extra triangles, too much to keep: repeat a few meshes, and show them only near the player.

## For the building (critic, 24 December; sheet v3 passed)
- **Wet film:** long soft strips along the waterline, no scattered patches.
- **Stone hand:** fingers bent unevenly, one broken off, sunk deeper and at an angle.
- **Ray on the Wine Sands:** a clearer outline, or lying in a pool.
- **Coral and weed:** a few repeated models, shown only up close.
- **Photos of the Wine Sands** at high, half and low tide go to the critic.
