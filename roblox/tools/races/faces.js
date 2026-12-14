// Elysium race faces: the layered face decals for the standard Roblox head, and the
// proposal-sheet preview. Used by export.html (PNG layers) and the proposal renderer.
// Canvas 2048x640 wraps the head; front centre is x=1024. 533 px per stud.
export const FW = 2048, FH = 640, K = 533;

export function shade(hex, k) {
  const n = parseInt(hex.slice(1), 16);
  const f = (v) => Math.max(0, Math.min(255, Math.round(k < 0 ? v * (1 + k) : v + (255 - v) * k)));
  return '#' + [(n >> 16) & 255, (n >> 8) & 255, n & 255].map((v) => f(v).toString(16).padStart(2, '0')).join('');
}
export function mix(a, b, t) {
  const A = parseInt(a.slice(1), 16), B = parseInt(b.slice(1), 16);
  return '#' + [16, 8, 0].map((s) => Math.round(((A >> s) & 255) * (1 - t) + ((B >> s) & 255) * t).toString(16).padStart(2, '0')).join('');
}
const rgba = (hex, a) => { const n = parseInt(hex.slice(1), 16); return `rgba(${(n >> 16) & 255},${(n >> 8) & 255},${n & 255},${a})`; };

function line(c, pts, w, col, cap = 'round') {
  c.beginPath(); c.moveTo(pts[0][0], pts[0][1]);
  for (let i = 1; i < pts.length; i++) c.lineTo(pts[i][0], pts[i][1]);
  c.lineWidth = w; c.strokeStyle = col; c.lineCap = cap; c.lineJoin = 'round'; c.stroke();
}
function curve(c, a, ctrl, b, w, col) {
  c.beginPath(); c.moveTo(...a); c.quadraticCurveTo(...ctrl, ...b); c.lineWidth = w; c.strokeStyle = col; c.lineCap = 'round'; c.stroke();
}
function dot(c, x, y, r, col) { c.beginPath(); c.arc(x, y, r, 0, Math.PI * 2); c.fillStyle = col; c.fill(); }
function glowDot(c, x, y, r, col) {
  const g = c.createRadialGradient(x, y, 0, x, y, r * 4); g.addColorStop(0, rgba(col, 0.55)); g.addColorStop(1, rgba(col, 0));
  c.fillStyle = g; c.fillRect(x - r * 4, y - r * 4, r * 8, r * 8); dot(c, x, y, r, col);
}
function star(c, x, y, R, r0) {
  c.beginPath();
  for (let i = 0; i < 8; i++) { const a = i / 8 * Math.PI * 2 - Math.PI / 2, rr = i % 2 ? r0 : R; c.lineTo(x + Math.cos(a) * rr, y + Math.sin(a) * rr); }
  c.closePath(); c.fillStyle = 'rgba(255,255,255,0.95)'; c.fill();
}
function softSpot(c, x, y, rx, ry, col, a) {
  c.save(); c.translate(x, y); c.scale(1, ry / rx);
  const g = c.createRadialGradient(0, 0, 0, 0, 0, rx); g.addColorStop(0, rgba(col, a)); g.addColorStop(1, rgba(col, 0));
  c.fillStyle = g; c.fillRect(-rx, -rx, rx * 2, rx * 2); c.restore();
}

const CX = 1024, EYE_Y = 292, EYE_DX = 116, MOUTH_Y = 444;
const INK = '#1d1512';

