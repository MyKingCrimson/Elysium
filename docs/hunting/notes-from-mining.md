# Notes from the mining minigame (for hunting)

Written 1 Jan 2027 from the study behind the mining minigame (PR 80). Games looked at: The Forge (Roblox), Balatro, RuneScape, plus Deep Rock Galactic and Stardew Valley for mining feel.

## What makes them rewarding
- **Every hit answers you.** The Forge and Deep Rock give each swing a sound, sparks and a small camera kick. A good hit looks and sounds different from a plain one, so players can feel they did well without reading a number.
- **Skill shows up as a multiplier, not a flat bonus.** Balatro's core pleasure is watching a number multiply. A run of good inputs that builds a multiplier keeps players leaning in.
- **The payout is counted, not dumped.** Balatro counts each line up with a tick and a ring, then slams the total down. The wait is short but it turns "you got 7 ore" into a little show. Keep it under about two seconds and let players skip it.
- **Rare things get a moment.** RuneScape's rare drop beam and level-up fanfare are remembered for years. A level-up is a big event: a ring, a banner, a sound that only plays then.
- **Long goals sit behind short loops.** RuneScape levels and The Forge's better ores give each short session a reason to exist.

## What bores or annoys players
- The same input with the same result every time (hold E, wait, get item). Players call it a chore.
- Punishing failure that wipes progress. Missing should lower the reward, never take things away.
- Effects so loud they hide the game, or that look the same for good and bad play.
- Long tallies you can't skip, and pop-ups that cover where you are looking.
- Rewards decided on the client. They get exploited, and then nerfed for everyone.

## What mining took from it
- A soft spot on the rock with a closing ring: strike when the ring meets it. Perfect, good and miss each look and sound different.
- **Heat:** perfect strikes in a row build a multiplier that raises ore and crit chance, and carries to the next vein one step cooler.
- **Crits** (rose sparks, harder kick) on a curve by level.
- **Tally** at the end of a vein that counts lines up one by one, with job perks as their own lines.
- The RuneScape-style level-up ring and banner.
- A framed over-the-shoulder camera with some give, switchable to free.
- The server decides every score and reward; the client only shows them.

## The shared module: CraftJuice
File: `craft/juice/CraftJuice.lua`, installed as `ReplicatedStorage.Craft.CraftJuice` (client only). It stands on MiningJuice, so it needs MiningJuice installed beside it. Smithing uses it too. Nothing in it decides a reward.

| Function | What it does |
|---|---|
| `lock(target)` / `unlock()` | frame the camera over the shoulder onto a Model or BasePart, and hand it back |
| `judge(at, word, kind)` | a word that pops at a world position |
| `ring(at, kind, radius)` | the closing-ring burst |
| `sparks(at, kind, count)` | sparks, scaled by the Quality setting |
| `punch(strength)` | camera kick, 0..1 (1 = a critical) |
| `sound(id, speed, volume)` | a one-shot sound |
| `tally(parent, spec)` | the count-up tally; returns how many seconds it takes. `spec = { subtitle?, lines = { {label, value, kind} }, position?, size? }` |
| `levelUp(skill, level)` | the ring and banner for a level gained |
| `juiceSkill(skill)` | let a job's level-ups use the ring and banner, e.g. `juiceSkill("Hunting")` |
| `color(kind)`, `reduced()`, `quality()` | the colour for a kind, reduced-motion and Quality checks |

Kinds: `add` (ink), `perfect` / `luck` (verdigris), `good` (soft ink), `mult` (tide), `crit` / `master` (rose), `miss` (alarm, trouble only). Never gold.
