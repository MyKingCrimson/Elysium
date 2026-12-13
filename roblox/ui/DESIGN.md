# Elysium UI design system

No written design system existed, so this one is taken from the Elysium world
viewer (`app.py`): its colours, its serif type and its gilt map markers. Every
screen in the game builds on `ReplicatedStorage.ElysiumUI`, so changing a token
there restyles the whole game.

## Colour

| Token | Hex | Use |
| --- | --- | --- |
| Bg | #14110f | Screen dims, vignettes |
| Panel | #1e1a16 | Panels |
| Panel2 | #26211b | Raised surfaces: slots, buttons, keycaps |
| Ink | #e8ddc8 | Main text (parchment) |
| Muted | #9b8e76 | Captions, secondary text |
| Accent | #c9a14a | Gilt: titles, the held slot, focus, dividers |
| Accent2 | #7c9c84 | Sage: meta lines, place types |
| Line | #3a3128 | Hairline borders |
| Health / Poise / Resolve | #a8322d / #c9a14a / #6f8fa6 | Resource bars |

Rarity: common #b9ad95, uncommon #7c9c84, rare #6f8fa6, legendary #c9a14a, unique #b07cc6.

## Type

Serif, like the viewer. Garamond for display (titles, menu entries, item
names), Merriweather for reading text (descriptions, quotes), Source Sans
semibold in capitals for small labels and numbers, where a serif blurs.
Sizes are laid out at 1080p and scale with the screen (and the player's
Interface size setting).

## Shape and ornament

- Corners 3 px: crisp, nearly square.
- 1 px hairline borders; the border lights to gilt on hover or when active.
- The gilt diamond (the viewer's region marker) is the one ornament: panel
  corners, the centre of dividers, the held-slot marker, ring cracks, the
  hover pip on menu entries.
- Dividers fade out from a diamond.

## Motion

Quint ease-out. 0.12 s for hover and press, 0.22 s for panels, 0.6 s for
title cards and fades. Presses squash to 0.97 and spring back. Health drops
leave a pale chip that drains after a beat, so a hit reads at a glance.

## Components (ElysiumUI)

`screen`, `panel`, `text` (Hero, Title, Heading, Subheading, Body, Small,
Label, Caption, Number), `divider`, `keycap`, `button` (primary, ghost, menu),
`choice`, `bar`, `showTooltip`/`hideTooltip`, `itemIcon` (a 3D render of the
weapon model, drawn shapes for other items, including one per armor slot,
rings, cloaks, pendants and charms).

`CharacterPreview` is the shared 3D figure (equipment menu, body X-ray,
character creation): dark-to-ink gradient behind it, a dark floor disc with a
gilt rim, warm key light. The Ringbearer Ring's slot is the one tile with a
permanent gilt frame and glow, so it reads as bound at a glance.
