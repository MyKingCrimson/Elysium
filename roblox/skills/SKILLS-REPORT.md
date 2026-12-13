# Skills report: Strength, Dexterity, Magic Attunement, Hunting

Source: `roblox/skills` (installer `roblox/install/install_skills.lua`, built by `skills/build.ps1`).
Every number is in `SkillConfig.lua`. Values marked (proposed) there are first-build defaults.

## 1. What was built

### Shared: levels and saving
- Four new skills on the Mining/Smithing curve (levels 1-99, read from `CraftConfig.Skills.Curve`, so the curves never drift). Hunting's curve runs 1.3x faster.
- XP is saved per character as `skills = { xp = {...} }` inside GameServer's session-locked profile, the same `UpdateAsync` write as the craft data. Players see `<Skill>XP` / `<Skill>Level` attributes, like Mining.
- Skills window (J, or the new Skills button in the character menu on C): level, XP bar, XP to next level and the current bonuses for Strength, Dexterity, Magic Attunement and Hunting, plus Mining / Smithing / Crafting when present. It also shows the skinning knife carried and the spells.

### Phase 1: damage attribution
- Every weapon, attack and spell has a scaling tag (`SkillConfig.Tags`). Dagger and Spear are DEX, Greataxe is STR, the Arming Sword is STR 50 / DEX 50, Fists STR 60 / DEX 40, spells MAG. Classes for gear that does not fight yet (greatswords, maces, bows, crossbows, throwing weapons, staffs, wands) are tagged too. Forged weapons of a magic metal (MagicAffinity 50+: silver, gold, electrum, platinum, mithral) move part of their tag to MAG (silver: 45 %).
- CombatServer's `applyDamage` now knows the attacker and the attack. It scales the damage by the attacker's skills, lets Aegis shields absorb it, then records the HP actually removed in a per-target ledger (`SkillService.damaged`).
- XP = effective damage x 0.4 x the target's XP multiplier x the level penalty, split by the tag. Effective damage is `HP before - HP after`, so overkill, shield-absorbed, invulnerable (dodged, ForceField) and dead targets give 0.
- Per target, XP-eligible damage is capped at its max HP for its whole life (a healed creature, or a dummy that gets back up, gives nothing more).
- Only creatures and hostile NPCs (admin "bandit" NPCs, or any model with `Hostile = true`) give full XP. Players give 0. Training dummies, punching bags and wanderers give 25 % until the skill reaches level 10, then 0 (proposed).
- Targets far below the skill's level give less: full XP up to 10 levels below, sliding to -50 % at 20+ levels below.