// ---------------------------------------------------------------------------
// Face styles: the face a player picks, shared by every people (Deepwoken and Gakuran
// give each character one of a set of drawn faces; the people adds pupils and markings).
// eye: w/h opening in px, tilt = outer corner up, lid = upper lid cover (0..0.5),
//      lower = lower lid raised (squint). brow: tilt = inner end down (anger, + ) or up (sorrow, -),
//      arch, low = whole brow lowered, len, thick, lift = one brow raised {side, by}.
// mouth: l/r = corner drop in px (negative = smile), w = width, grit = teeth showing.
// lines: bags, crow (crow's feet), naso (cheek folds), furrow (between the brows), dimple.
// ink: weight of the lash line. grade: how rare a roll is (design system grade names).
// eyes: a special eye of the style (pop culture eye tropes); it replaces the people's pupil.
// share: the style whose brows and mouth images this one reuses.
const special = (id, grade, base, eye, eyes, extra = {}) => {
  const b = BASE.find((x) => x.id === base);
  return { ...b, ...extra, id, name: id, grade, share: base, eye: { ...b.eye, w: (b.eye.w || 86) * 1.1, h: (b.eye.h || 44) * 1.12, ...eye }, eyes, lines: { ...b.lines, ...(extra.lines || {}) } };
};
const BASE = [
  { id: 'Steady', name: 'Steady', grade: 'Common', eye: {}, brow: {}, mouth: {}, lines: {} },
  { id: 'Keen', name: 'Keen', grade: 'Common', eye: { w: 96, h: 34, tilt: 7, lid: 0.08 }, brow: { tilt: 2.5, arch: 1, low: 6, len: 1.05 }, mouth: { w: 0.9 }, lines: { furrow: 0.5 }, ink: 1.3 },
  { id: 'Hooded', name: 'Hooded', grade: 'Common', eye: { w: 88, h: 40, lid: 0.32 }, brow: { tilt: 0.5, arch: -3, low: 4 }, mouth: { l: 3, r: 3 }, lines: { bags: 1 } },
  { id: 'Bright', name: 'Bright', grade: 'Common', eye: { w: 84, h: 54, tilt: 1 }, brow: { arch: 6, low: -10 }, mouth: { l: -5, r: -5, w: 1.05 }, lines: { dimple: 1 } },
  { id: 'Stern', name: 'Stern', grade: 'Common', eye: { w: 88, h: 36, lid: 0.16 }, brow: { tilt: 2, arch: -6, low: 12, thick: 1.3 }, mouth: { l: 5, r: 5, w: 0.95 }, lines: { furrow: 1, naso: 1 } },
  { id: 'Sly', name: 'Sly', grade: 'Common', eye: { w: 90, h: 38, tilt: 4, lid: 0.3 }, brow: { arch: 3, lift: { side: 1, by: 12 } }, mouth: { l: 2, r: -7 }, lines: { dimple: 0.5 } },
  { id: 'Weary', name: 'Weary', grade: 'Common', eye: { w: 86, h: 42, tilt: -5, lid: 0.14 }, brow: { tilt: -2.5, arch: 2 }, mouth: { l: 2, r: 2 }, lines: { bags: 1.3, crow: 1, naso: 0.6 } },
  { id: 'Gentle', name: 'Gentle', grade: 'Common', eye: { w: 86, h: 46, tilt: 2 }, brow: { arch: 5, low: -4, thick: 0.8 }, mouth: { l: -3, r: -3, w: 0.95, full: 1.15 }, lines: {}, lashes: true },
  { id: 'Fierce', name: 'Fierce', grade: 'Masterwork', eye: { w: 98, h: 36, tilt: 9, lid: 0.1, lower: 0.22 }, brow: { tilt: 3, arch: 4, low: 12, thick: 1.2, len: 1.05 }, mouth: { grit: true, w: 0.95 }, lines: { furrow: 1, bags: 0.5 }, ink: 1.5, wing: true },
];
// Rolled faces with special eyes, from common anime and fantasy tropes (original drawings)
export const FACE_STYLES = [
  ...BASE.filter((b) => b.grade === 'Common'),
  special('Glare', 'Fine', 'Keen', { h: 32, lid: 0.12 }, 'glare'), // shadowed villain eyes
  special('Sleepless', 'Fine', 'Hooded', {}, 'dull', { lines: { bags: 1.8 } }), // dead-eyed, no shine
  special('Mismatched', 'Fine', 'Steady', {}, 'mismatch'), // heterochromia: one ice-blue eye
  special('Scarred', 'Fine', 'Stern', {}, 'scar'), // a blind, scarred eye
  special('Starstruck', 'Superior', 'Bright', { h: 56 }, 'star'), // star-shaped shine
  special('Pinpoint', 'Superior', 'Bright', { h: 56, w: 88 }, 'pinpoint'), // tiny pupils, wide whites
  special('Spiral', 'Superior', 'Steady', { h: 52 }, 'spiral'), // hypnotic spiral irises
  special('Hollow', 'Superior', 'Stern', { h: 44 }, 'hollow'), // black eyes with burning rings
  BASE.find((b) => b.id === 'Fierce'),
  special('Eclipse', 'Masterwork', 'Keen', { h: 44, w: 100 }, 'eclipse'), // dark iris with a corona
  special('Lotus', 'Masterwork', 'Gentle', { h: 54 }, 'lotus'), // six-petal flower pupils
];
// Chance of each grade when a face is rolled (split evenly between the styles of a grade)
export const GRADE_WEIGHTS = { Common: 60, Fine: 25, Superior: 11, Masterwork: 4 };
export const styleImageId = (st, L) => (L === 'Brows' || L === 'Mouth') && st.share ? st.share : st.id;
export const styleOf = (id) => FACE_STYLES.find((s) => s.id === id) || FACE_STYLES[0];

// The eye opening of a style, as points: the inner corner (towards the nose) sits a little
// lower and sharper than the outer one; the lid cover flattens the top curve.
function eyeGeo(r, side) {
  const E = r.style.eye, w = E.w || 86, h = E.h || 44, tilt = E.tilt || 0, lid = E.lid || 0, lower = E.lower || 0;
  const x = CX + side * EYE_DX, y = EYE_Y;
  return {
    x, y, w, h, lid,
    in: [x - side * w / 2, y + h * 0.1], out: [x + side * w / 2, y - h * 0.06 - tilt],
    u1: [x - side * w * 0.22, y - h * 0.72 * (1 - lid * 1.6)], u2: [x + side * w * 0.3, y - h * 0.62 * (1 - lid * 1.6) - tilt * 0.6],
    l1: [x + side * w * 0.28, y + h * 0.5 * (1 - lower) - tilt * 0.3], l2: [x - side * w * 0.2, y + h * 0.48 * (1 - lower)],
  };
}
function almond(c, g) {
  c.beginPath(); c.moveTo(...g.in);
  c.bezierCurveTo(...g.u1, ...g.u2, ...g.out);
  c.bezierCurveTo(...g.l1, ...g.l2, ...g.in);
  c.closePath();
}

// Face layers. In the game each is one Decal on the head, stacked in this order;
// tinted layers are drawn in white/grey so Decal.Color3 can dye them.
// Shade and Marks belong to the people; Brows, Whites, Iris, Shine and Mouth to the face style.
export const LAYERS = ['Shade', 'MarksUnder', 'Brows', 'Whites', 'Iris', 'Shine', 'Mouth', 'MarksOver'];
export const STYLE_LAYERS = { Brows: true, Whites: true, Iris: true, Shine: true, Mouth: true };
export const TINTED = { Brows: 'brow', Iris: 'eye', Mouth: 'lip', MarksUnder: 'mark', MarksOver: 'mark' };
export const PUPILS = ['round', 'slit', 'goat', 'glow', 'none', 'rune'];

const hasIris = (p) => p !== 'none' && p !== 'glow';
const hasWhites = (p) => hasIris(p);
export const SPECIAL_EYES = ['glare', 'dull', 'mismatch', 'scar', 'star', 'pinpoint', 'spiral', 'hollow', 'eclipse', 'lotus'];
const DARK = '#1e0f0a';

