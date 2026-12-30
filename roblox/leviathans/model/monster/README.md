# The five leviathans in the drake's look (concept models, Dec 30)

Design pictures only: nothing here is in the game yet, and no game mesh is made before the owner approves the designs.

- `lk.py`: drawing kit (bodies as one even grid, limbs, plates, webs, eyes, painted sea, the 200 stud ship). It stands on `kit3.py` and `four3.py`, copies of the feral drake's kit (project files, `creatures/dragons/opus-1/`).
- `lotan.py`, `kishar.py`, `shaqum.py`, `nuru.py`, `labbu.py`: one leviathan each. `DET=1.25 python3 lotan.py hero|side|face 1.0` (Lotan also `grip`).
- `sil.py`: the five heads in plain black, the test that each outline can be told apart.
- `sheet.py`: the lettered sheets; `pos.json` holds the places of the letters.

Paths: the kit is expected in `/tmp/o1`, the rest in `/tmp/m`. 1 unit = 10 studs, sea at z 0. Needs `bpy`, `scipy`, `scikit-image`.
`DET` is the fineness of the painted edges, larger is coarser: 1.25 for wide pictures, 0.9 for heads, 1.55 for Labbu's hero. A picture takes up to 8 GB of memory, so run one at a time.

## Round 5: bigger, darker (Dec 30, replaces the colours above)

The owner found the first set too colourful and too small. Same five animals, now 1 unit = 30 studs, near colourless, in storm and mist.

- `dread.py`: `DET=1.25 python3 dread.py lotan|kishar|shaqum|nuru|labbu hero|face 1.0`. Draws the picture and its depth, then lays mist, cloud, rain, glow and foam over it. Use `DET=1.6` for Labbu's hero, or memory runs out.
- `tune.py`: new weather on a picture already drawn, in seconds: `python3 tune.py kishar hero "dict(fog=(57,170,13,1.7))" 2.2`. The delivered Kishar hero uses exactly that. Nuru face: `dict(exp=c.get('exp',1.)*.55)`. Labbu hero: `dict(exp=1.2,lo='#4f4e49',glow='#7d7768',pit=-5.,pitk=7.,whirl=(8.,15.,15.))`. Labbu face: `dict(pit=-3.,pitk=5,exp=1.25,lo='#45443f',hi='#141618',glow='#6f6a5d',fog=(47,110,5,.8))`.
- `size.py`: the five outlines beside the ship at one scale. `sheet2.py` + `shot3.js`: the sheets.

## Round 6: the critic's four repairs (Dec 30)

- The ship is the Dalbry longship, 105 studs: copy `ships/fleet/class-1-and-2/models/longship.glb` (project files) to `/tmp/m`. `boat` seats it on the nearest crest the camera can see.
- `surf` in a scene's settings: foam, water running off and mist where a body breaks the sea. `whirl` and `pit`: Labbu's foam and dark gullet.
- The retouch lines under round 5 are outdated. Drawn as is, except Labbu: hero `dict(exp=.95,lo='#4a4944',hi='#121417',glow='#8f8878',run=.25,pit=-9.,pitk=6.,whirl=(8.,15.,15.))`, face `dict(pit=-3.,pitk=5.,exp=1.0,lo='#45443f',hi='#141618',glow='#6f6a5d')`.

## Round 7: closer and rougher (Dec 30, the current pictures)

The owner approved the look and size of round 6 and asked for more of it. No `tune.py` step is needed any more, all weather is in `dread.py`.

- `lk.strands`: slime and sinew between two rows of points. `lk.WET`: a wet edge on the eye.
- Lotan: torn gills and flap, ragged sail and weed on the hind body. Shaqum: jaws pushed forward out of the skull on sinew. Kishar: barnacles on the head. Nuru: open beak with two rings of hooks, the close-up has its own pose. Labbu: the sea falls into the throat.
- A Clay body is inside where its value is below 0: shoot `hitc` from inside outward, or what you seat on the skin floats.
- `DET` used: heroes nuru and lotan 1.35, kishar and shaqum 1.3, labbu 1.6; faces 1.1 to 1.2.
- `export_lotan.py`: Lotan stretched out straight, for the sea thread's water.
- After the critic: `lk.sinews` (rooted strands of uneven thickness, some snapped or forked) replaces `strands` for Shaqum's jaw and Nuru's slime; Nuru's `beak` is a wedge of horn with a chipped edge; `dread.pour` is the sea bending into Labbu's throat; `labbu.SKIP` leaves out the mouth leg in front of the ship.
- Coarse tests (`DET` 1.9, scale .6) can run three at a time, finals one at a time.

## Round 8: the owner's changes (Dec 30, the current pictures)

Nuru and Labbu are approved as they stand in round 7. The other three changed on the owner's word:

- `kishar.py`: a giant crab and lobster (eight arched legs, door mouth, crusher and cutter, lobster tail) with the ruined town on the back. She is built facing +x and turned as an object in `dread.py` (`YAW`, `AT`). `kishar_turtle.py` is the old turtle; only its houses, trees and colours are still used.
- `shaqum.py`: an arctic bobbit worm, `RING` units long each ring, `bristles` on both sides, the body as thick as the head. Goblin shark's jaw thrown out on sinew, between two sickles that shut sideways; blunt blade of a snout; five soft banded feelers low round the mouth. The old ear, tusk and arms are gone.
- `lotan.py`: a moray's head painted with the body's own `hide`: short, humped behind the eyes, three gill holes, feelers at the corners of the jaw. Belly of loose folded skin (no plates), one low fin from nape to sail, `ribbon` for a tail (no fluke). `paddle` is no longer used.
- What reads as DRAGON and must stay out: horns, swept crests, a thin arched neck, a long snout with nose whiskers, a ladder of belly plates, a forked bat-wing tail.
- Coarse tests side by side: `DET=2.6`, scale .55, three at a time.

## Round 9: Shaqum a true bobbit worm, Lotan's sails (Dec 30, the current pictures)

- The owner approved Kishar and Lotan, asked for "more fins between its weird arms ... like sails" on Lotan, and dropped Shaqum's extending jaw.
- `lotan.py`: `crook` returns its bones, `sail` strings torn skin between neighbouring arms on each side.
- `shaqum.py`: written anew. One body along a path of about 745 units (22,000 studs), 250 thick; `UP` = the strike, `LONG` = seen from the air, `ROUND` = the size sheet. The fourth ring is white, as on the real animal. `shore` and `sheet_` draw the ice, `burst` the broken plates round each hole, `shade` + `icepaint` his shadow through the ice.
- `shaqum_goblin.py` is the rejected version with the thrown jaw, kept only for reference.
- `dread.py shaqum long` draws the view from the air (one unbroken line under the ice), `dread.py shaqum wait` the moment before he strikes: `tips` sets five feelers in a crack, a ship comes closer.
- Memory: the ice is the heavy part. `wait` at DET 1.7, `long` at 1.5, `hero` at 1.4; finer runs out of 15 GB. After a killed run the old picture stays on disk, so check its time.
