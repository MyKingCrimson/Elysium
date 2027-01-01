# Progression: Combat Rating, stats, perk cards, abilities, jobs

See "Progression" in `roblox/SYSTEMS.md` for the API and what works in a fight today.

- `shared/` config, decks (generated), rules, build changes, the F2 tab. `server/` the service. `client/` the screens.
- `data/`, `gen_data.py`: the approved designs the decks are made from. `data/` also holds cards players must not know about; they are left out of the decks.
- `patches.py`: every change to live scripts. `build_install.py`: makes `roblox/install/install_progression.lua`; `--dry <live scripts>` checks the anchors.
- `patches_cards.py`, `patches_world.py` (bandages, limbs, skinning, mining, movement), `patches_abilities.py`, `patches_jobs.py`: what cards, abilities and job perks change in live scripts, one installer: `python3 roblox/loot/build_install.py --set progression:patches_abilities [--dry <live scripts>]` makes `roblox/install/install_abilities.lua`. The combat patches fit the playtest file and PR 53, the mining ones the playtest file and PR 80 (`EITHER`).
- `patches_deeds.py`: the newest 59 cards, the job Sailing and groups of players, on top of the above: `python3 roblox/loot/build_install.py --set progression:patches_deeds [--dry <live scripts>]` makes `roblox/install/install_card_deeds.lua`.
- `patches_gear.py`: single pieces of gear, on top of that: `--set progression:patches_gear` makes `roblox/install/install_gear.lua`.
- `patches_body.py`: crouching, fear, stamina and falls, on top of both: `--set progression:patches_body` makes `roblox/install/install_body.lua`.
- `art/`, `UPLOADS.md`: pictures.

## Cooking

Sit by a campfire (hold C), hold C again: the window. Pick a dish, turn the pot as the ring meets the rim (Space, click, tap, A). Meals are ordinary items; sit down to eat. One meal bonus at a time. Rules and numbers: `shared/CookConfig.lua`. Nothing punishes who doesn't eat.

- Six ways (roast 1, bone broth 15, stew 25, great pot 50, blooms 75, feast 93) times six animals: 31 dishes. Everything good: one portion more, a quarter more XP. Nothing pressed: half the portions.
- Level 100 takes about 9,000 pieces of meat, what one hunter brings home on the way to 100: cooks buy from hunters. Bought meat, sold meals: the market.
- Fourteen cards (265 of 380 work) and six job perks (One Pot, Any Fire, Smoke House, Leftovers, Never Burnt, Home Fire). New texts: the game has no hunger, no spoiling and no raw food. Waiting: Smell of Home; Taste Memory, Good Salt, Regional Dish, House Special.
- No fishing here: the owner builds it. A fish dish is one line in `Meats` with its raw item.
- Installer: `install/install_cook.lua` (`--set progression:patches_cook`). It holds ALL of install_field.lua and takes its place as the last one; don't rebuild patches_field any more. Switch: F2, Fighter, Cooking.
- In the world: `server/CookModels.lua` builds the pot under three poles (roasts and feasts on a spit), the food that changes with each good turn, and the bowls; `shared/CookScene.lua` moves ladle, roast and camera on each client, only within `K.View.Far`. Character attribute `Hands` = `ladle` or `bowl`: `StancePoses` lays those arms over the sitting pose. One pot per fire. Looks and places: `K.View`, `K.Scene`.
- The fire: `CampConfig.Fire` holds flames, sparks, smoke and lamp (about 28 particles in all, no shadows); `CookScene.watch` lets each lamp flicker with two engine tweens, thins the fire by quality level (at once when it changes), and beyond `Fire.Far` (250 studs) leaves only the lamp.
- The carved camp set (3D models thread, project files `item-textures/camp-set/`): import the eleven pieces, then put one MeshPart each, with its SurfaceAppearance, into a folder `ServerStorage.CampSet`, named Campfire, PotRack, Stew, Spit, Ladle, Bowl, TrophyPost, Pelt, Heart, Banner, BannerCloth. `server/CampSet.lua` sets their size and place from `CampConfig.Set`, whatever the import did to scale or pivot; if one comes in turned, turn the mesh, not the table. A missing piece keeps its plain stand-in. Draw it: `tests/scene/scene.py ... set=<folder with the fbx and png files>`; build check: `tests/scene/scene.py <live scripts> models set`.
- **install_body, install_camp and install_field are retired: don't run them.** The last two asked the theme for `Dive.Finds`, which does not exist, so lighting a fire would fail. install_cook.lua holds all three, mended.
- `python3 tests/scene/scene.py <live scripts> models` builds every model with the real theme and stops at anything set to nil, as Studio would. The other form of the command draws the fire in three.js.
- Pictures of the dishes are shapes in ElysiumUI; `tests/screens/icons.py` draws them for the offline screens (`run.py ... cook`).