function eyeWhites(c, r, side) {
  const g = eyeGeo(r, side), { x, y, w } = g, p = r.eyes.pupil;
  if (p === 'hollow') {
    c.save(); almond(c, g); c.fillStyle = '#140d0d'; c.fill(); c.restore();
    return;
  }
  if (p === 'mismatch' && side === 1) {
    // the second, undyed eye: ice blue
    c.save(); almond(c, g); c.fillStyle = '#efe8de'; c.fill(); c.clip();
    irisDisc(c, x - side * 3, y - 1, 20, '#9cc8de', 'round');
    c.restore();
    return;
  }
  if (p === 'scar' && side === -1) {
    // a blind eye: milky, no pupil
    c.save(); almond(c, g); c.fillStyle = '#e6e2da'; c.fill(); c.clip();
    softSpot(c, x - side * 3, y - 1, 20, 20, '#a8b4b8', 0.7);
    c.restore();
    return;
  }
  if (p === 'rune' && side === -1) {
    // the Aesir rune eye: a gold Odin-Unit mark in place of the right eye
    c.save(); almond(c, g); c.clip();
    const gr = c.createRadialGradient(x, y, 2, x, y, 40); gr.addColorStop(0, '#fff3c4'); gr.addColorStop(0.5, '#e0b85a'); gr.addColorStop(1, '#8a6d33');
    c.fillStyle = gr; c.fillRect(x - 60, y - 40, 120, 80);
    line(c, [[x, y - 18], [x, y + 18]], 3, '#5a3e14'); line(c, [[x - 10, y - 8], [x, y - 2], [x + 10, y - 8]], 3, '#5a3e14'); line(c, [[x - 8, y + 10], [x + 8, y + 4]], 3, '#5a3e14');
    c.restore();
    return;
  }
  c.save(); almond(c, g); c.fillStyle = '#efe8de'; c.fill(); c.clip();
  softSpot(c, x + side * w * 0.5, y, 18, 16, '#8a7a70', 0.45);
  softSpot(c, x - side * w * 0.5, y, 14, 14, '#8a7a70', 0.35);
  c.restore();
  softSpot(c, g.in[0] + side * 3, g.in[1], 5, 4, '#c87a72', 0.8);
}

function irisDisc(c, ix, iy, R, col, pupil) {
  const g = c.createRadialGradient(ix, iy + 3, 1, ix, iy, R); g.addColorStop(0, shade(col, 0.3)); g.addColorStop(0.55, col); g.addColorStop(0.9, shade(col, -0.35)); g.addColorStop(1, shade(col, -0.7));
  dot(c, ix, iy, R, g);
  for (let a = 0; a < 18; a++) { const t = a / 18 * Math.PI * 2; line(c, [[ix + Math.cos(t) * 6, iy + Math.sin(t) * 6], [ix + Math.cos(t) * (R - 2), iy + Math.sin(t) * (R - 2)]], 0.9, rgba(shade(col, a % 2 ? -0.35 : 0.3), 0.5)); }
  if (pupil === 'round') dot(c, ix, iy, 7.5, INK);
  if (pupil === 'slit') { c.beginPath(); c.ellipse(ix, iy, 3, 17, 0, 0, Math.PI * 2); c.fillStyle = INK; c.fill(); }
  if (pupil === 'goat') { c.beginPath(); c.roundRect(ix - 14, iy - 3.5, 28, 7, 3.5); c.fillStyle = INK; c.fill(); }
}

function eyeIris(c, r, side, dye) {
  const g = eyeGeo(r, side), { x, y } = g, p = r.eyes.pupil;
  const col = dye ? r.eyes.iris : '#ffffff';
  c.save(); almond(c, g); c.clip();
  const ix = x - side * 3, iy = y - 1;
  if (p === 'glow') {
    const gr = c.createRadialGradient(ix, iy, 1, ix, iy, 30); gr.addColorStop(0, '#ffffff'); gr.addColorStop(0.35, col); gr.addColorStop(1, shade(col, -0.3));
    c.fillStyle = gr; c.fillRect(x - 60, y - 40, 120, 80);
  } else if (p === 'none') {
    const gr = c.createRadialGradient(x, y - 3, 1, x, y, 34); gr.addColorStop(0, shade(col, 0.45)); gr.addColorStop(0.6, col); gr.addColorStop(1, shade(col, -0.45));
    c.fillStyle = gr; c.fillRect(x - 60, y - 40, 120, 80);
  } else if ((p === 'rune' || p === 'scar') && side === -1) {
    // drawn in the Whites layer, which is not dyed
  } else if (p === 'mismatch' && side === 1) {
    // the undyed second eye is in the Whites layer
  } else if (p === 'glare') {
    irisDisc(c, ix, iy, 16, col, 'none'); dot(c, ix, iy, 5, INK);
  } else if (p === 'dull') {
    dot(c, ix, iy, 19, shade(col, -0.15)); dot(c, ix, iy, 8, INK);
  } else if (p === 'pinpoint') {
    irisDisc(c, ix, iy, 10, col, 'none'); dot(c, ix, iy, 2.6, INK);
  } else if (p === 'hollow') {
    // a burning ring on black, dyed with the eye colour
    const gr = c.createRadialGradient(ix, iy, 6, ix, iy, 24); gr.addColorStop(0, rgba(col, 0)); gr.addColorStop(0.45, col); gr.addColorStop(0.62, '#ffffff'); gr.addColorStop(0.8, col); gr.addColorStop(1, rgba(col, 0));
    c.fillStyle = gr; c.fillRect(ix - 26, iy - 26, 52, 52); dot(c, ix, iy, 4, '#ffffff');
  } else if (p === 'spiral') {
    irisDisc(c, ix, iy, 23, col, 'none');
    c.beginPath(); for (let t = 0; t < Math.PI * 6; t += 0.1) { const rr = 1.5 + t * 1.12; c.lineTo(ix + side * Math.cos(t) * rr, iy + Math.sin(t) * rr); }
    c.lineWidth = 3.6; c.strokeStyle = INK; c.stroke();
  } else if (p === 'eclipse') {
    // a dark disc with a corona of the eye colour
    const gr = c.createRadialGradient(ix, iy, 15, ix, iy, 30); gr.addColorStop(0, '#ffffff'); gr.addColorStop(0.25, '#ffffff'); gr.addColorStop(0.5, col); gr.addColorStop(1, rgba(col, 0));
    c.fillStyle = gr; c.fillRect(ix - 32, iy - 32, 64, 64); dot(c, ix, iy, 16, '#0e0a0a');
    c.beginPath(); c.ellipse(ix, iy, 2, 11, 0, 0, Math.PI * 2); c.fillStyle = shade(col, 0.4); c.fill();
  } else if (p === 'lotus') {
    dot(c, ix, iy, 24, shade(col, -0.45));
    for (let k = 0; k < 6; k++) { const a = k / 6 * Math.PI * 2; c.save(); c.translate(ix, iy); c.rotate(a); c.beginPath(); c.moveTo(0, 0); c.quadraticCurveTo(9, -12, 0, -22); c.quadraticCurveTo(-9, -12, 0, 0); c.fillStyle = shade(col, 0.35); c.fill(); c.lineWidth = 1.2; c.strokeStyle = rgba(INK, 0.6); c.stroke(); c.restore(); }
    dot(c, ix, iy, 4.5, INK);
  } else {
    irisDisc(c, ix, iy, 20, col, p === 'rune' ? 'round' : p);
  }
  c.restore();
}

