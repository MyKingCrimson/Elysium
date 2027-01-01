# The fleet: where it stands (Dec 24 2026) and what comes next

The user, Dec 24: "I want better ship models ... larger grander ships that fit leviathan class ghostwood ships aswell as smaller ships for all purposes, you need to work your way up from class to class". Later the same day: "the boats should be a bit bigger again". No upload is meant by either.

## Files
- `meshkit.py` triangles, tubes, lofts. `yard.py` hull lines and every part a ship is made of. `fleet.py` twelve ships and `FLEET` (class, home, trade, cost, crew, growth). `titans.py` the Titan and the ghostwood ship.
- `finish.py <folder> <ships>` writes .glb with baked shade and paints ghostwood, frost cloth, copper. `sheet.py <out.png> <lotan.glb>` draws the sheet. `lineup.py <ships> [height]` writes black side views to /tmp.
- `../film/fleet/`: a ship of the fleet on the painted sea (`fleet_shots.js`, `fleet_scenes.js`, `dress.js`); needs `~/w/film` as described in `../film/night/shots.js`.

## The ladder (black outlines checked by eye, not yet by the design critic)
I boats: skiff, Orchard coaster, bell tender. II small ships: storm cutter, twin-hulled lifter, Orchard cog, Dalbry longship. III ships: Onsrun white-oak, Ashen ironside, Jaeger. IV great ships: Sovereign's bulwark, Drakewing. V leviathan class: ghostwood ship, Titan.
Bone is on Jaeger and Titan only (Siren's End); the Drakewing of the same port wears hide.

## How it keeps to the book (own reading, to be put to the user with the sheet)
- Titan: a new house may raise one from the leviathan its founder killed before a witness. The player founds the seventh house.
- Ghostwood: eleven sail, none is built from nothing. AshenFell always has one on the slip, begun 150 years ago: the player brings the last planks and finishes the twelfth. Kairos has first refusal and always refuses.

## Done Dec 24, evening
Ghostwood ship (fuller bow curl, cold light in the seams, trodden ashwood deck, softer grain), Titan and Drakewing looked at from the bow at sea, the sheet of all fourteen (`ships/fleet/round-1/` in the project files). With the design critic.

## Done Dec 24, second round
Round 2 (`ships/fleet/round-2/`) posted to the user. Round 3 for the critic: the bulwark redrawn (town wall, keep over the stern, wheel on a gallery at y 58), ghostwood deck pale with the wheel before the trunk, white-oak's and lifter's houses out of the helmsman's sight, small ships at sea, the view from the wheel in classes II to V.
Scenes: a camera at positive "helm" stands astern, negative ahead of the bow. `up` sinks a ship to her waterline, `low` keeps the water out of her.

Round 4: the bulwark's keep 18% lower (gallery at y 56) and her courses end higher, ghostwood stairs pale, and a camera at the wheel for every ship but skiff and longship.

Round 5: the user wants the camera in the MIDDLE (Dec 24). `ShipCamera`: straight behind, up 36 studs per 100 of length, never to the side; `ShipView.clear` makes sails and masts between the captain and the bow see-through (parts named Sail*, Mark*, Mast*: keep those names, and let each sail be its own mesh). The scenes ccoas, ccut, cjae use exactly that camera. The Titan needs an eye of her own (91 up, 124 astern of her middle, pitch -.12), under the ribs: ShipConfig entry owed. Her three masts before the wheel stand on two legs, her ribs stand parallel as one vault with the last three a little wider, her skull sits 5 studs lower than at first (round 6). Working ships' deck picture: `shipdeck` in finish.py, calmer.

## Class one, Dec 30: ready for the game, offline only
Skiff 27, Orchard coaster 45, bell tender 51 studs: models with fits, far version and wreck (`game.py`), hulls in `ShipConfig`, decks and tillers in `ShipDeck`, posts in `Muster`, prices in `CompanyData`. The skiff is rowed: no wind, no mast. Pictures `ships/fleet/class-1/` in the project files (`../film/fleet/`: scenes `one_*`, `see_*`, `film_*`, `bench.js`, `class_sheets.py`). Own proposals: numbers, prices, rowing. Not there yet: lowering the bell (waits for the diving thread).
Colours (every ship has her own and names her port at thumb size): skiff chalk blue worn to grey wood, pale rim; coaster apple green, cream band, painted apple bough; bell tender black tar, salt-white edge, bone at bow and rail. Pictures made by `finish.py`: `paintblue`, `paintgreen`, `painttar`, `paintpale` (rims and floats, tinted by the vertices), `bronze`, `orchardsail`. The meshes are `HullPaint` and `HullTrim`; a sail with a picture of its own has `ShipConfig.Cloths = "own"`.
A stroke is `ShipConfig.Oars` (sweep, dip, surge, nod); the net swings from `Hull.net`; the bell lies lashed at z 11.3, the captain stands beside it.
Turning back at the whirlpool, last point sure from every side at full sail (every sail set): skiff 1000 (760), coaster 800 (680), bell tender 1040 (860), longship 660 (680), white-oak 840 (780), Jaeger 760 (740). The captain's chart counts nine sides of twelve: coaster 760 (620).

## Next, in this order
1. The user's word on round 2 (also: earn one of the eleven ghostwood ships, or finish a twelfth) and the critic's on round 3.
2. After the user's yes: fits and exchangeable parts, damage and wrecks, levels of detail, ShipConfig (hulls, posts, decks, harbour depth); tell the leviathan thread the final lengths.

## Class two and plain sails, Dec 30: ready for the game, offline only
The user on class one repainted and the class two outlines: "i dont want the sails to have signs on it focus on the ships itself". No sail in the fleet carries a sign or a picture any more, the Jaeger's house mark is gone too. The character sits in the hulls: `yard.py` has carving (`moulding`, `dentils`, `scales`, `scroll`, `fan`), `swags`, `fender`, `mended`, `plates`, `anchor`, `coil`; `finish.py` paints joints, nails and rust, and weed along the waterline.
Storm cutter 78 studs (StormWall), Breaker's lifter 89 (sold at AshenFell, own proposal: the yards have no harbour yet), Orchard cog 97 (Hearthholm), Dalbry longship 105 (Dalbry). Same files, fits, far version and wreck as class one. In the code: the lifter's mast stands off the middle (`mast.x`), the longship has a tiller beside the captain and a bank of oars with rowers (`bank`), pulled under battle sail and lifted under more. Own proposals: prices, speeds, hulls. Not there: raising wrecks with the lifter.
Pictures: `ships/fleet/class-1-and-2/` (scenes `one_*`, `near_*`, `see_*`, `film_*`, `row_longship`, `fit_cutter`, `lost_lifter`).

## Class three, Dec 30: ready for the game, offline only
Onsrun white-oak 130 studs (Dalbry sells her), Ashen ironside 146 (AshenFell), Jaeger 156 (Siren's End). Same files as class one. In the code: `ShipDeck` counts whoever hangs far below a high deck as overside, `ShipWorld.push` leans great hulls by the root of the share they are shoved. Lanterns, carved sterns and the aft fern stay out of the captain's view (`ShipConfig.Lamps` follows the models). The white-oak's fitted prow lantern stands beside the fern. Wrecks keep what one knows a ship by (`RELICS` in `game.py`): the fern, plates and ram, skull and ribs; 7,300 to 13,400 triangles.
Pictures: `ships/fleet/class-3/` (scenes `one_*`, `near_*`, `see_*`, `fit_whiteoak`, `lost_jaeger`, `wet_*`, `film_*` at 2.5 s; sheets by `film/fleet/class_three.py`).
After the critic (Dec 30): the Jaeger's skull has no horns and empty sockets, her tail lies flat under the stern rail (a whale, not a dragon); the fern is pale oak (`Fern`); the ironside's plates have a picture of their own (`plate.png`: grey iron without joints), bright edges and rust below the bolts. All three ride deeper (`sit` .4 / .5 / .45) and fall harder off a crest (`falls` = 2, at 3 the gunnery test breaks); great hulls throw more water when the bow comes down (`Wash.Great`).
Can wait, by the critic: the painted eye as worn paint along the planks, the Jaeger's prow lantern on a curved rib, windows of smoky glass, weed and sand on the wrecks.

## Class four, the great ships, Dec 30: ready for the game, offline only
Sovereign's bulwark 273 studs (StormWall), Drakewing 255 (Siren's End). Same files as class one. She is a wall and he is a beast: nothing of the Jaeger's outline comes back. Bulwark: slate-blue planks, limewashed battlement, green copper, a rod on everything that stands, a wall walk with bows between the crenels, the captain on a gallery of the keep. Drakewing (rebuilt Jan 1 2027, the owner: "should be different more leviathans themed"): a beast of the deep made into a ship, no bone, no scales, no wings, nothing of the Jaeger and nothing of a dragon. Its blotched hide is sewn over her frames (picture `eelskin`), a neck rises out of her bow into a moray's head (`eelhead`: blunt, needles in two rows, small violet eyes, feelers), gills behind it, five crooked arms on each rail with torn fins for sails (picture `finskin`; `Cloths.Drakewing = "own"` keeps it undyed; they roll up along the fore arm: `path`, `side` in `sails`), one timber mast with two spines of the tall fin that fall with it, a ribbon tail behind the rudder that carries the stern lantern behind the captain's camera. Her hides are sewn with dark sinew only where two pieces meet (`sewn`). The two pairs of arms beside the wheel are meshes of their own (`NearArm2`, `NearArm3`): `ShipView.clear` fades them for the captain (`ClearArm`). She is not Lotan: smaller kind, no glow.
In the code: `batteries.*.spots` (bows on several decks), `eye` (a captain's camera of her own; the Titan will need one), `ShipWash` with a wall of a bow that pushes the sea ahead of it (`Wash.Blunt`), foam along the whole waterline of a great hull (`Rubs`), throws that do not grow for ever (`Farthest`, `Walls`, `Tame`), white water that goes up over the rail where a great bow digs in (`Plume`), the captain's camera of a hull with `eye` pitches along so that the keep never tips through it, a foam window of 512 studs from 200 studs on; `DeckWash` leaves floors that do not cross the middle dry; a mast that stands high falls further until its top lies in the water (`ShipView`, `MastDips`).
Wrecks: the keep lies broken off beside the bulwark; the Drakewing keeps head, neck and tail, three arms lie beside her. Own proposals: prices, speeds, numbers of bows.
Pictures: `ships/fleet/class-4/` (scenes `one_*`, `near_*`, `see_*`, `fit_drakewing`, `lost_bulwark`, `wet_*`, `wheel_*`, `film_*`; sheets by `film/fleet/class_four.py`). A new great ship in `fleet_scenes.js` needs `n:192` for the fine sea.