## Installing (playtest file only)

1. Save a copy of the place. 2. Extract its scripts, run `build_install.py --dry` on them. 3. Edit mode, run the installer in the command bar; it stops without a change when a script is not the version it was made for. 4. Play: F2, tab Fighter; key J; `SkillTests`.
The playtest file starts with empty character slots: its saves are apart from the main game's (`Save` in `ProgressionConfig`).
Undo: `ServerStorage.ProgressionInstallBackup` and the installer's own backup.

## The newest cards and the job Sailing (Jan 1, built offline, not yet in the playtest file)

Install: save a copy, extract the live scripts, run the dry run above on them, then run `install_card_deeds.lua` in the command bar in Edit mode. No uploads. It fits the playtest file as it is and also with the weapons installer of PR 53: run offline in both orders (also with the eleven weapons of Jan 1), the scripts both change come out the same.
Then play: F2, tab Fighter, give Pocket Full of Knives, The Cloak Stays and Falling Star; Tab uses the chosen card, held it takes the next.

Work now: Quick Hands, Quicker Still, Come Back Here, Pocket Full of Knives, Pommel Strike, Past the Limit, Drag the Iron, Leave It Hanging, Belt Grab, Send Them Back, Living Shield, Hook and Blade, Soft Feet, False Seal, Clean Slate, Turn the Page, Bite the Tongue, Say It Aloud, Look Twice, Under the Guard, The Knife Says It, Falling Star, Full Load, Rope and Rider, Borrowed Spell, Shield Throw, Lance Arm, Turn With It, Old Friend, Late Medicine, Smoke Flower, Fire Water, Good Snare, The Long Hunt, The Cloak Stays, The Kindest Theft, Two Hands One Seal, The Calm, Ring of Roots, Harvest Home, Moon on a Hook, Counterweight. Paper Cuts starts working by itself when the limb wounds of PR 53 are installed.
Ring of Roots, Harvest Home, Moon on a Hook and Counterweight belong to jobs that are not in the game yet: until then only F2 gives them.
A loaded spell is lost when the blow or the thrown weapon misses. The Kindest Theft refuses when your own ring would break.

### Sailing and diving (the sixth job, in the same installer)

`SailingJob` earns its XP: a voyage by distance (straight from pier to pier, or to the furthest point when she comes home), more for deep water and night, nothing at anchor; ships sunk and leviathans slain, the same for everyone who served 30 seconds, 25% less each time for the same class until two hours without one; finds from the sea floor by depth; a new harbour or sea. A beginner on a great ship learns as a beginner.
Model of an hour (under way 55% of the time, offline): 7k, 18k, 48k, 116k, 190k, 190k XP at level 10, 30, 50, 70, 85, 95, against goals of 8k, 20k, 50k, 120k, 190k, 220k. Battles and dives are not in it. Real hours are not measured.
Perks that work: Trim Sails, Good Pay (hiring too), Slow Breath, Sharp Glass, Lift Bag, Pearl Hand (one pearl more), Wreck Rights. Cards: Safety Line (card key), First Aboard, Sing Them On, Used to the Deep, Swim in Iron, Where It Sank.
Play: F2, Sailing to 100; sail Siren's End to another pier and read the XP; dive at a wreck with Lift Bag; fall overboard with Safety Line; the list of skills on the screen is one line longer.