// upper lash line, along the top of the opening
function lashLine(c, g, side, k, wid, col) {
  c.beginPath(); c.moveTo(g.in[0] + side * 2, g.in[1] - 1 - k);
  c.bezierCurveTo(g.u1[0], g.u1[1] - k, g.u2[0], g.u2[1] - k, g.out[0] + side * 3, g.out[1] - 1);
  c.lineWidth = wid; c.strokeStyle = col; c.lineCap = 'round'; c.stroke();
}

function eyeShine(c, r, side) {
  const S = r.style, g = eyeGeo(r, side), { x, y, w, h } = g, ink = (S.ink || 1) * 1.2;
  const ix = x - side * 3, iy = y - 1;
  c.save(); almond(c, g); c.clip();
  const p = r.eyes.pupil;
  if (p === 'star') { star(c, ix - 6, iy - 6, 12, 3.4); star(c, ix + 9, iy + 8, 6, 2); }
  else if (p === 'pinpoint') dot(c, ix - 5, iy - 6, 2.2, rgba('#ffffff', 0.9));
  else if (p !== 'dull' && !(p === 'scar' && side === -1)) { dot(c, ix - 6, iy - 7, 4.2, rgba('#ffffff', 0.95)); dot(c, ix + 7, iy + 6, 2, rgba('#ffffff', 0.55)); }
  if (p === 'glare') { const top = Math.min(g.u1[1], g.u2[1]); const sg = c.createLinearGradient(0, top - 4, 0, y + 6); sg.addColorStop(0, rgba(INK, 0.85)); sg.addColorStop(0.7, rgba(INK, 0.5)); sg.addColorStop(1, rgba(INK, 0)); c.fillStyle = sg; c.fillRect(x - w, top - 6, w * 2, y + 6 - top + 6); dot(c, ix - 4, iy + 3, 2.4, rgba('#ffffff', 0.9)); }
  // the upper lid casts a shadow on the ball
  const top = Math.min(g.u1[1], g.u2[1]);
  const lg = c.createLinearGradient(0, top, 0, top + h * 0.5); lg.addColorStop(0, rgba('#2a1a14', 0.5 + g.lid * 0.6)); lg.addColorStop(1, rgba('#2a1a14', 0));
  c.fillStyle = lg; c.fillRect(x - w, top - 4, w * 2, h);
  c.restore();
  for (let i = 0; i < 3; i++) lashLine(c, g, side, i * 0.6, [6, 4, 2][i] * ink, rgba(INK, [0.95, 0.6, 0.35][i]));
  // outer flick; a longer wing on sharp faces
  const o = g.out;
  if (S.wing) line(c, [[o[0], o[1]], [o[0] + side * 18, o[1] - 12]], 4, INK);
  else line(c, [[o[0], o[1]], [o[0] + side * 8, o[1] - 26 * 0.0 - 10]], 2.5 * ink, INK);
  if (S.lashes) for (let i = 0; i < 5; i++) { const t = 0.5 + i * 0.11, px = x + side * w * (t - 0.5), py = (g.u2[1] + g.u1[1]) / 2 + (t - 0.65) * (t - 0.65) * 60 - 4; line(c, [[px, py], [px + side * 6, py - 9]], 1.8, INK); }
  // lid crease: close to the lashes on a hooded lid, higher on an open one
  const creaseY = Math.min(g.u1[1], g.u2[1]) - 10 - (1 - g.lid * 2) * h * 0.35;
  curve(c, [g.in[0] + side * 6, g.in[1] - h * 0.5], [x + side * 4, creaseY], [g.out[0] - side * 2, g.out[1] - h * 0.45], 2 + g.lid * 3, rgba(DARK, 0.35 + g.lid * 0.4));
  softSpot(c, x + side * 4, creaseY - 6, w * 0.6, 14, DARK, 0.12);
  // lower lid: a soft line, faint lashes, a little shadow under the eye
  const ly = (g.l1[1] + g.l2[1]) / 2;
  curve(c, [g.in[0] + side * 6, g.in[1] + h * 0.2], [x, ly + h * 0.2], [g.out[0] - side * 4, g.out[1] + h * 0.28], 1.6, rgba(INK, 0.4 + (r.style.eye.lower || 0)));
  for (let i = 0; i < 4; i++) { const px = x + side * (6 + i * 7); line(c, [[px, ly + h * 0.1 - i], [px + side * 2, ly + h * 0.1 + 4 - i]], 1, rgba(INK, 0.35)); }
  softSpot(c, x, y + h * 1.0, w * 0.5, 9, DARK, 0.1);
  // the face style's lines
  const Ln = S.lines || {};
  if (Ln.bags) { curve(c, [x - side * w * 0.3, ly + 16], [x + side * 2, ly + 30 * Ln.bags], [x + side * w * 0.38, ly + 10], 2, rgba(DARK, 0.22 * Ln.bags)); softSpot(c, x, ly + 18, w * 0.45, 10, '#3a2030', 0.12 * Ln.bags); }
  if (r.eyes.pupil === 'scar' && side === -1) {
    // the scar runs from the brow over the eye to the cheek
    const pts = [[x + 14, y - 92], [x + 4, y - 30], [x - 6, y + 30], [x - 14, y + 78]];
    line(c, pts, 9, rgba('#6a2e2a', 0.45)); line(c, pts, 3.5, rgba('#f0c8b8', 0.55));
    for (let i = 0; i < 5; i++) { const [px, py] = [x + 12 - i * 6.5, y - 80 + i * 38]; line(c, [[px - 9, py - 2], [px + 9, py + 2]], 2, rgba('#6a2e2a', 0.4)); }
  }
  if (r.eyes.pupil === 'dull') softSpot(c, x, y + h * 0.95, w * 0.55, 14, '#3a2040', 0.22);
  if (Ln.crow) for (let i = -1; i <= 1; i++) curve(c, [o[0] + side * 10, o[1] + 8 + i * 10], [o[0] + side * 22, o[1] + 6 + i * 14], [o[0] + side * 34, o[1] + 4 + i * 18], 1.4, rgba(DARK, 0.22 * Ln.crow));
}

