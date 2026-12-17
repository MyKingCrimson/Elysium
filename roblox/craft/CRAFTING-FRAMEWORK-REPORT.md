# Crafting framework: recipes, discovery, rhythm minigame, bulk crafting

Report for the crafting framework task (Dec 13 2026). Everything below is in the repo and in
`roblox/install/install_craft.lua` (plus a rebuilt `install_admin.lua`). It has been tested offline
with the Luau CLI (`offline-tests/`, 26 of 26 checks pass) and in Studio (see below).

## Studio test (Dec 13 2026, Elysium Playtest)
Installed `install_craft.lua` + `install_admin.lua` (backup first: `Elysium Playtest.before-crafting-framework.rbxl`), then played:
- Workbench book opens; component discovery toasts ("3 new recipes learned") and New badges work.
- Rhythm single craft runs end to end (12 s at difficulty 1), server scores it, grade reveal shows; with a full pack the item goes to the collection box.
- Bulk craft: materials taken per item, progress panel, grades per item, cancel refunds the item in progress.
- Furnace: Copper bar single craft with the heat/quench forge minigame works.
- No server or client errors.
- Fixed during the test: result screen text overlapped the Continue button; Copper bar said "made at the crimson forge"; collection box count and progress bar went stale; toasts sat behind the book; the tailor stood in the furnace's working spot; opening a station of another skill kept showing the last recipe; the assembling item now shows as a faint ghost before notes land.
- Not exercised live: AFK cutoff (offline tested), scrolls, NPC dialogue, quests, Mythic rolls, gamepad/touch.


## Bulk-only recipes (owner's change, Dec 13)
Only equipment gets a minigame: weapons, armor, tools, rings, amulets/jewellery, charms, bags, clothing (and implants when they exist). Everything that stacks is made **only in bulk**, with no Single craft button, no minigame, and **full XP** per item (not the 75% bulk share):
- Bars & alloys (13), cut gems (5), arrowheads (9), bandages (1): 28 of the current recipes. Any future stackable output (components, potions, food...) is bulk-only automatically.
- Rule: a recipe whose output item stacks is bulk-only. Overrides per recipe in `RecipeConfig.BulkOnly.Force` / `.Minigame`; full-XP share in `RecipeConfig.BulkOnly.XPShare`.
- The station shows one full-width **Craft** button with the quantity selector; the server also refuses a single craft of a bulk-only recipe.
- Graded bulk-only items (bandages) roll from the bulk odds table; bars, gems and arrowheads stay ungraded.
- Time per item stays the recipe's base time (bar 7 s, arrowheads about 10 s, cut gem about 3-8 s, bandage 12 s). OPEN: should bulk-only items be faster?

## What was built, per phase

### Phase 1: recipe data and unlocks
- `RecipeConfig.lua`: every number and table (difficulty, rhythm tuning, bulk odds, AFK timers, unlock rules, teachers, quests, scrolls, sounds).
- `Recipes.lua` (shared): 145 recipes built from data. 133 Smithing (every bar and alloy, every forged type x metal, cut gems) and 12 Crafting placeholders. Each recipe has `id, skill, levelReq, station, materials{item,qty}, outputItem, outputQty, rarity, difficulty, baseCraftTime, xp, unlockSources[]`.
- `RecipeService.lua` (server): per-character book saved with the profile (`craft.book`), unlocks from starter, scroll (consumed, tradeable on the Trade Ledger), quest (`ServerStorage.RecipeGrant` bindable, or `/craft quest`), NPC teachers (level and quest-flag checks, dialogue panel), and component discovery (first time an item enters your pack or equipment, paired recipes unlock). Learning fires a toast "New recipe(s) learned" with a sound, and new recipes get a **New** badge until seen.

