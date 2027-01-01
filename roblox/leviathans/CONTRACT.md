# Leviathans: what other threads can rely on
Owner: thread "Create leviathans and sea goddess favour". Repo `roblox/leviathans/`, branch `claude/project-thread-rzv7o9`. Version 1, Dec 24. Names stay, numbers may move.

## For the ships (ServerScriptService.LeviathanService)
- `hit(leviathanId, zone, amount, kind, shipId?, player?) -> taken`. kind "bolt" | "harpoon" | "fire" | "ram" | "blade". Safe with an unknown id.
- `pull(leviathanId) -> 0..1`, called while a line is tied. The calls themselves tire her: about half a minute on the line and she lies still.
- Hit parts: tag `LeviathanZone`, attributes `LeviathanId`, `Zone`, `Open` (a blow counts there now). `CanCollide` is on only while she lies tired or dead, so a crew can cross.
- She calls `near`, `pose`, `damage`, `push`, `hold`, `riderAt`, and listens to `OilDropped` (she goes for the oil) and `Sunk`.
- `SeaFavourService.get(player) -> { [stat] = multiplier }` with your stat keys. Only the captain's count. `SeaFavourService.Changed(player)` when they change.
- `SeaFavourService.Skill(player, key, shipId)`: yours are "gust" (sails full at once) and "mend" (leaks close). The cooldown is already kept.
- Great parts: `ReplicatedStorage.Leviathans.LeviathanItems.Fittings[itemId] = { slot, stats, from }`. The common salvage uses the names in your `Upgrades` (LeviathanRib, LeviathanFin, LeviathanVertebra, LeviathanSinew, LeviathanTusk).
- `owner` in the records of `near` is the captain, whoever steers. Only a ship without a connected owner counts her `helm`. If the captain loses the connection the hunt goes on against the ship; on return they are its captain again. With no captain anyone in `crew` may choose where the heart-bone goes.
- `Stage(kind, stage, player, shipId, x, z)` on every step: "mark" = that ship is marked, "measure" and "hunt" = she is at the surface. `near(x, z, radius) -> { { id, kind, stage, up, x, z } }`.
- `Slain({ kind, captain, witnesses, at })`.
- Two stats of `SeaFavourService.get` are for the crew: `dread` (how fast it rises) and `stores` (how fast food runs out). Below 1 is better.
- The ships fit great parts at Siren's End (their code). Hide and Seam-plate pay for plating and the lantern.

## For the sea
- Used: `height`, `deepness`, `region`, `tide`, `disturb`, `calm`. She keeps at most three of your eight disturbances alive in a fight, one of them a ring or a whirlpool.
- Every part of her body asks for `Sea.height` at its own place, so the big storm waves carry her along her length.
- She needs `deepness` 0.12 or more to swim. Below that is the shelf, where a ship can wait for the tide.
- Labbu's sleeping ring on the dry reef: thirteen worn stones, 118 studs from the middle, 26 to 132 high, a round pool in the middle about 60 across, in the Eastern Reefs. Its place is `SeaConfig.SleepingRing`: x 13650, z -5070, ground about y -7.7. It is scenery: the hunting Labbu rises in deep water.
- `LeviathanService.Ended(kind, how, player, x, z)`: with how = "taken" part of the cargo should wash up near there at the next low tide.

- The water: `SeaRender.below(owner, spots)` is called ten times a second for every hunt near the client, at most 16 spots each (`LeviathanBelow.spots`, pure). Owner = the name of her folder. An empty list ends it. Spots that shine carry `light = true`; the ones with `lamp = true` are only our own small Neon bodies and are not sent to the sea; heights are world heights. From above she is an outline a little darker than the sea (deep blue-green, never black): Lotan her measured outline in eight long strokes (`to`) from the snout to the tail and four soft gleams on the flank, with one slow bend, Kishar a hill, Shaqum a paler patch that grows, Nuru two harbour lamps, Labbu a ring. In the warning before a blow small lights wake along her flank from head to tail, the pale eye last (`LIGHTS` in LeviathanBelow).

