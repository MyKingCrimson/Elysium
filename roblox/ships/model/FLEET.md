# The fleet: where it stands (Dec 24 2026) and what comes next

The user, Dec 24: "I want better ship models ... larger grander ships that fit leviathan class ghostwood ships aswell as smaller ships for all purposes, you need to work your way up from class to class". Later the same day: "the boats should be a bit bigger again". No upload is meant by either.

## Files
- `meshkit.py` triangles, tubes, lofts. `yard.py` hull lines and every part a ship is made of. `fleet.py` twelve ships and `FLEET` (class, home, trade, cost, crew, growth). `titans.py` the Titan and the ghostwood ship.
- `finish.py <folder> <ships>` writes .glb with baked shade and paints ghostwood, frost cloth, copper. `sheet.py <out.png> <lotan.glb>` draws the sheet. `lineup.py <ships> [height]` writes black side views to /tmp.
- `../film/fleet/`: a ship of the fleet on the painted sea (`fleet_shots.js`, `fleet_scenes.js`, `dress.js`); needs `~/w/film` as described in `../film/night/shots.js`.

## The ladder (black outlines checked by eye, not yet by the design critic)
I boats: skiff, Orchard coaster, bell tender. II small ships: storm cutter, twin-hulled lifter, Orchard cog, Dalbry longship. III ships: Onsrun white-oak, Ashen ironside, Jaeger. IV great ships: Sovereign's bulwark, Drakewing. V leviathan class: ghostwood ship, Titan.
Bone is on Jaeger, Drakewing and Titan only (Siren's End).

## How it keeps to the book (own reading, to be put to the user with the sheet)
- Titan: a new house may raise one from the leviathan its founder killed before a witness. The player founds the seventh house.
- Ghostwood: eleven sail, none is built from nothing. AshenFell always has one on the slip, begun 150 years ago: the player brings the last planks and finishes the twelfth. Kairos has first refusal and always refuses.

## Done Dec 24, evening
Ghostwood ship (fuller bow curl, cold light in the seams, trodden ashwood deck, softer grain), Titan and Drakewing looked at from the bow at sea, the sheet of all fourteen (`ships/fleet/round-1/` in the project files). With the design critic.

## Done Dec 24, second round
Round 2 (`ships/fleet/round-2/`) posted to the user. Round 3 for the critic: the bulwark redrawn (town wall, keep over the stern, wheel on a gallery at y 58), ghostwood deck pale with the wheel before the trunk, white-oak's and lifter's houses out of the helmsman's sight, small ships at sea, the view from the wheel in classes II to V.
Scenes: a camera at positive "helm" stands astern, negative ahead of the bow. `up` sinks a ship to her waterline, `low` keeps the water out of her.

Round 4: the bulwark's keep 18% lower (gallery at y 56) and her courses end higher, ghostwood stairs pale, and a camera at the wheel for every ship but skiff and longship.

## The camera at the wheel (for ShipCamera, studs from the wheel at full growth: to port, up, astern)
coaster 5 9 11, bell tender 3 9 2, cutter 6 10 12, lifter 8 12 13, cog 9 12 10, white-oak 12 13 8, ironside 11 15 16, Jaeger 14 17 8, bulwark 20 17 12, Drakewing 15 20 16, ghostwood 17 13 7, Titan 25 25 3. The exact scenes are in `../film/fleet/fleet_scenes.js`. The lighter decks in those pictures come from the scene (deck tint about 2.2, more fill light); the game needs the same in the deck picture itself.

## Next, in this order
1. The user's word on round 2 (also: earn one of the eleven ghostwood ships, or finish a twelfth) and the critic's on round 3.
2. After the user's yes: fits and exchangeable parts, damage and wrecks, levels of detail, ShipConfig (hulls, posts, decks, harbour depth); tell the leviathan thread the final lengths.
