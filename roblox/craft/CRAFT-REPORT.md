# Mining, Smithing and The Trade Ledger: build report

Installed in `Elysium Playtest.rbxl` (saved 2026-12-12). Backup of the place before this work: `Elysium Playtest.before-craft.rbxl`.
Source lives in `craft\`. `craft\build.ps1` builds `craft-install.lua`, which installs everything and patches the existing scripts once (marker `[ElysiumCraft]`). It is safe to rerun.

Every number is in `ReplicatedStorage.Craft.CraftConfig`. The server decides every roll, all XP, loot, gold, inventory and trades. Clients only send clicks, strike points and minigame timings, and each one is checked for rate, range, station and materials.

---

## 1. What was built, per phase

### Phase 1: items and materials
- **Skills** Mining and Smithing, levels 1 to 99 on a RuneScape-style curve (`C.Skills.Curve`). Levels and XP sit on the player as attributes, and the HUD shows both bars and XP drops.
- **17 ores** with level, XP, pickaxe tier, respawn, vein HP, guide value and glint (`C.Ores`). Glacial Obsidian needs a magic tool.
- **Materials** with Hardness, Sharpness, Weight, Durability, MagicAffinity and BaseValue (`C.Materials`), alloys flagged, gems with socket bonuses.
- **Items** are generated, not hand-listed: `Ore_*`, `Bar_*`, `Gem_*` (cut), `Comp_*` (placeholder components), `IronResidue`. Forged items use ids like `Sword_Steel@Fine` or `Ring_Gold_Ruby@Masterwork`. They resolve on demand in `ItemData.Items`, and forged armour, rings and amulets also resolve in `EquipmentData.Items`, so they can be worn and are saved.
- **Caves**: 3 depth zones each (entrance, middle, deep). Common ores thin out deeper while cold iron and gold rise. Cold iron, gold and platinum can turn up embedded in other ores' clusters, more often deeper. Every deep zone carries mithral pockets (the underworld below Aster Eve). There are specialised Iron, Copper, Lead, Coal and Cold Iron caves, one cave per gem, and the hidden Platinum-Gold cave (level 80+).

### Phase 2: mining
- **Pickaxes**: tiers 1 to 6 (Copper, Iron, Steel, Cold Iron, Mithral, Adamantine) gate ore hardness. A tier 7 "Runed" placeholder is the only magic tool (admin only, see OPEN). Pickaxes lose durability per swing or strike and are repaired for gold at an anvil (gold sink). Worn tools keep their wear in the save. They can't be listed on the market and aren't dropped on death, so dropping one can't reset its wear.
- **Shared veins, per-player depletion**: each player has their own progress and respawn timer on every vein. Cracks show in 3 stages, then the vein crumbles and regrows. Glint particles and lights make veins easy to spot.
- **Static (AFK) veins**: one click starts a swing loop. Each swing rolls success from level and pickaxe power against the ore. Sparks fly, and when a vein is worked out the character walks to the next static vein in range. Static mining lands at about 50% of active XP/hour (41% to 52% across ores, table below).
- **Active veins**: veins have HP and a glowing soft spot that drifts over the surface. A strike on the spot deals big damage times a combo, and the spot then jumps. A strike elsewhere is weak and resets the combo. Spots shrink and move faster with combo and ore tier. Strikes aim where you click or tap, or at a gamepad reticle (stick + R2/A). Hits flash, throw chunks, shake the camera and raise the pitch. A break gives a bigger yield, bonus rolls and a chance at embedded gems.
- **Placement** (from the world database): Hearthholm Delve, the Astorre Deeps (cold iron under Astorre's sealed dwarven halls), Colum iron and copper caves, a Lead cave near Brewham, a Coal cave near Axholm. Surface ridges by the Colum Falls and the Astorre foothills, obsidian among the AshenFell volcanoes (volcanic heat hurts slowly), adamante on the Colum's highest peaks (found by sampling terrain height), and glacial obsidian in western Beleth. 488 veins in all. In Studio only, a gallery next to Hearthholm has one static and one active vein of every ore, plus doors to every cave.

### Phase 3: smithing
- **Stations** in 10 cities: Furnace, Anvil and Jeweller's Bench (not every city has all three), a Great Furnace in AshenFell and the Crimson Forge in Vessina Sangrata. Each smithy has a supplier that sells the placeholder components.
- **Smelting**: server-timed batches of up to 28. Iron smelting can drop Iron Residue. Alloys: Steel (Iron bar + 2 Coal), Electrum (Silver + Gold bars), Crimson Steel (Steel + 2 Iron Residue, Crimson Forge only), Adamantine (Adamante + Silver + Electrum bars, Great Furnace only). The Glacial Obsidian alloy is defined but switched off (OPEN).
- **Products**: pickaxe, smithing hammer, hatchet, dagger, sword, mace, spear, battleaxe, arrowheads (batch of 15), helm, cuirass, gauntlets, greaves, sabatons (the equipment slots), rings for the 5 ring slots, amulets with gems, and gem cutting.
- **Forging minigame**: HEAT (hold to work the bellows and keep the needle in a drifting band), HAMMER (tap on the beat, on the glowing mark), QUENCH (release in the window). The run is generated from a seed the server picks. The client sends its timings and the server scores them again. Runs that finish too fast, take too long, or have every tap within 10 ms of the beat are rejected or capped.
- **Grades**: Poor 0.85, Common 1.0, Fine 1.1, Superior 1.25, Masterwork 1.4, Mythic 1.6. Grade = score + level bonus + a small random spread. Mythic needs a score of 92+ and Smithing 80+. Stats = material × item type × grade, and the grade is part of the item id, so each grade stacks separately and has its own market book.

### Phase 4: The Trade Ledger (player market)
- **Order book across servers**: one book per item and grade, kept in one DataStore key (`ElysiumMarketBooks_v1`). Matching runs inside a single `UpdateAsync` on that key, so a fill changes both orders in one atomic write. A MemoryStore lease queues servers on a book, and a MemoryStore sorted map indexes best buy, best sell and guide price for search.
- **Buy and sell orders** with grade, automatic best-price matching (cheapest first, then oldest), partial fills, and a collection box per order. Your own orders never fill each other.
- **Escrow and no duplication**: placing an order removes the items or gold, writes a "pending" step into the session-locked character save, and only then writes the book. Every book write carries an operation id, so a retry, a crash or another server replaying the step gets the same answer and changes nothing twice. Collecting works the same way in the other direction. Unfinished steps replay when you next play, and every 45 s. Every trade is logged (`ElysiumMarketLog_v1`, plus the last 60 in the book).
- **Session locking** was added to the existing save code: a save belongs to one server at a time, saves for one player queue so an older snapshot can't land after a newer one, a server that lost its lock stops writing and kicks, and leaving or shutting down releases the lock.
- **Rules**: 2% sale tax, a per-item buy limit per 4 hours, prices bound to 0.5× to 2× the guide, and a guide price that is the 7-day volume-weighted average and moves at most 25% a day. NPC merchants buy at 30% of the guide (a price floor) and never sell.
- **UI** at the counter in each city's market hall: search, guide, best buy and sell, depth, a 30-day price and volume chart, recent trades, a buy/sell form with total, tax and bounds, and My orders (status, collection box, collect, cancel, collect all). There is also a merchant panel.

---

## 2. Proposed values (all in CraftConfig)

| Area | Value |
|---|---|
| XP curve | A 300, B 7, D 4 (RuneScape's exact formula: level 99 = 13,034,431 XP) |
| Ore levels, XP, respawn, HP, value | `C.Ores` (e.g. Copper 1/15xp/18s/5g, Mithral 75/190xp/110s/540g, Glacial Obsidian 95/320xp/160s/1450g) |
| Material properties and gem bonuses | `C.Materials` |
| Pickaxe tiers | power 1/2/3/4/6/8/9, durability 500 to 6000, repair 0.05 to 2 gold per point |
| Static mining | swing 2.4 s (faster with power), chance 0.32 + 1.1%/level over the ore + 5%/power over the tier (6% to 85%), 3 to 5 ores per vein, XP ×1.0, static veins regrow ×1.6 slower, session cap 15 min |
| Active mining | vein HP = ore HP ×3, spot hit = power ×3 × (1 + 0.18 × combo, max 10), weak hit = power ×0.6, strike every 0.2 s at most, 3 to 5 ores + 3 bonus rolls at 30%, 5% gem chance per roll in deep zones |
| Caves | 50% active veins, 9/9/8 veins per zone, embedded chances 6% / 5% / 1.5% × depth (0.6, 1, 1.6) |
| Cave and vein placements | all marked `proposed = true` in `C.Sites` |
| Smelting | 1.6 s per bar, 25% iron residue, smelt XP per bar in `C.Smithing.Smelt` |
| Recipes | bars, components, hammer beats and levels per item type in `C.Smithing.Types` |
| Grades | thresholds 0/35/60/75/87/95, level bonus 0.4 per level (max 12), spread ±4 |
| Minigame | heat 5 s, hammer beats every 0.72 s (perfect ±70 ms, good ±160 ms), quench sweep 1.5 s; weights 30/50/20 |
| Market | name "The Trade Ledger", tax 2%, buy limits ore/bar 6000, gem 600, gear 60 per 4 h, price bounds 0.5× to 2×, NPC floor 30%, 12 orders per character, starting gold 100 |
| Guide value markups | bars ×1.15 of inputs, forged items ×1.25 of inputs × grade |

---

## 3. Animation and assets that need manual art

The animation works now, but all of it is procedural (no uploaded assets):
- **Animation** is procedural, like the combat system: 3 mining swing variants, 3 hammer variants, bellows, smelting and quench poses. Each has wind-up, contact and recovery segments that ease from wherever the joints are, with a little random spread, and they blend through `CharacterLayers` (no snaps or hard loops). The legs keep walking when you move. An animator could replace these with authored animations later. The pose tables are in `CraftAnim.lua`.
- **Tools in hand** (pickaxe, hammer, tongs) are built from parts. They need real models, ideally one per pickaxe tier and material.
- **Vein rocks and crystals, crack decals and debris** are primitive parts and need sculpted rock meshes.
- **Station models** (furnace, anvil, jeweller's bench, Great Furnace, Crimson Forge, supplier stall) and the **market hall counter and merchant table** are blockouts.
- **Cave interiors** are blockout chambers with ramps and torches.
- **Forged weapons** reuse the existing Dagger, Sword, Spear and Greataxe models, so they don't show their material. Maces have no model.
- **Forged armour** uses the existing "plate" look tinted by material.
- **Icons** are drawn shapes (ore, bar, gem, strap, pick, hammer, hatchet, mace, arrowheads) added to ElysiumUI.
- **Sounds** are Roblox built-in stand-ins (`C.Sounds`).

---

## 4. Gold/hour and XP/hour, static vs active (model from the live config)

Assumptions (`CraftTests.Rates`): the miner is 10 levels above the ore with the best pickaxe for that level, 3 veins of the ore are in reach, 3 s of walking between veins, active strikes every 0.45 s with 80% on the spot, and ore valued at its guide price. Bank trips are not counted. Run it again with `ServerStorage.CraftDebug:Invoke("rates")` in Play.

| Ore | Lvl | Pick | Static ore/h | Static gold/h | Static XP/h | Active ore/h | Active gold/h | Active XP/h | Static XP share |
|---|---|---|---|---|---|---|---|---|---|
| Coal | 11 | T2 | 663 | 3,983 | 7,966 | 1,618 | 9,708 | 19,417 | 41% |
| Copper | 11 | T2 | 663 | 3,319 | 9,957 | 1,626 | 8,134 | 24,403 | 41% |
| Iron | 20 | T3 | 762 | 9,148 | 22,870 | 1,635 | 19,628 | 49,071 | 47% |
| Lead | 25 | T3 | 692 | 9,701 | 24,252 | 1,475 | 20,651 | 51,627 | 47% |
| Silver | 30 | T3 | 587 | 17,622 | 26,433 | 1,218 | 36,545 | 54,818 | 48% |
| Cold Iron | 45 | T4 | 447 | 26,852 | 31,327 | 907 | 54,433 | 63,505 | 49% |
| Gold | 50 | T4 | 383 | 36,470 | 30,712 | 780 | 74,123 | 62,419 | 49% |
| Amethyst | 55 | T4 | 336 | 40,333 | 30,249 | 671 | 80,638 | 60,478 | 50% |
| Sapphire | 60 | T5 | 326 | 50,627 | 32,662 | 649 | 100,714 | 64,977 | 50% |
| Obsidian | 60 | T5 | 326 | 57,159 | 34,295 | 656 | 114,834 | 68,900 | 50% |
| Emerald | 65 | T5 | 305 | 59,568 | 35,130 | 608 | 118,670 | 69,984 | 50% |
| Ruby | 70 | T5 | 289 | 70,835 | 37,586 | 571 | 139,960 | 74,264 | 51% |
| Platinum | 75 | T5 | 261 | 86,182 | 39,173 | 514 | 169,703 | 77,137 | 51% |
| Diamond | 80 | T6 | 252 | 95,939 | 41,657 | 495 | 188,320 | 81,770 | 51% |
| Mithral | 85 | T6 | 230 | 124,676 | 43,867 | 452 | 244,335 | 85,969 | 51% |
| Adamante | 95 | T6 | 197 | 161,673 | 47,319 | 380 | 311,841 | 91,270 | 52% |
| Glacial Obsidian | 99 | T7 | 160 | 232,635 | 51,340 | 311 | 452,197 | 99,795 | 51% |

Check passed: every ore pays more gold/hour than every lower-level ore, both static and active.

Key smithed items (Common grade, inputs at guide value; gold/h is value added over the inputs):

| Item | Smith lvl | s each | Guide | Inputs | Gold/h added | XP/h |
|---|---|---|---|---|---|---|
| Copper sword | 5 | 18.9 | 24 | 19 | 951 | 2,283 |
| Iron sword | 14 | 18.9 | 44 | 35 | 1,712 | 4,567 |
| Steel sword | 29 | 18.9 | 84 | 67 | 3,235 | 7,041 |
| Cold iron sword | 39 | 18.9 | 181 | 145 | 6,851 | 9,706 |
| Mithral sword | 79 | 18.9 | 1,561 | 1,249 | 59,379 | 21,315 |
| Adamantine sword | 92 | 18.9 | 3,299 | 2,639 | 125,611 | 35,018 |
| Iron cuirass | 18 | 26.6 | 98 | 78 | 2,703 | 9,732 |
| Steel cuirass | 33 | 26.6 | 198 | 158 | 5,406 | 14,598 |
| Mithral cuirass | 83 | 26.6 | 3,891 | 3,113 | 105,164 | 44,607 |
| Adamantine cuirass | 96 | 26.6 | 8,235 | 6,588 | 222,630 | 72,993 |
| Steel pickaxe | 27 | 17.9 | 79 | 63 | 3,217 | 6,434 |
| Adamantine pickaxe | 90 | 17.9 | 3,294 | 2,635 | 132,502 | 32,572 |
| Iron arrowheads (15) | 11 | 14.7 | 15 | 14 | 244 | 2,204 |
| Adamantine arrowheads (15) | 89 | 14.7 | 1,650 | 1,316 | 81,802 | 17,144 |
| Gold ring with ruby | 65 | 8.4 | 565 | 452 | 48,496 | 20,171 |
| Platinum amulet with diamond | 75 | 9.3 | 1,144 | 915 | 88,677 | 31,366 |

Notes. Absolute gold/hour is high next to 100 starting gold, because a vein gives 3 to 5 ores and nothing yet limits trips (pack size, bank runs). The relative order is what was tuned. To scale the whole economy, change ore `value` (or add pack and bank pressure). Higher grades multiply product value (Masterwork ×1.4).

---

## 5. Exploit and dupe tests

`ServerStorage.CraftDebug:Invoke("selftest")` in Play: **33 passed, 0 failed.**

Order book (pure, on the real transform code):
- A buy fills against the cheaper resting sell at the resting price. The buyer's box gets the items plus the escrow above the trade price. The seller gets the gold after 2% tax.
- A partial fill leaves the rest waiting, and best buy/sell update.
- Replaying a placed op changes nothing. Your own orders never match each other. Fills go cheapest first, then oldest.
- A cancel puts the unfilled escrow in the box. Cancelling twice is harmless, and cancelling someone else's order is refused.
- A collect respects pack room. Replaying a collect pays nothing twice. The last collect removes the order. Someone else collecting gets nothing.
- 400 random orders from 5 traders with random cancels: every item comes back out, gold out + tax = gold in exactly, and the book is empty afterwards.

Concurrency: 16 writers on one book at once, on the stand-in store that re-runs transforms when the key changes under them. All landed, bought = sold, and no order was over-filled (each also retried its op once, with no double effect).

Session locks: a load is refused while another server holds the save, a stale lock from a crashed server is taken over, our own save goes through, a save after another server took over is refused without overwriting, and leaving releases the lock.

Player path in Play (a real character):
- Double click: the second order is turned away while the first runs.
- Escrow takes the items once.
- **Crash between the save and the book write**: the pending step replays (twice) and the order is on the book exactly once.
- Cancel + collect all returns every item. A buy order holds the gold, and a cancelled buy returns all of it.
- An out-of-bounds price is refused.

Also checked by hand in Play:
- Mining: 20 strikes sent at once count as 1. Strikes off the rock are ignored, off-spot strikes are weak, and you can't mine from range. The Mining level gate holds, depleted veins refuse, and veins regrow on time.
- Smithing: smelting from a distance is refused, a level-gated alloy is refused, and a full pack stops smelting or forging with nothing lost (inputs are taken first and put back). Finishing the minigame early is refused, finishing twice is refused, and a near-perfect run at level 1 gave Masterwork (Mythic held back by the level gate).
- Market: refused away from a hall, can't sell more than you have, price bounds hold, and the placeholder pickaxe can't be traded.

Not tested yet:
- The place is unpublished, so real DataStore and MemoryStore were not exercised. The market and the lock code ran on in-memory stand-ins with the same calls. A published test place is needed to check them live, including the kick when a lock is lost.
- Two-player trades in Play (covered by the transform tests), gamepad and touch input, and a visual review of the animations. The arm swing was confirmed numerically: the right shoulder moves through wind-up, contact and recovery.

Known limits:
- A DataStore key takes about one write per 6 s. A very busy book will queue or throttle, so at scale move the live book into MemoryStore and keep DataStore as the journal.
- A book keeps 30 days of op ids. A book with tens of thousands of orders a month would need sharding to stay under the 4 MB key limit.

### Roblox's 20-minute idle kick (not bypassed)
Options:
1. **Built:** the static swing loop stops after 15 minutes, and one click carries on. The player stays inside the idle timer by touching the game.
2. Shorter sessions with a gentle "your arms ache" prompt and a sound before the cap.
3. Accept the kick: progress is saved by autosave and on leave, and the session-locked save makes rejoining safe.

Simulated input or anything else that defeats the idle kick was deliberately left out.

---

## 6. OPEN QUESTIONS (not invented; placeholders in place)

1. **Silver**: where is it found? It is in the general cave tables and ridge weights for now.
2. **Gem caves** (Amethyst, Sapphire, Emerald, Ruby, Diamond): locations are not in the world database, so they are Studio-only for now.
3. **Hidden Platinum-Gold cave**: its location. It is Studio-only, with level 80+ to enter.
4. **Glacial Obsidian alloy**: the second ingredient, and where the strong magical fire burns. The recipe is defined but switched off.
5. **Magic-enhanced tools / enchanting**: there is no system yet. The "Runed Pickaxe" placeholder (admin only) stands in so Glacial Obsidian can be tested.
6. **Westernmost Beleth**: the exact point. Glacial obsidian veins sit 900 studs west of Dalbry (proposed).
7. **Cave and vein placements** marked proposed: Hearthholm Delve, the Colum iron and copper caves, the Lead cave by Brewham, the Coal cave by Axholm, and the surface ridges.
8. **Market buildings**: which buildings in each city? Each city got a simple hall next to its anchor.
9. **Market name**: "The Trade Ledger" is proposed.
10. **Crimson Steel "quenched in the River of Wine"**: right now it can only be smelted at the Crimson Forge in Vessina Sangrata. Should the quench be its own step at the river?
11. **Missing skills** for components (leatherworking, woodcutting, tailoring, fletching): components are sold by the supplier until those exist. Hatchets and arrowheads can be forged but have no use yet.
12. **Combat hookup**: forged weapons wield as their base weapon, but their Damage stat isn't read by the combat system yet. Maces have no fighting style. Forged armour stats do count through the equipment system.
13. **Starting gold** (100) and how gold enters the economy beyond the NPC floor and the market.
14. **NPC shops**: which items, if any, should NPCs sell (never rare materials)?
15. **Obsidian smithing**: it is knapped at the anvil with no smelting. Confirm that is wanted.

---

## Test hooks
- `ServerStorage.CraftDebug:Invoke(cmd, ...)`: `"selftest"`, `"rates"`, `"report"` (world build), `"inv", player`, `"give", player, id, n`, `"gold", player, n`, `"xp", player, skill, xp`, `"level", player, skill, level`, `"player"`.
- Characters must be playing a slot (ProfileRemote Create/Play) before items can be given.

---

## Update 2026-12-13: pickaxe models, cave teleports, cave systems

**Pickaxes.** `PickaxeModels` (ReplicatedStorage.Craft) builds a different pickaxe for each tier, and every look is in its `Looks` table:
- Copper: short and crude, one point and a blunt back, green patina, twine lashing.
- Iron: the classic double pick with a leather grip.
- Steel: longer and polished, with steel bands, rivets and a butt cap.
- Cold Iron: blue-grey and angular, with a frost line on the head.
- Mithral: slender, with long sweeping points and a pale ash haft that shines faintly.
- Adamantine: heavy dark-green head with a gold collar and a spiked pommel.
- Runed: glacial glass head with glowing runes and sparkles.

Superior grades and better add a collar in the grade's colour. The model is held while mining and swings with the arm. The best pickaxe you carry also hangs across your back. Tier still decides which ores you can break, and the smithy supplier now sells a starter copper pickaxe for 30 gold (`C.SupplierTools`, proposed).

**Floating at the Astorre mine (fixed).** The sea system's wading code checks for ground with a ray cast from y = 90. Under the Astorre mountains the ground is at y = 220, so the ray found nothing, the code took the cave for open sea, and it pushed players upward. Underground the wading shelf is now off, and rain is off inside caves too (patches `[ElysiumCraft]` in WaterSystem and WeatherFX). Checked in Play: after riding the lift you stay at the bottom with no drift, both going in and coming back out.

**Caves rebuilt** as carved Terrain cave systems, after the usual layout of mining games and real caves (`C.CaveGen`, all proposed):
- Entrance: a timbered mine head on the surface. "Go down the mine" fades to black and you step out of a lift cage at the bottom of a shaft, with daylight far above.
- A timbered tunnel with rails, sleepers, lanterns, crates and an ore cart.
- Cavern 1, the entrance zone: torch-lit.
- A winding tunnel down to cavern 2: a still pool, glowing fungi, and a side passage to a grotto.
- Another tunnel down to cavern 3, the deep zone: dark, with wall crystals, lava cracks in hot and iron caves, and another grotto.
- Throughout: rough domed rock in mixed rock types, stalactites, stalagmites and columns.
- Veins sit in clusters on the floor along the walls, and about a third are set into the walls. They keep tunnel mouths and the pool clear.
- Underground the lighting turns dark and warm, sound echoes, and water drips.
- Each cave has its own cell of an underground grid, so the six Studio test caves no longer overlap each other.
- The Platinum-Gold cave now really checks for Mining 80 at the entrance.

New OPEN items:
- Should the caves be walk-in (carved down from the surface) instead of a lift? That needs voxel terrain on the surface, and the map is built from parts.
- The drip and lift sounds are built-in stand-ins.

Debug: `CraftDebug:Invoke("enter"|"leave", player, siteId)`, `("cave", siteId)`.