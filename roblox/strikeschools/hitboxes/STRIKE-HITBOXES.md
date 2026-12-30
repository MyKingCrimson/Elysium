# Hitboxes of the magic strikes (proposal, Dec 30, offline)

For the shared hitbox system (HITBOX-RULES.md, animation thread). The blade's own box comes from the weapon and is the same for every school. This table is only what a strike adds.

## Rules
1. A strike's box opens only when the server has already let the blade hit somebody (as today: no hit, no effect). A blocked or parried blow opens none.
2. It starts at the struck one and goes AWAY from the attacker. The struck one is not hit again by it, the attacker never, everybody else at most once per blow, blade and effect together.
3. The server tests the shape itself, at the moments below, and checks from front to front so nobody is skipped. The effect's picture is not asked.
4. Walls stop it: no hit through a wall (one ray from the struck one to the other).
5. Quality level changes the picture, never the box.
6. Anyone may dodge, block and parry it as a blow from the direction it runs.

## What hurts
Frame: middle = the struck one's root, away = flat, from attacker to struck one, cut = where the blade was going. Studs and seconds after contact. "Seen" = measured on the film stage, greatsword chain, highest quality (`duel.py SCHOOL OUT --weapon GreatswordChain --reach`; 95 of 100 drops lie inside).

| School | Blow | Shape | Size | Moves | On | Seen |
|---|---|---|---|---|---|---|
| Sea | breaker (level or falling cut) | box | 5 wide, 6 high, 2.5 deep | front runs 0 to 10 along cut x 0.92 + away x 0.38 | 0 to 0.22 | whole to 6, then torn to 12 to 15 |
| Sea | burst main (rising cut, thrust, third) | tube | 1.3 radius | straight, 0 to 15 along away, tilted up as the cut rose (at most 0.55) | 0.03 to 0.23 | 16.5 |
| Sea | wall (last) | box | 7 wide, 9 high, 3 deep | stands, 0.5 behind the middle | 0 to 0.35 | 3 deep, 7 to 9 wide, 20 high |
| Force | light 1, 2, 3 | box | 3 / 3.5 / 4 wide, 4 high | front runs 0 to 4 / 5 / 5.5 along away | 0 to 0.2 | 4 to 5.5 |
| Force | last | fan on the ground, 64 degrees | 4 high | front runs 0 to 11 | 0.05 to 0.4 | 11.4 |
| Fire | last | fan, 3 wide at its foot, 9 at its end | 7 high | front runs 0 to 9.5 | 0 to 0.3 | 9.7 |
| Holy | last, the light | upright round column | 4 radius | stands on the struck one | from 0.24, for 0.1 | shaft 8.5 wide |
| Storm | last, the bolt | upright round column | 4 radius | stands on the struck one | 0 to 0.05 | drops to 4 to 5 |
| Nature | last, the petals | box | 4 wide growing to 8, 6 high | front runs 0 to 10 along away | from the moment they burst, for 0.35 | 11 to 20, but above head height past 10 |
| Plain | the cut that flies on | box | 4 wide (last 6), 1.5 thick, lies as the cut lay | front runs 0.9 to 5.5 (last 8.5) along away | 0 to 0.2 | 5.4 (last 8.3) |

## What hurts nobody else, and gets no box
- **Death:** the bounds through the struck one, their plates, the ash of them: only on them. The bounds are drawn 7 to 11 studs to each side: LOOKS LONGER THAN IT HURTS, see below.
- **Ash, blood:** only the struck one (blood lies up to 6 studs behind them, ink on the ground, nobody takes it for a blow).
- **Holy's chains, nature's circling petals and rivers of light hits, storm's marks and light sparks, fire's light jets, all dust, light on the ground.**
- **Fire drawn back into them:** only the struck one.

## Pictures to bring in line with the boxes
- **Sea, breaker:** torn water flies 2 to 5 studs past the box. Shorten the last drops, so what still looks whole ends at 10.
- **Death:** a black line 18 long reads as a cut that long. Either 5 studs to each side, or it gets a thin box. Proposed: shorten, because death is about the one it takes.
- **Nature, last:** the stream climbs, so past 10 studs it goes over their heads. Right as it is.

## Not decided here (gameplay)
- **Damage to those behind.** Proposed: half of the blow for a last hit, a third for a light one, no knock-down from light ones. One number per school in the shared table.
- With this a school gives reach behind the first victim: sea most, then force, fire, nature; death, ash and blood none. Fair only if those three give something else.

## To mind
- A longer pause between light hits is coming. A combo is kept for 1.1 s (nature), 1.5 (sea, death, force), 1.8 (holy), 2 (ash), 2.4 (fire) after a hit. If two contacts ever lie further apart than about 0.95 s, nature's number goes up with it.
- The effect starts from the server's hit, never from a frame count, so moved contact frames need no change here.