Tried offline on top of the diving thread's installer 6 (PR 74) and before and after the ship crews installer. The diving thread's sources carry the marked lines too (they do nothing without `SailingJob`), so a later diving install keeps the perks.

Job perks that wait: Dry Hold (nothing spoils), Known Waters (no sea chart), Named Ship (no names or flags on ships); Sharp Eye, Clean Break, Mine Cart, Rest Below, Sort It Below (rich veins, carts and camps don't exist), Company Lift (groups exist now; it needs the speed of the mines' new lifts, once those are settled), Double Strike (the critical hits of PR 80); Save the Scraps (failed work is already given back), Two Tries, Pattern Book.

### Groups of players (in the same installer)

`GroupService` (who belongs together), `GroupCards` (what it means in a fight, and the cards), `GroupClient` (the list, invitations, the window: Menu, then Group). Numbers: `C.Groups`.
The owner's choices: up to eight; blows between friends do a quarter in a group of two and more with each member, everything in a group of eight (25, 37.5, 50, 62.5, 75, 87.5, 100%).
Our own additions: poise, guard stamina and the chance of a wound follow the same steps. Below eight a friend's blow only makes you flinch, can't finish you while you are down, and nothing of an ability holds, pushes, slows or throws a friend; aiming passes friends by, healing finds them. Nobody can ask, join or be asked during a fight, and who leaves in one goes when it is over (a lost connection: at once). The first member leads: asks and removes. Sworn rivals can't group. A ship's crew is something else.
Cards: Never Alone, Bad Company, Last One Up, Lone Wolf (alone: also without a group), Battle Cry, Point Them Out, Up You Go (card key), Trading Places, Behind You (creatures that attack, bandits, strangers with a weapon in the hand), Shared Burden, In One Voice. The ability Get Up now asks for a member of your group, as its text says.
Wounds: the chance follows the group only with the limb wounds of PR 53, which go in first. With the older limbs a friend wears a limb down as a stranger does.
Play alone: F2, tab Fighter, Group, Joins: the nearest dummy becomes a friend (several times for a bigger group). Two players have not been tried.

### Single pieces of gear (its own installer, `install_gear.lua`)

Install AFTER `install_card_deeds.lua`. Both write `ProgressionConfig`, `AbilityService` and `ProgressionService`: whenever the card installer runs again, run `install_gear.lua` once more after it. A second run on the same scripts changes nothing (tried offline). No uploads.
`GearConfig` holds every number, `GearService` the pieces, `GearCards` the fight, `GearClient` the window (inventory, pick a piece, Look closer).
The owner's choices (Jan 1): gear wears slowly and never breaks, up to 15% weaker until mended; better metal and grade give a small but clear edge: the finest blade 15% over a plain one, the finest full armour takes 20% off blows. Before this, metal, grade and armour did nothing in a fight.
Our own additions:
- Wear: 0.05 a landed blow (about 1000 to half worn), 0.02 a point of damage for every worn piece; weaker only past 50, evenly to 15% at 100. Spells and falls don't wear anything. The blade's edge counts for blows, not for spells; Armour stops blows, Ward stops spells (20% at the finest robes).
- Mending: the anvil's Repair does everything at once for gold (15% of a piece's guide value when it is worn through); by your own hand with the level to make it, one bar for every started 50; or ask a player within 14 studs, who gives the bars at their station and gets 60% of that price.
- Mark: every weapon, armour and tool made by hand or in bulk. It stays through saving, dropping, looting and wearing. The box at a station keeps counts, so a piece that goes there has no mark; the market sells by kind, so the mark ends there. A piece with its own name, or a worn one, can't be sold and is never used up as material.
Cards: Cut to Fit, Twice Folded, Fresh from the Fire, Ringing Steel, Smith's Eye, Loose Rivet, Back to the Fire, Patchwork (card key), Hidden Pocket, Hammer and Anvil. Job perks: Tool Maker, Signature, Nothing Lost, Straight Seam, Made to Measure.
To watch: with Nothing Lost a smith can forge and melt the same bars for XP. It is a perk of level 100, so the job itself has nothing left to gain by it; gems, straps and coal are not given back.
Play: F2, Fighter, Gear: My mark, Worn 80%, Whole. Then hit a dummy with a plain and a mythic blade, mend at an anvil, name a sword, drop it, pick it up, leave and come back. With two players: ask the other to mend. Not tried in Studio; two players, touch and gamepad not tried.