## The goddess
She shows herself only while someone receives her blessing, and she never leaves the sea. No other scene, text or place may show her. "She looks at a swimmer" below is the leviathan.
- Owed: `SeaFavourService.owed(player)`: a new step of favour that opens boons, or a heart-bone given back to the sea. New boons and gifts can be carried only after it.
- It happens by itself when that player is 10 studs under water where `Sea.deepness` is 0.3 or more and no hunt is within 900 studs. 14 seconds; the character is held still with an invisible ForceField.
- `SeaFavourService.blessing[player]` = server time until which she holds them; meanwhile `get(player)` gives `breath`, `cold` and `press` as 0. Damage that does not go through `Humanoid:TakeDamage` should look at it too.

## For the divers
- `LeviathanService.near(x, z, radius)`; `up` = she is at the surface. The leviathan only looks at a swimmer and never strikes one: a hunt is between her and a ship.
- `LeviathanService.guard(kindId, x, z, radius)`: once per held dive site. Her shadow circles it (drawn on the client) while she hunts nobody. `guard(kindId)` without a place: she leaves it.
- `LeviathanService.Ended(kind, how, player, x, z, aboard)`: `aboard` is everyone on that ship and the captain. "letgo" and "slain" open her site, the other ends do not.
- `SeaFavourService.pass(player, kindId, seconds?)` -> seconds left. Her leave to dive there, saved with the character in real time. A shorter leave never cuts a longer one.
- `LeviathanService.lure(x, z, seconds, reach?)`: hunting beasts within 2,400 studs turn to it, as to a burning cask.
- `SeaFavourService.deed(player, "name_returned")` gives 10 points (six an hour count, after that it returns 0), `"offering_robbed"` takes 60.
- `SeaFavourService.get(player)`: `breath`, `cold`, `press`, all "how fast it runs", so 0.8 is better than 1.
- `SeaFavourService.Skill(player, "light", shipId?)`: Drowning light, 15 seconds are yours to time; the cooldown is kept here.

## Realms (Dec 30, the owner: "each should hold separate boons and territories around the sea")
- `LeviathanService.realm(x, z) -> kindId?, studs` on the server, `ReplicatedStorage.Leviathans.LeviathanRealms` for charts and clients: `List[kindId].waters` = { { x1, z1, x2, z2, r } }, everything within r of the line. The sea, the sky and the music can take each realm's `sign` from there.
- Inside her border she notices a captain in 40 seconds, at a heart of the realm or if refused or marked in 18, in the open deep between the realms in 150. A share is kept when a border is crossed.
- A hunt that began in her waters ends ("escaped") when the ship is 1500 studs past the border for 40 seconds. One begun in the open sea does not.
- Each leviathan has three boons of its own: a leave ("letgo"), a trophy ("slain", which ends the leave) and the gift (heart back to the sea, through the goddess). One of each kind is carried. A leave is stronger in that leviathan's own waters: `SeaFavourService.get` already has it worked in, and `Changed` fires on crossing the border.

## The Storm Sovereign's water (Dec 30, the owner: Hadar "rules the sea around Stormwall and the leviathans rank lower than he does")
- `LeviathanRealms.Sovereign.waters`, `LeviathanRealms.sovereign(x, z) -> studs inside`; `LeviathanService.realm` answers `"Sovereign"` there, which is no leviathan.
- No leviathan notices, hunts, swims or guards a dive place in it. A hunted ship that stays in it for 6 seconds is let go (`"yielded"`: the mark is gone, that sea forgets for 15 minutes as after an escape).
- What he does himself, and whether he gives anything, is open: ask the owner. In visible text he is "the Storm Sovereign"; the sourcebook says mortals rarely know his name.
- `hold` of Kishar and Lotan moved out of his water: the Drowned Press belongs near -10800, 1000 now, Lotan's guarded place near -20800, 11000. The Toll Fleet (-18893, -4500) lies in his water and has no leviathan any more.

