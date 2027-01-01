# Smithing at the level of the mining minigame (design, 1 Jan 2027)

Still: `smithing-still.png` (mock-up over the progression anvil picture; not in the game).

## Its own rhythm
Mining is reacting to a spot that moves. Smithing is keeping time with the anvil.
The three acts stay (heat, hammer, quench), and the server keeps scoring every input and rolling the grade.

1. **Hammer on the anvil's rhythm.** Beat pips slide to a gate at the anvil's tempo. Every third or fourth is a heavy blow (hold, then release on the gate). Perfect strikes build **Temper** (a multiplier). Temper also lifts the tempo a little, like a smith and striker finding their stride.
2. **The metal cools while you work.** The heat gauge drifts down during the hammer act. When it goes dull you pump the bellows for a moment. Strikes on dull metal count as misses, so heat is part of the rhythm, not only the first act.
3. **Quench and tally.** A steam burst, then the lines count up one by one with a hammer ring each (Balatro): heat held, strikes, heavy blows, Temper, quench, Masterstroke. The grade card flips last.
4. **Masterstroke** is the smithing critical: rose sparks and a harder ring, with the same crit chance curve as mining.
5. **Level-ups** get the same ring and banner as mining (RuneScape-style).
6. **Camera** is framed over the shoulder onto the anvil, like mining; free camera on the same switch.

## Shared pieces
The timing ring, tally, level-up banner and camera framing move out of MiningJuice into one shared module (CraftJuice), used by mining, smithing and the hunting thread.

## Rules kept
Server decides every score and reward; materials are taken only at the end. Colours: verdigris for good work, tide for multipliers, rose for Masterwork, no gold (gold is for Mend and holy magic). VFX master prompt: no Neon, LightEmission at most 0.3, lights range at most 8 with no shadows, particles by Quality.

## Tally arithmetic in the still
25 + 36 + 6 + 14 = 81, x1.10 Temper = 89, + 6 Masterstroke = 95 -> Masterwork (87+).
