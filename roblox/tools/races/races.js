// Elysium race looks: the one source for the ten playable peoples' bodies, colours,
// face options and race parts. export.cjs turns it into
// roblox/src/shared/RaceLookData.lua (generated: edit here, then re-export).
// The proposal renderer reads it too, so the sheets and the game match.
//
// h/w/d/head: HumanoidDescription Height/Width/Depth/Head scales.
// Palettes are { name, color }; the first entry is the default.
// eyes.pupil: round | slit | goat | glow | none | rune (the Iris images exist per face style and pupil).
// brow.thick: heavier brows on every face style. look.face: the face style the sheets show.
// Face styles (eye shape, brows, mouth, lines) are shared by all peoples: FACE_STYLES in faces.js.
// marks: the race's markings layer(s); markTint 'mark' = dyed from the marks palette,
// 'hair' = dyed with the brow/fur colour.

import { styleOf } from './faces.js';

const p = (pairs) => pairs.map(([name, color]) => ({ name, color }));

export const RACES = [
  {
    id: 'Human', build: 'Medium height, even build', h: 1.0, w: 1.0, d: 1.0, head: 1.0, proportion: 0.0, bodyType: 0.0,
    skins: p([['Fair', '#f1d3b8'], ['Light', '#e2b48f'], ['Olive', '#c79a6e'], ['Tan', '#a87650'], ['Brown', '#7c5233'], ['Deep', '#4e321f']]),
    eyePalette: p([['Brown', '#5b3b22'], ['Hazel', '#7a6a3a'], ['Green', '#4f6e44'], ['Blue', '#4a6a8a'], ['Grey', '#7a8288']]),
    browPalette: p([['Dark brown', '#3a2618'], ['Black', '#1c1714'], ['Auburn', '#7a3a20'], ['Blond', '#b8995a'], ['Grey', '#8a8680']]),
    markPalette: p([['Natural', '#ffffff']]),
    eyes: { pupil: 'round' }, brow: {}, mouth: 'line',
    look: { face: 'Steady', skin: 2, hair: { style: 'short', color: '#4a3020' }, shirt: 'LinenShirt', tint: '#d8cfbd', pants: '#6a5a48' },
  },
  {
    id: 'Dwarf', build: 'Short and broad, a head under a Human', h: 0.8, w: 1.25, d: 1.2, head: 1.1, proportion: 0.0, bodyType: 0.0,
    skins: p([['Ruddy', '#e0a98a'], ['Weathered', '#c58f6c'], ['Copper', '#a86a45'], ['Umber', '#7a4c30'], ['Stone', '#9a8f86']]),
    eyePalette: p([['Coal', '#2b1d12'], ['Iron', '#4a5054'], ['Amber', '#8a5a1a'], ['Moss', '#4a5a30']]),
    browPalette: p([['Copper', '#7a3518'], ['Black', '#1c1714'], ['Ash', '#6a6460'], ['Gold', '#a8803a'], ['White', '#d8d2c8']]),
    markPalette: p([['Beard', '#ffffff']]), markTint: 'hair',
    eyes: { pupil: 'round' }, brow: { thick: true }, mouth: 'line', blush: '#c4605a', blushA: 0.3,
    look: { face: 'Steady', skin: 2, hair: { style: 'short', color: '#8a3f1e' }, shirt: 'QuiltedShirt', tint: '#b9a27a', pants: '#5a4a3a' },
  },
  {
    id: 'Vampire', build: 'Tall and slender', h: 1.05, w: 0.88, d: 0.9, head: 0.97, proportion: 0.6, bodyType: 0.25,
    skins: p([['Bone', '#efe6dc'], ['Ashen', '#d8d2cf'], ['Grave', '#c3c0c6'], ['Dusk', '#a49a9c'], ['Nightborn', '#6e6264']]),
    eyePalette: p([['Blood', '#b3221e'], ['Wine', '#7a1a2a'], ['Ember', '#c2501e'], ['Violet', '#6a2a6a']]),
    browPalette: p([['Black', '#1f1a1c'], ['Raven', '#2a2430'], ['Silver', '#b8b4b0'], ['Crimson', '#5a1a1e']]),
    markPalette: p([['Natural', '#ffffff'], ['Faint', '#d8d0d8']]),
    eyes: { pupil: 'slit' }, brow: {}, mouth: 'line', lip: '#6e1e24', blushA: 0.04,
    look: { face: 'Sly', skin: 1, hair: { style: 'swept', color: '#1f1a1c' }, shirt: 'LinenShirt', tint: '#7a2e30', pants: '#2e2628' },
  },
  {
    id: 'Werewolf', build: 'The tallest people, heavy-shouldered', h: 1.14, w: 1.12, d: 1.1, head: 1.0, proportion: 0.15, bodyType: 0.5,
    skins: p([['Weathered', '#d7a983'], ['Tanned', '#b07a52'], ['Bark', '#8a5a3a'], ['Peat', '#5e3e29'], ['Frost', '#d9cbbd']]),
    eyePalette: p([['Amber', '#d8a028'], ['Gold', '#c2a040'], ['Moon', '#c8d0c0'], ['Ember', '#c2601e']]),
    browPalette: p([['Grey wolf', '#6b5a48'], ['Black', '#2a2420'], ['Red', '#8a4a24'], ['White', '#d8d0c0'], ['Brown', '#5a3e28']]),
    markPalette: p([['Fur', '#ffffff']]), markTint: 'hair',
    eyes: { pupil: 'round' }, brow: { thick: true }, mouth: 'line', blushA: 0,
    parts: { dye: p([['Fur', '#6b5a48']]), furFromBrow: true },
    look: { face: 'Keen', skin: 2, hair: { style: 'mane', color: '#6b5a48' }, shirt: 'QuiltedShirt', tint: '#9a8a6a', pants: '#4e4236' },
  },
  {
    id: 'HighElf', build: 'Tall and slender', h: 1.08, w: 0.9, d: 0.9, head: 0.96, proportion: 0.5, bodyType: 0.2,
    skins: p([['Pearl', '#f3ebe4'], ['Ivory', '#eadfd6'], ['Lilac', '#dccfd8'], ['Honey', '#cbbcae']]),
    eyePalette: p([['Violet', '#8a6bb8'], ['Lavender', '#a89ac8'], ['Gold', '#c2a059'], ['Ice', '#9ab8c8']]),
    browPalette: p([['Flax', '#b8ad8c'], ['Silver', '#c8c4bc'], ['Copper', '#9a5a30'], ['Ink', '#2a2430']]),
    markPalette: p([['Gold', '#ffffff'], ['Silver', '#d0d4dc'], ['Rose', '#e8b0b8']]),
    eyes: { pupil: 'round' }, brow: {}, mouth: 'line',
    parts: { dye: p([['Gold', '#c9a85c'], ['Silver', '#b8bcc4']]) },
    look: { face: 'Hooded', skin: 2, hair: { style: 'long', color: '#ddd2ae' }, shirt: 'LinenShirt', tint: '#e6e0d2', pants: '#6e6a7a' },
  },
  {
    id: 'WoodElf', build: 'Medium height, lithe', h: 1.0, w: 0.92, d: 0.92, head: 0.98, proportion: 0.4, bodyType: 0.15,
    skins: p([['Peat', '#5c4844'], ['Silt', '#4b3c3a'], ['Mire', '#3c3234'], ['Night', '#2f2a2c']]),
    eyePalette: p([['Pale', '#cfe3d6'], ['Moonlit', '#d8dcec'], ['Moss', '#b8d8a0'], ['Ember', '#e8c890']]),
    browPalette: p([['Silver', '#d8d6cf'], ['White', '#eeece6'], ['Ash', '#a8a49c']]),
    markPalette: p([['Glow', '#ffffff'], ['Teal', '#a8e0d0'], ['Gold', '#f0d890']]),
    eyes: { pupil: 'glow' }, brow: {}, mouth: 'line', blushA: 0.05,
    look: { face: 'Gentle', skin: 2, hair: { style: 'long', color: '#e6e4de' }, shirt: 'LinenShirt', tint: '#7d8a6a', pants: '#4a4a3a' },
  },
  {
    id: 'Tiefling', build: 'Medium height', h: 1.0, w: 0.98, d: 0.98, head: 1.0, proportion: 0.2, bodyType: 0.1,
    skins: p([['Infernal', '#a8514c'], ['Plum', '#8a4a6a'], ['Dusk', '#6e5a72'], ['Mortal', '#c4a29a'], ['Cinder', '#5a3a3a']]),
    eyePalette: p([['Gold', '#c2a059'], ['Ember', '#d07030'], ['White', '#e8e0d0'], ['Black', '#2a2224']]),
    browPalette: p([['Black', '#2a1c1c'], ['Plum', '#4a2438'], ['Ash', '#6a6064']]),
    markPalette: p([['Brand', '#ffffff'], ['Gold', '#e0c070']]),
    eyes: { pupil: 'none' }, brow: {}, mouth: 'line', blushA: 0.05,
    parts: { dye: p([['Horn', '#6e5e52'], ['Obsidian', '#2a2628'], ['Ivory', '#d8ccb4'], ['Blood', '#6a2422']]) },
    look: { face: 'Keen', skin: 1, hair: { style: 'short', color: '#1e1820' }, shirt: 'LinenShirt', tint: '#3a3436', pants: '#3a3030' },
  },
  {
    id: 'Orc', build: 'Tall and broad', h: 1.08, w: 1.2, d: 1.15, head: 1.05, proportion: 0.0, bodyType: 0.3,
    skins: p([['Sage', '#93a072'], ['Moss', '#7f8c62'], ['Fen', '#66724f'], ['Stone', '#8a8478'], ['Slate', '#5e5a4c']]),
    eyePalette: p([['Rust', '#6b2a1a'], ['Amber', '#a8701e'], ['Black', '#1e1a16'], ['Yellow', '#b8a030']]),
    browPalette: p([['Black', '#2a2a1c'], ['Brown', '#4a3a24'], ['Grey', '#6a6a60']]),
    markPalette: p([['Ochre red', '#ffffff'], ['Ash', '#c8c8c8'], ['Blue', '#8aa0c8']]),
    eyes: { pupil: 'round' }, brow: { thick: true }, mouth: 'line', blushA: 0,
    parts: { dye: p([['Ivory', '#efe4cc'], ['Yellowed', '#d8c89a'], ['Black', '#3a3430']]) },
    look: { face: 'Stern', skin: 2, hair: { style: 'topknot', color: '#1c1a16' }, shirt: 'QuiltedShirt', tint: '#8a7a5a', pants: '#4a4032' },
  },
  {
    id: 'Aesir', build: 'Tall, built heavy', h: 1.06, w: 1.05, d: 1.0, head: 1.0, proportion: 0.1, bodyType: 0.2,
    skins: p([['Pale make', '#ddd0c2'], ['Clay', '#cdb9a6'], ['Ochre', '#a99482'], ['Iron', '#7d6c60']]),
    eyePalette: p([['Storm', '#5a7aa0'], ['Ice', '#9ab8c8'], ['Grey', '#7a8288'], ['Green', '#5a7a5a']]),
    browPalette: p([['Ash', '#8a8478'], ['Black', '#2a2420'], ['Red', '#8a4a24'], ['Blond', '#b8995a']]),
    markPalette: p([['Rune blue', '#ffffff'], ['Ember', '#f0b080'], ['Pale', '#e0e0e0']]),
    eyes: { pupil: 'rune' }, brow: {}, mouth: 'line', blushA: 0.05,
    parts: { dye: p([['Bone', '#e6dcc6'], ['Black horn', '#3a3430'], ['Gilded', '#c9a85c']]) },
    look: { face: 'Weary', skin: 2, hair: { style: 'braid', color: '#b8b2a6' }, shirt: 'LinenShirt', tint: '#9aa2a6', pants: '#4a4e52' },
  },
  {
    id: 'Vanir', build: 'Medium height, lithe', h: 1.0, w: 0.96, d: 0.96, head: 1.0, proportion: 0.3, bodyType: 0.15,
    skins: p([['Lichen', '#b9c4a6'], ['Sage', '#a8b49a'], ['Sand', '#c6ab8e'], ['Tide', '#8e9aa6']]),
    eyePalette: p([['Chartreuse', '#b7c25a'], ['Amber', '#c8902a'], ['Sea', '#5a9a9a'], ['Bark', '#6a4a2a']]),
    browPalette: p([['Moss', '#4a5a3a'], ['Bark', '#4a3424'], ['Sea', '#3a5a5a']]),
    markPalette: p([['Gold-green', '#ffffff'], ['Autumn', '#e8b070'], ['Frost', '#d0e0e8']]),
    eyes: { pupil: 'goat' }, brow: {}, mouth: 'line', blushA: 0.06,
    parts: { dye: p([['Spring', '#7f9a4e'], ['Autumn', '#b0702e'], ['Winter', '#9aa8a8'], ['Bloom', '#b0607a']]) },
    look: { face: 'Bright', skin: 2, hair: { style: 'swept', color: '#5e7a4a' }, shirt: 'LinenShirt', tint: '#b3a98a', pants: '#56523e' },
  },
];

// Lip colour of peoples that set none (the Mouth image is dyed with it)
export const DEFAULT_LIP = '#8a3a34';

// Fixed colours of part channels that are not dyed
export const FIXED = { gold: '#c9a85c', iron: '#5a5e62', gem: '#8a6bb8', bead: '#e8e2d0', inner: '#c98a7a' };

// The flat object the face painter and proposal renderer use, for a race and look indices
export function painterRace(r, opts = {}) {
  const style = styleOf(opts.face || r.look.face);
  const pick = (pal, i) => (pal[(i || 1) - 1] || pal[0]).color;
  return {
    id: r.id, style, extras: opts.extras || [], mouth: r.mouth, lip: r.lip, blush: r.blush, blushA: r.blushA,
    skin: pick(r.skins, opts.skin ?? r.look.skin),
    eyes: { ...r.eyes, pupil: style.eyes || r.eyes.pupil, iris: pick(r.eyePalette, opts.eye) },
    brow: { ...r.brow, color: pick(r.browPalette, opts.brow) },
    hair: { ...r.look.hair, color: r.markTint === 'hair' && opts.forExport ? '#e6e6e6' : pick(r.browPalette, opts.brow) },
  };
}
