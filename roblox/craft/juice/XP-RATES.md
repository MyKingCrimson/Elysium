# Mining XP per hour (PR 80), against the progression design's bands

Model: `xp-model.js` (Monte Carlo, 4,000 veins a level). A normal player: a strike every 0.6 s, 85% on the spot, 30% of those perfect, 7 s to the next vein, the best ore and pickaxe their level allows. Not modelled: banking, repairs and veins that have not grown back. The "proposal" rows add 20% for those.

## As built in PR 80

| Band | Ore at mid | XP/h now | Target | Too fast by |
|---|---|---|---|---|
| 1-20 | Iron (L10) | 82,600 | 8,000 | x10 |
| 20-40 | Silver (L30) | 129,800 | 20,000 | x6.5 |
| 40-60 | Obsidian (L50) | 307,000 | 50,000 | x6 |
| 60-80 | Diamond (L70) | 473,700 | 120,000 | x4 |
| 80-90 | Adamante (L85) | 688,900 | 190,000 | x3.6 |
| 90-100 | Adamante (L95) | 685,700 | 220,000 | x3.1 |

Level 100 after about 23 hours, not 80. The old minigame was already about 3 times too fast; PR 80's bonuses multiply it by about 2.8 (8.5 ore a vein instead of 4.9, plus the heat xp multiplier).

## Proposal

1. Smaller minigame bonuses, so skill adds about a third, not threefold: heat ore 0 / 0 / 1 / 2 (Cold, Warm, Hot, Blazing), no heat xp multiplier, 1 ore per 4 perfects (was 3). The perfect finish (+1) and Blazing's sure gem roll stay.
2. XP per ore fitted to a smooth curve through the design's bands, so each new ore is worth moving to:

| Ore | Now | Proposed |
|---|---|---|
| Coal | 12 | 4 |
| Copper | 15 | 5 |
| Iron | 30 | 6 |
| Lead | 35 | 8 |
| Silver | 45 | 11 |
| Cold Iron | 70 | 18 |
| Gold | 80 | 22 |
| Amethyst | 90 | 29 |
| Sapphire | 100 | 33 |
| Obsidian | 105 | 35 |
| Emerald | 115 | 46 |
| Ruby | 130 | 54 |
| Platinum | 150 | 67 |
| Diamond | 165 | 83 |
| Mithral | 190 | 101 |
| Adamante | 240 | 139 |
| Glacial Obsidian | 320 | 185 (scaled, not fitted: needs the magic pickaxe) |

With both: level 40 after 1.7 h, 60 after 4.5 h, 80 after 15 h, 90 after 33 h, 100 after 76 h (design: 2.2, 7, 21, 39, about 80). The early levels come out a little faster because the curve's first steps are small.

Not done yet: smithing, and the static (AFK) veins, which pay less per hour and need their own fit.

Jobs on the account later: mining only ever adds xp through `S.addXP`, so moving skills from the character to the account changes one place.
