# The fleet: where it stands (Dec 24 2026, paused) and what comes next

The user, Dec 24: "I want better ship models ... larger grander ships that fit leviathan class ghostwood ships aswell as smaller ships for all purposes, you need to work your way up from class to class". Later the same day: "the boats should be a bit bigger again". No upload is meant by either.

## Files
- `meshkit.py` triangles, tubes, lofts. `yard.py` hull lines and every part a ship is made of. `fleet.py` twelve ships and `FLEET` (class, home, trade, cost, crew, growth). `titans.py` the Titan and the ghostwood ship.
- `finish.py <folder> <ships>` writes .glb with baked shade and paints ghostwood, frost cloth, copper. `lineup.py <ships> [height]` writes black side views to /tmp.
- `../film/fleet/`: a ship of the fleet on the painted sea (`fleet_shots.js`, `fleet_scenes.js`, `dress.js`); needs `~/w/film` as described in `../film/night/shots.js`.

## The ladder (black outlines checked by eye, not yet by the design critic)
I boats: skiff, Orchard coaster, bell tender. II small ships: storm cutter, twin-hulled lifter, Orchard cog, Dalbry longship. III ships: Onsrun white-oak, Ashen ironside, Jaeger. IV great ships: Sovereign's bulwark, Drakewing. V leviathan class: ghostwood ship, Titan.
Bone is on Jaeger, Drakewing and Titan only (Siren's End).

## How it keeps to the book (own reading, to be put to the user with the sheet)
- Titan: a new house may raise one from the leviathan its founder killed before a witness. The player founds the seventh house.
- Ghostwood: eleven sail, none is built from nothing. AshenFell always has one on the slip, begun 150 years ago: the player brings the last planks and finishes the twelfth. Kairos has first refusal and always refuses.

## Next, in this order
1. Ghostwood ship: turn the bow curl (it reads thin), cold light in the seams is still hidden, deck too dark and too coarse, weave of the sails shows as dots, house lamp box behind the foremast, trunk stripes like brushed metal: softer grain.
2. Look at Titan and Drakewing in the sea scene (only their outlines have been looked at after the last change).
3. The sheet: all fourteen from the side at one scale, black, person and Lotan (1,200 studs, `leviathans/models/lotan-straight.glb`) beside them, name, trade, crew, cost.
4. The view from the helm for each class. Then the design critic, then the user.
5. After the user's yes: fits and exchangeable parts, damage and wrecks, levels of detail, ShipConfig (hulls, posts, decks, harbour depth); tell the leviathan thread the final lengths.