## The passage in the north (Dec 30, the owner: Shaqum's sea "is going to act like a Drake passage", "withered, full of ice", it pushes people "back out on the land", the land "being ice", and keeps them there "without really showing them what's outside")
- `LeviathanRealms.passage(x, z) -> ice, veil, push, dirX, dirZ`, the same on server and client. All three run 0 to 1, going north; (dirX, dirZ) points back to the coast. It has no ends: the line runs on east and west of his belt.
- `ice`: how much of the sea is ice, full on the middle line of his waters. The sea thread draws from it, and lays the shore of ice along the coast.
- `veil`: how far snow, spray and cloud have shut the view. At 1 nothing north of the ship may be drawn, not even a dark line: that is reached BEFORE the push stops a ship. The sky thread.
- `push`: sailing and swimming add a drift of `push * Passage.Over * the best speed that hull or swimmer can make` along (dirX, dirZ), on the server. So it holds at any speed, with any boon. A ship is stopped about 1,100 studs north of the middle line and carried home. It throws back, it does not kill.
- The player is told once: client event `"passage"`. Shaqum hunts there as in the rest of his waters.
- Open, ask the owner: what the phenomenon is, and whether anybody ever gets through.

## Ends of a hunt
"letgo", "escaped", "taken", "slain", "lost" (the ship was removed; the mark stays with the captain).

## Standing
Heart-bone to Siren's End: 400 with `bloc:sirens_end`, 600 more with `h_pristane`. A kill seen by the master of another house: 250 with the bloc for everyone who fought. Player attribute `House` decides who is of another house.

## Sizes (Dec 30, the approved bodies)
| | length | thick | keeps off the ship | swims |
|---|---|---|---|---|
| Lotan | 6,000 | 350 | 480 | 110 a second |
| Kishar | 4,300 | back 1,100 | 760 | 85 |
| Shaqum | 22,000 | 250 | 460 | 95 |
| Nuru | 1,900, shell 1,000 | 900 | 620 | 72 |
| Labbu | mouth 1,500 | | 900 | stays |

- Only the first 3,000 studs of Lotan and Shaqum exist as parts (`real` in LeviathanData); the rest is the shadow under water or ice.
- They stand hundreds of studs up. What a crew can shoot is where she leaves the water, and what she brings down: for `Config.Low` seconds after a blow, and while she lies tired, a zone sits at its `down` height. "strike" zones are open in those seconds too. So: dodge, then shoot.
- `LeviathanService.guard` without a radius: she circles 900 studs round the place.
- `LeviathanBelow.spots` draws only the first 2,000 studs of the two long ones, with strokes of 240 studs.
- Shaqum has no tusk and no ear any more: `sickle1L`, `sickle1R` and `feeler1` to `feeler5` (he is blind and hears with them). Kishar: `claw` instead of `tower`. Labbu: eight stones, eight mouth legs.

