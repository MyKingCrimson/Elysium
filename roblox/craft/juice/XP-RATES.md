# Mining and smithing XP per hour (PR 80), fitted to the progression bands

Bands (progression design, 31 Dec): a normal player, minigame bonuses included, reaches level 40 after about 2.2 hours, 60 after 7, 80 after 21, 90 after 39 and 100 after about 80. The level curve stays (A 300, B 7, D 4).

Model: `xp-model.js` (Monte Carlo). A normal player strikes every 0.6 s, 85% on the spot, 30% of those perfect, walks 7 s to the next vein, and uses the best ore and pickaxe their level allows. 20% is added for banking, repairs and veins that have not grown back.

## Before this pass (PR 80 as first built)

Level 100 after about 23 hours: 3 to 10 times too fast (82,600 xp/h at level 10 against 8,000). The old minigame was already about 3 times too fast, and the first version of the bonuses tripled it again.

## Now

Mining bonuses:
- Heat adds 0 / 0 / 1 / 2 ore (Cold, Warm, Hot, Blazing). No heat xp multiplier. Blazing still gives one sure gem roll.
- Heat stays rewarding in other ways: each heat step adds 2% crit chance, and the heat carries to your next vein, one step cooler, if you start it within 12 seconds. A good player keeps a streak going from vein to vein.
- 1 ore per 4 perfects (was 3); a perfect final blow still adds 1.

XP per ore, fitted to a smooth curve through the bands:

| Ore | Before | Now |
|---|---|---|
| Coal | 12 | 4 |
| Copper | 15 | 5 |
| Iron | 30 | 6 |
| Lead | 35 | 7 |
| Silver | 45 | 10 |
| Cold Iron | 70 | 15 |
| Gold | 80 | 18 |
| Amethyst | 90 | 22 |
| Sapphire | 100 | 25 |
| Obsidian | 105 | 26 |
| Emerald | 115 | 35 |
| Ruby | 130 | 41 |
| Platinum | 150 | 59 |
| Diamond | 165 | 78 |
| Mithral | 190 | 96 |
| Adamante | 240 | 131 |
| Glacial Obsidian | 320 | 175 (scaled, not fitted: needs the magic pickaxe) |

Result for a normal player: level 20 after 0.5 h, 40 after 2.2 h, 60 after 7.7 h, 80 after 22 h, 90 after 40 h, 100 after 83 h.

| Player | XP/h at level 50 | Ore a vein |
|---|---|---|
| careless (70% on the spot, 10% perfect) | 30,000 | 6.0 |
| normal | 42,700 | 7.2 |
| skilled (95% on the spot, 70% perfect) | 53,100 | 8.3 |

## AFK (static) veins

Before: 32% of active mining's xp/h at level 10, rising to 58% at level 95 (pickaxe speed and level both kept adding). Now SpeedPerPower 0.07 -> 0.03 and PerLevel 0.011 -> 0.008: 29% to 46% at every level (2,800 xp/h at level 10, 98,000 at level 95). Reaching 100 on AFK veins alone takes about 3 times as long as active mining.

## Smithing

Assumed loop: bars are smelted in the bulk queue (AFK, full xp, about 7 s a bar); equipment is forged with the minigame. A 5-bar piece gives 6 x the bar's smelt xp for about 19 s at the anvil.

Up to about level 47 smithing already met the bands. Above that it fell far behind (51,000 xp/h at level 70 against 120,000), because smelt xp grows about 12 times from copper to adamante while the bands grow about 30 times. Smelt xp per bar, fitted the same way:

| Bar | Before | Now |
|---|---|---|
| Copper | 6 | 6 |
| Lead | 10 | 8 |
| Iron | 12 | 9 |
| Silver | 14 | 11 |
| Steel | 18 | 16 |
| Cold Iron | 25 | 21 |
| Gold | 28 | 26 |
| Electrum | 32 | 31 |
| Crimson Steel | 40 | 53 |
| Platinum | 45 | 106 |
| Mithral | 55 | 143 |
| Adamante | 70 | 175 |
| Adamantine | 90 | 188 |
| Glacial Obsidian | 140 | 260 (scaled; the recipe is still disabled) |

AFK smelting then pays about 45% of active forging, the same share as AFK veins. Gem cutting keeps its rule (60% of the ore's xp), which with the new ore xp lands AFK gem cutting near 45% of the band too.

Not modelled: the forge's new four beats (mines thread's plan), and where materials come from. A smith who mines their own ore spends mining hours on top.

## Accounts

Mining and smithing add xp only through `S.addXP`, so moving jobs from the character to the account later changes one place. MaxLevel (99 -> 100) is left to the progression work, since it changes every skill.