// Lines of the face style that sit on the face itself (brow furrow, cheek folds, dimples):
// drawn once, with the left eye, into the Shine layer.
function styleLines(c, r) {
  const Ln = r.style.lines || {}, m = r.style.mouth || {}, mw = m.w || 1;
  if (Ln.furrow) for (const s of [-1, 1]) curve(c, [CX + s * 12, EYE_Y - 70], [CX + s * 8, EYE_Y - 52], [CX + s * 14, EYE_Y - 34], 2.4, rgba(DARK, 0.3 * Ln.furrow));
  if (Ln.naso) for (const s of [-1, 1]) curve(c, [CX + s * 40, 398], [CX + s * 66, 430], [CX + s * (48 * mw + 18), MOUTH_Y + 26 + (s < 0 ? m.l || 0 : m.r || 0)], 2.6, rgba(DARK, 0.2 * Ln.naso));
  if (Ln.dimple) for (const s of [-1, 1]) { const dy = s < 0 ? m.l || 0 : m.r || 0; if (dy < 0 || Ln.dimple >= 1) curve(c, [CX + s * (46 * mw), MOUTH_Y - 10 + dy], [CX + s * (54 * mw), MOUTH_Y + dy], [CX + s * (47 * mw), MOUTH_Y + 10 + dy], 2, rgba(DARK, 0.25)); }
}

function brow(c, r, side, dye) {
  const B = { ...r.style.brow }, x = CX + side * EYE_DX, low = (B.low || 0) + (B.lift && B.lift.side === side ? -B.lift.by : 0);
  const y = EYE_Y - 58 + low * 1.2, t = (B.tilt || 0) * 5.5, len = B.len || 1, col = dye ? r.brow.color : '#d9d9d9';
  const inner = [x - side * 46 * len, y + 2 + t], peak = [x + side * 14, y - 10 - (B.arch || 0)], outer = [x + side * 56 * len, y + 2 - t * 0.3];
  const th = (B.thick || 1) * (r.brow.thick ? 1.45 : 1);
  // a soft base so the brow reads at a distance, then single hairs along it
  c.beginPath(); c.moveTo(...inner); c.quadraticCurveTo(...peak, ...outer); c.lineWidth = 10 * th; c.strokeStyle = rgba(col, 0.6); c.lineCap = 'round'; c.stroke();
  const n = r.brow.thick ? 46 : 32;
  for (let i = 0; i < n; i++) {
    const u = i / (n - 1), px = (1 - u) * (1 - u) * inner[0] + 2 * (1 - u) * u * peak[0] + u * u * outer[0], py = (1 - u) * (1 - u) * inner[1] + 2 * (1 - u) * u * peak[1] + u * u * outer[1];
    const len2 = (u < 0.25 ? 12 : 9) * th + (i % 3), ang = u < 0.2 ? -1.35 : -0.35 - u * 0.2;
    const jitter = ((i * 37) % 7 - 3) * 0.6;
    line(c, [[px, py + 3 + jitter * 0.3], [px + side * Math.cos(ang) * len2, py + 3 + Math.sin(ang) * len2]], u < 0.2 ? 2 : 2.4, rgba(col, 0.95));
  }
}

// Lips: drawn light so Decal.Color3 dyes them with the people's lip colour; the line between stays dark
function lips(c, r, dye) {
  const M = r.style.mouth || {}, mw = M.w || 1, full = M.full || 1, L = (M.l || 0) * 1.6, R = (M.r || 0) * 1.6;
  c.save(); c.translate(CX, MOUTH_Y); c.scale(1.3 * mw, 1.2); c.translate(-CX, -MOUTH_Y);
  const lip = dye ? (r.lip || '#8a3a34') : '#ffffff', y = MOUTH_Y, la = dye ? 1 : 0.85;
  const lc = [CX - 34, y + L / 1.2], rc = [CX + 34, y + R / 1.2];
  // upper lip with a cupid's bow
  c.beginPath(); c.moveTo(...lc);
  c.bezierCurveTo(CX - 22, y - 9 * full + L * 0.3, CX - 10, y - 11 * full, CX - 3, y - 7 * full); c.lineTo(CX, y - 5 * full); c.lineTo(CX + 3, y - 7 * full);
  c.bezierCurveTo(CX + 10, y - 11 * full, CX + 22, y - 9 * full + R * 0.3, ...rc);
  c.bezierCurveTo(CX + 14, y + 1 + R * 0.3, CX - 14, y + 1 + L * 0.3, ...lc); c.fillStyle = rgba(lip, 0.55 * la); c.fill();
  // lower lip, fuller, with a highlight
  c.beginPath(); c.moveTo(lc[0] + 4, lc[1] + 1);
  c.bezierCurveTo(CX - 18, y + 16 * full + L * 0.2, CX + 18, y + 16 * full + R * 0.2, rc[0] - 4, rc[1] + 1);
  c.bezierCurveTo(CX + 12, y + 4, CX - 12, y + 4, lc[0] + 4, lc[1] + 1); c.fillStyle = rgba(lip, 0.42 * la); c.fill();
  softSpot(c, CX - 4, y + 8 * full, 10, 3, '#ffffff', 0.25);
  if (M.grit) {
    // teeth set behind parted lips
    c.beginPath(); c.moveTo(CX - 26, y - 1); c.quadraticCurveTo(CX, y - 4, CX + 26, y - 1); c.quadraticCurveTo(CX, y + 7, CX - 26, y - 1); c.fillStyle = '#efe8de'; c.fill();
    for (let i = -2; i <= 2; i++) line(c, [[CX + i * 9, y - 2], [CX + i * 9, y + 4]], 1, rgba(INK, 0.4));
  }
  // the line between, darker at the corners
  c.beginPath(); c.moveTo(lc[0] - 1, lc[1]); c.bezierCurveTo(CX - 12, y + 2 + L * 0.25, CX + 12, y + 2 + R * 0.25, rc[0] + 1, rc[1]);
  c.lineWidth = M.grit ? 3 : 2.4; c.strokeStyle = rgba('#3a1a16', 0.85); c.lineCap = 'round'; c.stroke();
  if (M.grit) { c.beginPath(); c.moveTo(CX - 26, y - 1); c.quadraticCurveTo(CX, y - 4, CX + 26, y - 1); c.lineWidth = 2; c.stroke(); }
  softSpot(c, lc[0] - 2, lc[1] + 1, 5, 4, DARK, 0.4); softSpot(c, rc[0] + 2, rc[1] + 1, 5, 4, DARK, 0.4);
  c.restore();
}