### Crouching, fear, stamina and falls (its own installer, `install_body.lua`)

Install LAST: after `install_card_deeds.lua` and `install_gear.lua`, and once more whenever one of them runs again (they share `ProgressionConfig`, `AbilityService` and others). No uploads. A second run changes nothing (tried offline).
`BodyConfig` holds every number. `StanceService`, `FearService` and `StaminaService` lie over the fight hooks in that order; `BodyClient` has the keys, the camera and the picture; `StancePoses` the body.
The owner (Jan 1): all three parts, and "make it so we can fine tune numbers later". So F2, tab Fighter, has "Body numbers": 18 of them, changed while playing. They hold until the server stops; to keep one, write it into `BodyConfig`.
- Crouch: C tapped on the ground below sprint (pad LT + left on the cross, touch: a button). Half the walking speed, creatures notice you from 70% of the distance, steps are heard from 20 studs. Running, a blow of your own, a dash, a climb or a jump ends it. A crouched body is hit like a standing one, so crouching dodges nothing.
- Crouched in three or more pieces of plate (our own addition, so that Quiet Plate means something): creatures notice you from 85% instead of 70%, steps are heard from 45 studs instead of 20.
- Lie Low: holding C on grass lies you down. Others see you only from 15 studs, creatures notice you from 30% of the distance, and you rest as if sitting. Grass is read by the colour of the ground, and paths and bare earth of `MeadowMap` do not count; how tall the blades are only the clients know. Hiding is done by the other clients, as for Cloak of Ash.
- Quiet Room: a soft tone from every stranger who crouches, lies low or is veiled. Arrow Habit: thrown weapons stop at the front of somebody who sprints; creatures' throws and spells do not (arrows once there are bows).
- Sit: hold C. Outside a fight 1 health a second. Moving or being hit ends it.
- Fear: Keeper, Stooper, Elder Mind and Moonmarked Wolf frighten whoever they see first (once in 90 s each). One second of warning, and a raised guard keeps it out; otherwise you run from it for 1.2 to 1.8 s. A quarter longer in the dark without a light. Other creatures: `FearService.warn`, or a line in `BodyConfig.Fear.Who`.
- Blinding: a FULLY charged spell of storm or holy dazzles whoever it hits for a second, one of ash or death darkens. Parried, blocked or dodged: nothing. Shapes stay visible.
- Stamina: running 2 a second, 4 in a fight, never the last 20, and it starts again at 35. Nothing comes back while you run. Climb and wall run 5 once; `scale` (the movement work's slow climb) 3 a second while you move on the wall (1 stud a second or more); hanging still gives 2 a second back (`Hang`), nothing once Winded. Empty: character attribute `Winded`.
- Falls: free to 30 studs, then 1 health a stud; a roll halves it; water, ropes, climbs, seats and lifts are free. The drop is measured on the server and never counts more than the speed of the landing allows. A fall can lay you down, not kill you.
Seven card texts changed with the rules: Arrow Habit (5 stamina each), Quiet Room (there are no secret doors), Quiet Plate and Lie Low (say what they do now), Quiet Casting (the charge is hidden, the sign before the strike stays, so it can be parried), Crawl (5 seconds sooner back up: lying down never kills by itself), Tuck and Roll (60 studs instead of 40).
Poses are plain stand-ins until the drawn clips come from the animation work.
Play: F2, Fighter, row Body: Down, Frighten, Dazzle, Darken, Fall 60. Then run until you walk, jump off 25, 40 and 60 studs with and without the roll, C and held C, Braced against a boar. Look at the feet of a crouched walk and at the knees of somebody who sits. With two players: is a crouched caster's charge hidden? Not tried in Studio; two players, touch and gamepad not tried.

### Camps with a fire (`install_camp.lua`, now part of `install_field.lua`)

The owner chose this piece on a card (Jan 1). Install LAST of the four, and once more whenever another of them runs again. It holds all of `install_body.lua` as well, so that one may be left out. No uploads. A second run changes nothing (tried offline). Don't build `patches_body` again: its scripts now ask for `CampService`.
`CampConfig` holds every number, `CampService` the rules, `CampModels` the look (plain stand-ins from a few parts). Our own rules, none of them asked for one by one:
- Sit (hold C), then hold the same key once more: a fire for one piece of coal. One each, 30 studs apart, on level solid ground, not within 14 studs of anything with a prompt, not in a fight, not on a ship.
- Sitting within 12 studs heals half as fast again (1.5 a second). Its light keeps the dark out of a fear. It goes out after two minutes with nobody within 60 studs, or when its owner lights another or leaves. At most 30 on a server.
- Cards: Warm Hands (no coal), Camp Hammer (any fire), Borrowed Edge (card key beside a friend), Trophy on the Wall (a rare piece of a wolf or bear from the bag, it stays yours), Hothouse (the flower belongs to the character and stands at every camp; saved), Banner (also away from a fire), The Table Is Set (saved by the day; damage in, out and through is nothing, and blows only flinch).
- Four card texts changed to say this: Warm Hands, Trophy on the Wall, Hothouse, Banner.
Play: F2, Fighter, Camp, Light; then the cards from F2. Look at the fire at night and in a cave, at a slope and beside an anvil; leave and come back for the flower. With two players: a blow into the fire of truce, a friend's blade, the banner. Not tried in Studio; two players, touch and gamepad not tried. The fire has one light without shadows and 14 particles a second; frame rate not measured.

### The fallen, weaknesses, the lamp (`install_field.lua`, the last installer)

`patches_field.py` holds all of `install_body.lua` and `install_camp.lua`. Order: `install_card_deeds.lua`, `install_gear.lua`, `install_field.lua`; once more whenever another of them runs again. No uploads. 251 of 380 cards work. Each of the three can be taken out while playing: F2, Fighter, "Pieces to switch off" (until the server stops; for good: `BodyConfig.On`). Our own rules, none asked for one by one:
- The fallen (`RescueService`, numbers `BodyConfig.Rescue`): only their own group. Hold E 4 s: up with 30% health; a blow breaks it off. Hold G: over the shoulder, at 55% of the walk, no running; fighting, guarding, dodging, water or a saddle let them go, the crouch key puts them down. Who lies still wakes after 20 s, also in somebody's arms. Cards: Broad Back (full speed, and you may run), Where They Fell.
- Weaknesses (`BeastLore`, `BeastService`): everybody does 15% more to a weakness and 15% less to what is resisted; by weapon class, or by school for spells. Kobolds and boulder crabs checked by the creatures thread; the feral drake's row is proposed; the rest are first guesses. Cards: Read the Beast and Lecture (face a creature 5 s within 45 studs; either card alone reads), Miner's Arm (boulder crabs; its text lost "armour made of stone", there is none).
- The lamp (`LampService`, numbers `BodyConfig.Lamp`): L (pad LT + down), at night and in the mines. Others see it, the dark no longer makes fear last longer, creatures notice you from 1.3 times as far. Daylight and water put it out. In the mines `MineView` tells the server about its lamp (three marked spots). Card: Longer Light.

- Ten cards that asked for what the game doesn't have got a new text that fits it (`FootworkCards`, numbers `BodyConfig.Footwork`; no lock-on, no slow turning, bandaging never stopped anybody, a horse comes from anywhere): Follow the Weight, Dust Cloud, Wind-Up, Let Them Flinch, Half-Sword, Tower and Gate, Slip Away, Gone, Needlework, Loyal Horse (two marked spots in `MountServer`). None changes wind-up or recovery.

Play: F2, Fighter. Group, Joins beside a training dummy, then Fallen, Friend down; raise it, carry it, put it down with C. Creature, Read. L at night, and in a mine. Look at: how the carried body lies, whether it drags the one who carries, feet, the prompts on a phone, a carried player's own screen, two players. Nothing of this has run in Studio.

### What waits, and for what

| Needs first | Cards |
|---|---|
| a map | Mapmaker |
| bows and guns | the 14 ranged cards, Hit and Run, Lightning Rod, Too Close, One White Arrow |
| bows | The Gap in the Plate |
| food | Small Appetite, Iron Stomach, Meat Eater, Second Helping, all cooking cards |
| walls and doors that break | Door Breaker, Through the Wall, Loose Ceiling, Keelbreaker |
| weapons that break or are knocked away | Called Home |
| a choice screen | Sewn Spell, Good Copy, The Unfinished Blade |
| potions and brewing | the alchemy cards about potions and oils, A Quiet Poison |
| `install_hunt.lua` (PR 83) in the playtest file | the job perks Fresh Print, Clean Knife, Season Book, Perfect Hide: then name them in `C.Jobs.Perks.Working` |
| jobs not in the game | fishing, forestry, farming, taming, delving |
| more from the ships | Fire on the Water, Sea Legs, Swing Across, Weather Nose, Gunner's Eye, Harbour in the Dark (groups) |
| a seventh ability slot, its key and place on the screen | Spare Thought |
| a rule the game does not have yet | Three for One (only one region has a common and a rarer flower), Quick Strap (armour can be changed in a fight already), Turn in the Air |

### The foggy meadow

Measured offline, game logic only: 60 fighters, one with every card, cost 0.009 ms a frame, the ability service 0.0002 ms at rest, six zones 0.014 ms. Between 60 and 40 fps lie about 8 ms. Readings on High from before the install also show about 40 (10:12) and 53 (15:09) in open country. So these scripts are very unlikely to be the cause; it is not proven in Studio. To prove it: same spot, with `AbilityClient`, `CardClient`, `CardKeyClient` and `ProgressionClient` off and on. The extra 4 fps lost while six people cast is drawing of the signs and is not explained by this. The ability and card rows now write to the screen only when something changes.

Not checked: any of it in Studio, two players, a real phone or gamepad, real cost of engine calls.

## Checks

    python3 roblox/progression/tests/run.py shared
    python3 roblox/progression/tests/run.py cards
    python3 roblox/progression/tests/run.py abilities
    python3 roblox/progression/tests/run.py deeds
    python3 roblox/progression/tests/run.py groups
    python3 roblox/progression/tests/run.py gearcards
    python3 roblox/progression/tests/run.py body
    python3 roblox/progression/tests/run.py camp
    python3 roblox/progression/tests/run.py rescue
    python3 roblox/progression/tests/run.py beasts
    python3 roblox/progression/tests/run.py lamp
    python3 roblox/progression/tests/run.py footwork
    python3 roblox/progression/tests/run.py gear <live scripts> <folder written by the dry run of patches_gear with --out>
    python3 roblox/progression/tests/run.py jobs <live scripts>
    python3 roblox/progression/tests/run.py server <live scripts>
    python3 roblox/progression/tests/run.py sailing <live scripts> <folder written by the dry run with --out>
    python3 roblox/progression/tests/screens/run.py <live scripts> <pictures and fonts> <out> [pc|phone|both]

## Played (Dec 31, playtest file)

Cards, abilities and job perks are installed and saved in the playtest file. Played there: one ability of each answer (parried, sent back, breaks guard, only dodge), charging, the four movement cards, First Light, Follow the Vein, Strike the Seam, Stone Sense, F2 tab Fighter, the card draw. 60 fps at Brewham before and after; about 40 in a foggy meadow, 36 with six casting there. Not played: two players, phone, gamepad, real saving, losing a character, the other job perks. Studio adds about 0.2 s to every remote, so a parry test by script must answer that much earlier.