### Phase 2: Strength
- STR-scaled damage up to +60 % at 99 (melee now, ranged when it exists).
- Carry limit x (1 + up to 25 %). Over the limit still slows you (GameServer's existing CarrySlow).
- Poise up to +25 %: poise damage and knockback you take are divided by 1.25 at 99.
- Gates: forged armour needs Strength by metal (iron 10, steel 20, cold iron 30, crimson steel 45, mithral 55, adamantine 70). Mail needs 10, plate 20. The STR implant (Ironsinew Graft) needs 40.

### Phase 3: Dexterity
- DEX-scaled damage up to +60 %.
- Attack speed on DEX weapons up to +10 % (wind-up and recovery shrink by the weapon's DEX share; the client's swing animation follows, because the server sends the faster timings).
- Run speed up to +8 % on foot (CombatServer's walk speed). Horses use their own humanoid's speed, so mounts are never affected.
- Resolve (stamina) recovery up to +25 %.
- Gates: leather tier 1 is ungated. Leatherworking tiers will raise it. The DEX implant (Quickwire Tendons) needs 40.

### Phase 4: Magic Attunement
- No spell system existed, so three placeholder spells stand in for one: **Ember Bolt** (Z, fire damage), **Mend** (X, heals you or the ally you face), **Aegis** (V, a shield). Mana: 100, regenerating 8/s after 1 s without casting. A mana bar and spell cooldowns sit above the hotbar.
- Spell damage up to +60 %, mana cost up to -30 %, heal/shield/duration up to +30 %.
- Spell damage goes through CombatServer (`ServerStorage.CombatNPC "damage"`), so it follows the same ledger, shields, dodges, blocks and the Gilded Path's no-PvP rule as weapons.
- XP: damage spells as Phase 1. Every successful cast gives 5 % of the base cost as flat XP, at most once per 10 s per spell. Heals give XP only for wounds that hostile NPCs or creatures dealt (a wound pool per character; PvP, falls and self-damage never fill it). Shields give XP only for hostile damage they absorb.
- Gates: robes need Magic 10 (no robes exist yet). The MAG implant (Aether Lattice) needs 45.

### Phase 5: Hunting
- The map had no huntable wildlife (ForestLife is client-only birds and fireflies), so 7 placeholder creatures were made: Hare, Grouse, Deer, Boar, Wolf, Bear and the Moonmarked Wolf. Their blocky bodies are built from parts, with Motor6D legs, neck and tail that clients animate from their speed.
- They spawn in 7 zones around map markers while a player is near, and are removed when nobody has been near for 90 s. Hares, grouse and deer come out by day, wolves at night, the Moonmarked Wolf only on a full-moon night (WorldTime). Creatures out of their hours slip away when no player is within 120 studs.
- Behaviour: prey flees, boars fight back when hit, wolves and bears attack anyone in range and give up past their leash. Creatures attack through CombatServer, so they can be parried, dodged and blocked, and their swings show the usual tell outlines.
- Kill: any damage type counts. Everyone who dealt 15 % or more of its HP gets the creature's Hunting XP and their own skin of the corpse.
- Corpse: lasts 120 s. Owners have it alone for 60 s, then one more skin is open to anyone who has not skinned it. Interact (E) to skin: 2 to 4 s depending on knife tier, interrupted by moving, being hit or attacking. Needs a skinning knife and the creature's hunting level (levels gate skinning, not killing). Skinning gives the same XP as the kill.
- Skinning knives are a Smithing product: the new `SkinningKnife` type in `CraftConfig.Smithing.Types` (copper to adamantine, 1 bar + a leather strap). PR 11's recipe book builds its recipes from the same Types table, so knives appear there with no extra work. A copper knife is also sold by the smithy supplier for 20 gold, so new players can start hunting at once.
- Hunting level and knife tier add part rolls and raise the rare chance. A simulation of the same roll (200,000 wolves) gives 5.9 parts a wolf at level 25 with a copper knife and 8.7 at level 99 with adamantine, and the Alpha Wolf Pelt drops 3.7 times as often (4.1 % to 15.1 %).
- Scorch (toggle `Hunting.Scorch.Enabled`): a fire killing blow with overkill of 25 %+ of max HP turns hides into Scorched Hide.
- All hunting materials are stackable items and appear in the admin menu (Items tab, and the Crafting tab under "hunting"). They are registered as Trade Ledger materials with guide prices, so they can be traded.

### Admin menu
- Hunting materials list under Crafting > hunting and in Items. Skinning knives list under the forged tools (the menu reads `CraftConfig.Smithing.Types`).

## 2. Stat curves and XP rates

All curves are linear from 0 at level 1 to the maximum at 99 (`bonus = Max x (level - 1) / 98`, exponent configurable).

| Skill | Bonus | At 30 | At 60 | At 99 |
|---|---|---|---|---|
| Strength | STR damage | +17.8 % | +36.1 % | +60 % |
| Strength | Carry limit | +7.4 % | +15.1 % | +25 % |
| Strength | Poise | +7.4 % | +15.1 % | +25 % |
| Dexterity | DEX damage | +17.8 % | +36.1 % | +60 % |
| Dexterity | DEX attack speed | +3.0 % | +6.0 % | +10 % |
| Dexterity | Run speed (on foot) | +2.4 % | +4.8 % | +8 % |
| Dexterity | Resolve recovery | +7.4 % | +15.1 % | +25 % |
| Magic | Spell damage | +17.8 % | +36.1 % | +60 % |
| Magic | Mana cost | -8.9 % | -18.1 % | -30 % |
| Magic | Heals, shields, durations | +8.9 % | +18.1 % | +30 % |
| Hunting | Extra part rolls | +0.30 | +0.60 | +1.0 |
| Hunting | Rare chance | +44 % | +90 % | +150 % |

XP rates:
- Combat XP: 0.4 XP per point of effective damage x the target multiplier (Hare, Grouse and Deer 1, Boar 1.6, Wolf 2.2, Bear 3.0, Moonmarked Wolf 4.5, bandits 1.5, dummies 0.25 below level 10).
- Level penalty: none up to 10 levels below the target, then sliding to -50 % at 20+ levels below.
- Magic: cast XP is 5 % of the base cost (Ember Bolt 1, Mend 1.25, Aegis 1.5), once per 10 s per spell. Heal and shield XP is 0.4 per point.
- Hunting XP per kill (and the same again per skin): Hare 25, Grouse 20, Deer 50, Boar 110, Wolf 160, Bear 350, Moonmarked Wolf 900.
- Hunting curve: XP needed / 1.3. Level 10 needs 888 XP, level 30 needs 10,280, level 60 needs 210,571, level 99 needs 10.0 M (combat skills: 1,154 / 13,363 / 273,742 / 13.0 M).
- PvP damage bonuses apply in full (`PvPDamageScale = 1`).

## 3. Estimated XP/hour

Model (`SkillDebug "rates"`, same formulas as the game): 12 raw damage a second while swinging, landing hits 40 % of the hour with melee and 60 % with spells, against the best creature a player can fight (up to 5 levels above them). Hunting assumes a find-kill-skin cycle of 20 s (hare) to 90 s (bear), with skin XP once the level allows skinning. Mining runs 20k to 70k XP/hour for comparison (CRAFT-REPORT.md).

| Level | Target | Strength | Dexterity | Magic | Hunting |
|---|---|---|---|---|---|
| 1 | Hare | 6,900 | 6,900 | 6,600 | 9,000 |
| 30 | Wolf | 17,900 | 18,400 | 18,000 | 20,900 |
| 60 | Bear | 14,100 | 15,000 | 15,900 | 28,000 |
| 60 | Moonmarked Wolf (full moon) | 42,300 | 44,900 | 46,900 | 43,200 |
| 90 | Bear | 16,000 | 17,500 | 20,200 | 28,000 |
| 90 | Moonmarked Wolf (full moon) | 24,000 | 26,200 | 30,100 | 43,200 |

Combat XP dips after 60 because the toughest everyday creature is the level-40 bear, which is 20 levels below by then (-50 %). This needs higher-tier creatures (open question 2).

## 4. Exploit tests

`ServerStorage.SkillDebug:Invoke("selftest")` runs these in Play against the live services and restores the player's XP afterwards:

| Test | Expected |
|---|---|
| Dummy farming | 25 % XP below level 10, 0 from level 10 |
| Healing loop | a creature's XP-eligible damage is capped at its max HP, however often it is healed |
| PvP boosting | damage to players gives 0 XP; a shield absorbing PvP damage gives 0; healing PvP wounds gives 0 |
| Overkill | a 50 hit on 10 HP gives XP for 10; hitting a dead target gives 0 |
| Cast spam | 5 Ember Bolts at nothing within 1 s give flat XP once |
| Hybrid split | Sword damage splits XP 50/50 STR/DEX |
| Level penalty | a creature 35 levels below gives -50 % |
| Kill share | a player with 10 % of the damage gets no kill XP or skin; 90 % does |
| Knife and level | level 99 + adamantine gives more parts and 2.5x+ the rare rate of level 25 + copper |
| Scorch | a fire overkill replaces the hide with Scorched Hide |
| Gates and carry | steel cuirass needs Strength 20; Strength 99 gives carry x1.25 |
| End to end | a hare killed through CombatServer gives kill XP and leaves a corpse with a skin prompt; skinning checks the knife |

**Studio run (2026-12-13, Elysium Playtest.rbxl): 22 passed, 0 failed.** Measured values: dummy below 10 gave 4.0 XP, heal loop 39.6 then 0.4, overkill 6.4 XP from a 50 hit on 10 HP, Sword split 8.0/8.0, cast spam 5 casts for 1.0 XP, L25 copper 6.0 parts and 4.0 % rare vs L99 adamantine 8.9 parts and 14.7 % rare, hare kill 25 Hunting XP.

Also checked by hand in Play: a boar killed with a Greataxe (140 dealt on 110 HP) gave 44 STR XP (capped at max HP) and 110 Hunting kill XP; at Hunting 1 the boar could not be skinned (level gate), at 30 the E prompt started a 3.1 s skin with an iron knife and gave Raw Boar Meat and Boar Hide plus 110 XP. Ember Bolt and Aegis cast through the remote (mana 100 to 50, 30 shield). Creatures spawn in the Hearthholm meadow zone; the other six zones fill when a player is near. The Skills window lists all four skills plus Mining, Smithing and Crafting. F2 admin menu: Crafting tab has a "hunting" group with all 25 materials and 7 Skinning Knife rows; the Items tab lists them too. No script errors in the console after the fixes.

## 5. Creatures and loot tables

| Creature | Lvl | HP | Active | Behaviour | Loot (min-max, chance) | Rare |
|---|---|---|---|---|---|---|
| Hare | 1 | 20 | day | flees | Hare Pelt 1, Raw Hare 1, Bone 0-1 (50 %) | Silver Hare Pelt 2 % |
| Grouse | 1 | 15 | day | flees | Grouse Feather 3-6, Raw Grouse 1, Bone 0-1 (30 %) | - |
| Deer | 5 | 60 | day | flees | Deer Hide 1, Raw Venison 1-2, Antler 0-2 (60 %), Bone 1-2 (80 %), Sinew 0-1 (50 %) | White Stag Antler 1.5 % |
| Boar | 15 | 140 | any | fights back | Boar Hide 1, Raw Boar 1-2, Boar Tusk 0-2 (70 %), Bone 1-2 (80 %), Sinew 0-1 (50 %) | - |
| Wolf | 25 | 120 | night | hostile (45 studs) | Wolf Pelt 1, Raw Wolf Meat 1, Wolf Fang 1-3 (80 %), Bone 1-2 (80 %), Sinew 0-2 (60 %) | Alpha Wolf Pelt 3 % |
| Bear | 40 | 320 | any | hostile (30 studs) | Bear Pelt 1, Raw Bear Meat 2-3, Bear Claw 1-4 (80 %), Bone 2-3, Sinew 1-2 (70 %) | Great Bear Heart 2.5 % |
| Moonmarked Wolf | 55 (skin 50) | 700 | full moon | hostile (60 studs) | Moonmarked Pelt 1, Wolf Fang 2-4, Bone 2-3, Sinew 1-3 | Moon Core 8 % |

Extra rolls (Hunting level, knife) add one non-hide part each. Rare chance = base x (1 + Hunting rare bonus) x knife multiplier (copper 1.0 to adamantine 2.0).

Zones (marker, ring in studs, cap): Hearthholm meadows (220-520, 8: hare, grouse, deer), Orchard Watchfort woods (160-420, 7: hare, deer, boar, wolf), Lumengard forest (380-750, 7: deer, boar, wolf), Arrendell wilds (300-700, 7), Astorre highlands (300-650, 6: boar, wolf, bear), Axholm pines and Dalbry edge (300-700: wolf, bear, Moonmarked Wolf). If no marker is found (a bare test place), one mixed test zone appears around the spawn.

## 6. OPEN QUESTIONS

1. **Two "Strength" stats (answered: retired).** Characters had `attributes.Strength` (attribute points, +3 carry each, no menu set it). You chose to retire it, so the installer drops it from the carry formula: carry = (40 + Vigor + bag) x (1 + Strength skill bonus). Saved points stay in old profiles but do nothing.
2. **Creatures past level 55.** Combat XP drops after level 60 because nothing everyday is tougher than the level-40 bear. Which monsters fill 60-99, and where? (The world database has the Resplendent Abyss hunters and Vore hunts, which could be good homes.)
3. **Werewolves.** I made the full-moon creature a Moonmarked Wolf (a wolf bearing Aranyi's mark), not a werewolf, because the database treats the absolved werewolves of Beleth as sacred. Is that right, or should something else come out on full moons?
4. **Real spells.** Ember Bolt, Mend and Aegis are placeholders (Z/X/V). What is the spell list, how are spells learned, and is mana the right resource? The XP rules already work for any spell that calls the same hooks.
5. **Ranged weapons and magic foci** have tags, but no bows, crossbows, throwing weapons, staffs or wands exist yet.
6. **Light armour and robes.** Only leather tier 1 exists (ungated) and no robes exist. Leatherworking and Tailoring should add the DEX and MAG tiers. Proposed gates: leather tiers 10 / 25 / 45 / 65 Dexterity, robes 10 / 30 / 50 / 70 Magic.
7. **PvP balance.** The +60 % damage bonuses apply in full in PvP. Should PvP use a smaller share (`PvPDamageScale`)?
8. **Dummy XP.** 25 % up to level 10 is on. Keep it, or set dummies to 0?
9. **Zone placement.** The zone rings and creature mixes are guesses around town markers. Please move them where they fit the map, especially Lumengard and Arrendell, whose surroundings I could not check by eye yet.
10. **Hunting level penalty.** The -50 % rule applies to combat XP only. Should Hunting kill XP also drop for creatures far below the hunter's level?
11. **Kill-share of 15 %** means up to 6 players can share one kill. Is a cap on owners wanted?
12. **Sounds, animations, models.** Creatures are blocky placeholders with procedural legs, skinning has no body animation yet (only a progress bar), and there are no sounds.
13. **Supplier text.** The smithy supplier's blurb for starter tools says "better pickaxes are forged at an anvil", which also shows for the starter knife.