// The whole face is drawn a little larger than the sketch grid above, so it reads on a small head
const FACE_SCALE = 1.16, FACE_PIVOT = [CX, 340];
function drawLayer(c, r, L, dye) {
  c.save(); c.translate(...FACE_PIVOT); c.scale(FACE_SCALE, FACE_SCALE); c.translate(-FACE_PIVOT[0], -FACE_PIVOT[1]);
  drawLayerAt(c, r, L, dye);
  c.restore();
}
function drawLayerAt(c, r, L, dye) {
  const D = DETAILS[r.id] || {};
  if (L === 'Shade') {
    // light from above: brow ridge, eye sockets, cheekbones, nose, mouth and jaw
    softSpot(c, CX - 150, 392, 64, 38, r.blush || '#c4605a', r.blushA ?? 0.12);
    softSpot(c, CX + 150, 392, 64, 38, r.blush || '#c4605a', r.blushA ?? 0.12);
    for (const s of [-1, 1]) {
      softSpot(c, CX + s * 175, 410, 46, 70, DARK, 0.1); // under the cheekbone
      softSpot(c, CX + s * 205, 250, 40, 70, DARK, 0.08); // temple
      softSpot(c, CX + s * 140, 350, 60, 20, '#fffaf0', 0.12); // cheekbone light
    }
    softSpot(c, CX, 160, 180, 60, '#fffaf0', 0.1); // forehead light
    softSpot(c, CX, 545, 230, 60, DARK, 0.12); // under the jaw
    softSpot(c, CX, 492, 40, 16, '#fffaf0', 0.12); // chin
    // nose: bridge sides, tip, wings, nostrils
    for (const s of [-1, 1]) {
      curve(c, [CX + s * 16, 300], [CX + s * 20, 350], [CX + s * 22, 384], 6, rgba(DARK, 0.07));
      softSpot(c, CX + s * 24, 394, 12, 10, DARK, 0.26);
      c.beginPath(); c.ellipse(CX + s * 13, 400, 8, 4, s * 0.35, 0, Math.PI * 2); c.fillStyle = rgba('#2a1210', 0.55); c.fill();
    }
    softSpot(c, CX, 378, 13, 11, '#fffaf0', 0.22); // tip highlight
    softSpot(c, CX, 300, 9, 40, '#fffaf0', 0.1); // bridge highlight
    softSpot(c, CX, 404, 26, 6, DARK, 0.14); // under the nose
    if (r.mouth !== 'beard') {
      for (const s of [-1, 1]) line(c, [[CX + s * 5, 408], [CX + s * 7, 428]], 2, rgba(DARK, 0.07)); // philtrum
      softSpot(c, CX, MOUTH_Y + 24, 26, 8, DARK, 0.16); // under the lower lip
    }
  }
  if (L === 'MarksUnder' && D.under) D.under(c, r);
  if (L === 'Brows') for (const s of [-1, 1]) brow(c, r, s, dye);
  if (L === 'Whites' && hasWhites(r.eyes.pupil)) for (const s of [-1, 1]) eyeWhites(c, r, s);
  if (L === 'Iris') for (const s of [-1, 1]) eyeIris(c, r, s, dye);
  if (L === 'Shine') { for (const s of [-1, 1]) eyeShine(c, r, s); styleLines(c, r); }
  if (L === 'Mouth' && r.mouth !== 'beard') lips(c, r, dye);
  if (L === 'MarksOver' && D.over) D.over(c, r);
}

// Which layers a race actually has (empty ones are not exported)
export function layersFor(r) {
  const D = DETAILS[r.id] || {};
  return LAYERS.filter((L) => (L !== 'MarksUnder' || D.under) && (L !== 'MarksOver' || D.over) && (L !== 'Mouth' || r.mouth !== 'beard') && (L !== 'Whites' || hasWhites(r.eyes.pupil)));
}
// Image name of a layer: style layers are shared by every people (the Iris also by pupil);
// brows and mouth of a style with special eyes are its base style's (styleImageId)
// (without the Face_<Style>_ prefix, which the game adds for the chosen style)
export function layerName(r, L) {
  if (!STYLE_LAYERS[L]) return `${r.id}_${L}`;
  if (L === 'Iris') return `Iris_${r.eyes.pupil}`;
  if (L === 'Whites' && r.style.eyes) return 'Whites';
  if (L === 'Brows' && r.brow.thick) return 'BrowsThick';
  if (L === 'Whites' && r.eyes.pupil === 'rune') return 'Whites_rune';
  return L;
}