### Phase 2: station interface (`CraftBookClient.lua`)
- Opens at every station (Workbench, Furnace, Great Furnace, Crimson Forge, Anvil, Jeweller's bench).
- Left: skill tabs, categories, search, filters (Craftable now / Missing materials / All known), undiscovered recipes as "???" rows with a one-line hint.
- Centre: rotatable ViewportFrame preview (drag, right stick, auto spin), grade range at your level, bulk odds bar.
- Right: materials have/need (red when short), level requirement, XP, gem selector for gem-set gear, quantity -/+/Max, **Single craft** and **Bulk craft** on every recipe. Collection box button.
- Bottom: bulk queue panel (progress bar, done/remaining, cancel, resume). A small tracker stays on screen when the book is closed.
- Mouse, touch and gamepad (L1/R1 tabs, right stick rotate, B closes). Walking away closes the book.

### Phase 3: single craft (`CraftFramework.lua`, `RhythmMap.lua`, `RhythmGame.lua`)
- Flow: server reserves materials (journaled in the save) -> minigame -> server scores -> grade roll -> item, with an animated grade reveal.
- Crafting uses a new rhythm minigame (original mechanics only, no third-party assets or branding): hit circles with approach rings, sliders from difficulty 5, spinners from 7, Perfect/Great/Good/Miss, combo, accuracy, procedural beat, the item assembling as notes land, particles and pops, combo glow, milestones at 10/25/50, soft miss, end screen. Reduce-flashing toggle. Gamepad gets an assisted cursor.
- Smithing single craft uses the existing forge minigame (heat, hammer, quench); smelting bars is heat + quench only.
- Anti-cheat: the server picks the seed and builds the same map, the client sends timestamps and positions, the server re-judges every note, drops impossible input (too fast, out of range, NaN), rejects spam, caps machine-perfect timing at score 85, and rejects runs that finish too fast, too slow, or after walking away (materials refunded).
- Minigame difficulty rises with the player's skill (Dec 15 rework): 1 + 7 x (level/90)^0.9, plus 0.4 per rarity step and 0.25 per material tier, clamped 1-10. Crafting level 1 plays at 1, level 40 at about 4, level 90 at about 8. Grades still reward skill. The old recipe-only rating (rarity + material tier - (skill - levelReq)/10) still sets each recipe's base craft time, so bulk times did not change.
- Grades Poor / Common / Fine / Superior / Masterwork / Mythic from score plus a small level bonus. Mythic needs score 92+.

### Phase 4: bulk craft (`BulkService.lua`)
- Crafting and Smithing. Quantity up to what you can afford (max 500). One item every `baseCraftTime` (about one minigame length), server side, online only.
- Materials are taken per item when it starts. Cancel refunds the item in progress and leaves the rest untouched. Leaving the game saves finished items and refunds the one in progress (journaled, so a crash refunds on next load).
- Full pack -> items go to the station's collection box.
- AFK: the client reports its last input every 15 s. Warning at 16 min, queue paused at 18 min (in-progress item refunded, profile saved), "Resume queue" button. Nothing here resets Roblox's idle kick.
- Bulk grades roll from the odds table (Poor 10 / Common 35 / Fine 35 / Superior 17 / Masterwork 3 / Mythic 0) on a bell curve that shifts up 0.02 SD per level over the requirement (cap 0.6). Mythic is single-craft only. Bulk XP is 75%.

### Phase 5: smithing on the framework
- All smithing (bars, alloys, weapons, tools, armor, arrowheads, rings, jewellery, cut gems) goes through the recipe book. The old Smelt/Forge remotes now answer "Use the recipe book at the station."
- Crimson Steel only at the Crimson Forge in Vessina Sangrata, taught by the Crimson Forgemaster NPC. Adamantine bars from a scroll.
- Graded items keep separate market listings (`<item>@<Grade>`), scrolls are listable, and placeholder components work as materials.
- Admin menu (F2): crafted items and recipe scrolls listed in the Crafting tab, plus "Learn every recipe" / "Forget all".

## Proposed values (all in `RecipeConfig.lua` / `CraftConfig.lua`)
| Value | Proposed |
|---|---|
| Scroll consumed on use | yes (not consumed if already known) |
| Bulk XP share | 75% |
| Bulk max quantity | 500 |
| Bulk level shift | +0.02 SD per level over req, max +0.6 |
| AFK warn / cutoff | 16 min / 18 min |
| In-progress item on cancel or AFK | refunded |
| Full pack | station collection box |
| Mythic | score >= 92 (single only). Smithing used to also need level 80; that rule is removed so a perfect run at the right level can reach Mythic, per the spec |
| Grade level bonus | +0.25 score per level over req, max +6, noise +-4 |
| Rhythm length | 12 s (d1) to 28 s (d10) |
| Rhythm score | accuracy^3 x 90 + max combo share x 10 |
| Machine-perfect cap | score 85 if timing spread < 4 ms |
| Single-craft timeout slack | 15 s |
| Starter recipes | Smithing: Copper bar, pickaxe, hammer, dagger. Crafting: Bandage, Linen shirt |

## Minigame length per difficulty tier
### Crafting (rhythm)
| Difficulty | Length (s) | BPM | Notes (avg) | Sliders | Spinners | Approach (s) | Perfect / Great / Good (± ms) | Circle size |
|---|---|---|---|---|---|---|---|---|
| 1 | 12.0 | 84 | 7 | 0.0 | 0.0 | 1.50 | 80 / 150 / 240 | 0.100 |
| 2 | 13.8 | 91 | 11 | 0.0 | 0.0 | 1.41 | 75 / 142 / 227 | 0.096 |
| 3 | 15.6 | 99 | 16 | 0.0 | 0.0 | 1.32 | 71 / 134 / 215 | 0.093 |
| 4 | 17.3 | 106 | 22 | 0.0 | 0.0 | 1.23 | 66 / 126 / 203 | 0.089 |
| 5 | 19.1 | 113 | 27 | 2.8 | 0.0 | 1.14 | 62 / 118 / 191 | 0.086 |
| 6 | 20.9 | 121 | 33 | 4.0 | 0.0 | 1.06 | 57 / 111 / 178 | 0.082 |
| 7 | 22.7 | 128 | 34 | 3.6 | 1.0 | 0.97 | 53 / 103 / 166 | 0.079 |
| 8 | 24.4 | 135 | 40 | 4.8 | 1.0 | 0.88 | 48 / 95 / 154 | 0.075 |
| 9 | 26.2 | 143 | 40 | 5.8 | 2.0 | 0.79 | 44 / 87 / 142 | 0.072 |
| 10 | 28.0 | 150 | 46 | 8.0 | 2.0 | 0.70 | 40 / 80 / 130 | 0.068 |

The run includes 0.8 s of quiet and a 4-beat count-in before the first note.

### Smithing (forge)
| Forge hits | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 |
|---|---|---|---|---|---|---|---|---|
| Seconds | 10.2 | 10.9 | 11.6 | 12.3 | 13.0 | 13.8 | 14.5 | 15.2 |

Jeweller's bench: 3.2-8.2 s. Smelting a bar: 7.0 s.

## Grade distribution, single craft vs bulk
300 simulated runs per row (simulated players: Beginner, Average, Skilled, Expert, different timing accuracy). Bulk rows roll the bulk table. Regenerate with `python3 offline-tests/run.py <path-to-luau> sim`.

| Recipe | Player | Level over req | Avg score | Poor | Common | Fine | Superior | Masterwork | Mythic |
|---|---|---|---|---|---|---|---|---|---|
| Crafting:WayfarerHood | Beginner | +0 | 41 |  38.0 |  48.0 |  10.7 |   2.7 |   0.7 |   0.0 |
| Crafting:WayfarerHood | Beginner | +10 | 43 |  26.7 |  54.0 |  13.3 |   4.7 |   0.3 |   1.0 |
| Crafting:WayfarerHood | Beginner | +30 | 43 |  19.7 |  56.0 |  19.7 |   3.0 |   1.3 |   0.3 |
| Crafting:WayfarerHood | Average | +0 | 75 |   0.3 |  19.7 |  29.7 |  23.3 |  15.3 |  11.7 |
| Crafting:WayfarerHood | Average | +10 | 75 |   0.7 |  17.3 |  24.3 |  24.0 |  17.7 |  16.0 |
| Crafting:WayfarerHood | Average | +30 | 75 |   0.0 |  11.3 |  22.3 |  28.7 |  17.3 |  20.3 |
| Crafting:WayfarerHood | Skilled | +0 | 93 |   0.0 |   1.3 |   8.7 |  13.3 |   8.7 |  68.0 |
| Crafting:WayfarerHood | Skilled | +10 | 94 |   0.0 |   1.3 |   3.7 |  14.3 |   5.7 |  75.0 |
| Crafting:WayfarerHood | Skilled | +30 | 94 |   0.0 |   0.3 |   3.7 |  13.7 |   5.3 |  77.0 |
| Crafting:WayfarerHood | Expert | +0 | 99 |   0.0 |   0.0 |   2.0 |   4.0 |   0.0 |  94.0 |
| Crafting:WayfarerHood | Expert | +10 | 98 |   0.0 |   0.3 |   1.3 |   6.0 |   0.0 |  92.3 |
| Crafting:WayfarerHood | Expert | +30 | 99 |   0.0 |   0.0 |   0.0 |   5.3 |   0.7 |  94.0 |
| Crafting:WayfarerHood | **Bulk** | +0 | – |   9.8 |  34.7 |  36.6 |  16.1 |   2.8 |   0.0 |
| Crafting:WayfarerHood | **Bulk** | +10 | – |   6.7 |  30.2 |  36.6 |  21.5 |   5.0 |   0.0 |
| Crafting:WayfarerHood | **Bulk** | +30 | – |   3.0 |  20.2 |  37.8 |  29.2 |   9.8 |   0.0 |
| Crafting:Gambeson | Beginner | +0 | 39 |  41.0 |  51.7 |   6.0 |   1.0 |   0.3 |   0.0 |
| Crafting:Gambeson | Beginner | +10 | 43 |  27.7 |  53.3 |  16.0 |   2.7 |   0.3 |   0.0 |
| Crafting:Gambeson | Beginner | +30 | 43 |  21.0 |  56.7 |  14.7 |   7.7 |   0.0 |   0.0 |
| Crafting:Gambeson | Average | +0 | 75 |   0.0 |  11.7 |  37.0 |  31.7 |  14.0 |   5.7 |
| Crafting:Gambeson | Average | +10 | 75 |   0.0 |  14.3 |  29.0 |  25.3 |  18.0 |  13.3 |
| Crafting:Gambeson | Average | +30 | 77 |   0.0 |   9.0 |  20.3 |  25.7 |  22.0 |  23.0 |
| Crafting:Gambeson | Skilled | +0 | 92 |   0.0 |   0.0 |   6.7 |  25.3 |  13.7 |  54.3 |
| Crafting:Gambeson | Skilled | +10 | 92 |   0.0 |   2.0 |   3.3 |  21.7 |   5.7 |  67.3 |
| Crafting:Gambeson | Skilled | +30 | 93 |   0.0 |   0.7 |   4.0 |  16.7 |   3.3 |  75.3 |
| Crafting:Gambeson | Expert | +0 | 98 |   0.0 |   0.0 |   0.3 |   8.7 |   0.0 |  91.0 |
| Crafting:Gambeson | Expert | +10 | 99 |   0.0 |   0.0 |   0.3 |   5.7 |   0.3 |  93.7 |
| Crafting:Gambeson | Expert | +30 | 99 |   0.0 |   0.0 |   0.0 |   5.3 |   0.7 |  94.0 |
| Crafting:Gambeson | **Bulk** | +0 | – |  10.6 |  33.4 |  35.2 |  17.9 |   2.9 |   0.0 |
| Crafting:Gambeson | **Bulk** | +10 | – |   7.8 |  30.0 |  36.5 |  20.6 |   5.1 |   0.0 |
| Crafting:Gambeson | **Bulk** | +30 | – |   2.7 |  20.0 |  36.4 |  30.4 |  10.5 |   0.0 |
| Smithing:Sword_Steel | Beginner | +0 | 55 |   5.0 |  57.0 |  34.0 |   4.0 |   0.0 |   0.0 |
| Smithing:Sword_Steel | Beginner | +10 | 55 |   7.3 |  49.7 |  32.0 |  10.0 |   1.0 |   0.0 |
| Smithing:Sword_Steel | Beginner | +30 | 55 |   4.0 |  36.7 |  46.7 |  12.3 |   0.3 |   0.0 |
| Smithing:Sword_Steel | Average | +0 | 76 |   0.0 |   7.7 |  33.0 |  47.3 |  11.7 |   0.3 |
| Smithing:Sword_Steel | Average | +10 | 75 |   0.0 |   6.0 |  26.7 |  49.3 |  17.0 |   1.0 |
| Smithing:Sword_Steel | Average | +30 | 77 |   0.0 |   1.3 |  19.7 |  42.7 |  34.7 |   1.7 |
| Smithing:Sword_Steel | Skilled | +0 | 90 |   0.0 |   0.0 |   1.7 |  25.3 |  52.3 |  20.7 |
| Smithing:Sword_Steel | Skilled | +10 | 90 |   0.0 |   0.0 |   0.3 |  13.3 |  53.3 |  33.0 |
| Smithing:Sword_Steel | Skilled | +30 | 90 |   0.0 |   0.0 |   0.7 |   7.7 |  44.3 |  47.3 |
| Smithing:Sword_Steel | Expert | +0 | 95 |   0.0 |   0.0 |   0.0 |   2.7 |  48.0 |  49.3 |
| Smithing:Sword_Steel | Expert | +10 | 95 |   0.0 |   0.0 |   0.0 |   0.7 |  17.3 |  82.0 |
| Smithing:Sword_Steel | Expert | +30 | 95 |   0.0 |   0.0 |   0.0 |   0.0 |  10.7 |  89.3 |
| Smithing:Sword_Steel | **Bulk** | +0 | – |  10.3 |  35.2 |  34.4 |  17.4 |   2.8 |   0.0 |
| Smithing:Sword_Steel | **Bulk** | +10 | – |   6.5 |  32.2 |  35.8 |  21.0 |   4.6 |   0.0 |
| Smithing:Sword_Steel | **Bulk** | +30 | – |   2.8 |  20.2 |  36.0 |  31.1 |  10.0 |   0.0 |
| Smithing:Cuirass_Mithral | Beginner | +0 | 55 |   8.3 |  54.7 |  32.7 |   4.3 |   0.0 |   0.0 |
| Smithing:Cuirass_Mithral | Beginner | +10 | 56 |   2.3 |  49.0 |  40.7 |   7.7 |   0.3 |   0.0 |
| Smithing:Cuirass_Mithral | Beginner | +30 | 54 |   5.7 |  46.3 |  37.0 |  10.7 |   0.3 |   0.0 |
| Smithing:Cuirass_Mithral | Average | +0 | 76 |   0.0 |   4.7 |  38.7 |  45.0 |  11.3 |   0.3 |
| Smithing:Cuirass_Mithral | Average | +10 | 76 |   0.0 |   3.7 |  28.0 |  52.0 |  16.0 |   0.3 |
| Smithing:Cuirass_Mithral | Average | +30 | 77 |   0.0 |   2.3 |  24.7 |  44.3 |  27.7 |   1.0 |
| Smithing:Cuirass_Mithral | Skilled | +0 | 90 |   0.0 |   0.0 |   2.3 |  23.0 |  57.3 |  17.3 |
| Smithing:Cuirass_Mithral | Skilled | +10 | 91 |   0.0 |   0.0 |   0.3 |  11.3 |  57.3 |  31.0 |
| Smithing:Cuirass_Mithral | Skilled | +30 | 90 |   0.0 |   0.0 |   0.3 |   8.3 |  57.7 |  33.7 |
| Smithing:Cuirass_Mithral | Expert | +0 | 95 |   0.0 |   0.0 |   0.0 |   3.3 |  45.7 |  51.0 |
| Smithing:Cuirass_Mithral | Expert | +10 | 95 |   0.0 |   0.0 |   0.0 |   0.7 |  28.7 |  70.7 |
| Smithing:Cuirass_Mithral | Expert | +30 | 95 |   0.0 |   0.0 |   0.0 |   0.0 |  15.3 |  84.7 |
| Smithing:Cuirass_Mithral | **Bulk** | +0 | – |  10.3 |  34.5 |  35.1 |  17.0 |   3.1 |   0.0 |
| Smithing:Cuirass_Mithral | **Bulk** | +10 | – |   6.9 |  29.8 |  37.5 |  21.4 |   4.3 |   0.0 |
| Smithing:Cuirass_Mithral | **Bulk** | +30 | – |   5.2 |  26.9 |  36.8 |  25.0 |   6.1 |   0.0 |

## Rhythm minigame rework (Dec 15)
Asked for: bigger, less awkward, fairer timing, more direction, and a learning curve that rises with Crafting skill.
- **Bigger**: the board fills 86% of the screen height (was 72%), centred, with a slim item column on the left. Circles are a third bigger (radius 0.10 to 0.068 of the board, was 0.075 to 0.05), numbers bigger.
- **Timing**: sounds are made once and reused (a new Sound per beat loaded late and drifted off the beat). Notes now sit on a steady beat in 4-beat bars from set patterns: quarter notes only until difficulty 4, half beats after; two bars often repeat like a phrase. A 3, 2, 1, Go count-in on the beat, and the board's edge pulses on every beat. Slightly wider windows at the easy end (Good 240 ms at difficulty 1).
- **Direction**: a line with an arrow from each note to the next; the next note is drawn brightest and the later ones dimmer; each hit says early or late, and a meter under the board shows where each hit landed. A how-to card shows on a player's first 3 runs per session (Begin, Z/X/Enter/A, or by itself after 12 s).
- **Fair**: the jump to the next note grows with the time to it (no long jump on a short gap); notes on screen together are always at least 2.4 radii apart (checked on 2,000 maps, closest 2.4 radii); spinners appear one beat before they start instead of covering notes early.
- **Learning curve**: see the difficulty line above.
- Server scoring is unchanged (same RhythmMap on both sides). Offline tests: 37 pass, including the new overlap, beat-grid, jump and learning-curve checks.
- Studio test (Dec 15, Elysium Playtest.rbxl, saved; backup Elysium Playtest.before-rhythm-rework.rbxl): runs at Crafting 3 (difficulty 1/10), 60 (6/10) and 85 (8/10) all play end to end and the server accepts them, including after the how-to card. Bulk time stays 12 s. Seen in game: count-in, lines with arrows, dim later notes, slides, spinner, early/late meter. Tuned after the first run: wider spacing at the easy end so the lines show, count-in held longer and moved above the first note, a line fades once the note it starts from is hit, clearer slide paths.
- Installer: `roblox/install/install_craft_rhythm.lua` (built by `build_rhythm.py`) rewrites only RecipeConfig, Recipes, RhythmMap and RhythmGame, so it does not undo the mining fix in PR 32.

## Minigame add-ons (Dec 15)
- **Personal best** per recipe: the server keeps the best single-craft score in the book (`book.best`, saved with it). The book shows "Your best", the end screen shows the best or "New personal best (was N)".
- **Timing tip** on the end screen: the average timing of your hits, e.g. "about 40 ms early on average, so press a touch later", or "well centred on the beat".
- Installer `install_craft_rhythm.lua` patches CraftFramework, RecipeService and CraftBookClient in place by exact text (skips what is already in, reports DRIFT and leaves a script alone if its text was changed by someone else), so it does not overwrite live edits.

## Optimize and bugfix pass (Dec 15)
- The time bar started a new tween (and, as it shrank, a delayed task) every frame: hundreds per run. It is now sized directly.
- Per-frame loops start at the first unjudged note instead of the first note, and slide head judgements live in their own table (no string building every frame).
- A watchdog ends a run that stops advancing, so the keys it holds (Space, A) are always released.
- If the minigame ever errors, the book cancels the craft (materials refunded) instead of staying stuck.

## Assets that need manual art or audio
- Item previews are procedural stand-ins (`ItemPreview.lua`): real models for crafted gear, bars, gems, scrolls.
- Workbench and teacher NPCs are blockouts beside the smithy.
- All sounds are built-in `rbxasset://` stand-ins (hit, miss, combo, milestone, grade reveal, toast). The beat is procedural; real music loops per difficulty would help a lot.
- The workbench crafting pose reuses the Smelt stance; needs a proper bench animation.
- Grade reveal and milestone effects are UI-only; a particle texture pass would help.

## OPEN QUESTIONS
1. **Crafting recipes are placeholders.** The 12 Crafting recipes (bandage, linen shirt, wayfarer set, satchel, travel cloak, gambeson, hunter's charm) and their materials (cloth wrap, leather strap) are invented stand-ins so the framework can run. What should Crafting actually make, and from what?
2. Where do scrolls drop or sell (bosses, vendors, chests)? Right now only the admin menu and the market.
3. NPC teacher names, lines and locations (Hearthholm Tailor, Crimson Forgemaster) are placeholders.
4. The "Wayfarer kit" quest is a stub flag; real quest content is needed.
5. Bars and cut gems are ungraded (a bar is a bar). OK, or should they carry grade into the forged item?
6. Mythic no longer needs Smithing 80 (spec says a perfect run at the right level can reach Mythic). Confirm.
7. AFK is reported by the client, so a modified client could hide up to about 2 extra minutes of idle time. The server can't see real input, so this is the best possible without kicking.
8. Single-craft XP is flat per recipe (not scaled by grade). Should better grades give more XP?
9. Workbench placement: next to the smithy for now. Where should workbenches live in the world?
10. Collection boxes are per station type, not per physical station. OK?