## What a blow touches (Dec 30, the owner: "add a hitbox invisible that makes sense with the attack")
- `LeviathanHitbox.lua` (pure): invisible shapes on the parts that strike, on only while the blow lands. Blows of her own body (claw, ram, sickles, arms, lure, stones) use boxes baked from the movement you see, `LeviathanBoxes.lua`, written by `model/lowpoly/boxes.py`; bake them again after every change of a movement. The other blows are drawn in the module: a bolt is an upright column, coils and feelers close on both sides of the hull, tail and leg fall over the place, foot and breach come straight down and up.
- Decided by the server, sixty looks a second at the moving shape, once per blow for each ship and each swimmer. A broken limb's blow is gone, also halfway down.
- Follows `HITBOX-RULES.md` in the project folder: only the limb wounds. What no solid part touched but lies inside the ring is shoved by the thrown water, fading outwards, only near the surface, without a wound. Where the wave itself is the blow (Kishar's tilt, Nuru's drowning) it does wound. A diver far below feels nothing.
- Ships: a line along the keel, half the beam thick (`length`, `beam` of the ship's record). Swimmers: a quarter of the blow, at most 80, and they are thrown; whoever stands on a deck is safe, the hull takes it. Numbers: `Config.Contact`.
- F2, Sea tab, "Boxes" shows the shapes in the world.

## Model files (not uploaded)
`model/lowpoly/fbx.py OUT` writes `Lev_<Who>_<Piece>[Mid|Far|Glow].fbx` and `Leviathans.json`. Every mesh carries the bone `Root` at the model's own zero. What shines is a small mesh of its own.

## Bodies that live (Lotan, Jan 1 2027)
- `LeviathanLiving.lua` moves her every picture instead of playing a clip. Her neck is sixteen points on springs that want a pose; a change of mind runs from the eyes to the root, the trunk lies on the road her root has swum with a wave that grows to the tail, arms, sails and feelers hang on their own springs and are thrown about by what they grow on. Fixed steps of 1/75 s on server time and a seed from her id, so every player sees nearly the same.
- It needs the finer skeleton (`model/lowpoly/rig2.py`, 166 joints, same shape and pictures) and so a NEW UPLOAD. The folder `LeviathanMeshes.Lotan` then gets the attribute `Living = true`; without it everything plays the baked clips as before.
- The server sets `Prey` (the ship) beside `At` on her model: she looks there.
- The ram: gathers from 3.6 s before, `place` is exact, then she dives after her head, swims round and rises again. `LeviathanConfig.Living.Up / Back` keep the hunt from telling a ram while she is not standing.
- Hitboxes of the ram: `LeviathanBoxesLive.lua`, written by `model/lowpoly/boxes_live.py` from the same Lua; run it again after every change of `LeviathanLiving`. Two bodies in different moods differ by at most about 65 studs there, her neck is 140 thick.
- Checks: `offline-tests/living_test.py` (jumps, folds, length of bones, where blows land, repeats), `body_test.py`, `hunt_test.lua`. Pictures: `model/lowpoly/film_live.py`, `swim_live.py`.
- Cost measured in the offline Luau: about 0.45 ms a picture for one animal. Not measured in Studio yet.

### Shaqum (Jan 1 2027, offline): a worm in a hole
- `LeviathanLiving<Who>.lua`, if it is there, is that one's own brain; else `LeviathanLiving` serves. Same API, and two things more: `:pose(out, track)` and `:shown(track)`. His rig has five tracks (front, and the same Middle four times); a length that lies deep below is neither bent nor drawn.
- He never swims about. Only the feelers stand in the hole ("trap"), he bursts up ("rise"), stands quite still with quick small moves ("stand"), rears back with open sickles for 0.7 s (his ONE warning), strikes, holds 3.3 s and is yanked back down his own line ("yank"); then another hole.
- Server: while `Hitbox.Live.Shaqum` holds, `At` is his HOLE, not his head. `LeviathanData` `holes` has the zones for that (`zones`, `off`, `far`, `feelers`), `LeviathanHunt.burrow` picks the hole and emits `moved`; every blow waits until he is up (`Config.Living.Hole`). Breach and feelers come up under the told place; before that he is gone (`Config.Living.Gone`).
- The sea answers through `SeaService.disturb`: a bulge 2.3 s before he breaks out and the ring wave after it (`Config.Living.Bulge / Wave / Burst`), and a shallow hollow under a hull the feelers hold (`Drag`); their `push` lays her over. When `SeaService.beast` goes in, take `bulge` in `LeviathanHunt` out, or he lifts the sea twice.
- The feelers stand round the told place (`ROUND`, `CFG.Hand`), feel, and close one after another; `Worm.reach` works out once how each must curl so its tip ends on the rail.
- `:water()` tells `LeviathanBody` where he breaks the sea and how wet he still is: two emitters a body at most, off beyond 4,000 studs. Looked at only on paper so far.
- All three blows read his own body: `LeviathanBoxesLive.Shaqum`, the other two under `also`; written by `model/lowpoly/boxes_live_shaqum.py --write`, run it after every change of his movement.
- Checks: `offline-tests/living_shaqum_test.py`, `body_test.py`, `hunt_test.lua` ("Shaqum alive"). Pictures: `model/lowpoly/film_live_shaqum.py`, quick grey ones `live_shaqum.py`. About 0.48 ms a picture offline.
- Needs nine new pieces (`model/lowpoly/rig_shaqum.py`, then `fbx.py`); `install_leviathan_living_shaqum.lua` files them and sets `Living`. Without them the baked clips play as before. Tail1 and Tail2 are no longer used.

## Her outline through the haze (LeviathanBody, table SHAPE)
Measured on a game photo by day, ship to head about 1,000 to 1,700 studs: sky 166 to 196, head 132, neck 151, trunk 129. Two thirds or more of that is haze, so the darkest possible skin would win about 12 steps of 255. The haze itself stays as it is. Instead every piece carries a Highlight of its own (Occluded) that covers a share of the haze in the dark colour of her kind: nothing up to 350 studs, complete from 1,300; body 0.46, head and neck 0.36 so face and markings stay, a piece half under water 0.2, one wholly under water nothing. Shares follow slowly (Ease), a lighter mesh takes over the share of its place, nothing jumps. Glowing pieces get their own colour instead, the eyes most. A thin pale rim is stronger at night, and a slow mist lies where she comes out of the sea. All five use it. Check in Studio: that it does not show through the water, behind masts, sails and waves, on the lowest graphics level, with two leviathans, and that no rim shows where two pieces meet.

## Kishar alive (LeviathanLivingKishar, server side `strides` in LeviathanData)
- No new pieces and no upload: the 67 joints she has in the game are enough. `LeviathanMeshes.Kishar` gets the attribute `Living = true`, the scripts do the rest.
- Nothing pushes her. She wants to be somewhere, the feet that lag most step there (never two neighbours, whoever lags most goes first), the shell hangs on springs between the feet that stand and sinks towards the one in the air. A standing foot never slides.
- Rises face first up a slope in 8 s, claws after it. Walks sideways in bursts and freezes, always facing the ship. The great arm threatens, the small one feeds; no idle pose comes down where the ship lies.
- Server: her place is the middle of her shell, `strides.room` 1,700 studs from the ship. A blow tells the place; she walks to where the blow needs her (`land`, the same arithmetic in LeviathanHunt `stand` and in `windup`), stands still 1.45 s, strikes. Too far to be there in time: no blow.
- Weight: before a blow the whole shell sinks and leans away from the limb that strikes, falls after it, and settles late. `:water()` gives a fifth value, the moment of her last blow: LeviathanBody answers it once with `WATER.Burst` and `WATER.Foam` (share from the player's `Quality`); the ring wave is the sea's own (`SeaService.disturb`), also when her face breaks out.
- Claw (pincer shuts round the place), stamp (front left foot), tilt (the whole shell falls, a wave). Claw and foot have shapes on their bones: `model/lowpoly/boxes_live_kishar.py --write` after every change of movement.
- Tests: `offline-tests/living_kishar_test.py`, hunt_test "Kishar alive". 0.08 ms a picture offline.

## Nuru alive (LeviathanLivingNuru, server side `strides` in LeviathanData)
- No new pieces and no upload: the 86 joints she has in the game are enough. `LeviathanMeshes.Nuru` gets the attribute `Living = true`.
- Two meetings. Stage "measure": only her two lanterns stand over the water, like harbour lights, her face stays under. Stage "hunt": the lanterns come up, then the face, then the arms one after the other (`LeviathanHunt.force` keeps her down and raises the swell only when she really rises).
- Her temper: slow. The shell hangs in the water on her own breath and drifts; each of the seven arms feels for itself and rests, no two in step; the lanterns hang and swing after her.
- An arm is nine pairs (rise, aim), each held inside 50 degrees of the one before. Poses may be written as lines through the water (`GRIP`, `LAMPS`); `read` turns them into angles.
- Server: her place is the middle of her shell, `strides.room` studs from the ship. Blows, each with a warning of its own: arms (both lanterns low and dim, two arms rise far apart and lean over the ship, a third waits under it, `land.arms`), lure (the arms sink, the right lantern swings far back and slowly brightens, the left one goes out, `land.lure`), drown (all lights out, seven arms laid wide and flat, she lifts herself and falls on her side). In each the shell leans away first and falls after the limb.
- `:lamps()` tells how bright each lantern burns; LeviathanBody hangs a small PointLight on those two bones and dims the glowing piece. `wring` turns the suckers of every arm to the inside of its bow.
- Shapes for arms and lantern on her own bones: `model/lowpoly/boxes_live_nuru.py --write` after every change of movement.
- Tests: `offline-tests/living_nuru_test.py`, `body_test.py`, hunt_test "Nuru alive". 0.17 ms a picture offline. Pictures: `model/lowpoly/film_live_nuru.py`, grey ones `live_nuru.py`.

## Labbu alive (LeviathanLivingLabbu, server side `ring(self)` in LeviathanHunt)
- No new pieces and no upload: the 88 joints in the game are enough. `LeviathanMeshes.Labbu` gets the attribute `Living = true`.
- Temper: the stillest of the five. Stage "measure": eight rocks come up one after another and only breathe; the mouth under them opens with the 30 seconds the ship has to leave (`Patience`). Stage "hunt": open altogether, the rim lies in the sea like a reef.
- Blows, each with a warning of its own: stones (thrown wide and held, then shut until the tips meet, one pair a moment later, a shudder, and `Config.Living.Ring.stones` throws the sea outwards as one ring), drink (the sea sinks 130 studs towards her, sixteen pale legs stand up as a crown, then fold over the hole; the sea comes back as a slow swell, `Ring.drink`), feeler (the ring leans away, two legs rear over the rim, the rim dips and they come down on the hull).
- Her place is the middle of the ring and she never slides: a jump of more than 400 studs (`Leap`) makes her go down and come up there. `Config.Living.Leap` seconds on the server before the next blow; she moves when the ship is 1.25 rooms away. Legs land only 650 to 740 studs from the middle: `arm` of the attack and `Reach` of the brain must be the same; nearer than that a hull would lie on her rim.
- At rest one breath runs round the ring through stones and throat, and every 3.4 s another leg, always on another side, comes up and feels over the rim (`Feel`).
- `CFG.Shut` holds how far each stone may close, measured on the skin; after a new model measure again. The legs are pale through their Highlight (`SHAPE.Pale` in LeviathanBody).
- The small spines on the stones have no joints and cannot rise by themselves; that would need new pieces.
- Stones 2 and 3 grow so close that they move as one.
- Shapes for stones (her own place and yaw) and legs: `model/lowpoly/boxes_live_labbu.py --write` after every change of movement. Drink keeps its drawn shape, the hole itself.
- Tests: `offline-tests/living_labbu_test.py`, `body_test.py`, hunt_test "Labbu alive". 0.07 ms a picture offline. Pictures: `model/lowpoly/film_live_labbu.py`, grey ones `live_labbu.py`.

## Lotan's other three blows (LeviathanLiving, table ACT)
- `tail`, `coil` and `bolt` are given standing: she does not dive after them. `windup(id, x, z, seconds, t, heading, beam)` takes the ship's heading and beam, sent by the server with the warning, so the coil lies along the hull and shuts on her rails.
- Tail and coil: her backs go under (1.5 s), her hinder part changes its place out of sight (0.5 s) and comes up at the ship; after the blow the same way back. What a joint does there depends only on place, heading and seconds from the blow, so all players and the server see the same.
- Warnings: tail 5.2 s, coil 5.4 s, lightning 3.2 s; each pose is held 0.6 s or longer. `Config.Living.Free` = seconds until she can strike again, `Lift` = the sea that rises over what comes up.
- Tail: her head and shoulders turn to the place where the tail stands before it falls. It is bent back like a whip and comes down across the ship at the told moment.
- Coil: one back on each side (`Rail`), stopping at the planks; her neck pulls back as she tightens. The sea lifts the ship (`Lift.coil`), LeviathanHunt `squeeze` rolls a held ship at each beat of `Squeeze` (seconds after the blow, push) and lets go at the end.
- Lightning: head back, mouth to the sky. `Living.sparks(line)` gives the points of the pale line that runs up her belly from the water to her throat in 0.8 s, and how bright the flash lights her; LeviathanBody draws it (table `SPARK`, pooled parts, nothing beyond `Seen`). Then ONE strike on `WorldRemotes.Lightning`, with its height (`CLOUD`, 2,600 studs) as third value: WeatherFX `bolt(pos, seed, high)`. An older WeatherFX ignores it and draws its usual bolt.
- `water()` also runs off tail and arches as sheets while they stand in the air.
- Hitboxes: `also` of Lotan in LeviathanBoxesLive, written by `model/lowpoly/boxes_live_lotan_blows.py --write` (run it after `boxes_live.py`). `along = true`: the frames lie along the ship.
- Stills: `model/lowpoly/film_live_lotan_blows.py tail|sweep|coil|grip|bolt|deck k`.