// One layer alone, as the game draws it (tinted layers in white)
export function drawFaceLayer(c, r, L) { drawLayer(c, r, L, false); }

// The whole head as the proposal sheets show it
export function drawHeadWrap(c, r) {
  c.fillStyle = r.skin; c.fillRect(0, 0, FW, FH);
  for (const L of LAYERS) drawLayer(c, r, L, true);
}

// ---------------------------------------------------------------------------
// Race-specific markings: the "fine details"
const DETAILS = {
  Human: {
    under(c, r) { for (const [x, y] of [[-60, 350], [-80, 362], [-45, 368], [62, 352], [80, 364], [46, 370], [-10, 345], [12, 347]]) dot(c, CX + x, y, 2.6, rgba('#3a1e10', 0.4)); },
  },
  Dwarf: {
    // a drawn beard (dyed with the beard colour): full cheeks and chin, braided below the frame
    under(c, r) {
      const f = r.hair.color, fd = shade(f, -0.3), fl = shade(f, 0.25);
      let seed = 7; const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647);
      c.save();
      c.beginPath(); c.moveTo(CX - 300, 300); c.quadraticCurveTo(CX - 260, 470, CX - 120, 600); c.lineTo(CX + 120, 600); c.quadraticCurveTo(CX + 260, 470, CX + 300, 300);
      c.lineTo(CX + 250, 330); c.quadraticCurveTo(CX + 150, 395, CX + 70, 410); c.lineTo(CX - 70, 410); c.quadraticCurveTo(CX - 150, 395, CX - 250, 330); c.closePath();
      c.fillStyle = rgba(f, 0.55); c.fill(); c.clip();
      for (let i = 0; i < 900; i++) {
        const x = CX - 300 + rnd() * 600, y = 300 + rnd() * 300, len = 18 + rnd() * 30, bend = (x - CX) / 300 * 8;
        line(c, [[x, y], [x + bend + (rnd() - 0.5) * 6, y + len]], 1.4 + rnd() * 1.4, rgba(i % 3 === 0 ? fd : i % 3 === 1 ? f : fl, 0.85));
      }
      c.restore();
      line(c, [[CX + 160, 230], [CX + 190, 330]], 3, rgba('#1e0f0a', 0.35));
    },
    // the moustache sits over the lip
    over(c, r) {
      const f = r.hair.color, fd = shade(f, -0.3);
      let seed = 11; const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647);
      for (const s of [-1, 1]) for (let i = 0; i < 70; i++) {
        const u = rnd(), x = CX + s * (8 + u * 70), y = 412 + u * 26 + rnd() * 8;
        line(c, [[x, y], [x + s * (10 + rnd() * 10), y + 14 + rnd() * 10]], 1.6 + rnd(), rgba(i % 2 ? fd : f, 0.9));
      }
    },
  },
  HighElf: {
    under(c, r) { softSpot(c, CX - EYE_DX, EYE_Y + 34, 40, 14, '#8a6ab0', 0.28); softSpot(c, CX + EYE_DX, EYE_Y + 34, 40, 14, '#8a6ab0', 0.28); },
    over(c) {
      const G = '#c9a85c';
      for (const s of [-1, 1]) {
        const x = CX + s * EYE_DX;
        for (let i = 0; i < 5; i++) dot(c, x - s * 20 + s * i * 11, EYE_Y + 46 + Math.abs(i - 2) * -3 + 6, i === 2 ? 3.5 : 2.4, G);
        c.beginPath(); c.moveTo(x + s * 4, EYE_Y + 62); c.quadraticCurveTo(x + s * 12, EYE_Y + 80, x + s * 4, EYE_Y + 92); c.quadraticCurveTo(x - s * 4, EYE_Y + 80, x + s * 4, EYE_Y + 62); c.fillStyle = G; c.fill();
        curve(c, [x + s * 44, EYE_Y - 8], [x + s * 70, EYE_Y - 30], [x + s * 80, EYE_Y - 70], 2.5, G);
        dot(c, x + s * 80, EYE_Y - 74, 3.5, G);
      }
      c.save(); c.translate(CX, 170); c.rotate(Math.PI / 4); c.fillStyle = G; c.fillRect(-9, -9, 18, 18); c.restore();
      line(c, [[CX, 186], [CX, 222]], 2.5, G); dot(c, CX, 228, 3, G);
      for (const s of [-1, 1]) curve(c, [CX + s * 16, 172], [CX + s * 50, 160], [CX + s * 70, 178], 2, G);
    },
  },
  WoodElf: {
    over(c) {
      const P = '#d8f2e6';
      const lines = [[[-150, 360], [-128, 336], [-104, 344], [-86, 326]], [[150, 360], [128, 336], [104, 344], [86, 326]], [[-30, 210], [0, 196], [30, 210]], [[-176, 300], [-196, 260], [-184, 224]], [[176, 300], [196, 260], [184, 224]]];
      for (const L of lines) { line(c, L.map(([x, y]) => [CX + x, y]), 1.2, rgba(P, 0.45)); for (const [x, y] of L) glowDot(c, CX + x, y, 3.2, P); }
    },
  },
  Vampire: {
    under(c, r) {
      const v = rgba('#6a5a7a', 0.5);
      for (const s of [-1, 1]) { const x = CX + s * 190; line(c, [[x, 220], [x - s * 10, 250], [x - s * 6, 270]], 1.6, v); line(c, [[x - s * 10, 250], [x - s * 26, 262]], 1.4, v); line(c, [[x - s * 4, 236], [x + s * 10, 246]], 1.2, v); }
      softSpot(c, CX - EYE_DX, EYE_Y + 30, 44, 16, '#5e3a4a', 0.25); softSpot(c, CX + EYE_DX, EYE_Y + 30, 44, 16, '#5e3a4a', 0.25);
    },
    over(c) {
      dot(c, CX + 70, MOUTH_Y - 18, 3.5, '#3a2226');
      // fangs over the lower lip (not dyed: the layer is tinted white for this people)
      for (const s of [-1, 1]) { c.beginPath(); c.moveTo(CX + s * 21, MOUTH_Y + 2); c.lineTo(CX + s * 13, MOUTH_Y + 2); c.lineTo(CX + s * 17, MOUTH_Y + 15); c.closePath(); c.fillStyle = '#f4efe6'; c.fill(); }
    },
  },
  Werewolf: {
    under(c, r) {
      const f = r.hair.color, fd = shade(f, -0.25);
      // fur along the cheeks and jaw, wrapping to the sides
      for (const s of [-1, 1]) for (let i = 0; i < 70; i++) {
        const y = 230 + i * 4.2, x0 = CX + s * (300 + Math.sin(i) * 8), len = 40 + (i % 5) * 14 + (y > 380 ? 40 : 0);
        line(c, [[x0, y], [x0 - s * len, y + 10]], 4, i % 3 ? f : fd);
      }
      for (const s of [-1, 1]) softSpot(c, CX + s * EYE_DX, EYE_Y - 6, 70, 46, fd, 0.35);
      softSpot(c, CX + 4, 384, 18, 14, '#2a1a14', 0.55);
    },
    over(c) { for (let i = 0; i < 3; i++) line(c, [[CX + 70 + i * 16, 330], [CX + 108 + i * 16, 400]], 3, 'rgba(110,50,40,0.65)'); },
  },
  Tiefling: {
    over(c, r) {
      const m = rgba('#1e0f0a', 0.5);
      for (const s of [-1, 1]) {
        const x = CX + s * EYE_DX;
        c.beginPath(); c.moveTo(x - 6, EYE_Y + 30); c.lineTo(x + 6, EYE_Y + 30); c.lineTo(x, EYE_Y + 96); c.closePath(); c.fillStyle = m; c.fill();
        dot(c, x, EYE_Y + 104, 3, m);
      }
      line(c, [[CX - 14, 498], [CX, 520], [CX + 14, 498]], 3.5, m);
      for (const s of [-1, 1]) softSpot(c, CX + s * EYE_DX, EYE_Y, 44, 30, '#e0b85a', 0.18);
    },
  },
  Orc: {
    under(c, r) {
      const p = '#6a2620';
      c.fillStyle = rgba(p, 0.85); c.fillRect(CX - 190, EYE_Y - 22, 380, 34);
      for (let x = -186; x <= 186; x += 14) { dot(c, CX + x, EYE_Y - 30, 3, rgba(p, 0.85)); dot(c, CX + x + 7, EYE_Y + 20, 3, rgba(p, 0.85)); }
      softSpot(c, CX, EYE_Y - 58, 170, 30, '#1e0f0a', 0.25);
    },
    over(c, r) { line(c, [[CX + 82, 200], [CX + 120, 300]], 4, rgba('#fffaf0', 0.4)); line(c, [[CX + 90, 222], [CX + 104, 216]], 2, rgba('#fffaf0', 0.4)); line(c, [[CX + 100, 250], [CX + 114, 244]], 2, rgba('#fffaf0', 0.4)); },
  },
  Aesir: {
    under(c, r) {
      const s = rgba('#1e0f0a', 0.45);
      const stitch = (pts) => { line(c, pts, 2.5, s); for (let i = 0; i < pts.length - 1; i++) { const [x0, y0] = pts[i], [x1, y1] = pts[i + 1]; const n = Math.ceil(Math.hypot(x1 - x0, y1 - y0) / 16); for (let k = 0; k < n; k++) { const t = k / n, x = x0 + (x1 - x0) * t, y = y0 + (y1 - y0) * t; const dx = (y1 - y0), dy = -(x1 - x0), L = Math.hypot(dx, dy); line(c, [[x - dx / L * 7, y - dy / L * 7], [x + dx / L * 7, y + dy / L * 7]], 2, s); } } };
      stitch([[CX - 150, 40], [CX - 160, 200], [CX - 150, 250]]); stitch([[CX - 150, 340], [CX - 130, 470], [CX - 60, 600]]);
      stitch([[CX + 60, 520], [CX + 200, 500], [CX + 420, 520]]);
      const B = '#5a7aa0';
      line(c, [[CX + 150, 330], [CX + 150, 410]], 3, rgba(B, 0.8)); line(c, [[CX + 150, 345], [CX + 172, 330]], 3, rgba(B, 0.8)); line(c, [[CX + 150, 365], [CX + 172, 350]], 3, rgba(B, 0.8));
      line(c, [[CX + 186, 340], [CX + 200, 380], [CX + 186, 410]], 3, rgba(B, 0.8));
    },
    over(c) {
      // the glow around the rune eye (the eye itself is the 'rune' pupil of the Iris layer)
      softSpot(c, CX - EYE_DX, EYE_Y, 60, 46, '#e0b85a', 0.25);
    },
  },
  Vanir: {
    under(c, r) {
      for (const [x, y, rx] of [[-170, 220, 70], [190, 180, 80], [-210, 420, 60], [230, 400, 70], [0, 120, 90], [-420, 320, 90], [420, 300, 90]]) softSpot(c, CX + x, y, rx, rx * 0.7, '#fffaf0', 0.22);
      const G = '#8a9a4a';
      const vein = (x, y, a, len, d) => { if (d > 3 || len < 8) return; const x2 = x + Math.cos(a) * len, y2 = y + Math.sin(a) * len; line(c, [[x, y], [x2, y2]], 3.2 - d * 0.7, rgba(G, 0.85)); vein(x2, y2, a - 0.5, len * 0.62, d + 1); vein(x2, y2, a + 0.45, len * 0.6, d + 1); };
      vein(CX - 230, 340, -1.2, 60, 0); vein(CX + 230, 340, -1.95, 60, 0); vein(CX - 120, 420, -0.4, 34, 1); vein(CX + 120, 420, -2.7, 34, 1);
      for (const s of [-1, 1]) { dot(c, CX + s * 160, 330, 4, '#c9a85c'); dot(c, CX + s * 176, 344, 3, '#c9a85c'); }
    },
  },
};
