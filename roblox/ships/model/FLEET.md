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

## Next, in this order
1. The critic's word, then the user's.
2. The view from the helm for each class (on the ghostwood ship the aftermost trunk stands right before the wheel).
3. After the user's yes: fits and exchangeable parts, damage and wrecks, levels of detail, ShipConfig (hulls, posts, decks, harbour depth); tell the leviathan thread the final lengths.
