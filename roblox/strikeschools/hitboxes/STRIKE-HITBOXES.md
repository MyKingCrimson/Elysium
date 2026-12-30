# Hitboxes of the magic strikes

**User, Dec 30 16:47 Brussels: strikes hurt nobody but the one who is hit.** So every school uses the weapon's own box (HITBOX-RULES.md, animation thread) and adds none.

- An effect starts only after the server has let the blade hit somebody. It decides nothing.
- No effect may look as if it reaches further. What reads as part of the blow (water, fire, pressed air, stones, the white cut that flies on, death's lines) ends about 5 to 6 studs behind the middle of the struck one: a greatsword's tip comes that far as well.
- Upwards is free: the sea's wall, nature's stream, holy's light and chains, the storm's bolt.
- Loose dust, drops, petals and light on the ground may drift on.
- Check: `duel.py SCHOOL OUT --weapon GreatswordChain --reach` prints how far each hit is seen.
