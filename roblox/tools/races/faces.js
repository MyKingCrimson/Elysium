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
// A filled, tapered stroke along points sampled from fn(u), u 0..1: thickness th(u) on the side
// given by up (-1 = above the line). Clean flat ink, the way hand-drawn decal faces are inked.
function taper(c, fn, th, col, up = -1, n = 24) {
  const P = [], Q = [];
  for (let i = 0; i <= n; i++) {
    const u = i / n, [x, y] = fn(u), [x2, y2] = fn(Math.min(1, u + 0.01)), [x0, y0] = fn(Math.max(0, u - 0.01));
    let nx = -(y2 - y0), ny = x2 - x0; const L = Math.hypot(nx, ny) || 1; nx /= L; ny /= L;
    if (ny * up < 0) { nx = -nx; ny = -ny; }
    P.push([x, y]); Q.push([x + nx * th(u), y + ny * th(u)]);
  }
  c.beginPath(); c.moveTo(...P[0]); for (const q of P) c.lineTo(...q); for (const q of Q.reverse()) c.lineTo(...q); c.closePath();
  c.fillStyle = col; c.fill();
}
const bez3 = (a, b, cc, d) => (u) => { const v = 1 - u; return [v * v * v * a[0] + 3 * v * v * u * b[0] + 3 * v * u * u * cc[0] + u * u * u * d[0], v * v * v * a[1] + 3 * v * v * u * b[1] + 3 * v * u * u * cc[1] + u * u * u * d[1]]; };
const bez2 = (a, b, d) => (u) => { const v = 1 - u; return [v * v * a[0] + 2 * v * u * b[0] + u * u * d[0], v * v * a[1] + 2 * v * u * b[1] + u * u * d[1]]; };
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
  { id: 'Proud', name: 'Proud', grade: 'Common', eye: { w: 90, h: 38, tilt: 3, lid: 0.22 }, brow: { arch: 6, low: -2, len: 1.05 }, mouth: { l: 1, r: -3, w: 0.9 }, lines: {} },
  { id: 'Wary', name: 'Wary', grade: 'Common', eye: { w: 86, h: 42, lid: 0.06 }, brow: { tilt: -1, arch: 3, low: 2 }, mouth: { l: 2, r: 2, w: 0.85 }, lines: {}, glance: 7 },
  { id: 'Grim', name: 'Grim', grade: 'Common', eye: { w: 90, h: 34, lid: 0.18 }, brow: { tilt: 1, arch: -8, low: 8, thick: 1.15, len: 1.08 }, mouth: { l: 4, r: 4, w: 1.05 }, lines: { bags: 0.8, naso: 0.6 } },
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
  special('Squint', 'Fine', 'Bright', {}, 'shut'), // the fox-eyed smile: eyes shut in arcs
  special('Teary', 'Fine', 'Gentle', { h: 52 }, 'teary'), // wet, shining eyes
  special('Cross', 'Superior', 'Keen', { h: 40 }, 'cross'), // cross-shaped pupils
  special('Ghost', 'Superior', 'Weary', {}, 'ghost'), // the blind seer: pale, no pupil
  special('Crowned', 'Mythic', 'Proud', { h: 46 }, 'crown'), // gold sunburst irises
  special('Voidstar', 'Mythic', 'Stern', { h: 46 }, 'voidstar'), // black eyes, a star for a pupil
];
const GRADE_ORDER = ['Common', 'Fine', 'Superior', 'Masterwork', 'Mythic'];
FACE_STYLES.sort((a, b) => GRADE_ORDER.indexOf(a.grade) - GRADE_ORDER.indexOf(b.grade));
// Chance of each grade when a face is rolled (split evenly between the styles of a grade)
export const GRADE_WEIGHTS = { Common: 58, Fine: 25, Superior: 11, Masterwork: 5, Mythic: 1 };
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
  if (p === 'hollow' || p === 'voidstar') {
    c.save(); almond(c, g); c.fillStyle = '#140d0d'; c.fill(); c.restore();
    return;
  }
  if (p === 'shut') return;
  if (p === 'crown') {
    // gold sunburst irises, not dyed
    c.save(); almond(c, g); c.fillStyle = '#f3eee6'; c.fill(); c.clip();
    const ix = x - side * 3, iy = y - 1;
    dot(c, ix, iy, 21, '#d9a83a'); c.save(); c.beginPath(); c.arc(ix, iy, 21, 0, Math.PI * 2); c.clip(); c.fillStyle = '#a8741e'; c.fillRect(ix - 21, iy - 21, 42, 18); c.restore();
    for (let k = 0; k < 12; k++) { const a = k / 12 * Math.PI * 2; line(c, [[ix + Math.cos(a) * 7, iy + Math.sin(a) * 7], [ix + Math.cos(a) * 18, iy + Math.sin(a) * 18]], 2.2, '#6a4410'); }
    c.beginPath(); c.arc(ix, iy, 20, 0, Math.PI * 2); c.lineWidth = 2.5; c.strokeStyle = '#6a4410'; c.stroke();
    dot(c, ix, iy, 6, '#3a2408');
    c.restore();
    return;
  }
  if (p === 'ghost') {
    c.save(); almond(c, g); c.fillStyle = '#e8eef0'; c.fill(); c.restore();
    return;
  }
  if (p === 'mismatch' && side === 1) {
    // the second, undyed eye: ice blue
    c.save(); almond(c, g); c.fillStyle = '#f3eee6'; c.fill(); c.clip();
    irisDisc(c, x - side * 3, y - 1, 20, '#9cc8de', 'round');
    c.restore();
    return;
  }
  if (p === 'scar' && side === -1) {
    // a blind eye: milky, no pupil
    c.save(); almond(c, g); c.fillStyle = '#ece8e0'; c.fill(); c.clip();
    dot(c, x - side * 3, y - 1, 19, '#c6ced2'); dot(c, x - side * 3, y - 1, 12, '#d4dadc');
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
  // flat whites with one flat band of lid shadow, no painted shading
  c.save(); almond(c, g); c.fillStyle = '#f3eee6'; c.fill(); c.clip();
  c.fillStyle = 'rgba(150,135,128,0.35)'; c.fillRect(x - w, Math.min(g.u1[1], g.u2[1]) - 20, w * 2, 28 + g.lid * 20);
  c.restore();
}

function irisDisc(c, ix, iy, R, col, pupil) {
  // flat colour, a darker upper half under the lid, a dark rim, the pupil: drawn, not painted
  dot(c, ix, iy, R, col);
  c.save(); c.beginPath(); c.arc(ix, iy, R, 0, Math.PI * 2); c.clip();
  c.fillStyle = shade(col, -0.32); c.fillRect(ix - R, iy - R, R * 2, R * 0.85);
  c.beginPath(); c.arc(ix, iy + R * 0.55, R * 0.55, 0, Math.PI * 2); c.fillStyle = shade(col, 0.22); c.fill();
  c.restore();
  c.beginPath(); c.arc(ix, iy, R - 1, 0, Math.PI * 2); c.lineWidth = 2.5; c.strokeStyle = shade(col, -0.6); c.stroke();
  if (pupil === 'round') dot(c, ix, iy, 8, INK);
  if (pupil === 'slit') { c.beginPath(); c.ellipse(ix, iy, 3.2, 17, 0, 0, Math.PI * 2); c.fillStyle = INK; c.fill(); }
  if (pupil === 'goat') { c.beginPath(); c.roundRect(ix - 14, iy - 3.5, 28, 7, 3.5); c.fillStyle = INK; c.fill(); }
}

function eyeIris(c, r, side, dye) {
  const g = eyeGeo(r, side), { x, y } = g, p = r.eyes.pupil;
  const col = dye ? r.eyes.iris : '#ffffff';
  c.save(); almond(c, g); c.clip();
  const ix = x - side * 3 + (r.style.glance || 0), iy = y - 1;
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
  } else if (p === 'shut' || p === 'crown') {
    // nothing: shut eyes have no iris, the crown eye is in the undyed Whites layer
  } else if (p === 'teary') {
    irisDisc(c, ix, iy, 22, col, 'round');
  } else if (p === 'cross') {
    irisDisc(c, ix, iy, 21, col, 'none');
    c.fillStyle = INK; c.fillRect(ix - 2.5, iy - 13, 5, 26); c.fillRect(ix - 13, iy - 2.5, 26, 5);
  } else if (p === 'ghost') {
    c.beginPath(); c.arc(ix, iy, 18, 0, Math.PI * 2); c.lineWidth = 2.5; c.strokeStyle = rgba(col, 0.6); c.stroke();
  } else if (p === 'voidstar') {
    c.beginPath(); for (let k = 0; k < 8; k++) { const a = k / 8 * Math.PI * 2 - Math.PI / 2, rr = k % 2 ? 4 : 16; c.lineTo(ix + Math.cos(a) * rr, iy + Math.sin(a) * rr); } c.closePath(); c.fillStyle = col; c.fill();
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
  const S = r.style, g = eyeGeo(r, side), { x, y, w, h } = g, ink = S.ink || 1;
  if (r.eyes.pupil === 'shut') {
    // a shut, smiling eye: one arched inked line with a flick, lashes at the outer end
    taper(c, bez2([x - side * w * 0.5, y + 6], [x, y - h * 0.55], [x + side * w * 0.5, y + 2]), (u) => ink * (2 + 5 * Math.sin(Math.PI * u)), INK, -1, 24);
    taper(c, bez2([x + side * w * 0.46, y + 2], [x + side * w * 0.56, y - 2], [x + side * w * 0.64, y - 10]), (u) => 3.5 * (1 - u), INK, -1, 8);
    return;
  }
  const ix = x - side * 3 + (S.glance || 0), iy = y - 1, p = r.eyes.pupil;
  c.save(); almond(c, g); c.clip();
  if (p === 'glare') { c.fillStyle = rgba(INK, 0.72); c.fillRect(x - w, Math.min(g.u1[1], g.u2[1]) - 6, w * 2, (y - Math.min(g.u1[1], g.u2[1])) + 6); }
  // crisp highlights: one big, one small
  if (p === 'star') { star(c, ix - 6, iy - 6, 12, 3.4); star(c, ix + 9, iy + 8, 6, 2); }
  else if (p === 'pinpoint') dot(c, ix - 5, iy - 6, 2.4, '#ffffff');
  else if (p === 'glare') dot(c, ix - 4, iy + 4, 2.6, '#ffffff');
  else if (p === 'teary') { c.beginPath(); c.ellipse(ix - 7, iy - 8, 7, 5.5, -0.5, 0, Math.PI * 2); c.fillStyle = '#ffffff'; c.fill(); dot(c, ix + 8, iy + 6, 3.4, '#ffffff'); dot(c, ix - 10, iy + 9, 2, '#ffffff'); c.fillStyle = 'rgba(190,225,240,0.55)'; c.fillRect(x - w, y + h * 0.18, w * 2, h); }
  else if (p === 'ghost' || p === 'voidstar') { /* no shine */ }
  else if (p !== 'dull' && !(p === 'scar' && side === -1)) {
    c.beginPath(); c.ellipse(ix - 7, iy - 7, 5.5, 4.5, -0.5, 0, Math.PI * 2); c.fillStyle = '#ffffff'; c.fill();
    dot(c, ix + 8, iy + 7, 2.2, '#ffffff');
  }
  c.restore();
  // the upper lash line: one inked shape, thin at the inner corner, heavy towards the outer
  const upper = bez3([g.in[0] + side * 2, g.in[1] - 1], g.u1, g.u2, [g.out[0] + side * 3, g.out[1] - 1]);
  taper(c, upper, (u) => ink * (1.5 + 6.5 * Math.pow(Math.sin(Math.PI * Math.min(1, u * 0.85 + 0.1)), 0.8) * (0.55 + 0.45 * u)), INK, -1);
  // outer flick; a longer wing on sharp faces
  const o = g.out;
  taper(c, bez2([o[0] - side * 4, o[1] - 2], [o[0] + side * 6, o[1] - 4], [o[0] + side * (S.wing ? 22 : 11), o[1] - (S.wing ? 14 : 9)]), (u) => ink * 4 * (1 - u), INK, -1, 10);
  if (S.lashes) for (let i = 0; i < 3; i++) { const t = 0.62 + i * 0.13, [px, py] = upper(t); taper(c, bez2([px, py - 2], [px + side * 5, py - 8], [px + side * 11, py - 12]), (u) => 2.4 * (1 - u), INK, -1, 8); }
  // lid crease: one thin line
  const creaseY = Math.min(g.u1[1], g.u2[1]) - 8 - (1 - g.lid * 2) * h * 0.28;
  taper(c, bez2([g.in[0] + side * 10, g.in[1] - h * 0.48], [x + side * 6, creaseY], [g.out[0] - side * 6, g.out[1] - h * 0.42]), (u) => (1.2 + g.lid * 2.5) * Math.sin(Math.PI * u), rgba(INK, 0.55), -1, 16);
  // lower lid: a short stroke under the outer third only
  taper(c, bez2([x + side * w * 0.05, (g.l1[1] + g.l2[1]) / 2 + h * 0.08], [x + side * w * 0.32, (g.l1[1] + g.l2[1]) / 2 + h * 0.04], [o[0] - side * 1, o[1] + h * 0.2]), (u) => 2.6 * Math.sin(Math.PI * u) * (1 + (S.eye.lower || 0) * 2), rgba(INK, 0.75), 1, 14);
  // the face style's lines, as single strokes
  const Ln = S.lines || {}, ly = (g.l1[1] + g.l2[1]) / 2;
  if (Ln.bags || p === 'dull') { const k = Ln.bags || 1; taper(c, bez2([x - side * w * 0.28, ly + 14], [x + side * 2, ly + 14 + 12 * k], [x + side * w * 0.34, ly + 10]), (u) => 1.8 * Math.sin(Math.PI * u), rgba(INK, 0.35 + (p === 'dull' ? 0.25 : 0)), 1, 14); }
  if (Ln.crow) for (let i = 0; i < 2; i++) taper(c, bez2([o[0] + side * 12, o[1] + 6 + i * 10], [o[0] + side * 20, o[1] + 6 + i * 13], [o[0] + side * 28, o[1] + 4 + i * 17]), (u) => 1.6 * (1 - u), rgba(INK, 0.45), -1, 8);
  if (p === 'scar' && side === -1) {
    // the scar from the brow over the eye to the cheek: one pale gash with a dark edge
    const sc = bez3([x + 16, y - 96], [x + 6, y - 40], [x - 4, y + 30], [x - 14, y + 80]);
    taper(c, sc, (u) => 7 * Math.sin(Math.PI * u), rgba('#7a3a34', 0.6), 1, 24);
    taper(c, sc, (u) => 3.5 * Math.sin(Math.PI * u), rgba('#f2d2c4', 0.8), 1, 24);
  }
}

// Lines of the face style that sit on the face itself (brow furrow, cheek folds, dimples):
// drawn once, with the left eye, into the Shine layer.
function styleLines(c, r) {
  const Ln = r.style.lines || {}, m = r.style.mouth || {}, mw = m.w || 1;
  if (Ln.furrow) for (const s of [-1, 1]) taper(c, bez2([CX + s * 12, EYE_Y - 72], [CX + s * 7, EYE_Y - 54], [CX + s * 12, EYE_Y - 38]), (u) => 2.2 * Ln.furrow * Math.sin(Math.PI * u), rgba(INK, 0.4), s, 12);
  if (Ln.naso) for (const s of [-1, 1]) taper(c, bez2([CX + s * 42, 400], [CX + s * 66, 430], [CX + s * (48 * mw + 18), MOUTH_Y + 24 + (s < 0 ? m.l || 0 : m.r || 0)]), (u) => 2 * Ln.naso * Math.sin(Math.PI * u), rgba(INK, 0.3), s, 14);
  if (Ln.dimple) for (const s of [-1, 1]) { const dy = (s < 0 ? m.l || 0 : m.r || 0) * 1.6; if (dy < 0 || Ln.dimple >= 1) taper(c, bez2([CX + s * (50 * mw), MOUTH_Y - 8 + dy], [CX + s * (57 * mw), MOUTH_Y + dy], [CX + s * (51 * mw), MOUTH_Y + 8 + dy]), (u) => 2 * Math.sin(Math.PI * u), rgba(INK, 0.4), s, 10); }
}

function brow(c, r, side, dye) {
  const B = { ...r.style.brow }, x = CX + side * EYE_DX, low = (B.low || 0) + (B.lift && B.lift.side === side ? -B.lift.by : 0);
  const y = EYE_Y - 58 + low * 1.2, t = (B.tilt || 0) * 5.5, len = B.len || 1, col = dye ? r.brow.color : '#d9d9d9';
  const inner = [x - side * 46 * len, y + 4 + t], peak = [x + side * 14, y - 8 - (B.arch || 0)], outer = [x + side * 58 * len, y + 4 - t * 0.3];
  const th = (B.thick || 1) * (r.brow.thick ? 1.5 : 1);
  // one solid shape: blunt and full at the inner end, tapering to a point at the outer end
  taper(c, bez2(inner, peak, outer), (u) => th * (9 * Math.pow(1 - u, 0.6) + 1.5) * Math.min(1, 0.55 + u * 4), col, -1, 28);
}

// Lips: drawn light so Decal.Color3 dyes them with the people's lip colour; the line between stays dark
function lips(c, r, dye) {
  // a drawn mouth: one line with shaped corners and a short stroke for the lower lip; the
  // lip colour (Decal.Color3) only tints the soft lower-lip stroke, the line stays dark
  const M = r.style.mouth || {}, mw = M.w || 1, full = M.full || 1, L = (M.l || 0) * 1.6, R = (M.r || 0) * 1.6;
  const y = MOUTH_Y, hw = 40 * mw, lip = dye ? (r.lip || '#8a3a34') : '#ffffff';
  const lc = [CX - hw, y + L], rc = [CX + hw, y + R];
  if (M.grit) {
    c.beginPath(); c.moveTo(CX - hw * 0.75, y - 2); c.quadraticCurveTo(CX, y - 6, CX + hw * 0.75, y - 2); c.quadraticCurveTo(CX, y + 10, CX - hw * 0.75, y - 2); c.fillStyle = '#f3eee6'; c.fill();
    for (let i = -2; i <= 2; i++) line(c, [[CX + i * 10, y - 3], [CX + i * 10, y + 5]], 1.4, rgba(INK, 0.5));
  }
  taper(c, bez3(lc, [CX - hw * 0.4, y + 3 + L * 0.3], [CX + hw * 0.4, y + 3 + R * 0.3], rc), (u) => 1.4 + 2.2 * Math.sin(Math.PI * u), rgba('#3a1a16', 0.9), 1, 24);
  taper(c, bez2([CX - hw * 0.38, y + 13 * full], [CX, y + 18 * full], [CX + hw * 0.38, y + 13 * full]), (u) => 3.2 * full * Math.sin(Math.PI * u), rgba(lip, dye ? 0.55 : 0.6), 1, 16);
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
    // no painted shading on the plastic head: a soft blush and a drawn nose (two short strokes)
    softSpot(c, CX - 150, 392, 60, 30, r.blush || '#c4605a', (r.blushA ?? 0.12) * 0.8);
    softSpot(c, CX + 150, 392, 60, 30, r.blush || '#c4605a', (r.blushA ?? 0.12) * 0.8);
    taper(c, bez2([CX + 10, 352], [CX + 18, 384], [CX + 6, 396]), (u) => 2.6 * Math.sin(Math.PI * u), rgba(DARK, 0.4), 1, 12);
    taper(c, bez2([CX - 12, 398], [CX - 2, 402], [CX + 8, 398]), (u) => 2 * Math.sin(Math.PI * u), rgba(DARK, 0.3), 1, 10);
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
  // extras, dyed: drawn on their own canvas and multiplied by their colour, as Decal.Color3 does
  for (const ex of r.extras || []) {
    const m = document.createElement('canvas'); m.width = FW; m.height = FH; drawExtra(m.getContext('2d'), ex.id);
    const t = document.createElement('canvas'); t.width = FW; t.height = FH; const x = t.getContext('2d');
    x.drawImage(m, 0, 0); x.globalCompositeOperation = 'multiply'; x.fillStyle = ex.color; x.fillRect(0, 0, FW, FH);
    x.globalCompositeOperation = 'destination-in'; x.drawImage(m, 0, 0); c.drawImage(t, 0, 0);
  }
}

// ---------------------------------------------------------------------------
// Face extras: scars, paint, tattoos and piercings a player picks freely (up to two), drawn
// light so Decal.Color3 dyes them from EXTRA_COLORS. Same flat ink style as the faces.
export const EXTRA_COLORS = [
  { name: 'Natural', color: '#ffffff' }, { name: 'Ink', color: '#3a3438' }, { name: 'Ochre', color: '#b0563a' },
  { name: 'Woad', color: '#4a6a9a' }, { name: 'Ash', color: '#d8d4cc' }, { name: 'Gold', color: '#d0a850' },
];
const SCAR = 'rgba(230,180,170,0.95)', SCAR_EDGE = 'rgba(150,90,84,0.8)';
function scar(c, pts, wid) { const f = bez3(...pts); taper(c, f, (u) => wid * Math.sin(Math.PI * u), SCAR_EDGE, 1, 24); taper(c, f, (u) => wid * 0.5 * Math.sin(Math.PI * u), SCAR, 1, 24); }
export const FACE_EXTRAS = [
  { id: 'Freckles', name: 'Freckles', draw(c) { for (let i = 0; i < 26; i++) { const sd = i % 2 ? 1 : -1, k = Math.floor(i / 2), x = CX + sd * (26 + (k * 37) % 90), y = 352 + (k * 23) % 34; dot(c, x, y, 2 + (k % 3) * 0.5, 'rgba(200,170,150,0.9)'); } } },
  { id: 'CheekScar', name: 'Cheek scar', draw(c) { scar(c, [[CX + 110, 340], [CX + 140, 380], [CX + 150, 420], [CX + 140, 470]], 9); } },
  { id: 'LipScar', name: 'Lip scar', draw(c) { scar(c, [[CX - 30, 410], [CX - 24, 430], [CX - 20, 455], [CX - 26, 480]], 7); } },
  { id: 'NoseScar', name: 'Nose scar', draw(c) { scar(c, [[CX - 70, 330], [CX - 20, 340], [CX + 20, 350], [CX + 70, 362]], 7); } },
  { id: 'Bandage', name: 'Bandage', draw(c) { c.save(); c.translate(CX + 4, 352); c.rotate(-0.2); c.fillStyle = 'rgba(240,232,214,1)'; c.fillRect(-56, -12, 112, 24); c.strokeStyle = 'rgba(150,135,110,0.9)'; c.lineWidth = 2.5; c.strokeRect(-56, -12, 112, 24); for (const xx of [-30, 0, 30]) line(c, [[xx, -12], [xx, 12]], 1.4, 'rgba(150,135,110,0.7)'); c.restore(); } },
  { id: 'EyeStripes', name: 'Eye stripes', draw(c) { for (const sd of [-1, 1]) for (let i = 0; i < 2; i++) taper(c, bez2([CX + sd * (EYE_DX - 26 + i * 26), EYE_Y + 34], [CX + sd * (EYE_DX - 30 + i * 26), EYE_Y + 70], [CX + sd * (EYE_DX - 34 + i * 26), EYE_Y + 104]), (u) => 6 * (1 - u * 0.6), 'rgba(235,235,235,0.95)', sd, 12); } },
  { id: 'WarPaint', name: 'War paint', draw(c) { const P = 'rgba(235,235,235,0.92)'; for (const sd of [-1, 1]) for (let i = 0; i < 2; i++) taper(c, bez2([CX + sd * 70, 372 + i * 30], [CX + sd * 140, 352 + i * 30], [CX + sd * 215, 360 + i * 30]), (u) => 11 * Math.pow(1 - u, 0.7) + 1, P, sd, 18); taper(c, bez2([CX, 140], [CX + 2, 180], [CX, 226]), (u) => 13 * (1 - u) + 1, P, 1, 14); } },
  { id: 'Tear', name: 'Tear tattoo', draw(c) { const x = CX - EYE_DX + 16, y = EYE_Y + 50; c.beginPath(); c.moveTo(x, y); c.quadraticCurveTo(x + 9, y + 16, x, y + 22); c.quadraticCurveTo(x - 9, y + 16, x, y); c.fillStyle = 'rgba(235,235,235,0.95)'; c.fill(); } },
  { id: 'Runes', name: 'Cheek runes', draw(c) { const x = CX + 160, y = 360, w = 'rgba(235,235,235,0.95)'; line(c, [[x, y], [x, y + 50]], 3.5, w); line(c, [[x, y + 12], [x + 16, y]], 3.5, w); line(c, [[x + 30, y], [x + 30, y + 50]], 3.5, w); line(c, [[x + 30, y + 25], [x + 46, y + 10]], 3.5, w); line(c, [[x + 30, y + 25], [x + 46, y + 40]], 3.5, w); } },
  { id: 'NoseRing', name: 'Nose ring', draw(c) { c.beginPath(); c.arc(CX - 14, 406, 9, -0.6, Math.PI + 0.2); c.lineWidth = 3.5; c.strokeStyle = 'rgba(240,240,240,1)'; c.stroke(); } },
  { id: 'BrowRings', name: 'Brow rings', draw(c) { for (let i = 0; i < 2; i++) { c.beginPath(); c.arc(CX + EYE_DX + 44 + i * 12, EYE_Y - 66 + i * 4, 6, -1.2, Math.PI * 0.9); c.lineWidth = 3; c.strokeStyle = 'rgba(240,240,240,1)'; c.stroke(); } } },
  { id: 'Mole', name: 'Beauty mark', draw(c) { dot(c, CX - 66, MOUTH_Y - 20, 4.5, 'rgba(120,90,80,1)'); } },
];
export function drawExtra(c, id) {
  const e = FACE_EXTRAS.find((x) => x.id === id); if (!e) return;
  c.save(); c.translate(...FACE_PIVOT); c.scale(FACE_SCALE, FACE_SCALE); c.translate(-FACE_PIVOT[0], -FACE_PIVOT[1]); e.draw(c); c.restore();
}

// ---------------------------------------------------------------------------
// Race-specific markings: the "fine details"
const DETAILS = {
  Human: {
    // light freckles over the nose and the tops of the cheeks
    under(c, r) { for (const [x, y, rr] of [[-34, 352, 2.2], [-52, 360, 2.6], [-70, 354, 2], [-44, 372, 1.8], [-86, 366, 2.2], [34, 350, 2.2], [54, 358, 2.6], [72, 352, 2], [46, 372, 1.8], [88, 366, 2.2], [-8, 342, 1.6], [10, 344, 1.6]]) dot(c, CX + x, y + 8, rr, rgba('#6a3a22', 0.35)); },
  },
  Dwarf: {
    // a drawn beard (dyed with the beard colour): one flat shape over cheeks and chin, a darker
    // inner band and a few inked strands, the way decal faces draw hair
    under(c, r) {
      const f = r.hair.color, fd = shade(f, -0.28), ink = rgba(shade(f, -0.6), 0.85);
      const outline = (k) => { c.beginPath(); c.moveTo(CX - 300 * k, 300); c.quadraticCurveTo(CX - 270 * k, 480, CX - 110 * k, 610); c.lineTo(CX + 110 * k, 610); c.quadraticCurveTo(CX + 270 * k, 480, CX + 300 * k, 300);
        c.lineTo(CX + 250 * k, 330); c.quadraticCurveTo(CX + 150 * k, 398, CX + 60, 412); c.lineTo(CX - 60, 412); c.quadraticCurveTo(CX - 150 * k, 398, CX - 250 * k, 330); c.closePath(); };
      outline(1); c.fillStyle = f; c.fill();
      c.save(); outline(1); c.clip();
      c.beginPath(); c.moveTo(CX - 200, 640); c.quadraticCurveTo(CX - 120, 480, CX - 40, 470); c.lineTo(CX + 40, 470); c.quadraticCurveTo(CX + 120, 480, CX + 200, 640); c.closePath(); c.fillStyle = fd; c.fill();
      for (const [x0, y0, x1, y1] of [[-230, 360, -200, 470], [-160, 420, -140, 540], [-80, 470, -70, 590], [0, 480, 0, 610], [80, 470, 70, 590], [160, 420, 140, 540], [230, 360, 200, 470], [-270, 330, -250, 410], [270, 330, 250, 410]])
        taper(c, bez2([CX + x0, y0], [CX + (x0 + x1) / 2 + 6, (y0 + y1) / 2], [CX + x1, y1]), (u) => 3 * Math.sin(Math.PI * u), ink, 1, 12);
      c.restore();
      outline(1); c.lineWidth = 3; c.strokeStyle = ink; c.stroke();
    },
    // the moustache sits over the lip: two flat swept shapes
    over(c, r) {
      const f = r.hair.color, ink = rgba(shade(f, -0.6), 0.85);
      for (const s2 of [-1, 1]) {
        c.beginPath(); c.moveTo(CX, 410); c.quadraticCurveTo(CX + s2 * 50, 404, CX + s2 * 86, 440); c.quadraticCurveTo(CX + s2 * 60, 438, CX + s2 * 40, 442); c.quadraticCurveTo(CX + s2 * 16, 440, CX, 428); c.closePath();
        c.fillStyle = f; c.fill(); c.lineWidth = 2.5; c.strokeStyle = ink; c.stroke();
        taper(c, bez2([CX + s2 * 14, 420], [CX + s2 * 40, 418], [CX + s2 * 66, 434]), (u) => 2 * Math.sin(Math.PI * u), ink, 1, 10);
      }
    },
  },
  HighElf: {
    under(c, r) { for (const s2 of [-1, 1]) taper(c, bez2([CX + s2 * (EYE_DX - 40), EYE_Y + 30], [CX + s2 * EYE_DX, EYE_Y + 44], [CX + s2 * (EYE_DX + 44), EYE_Y + 24]), (u) => 7 * Math.sin(Math.PI * u), 'rgba(138,106,176,0.4)', 1, 16); },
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
      for (const s2 of [-1, 1]) taper(c, bez2([CX + s2 * (EYE_DX - 40), EYE_Y + 28], [CX + s2 * EYE_DX, EYE_Y + 42], [CX + s2 * (EYE_DX + 44), EYE_Y + 22]), (u) => 6 * Math.sin(Math.PI * u), 'rgba(94,58,74,0.4)', 1, 16);
    },
    over(c) {
      dot(c, CX + 70, MOUTH_Y - 18, 3.5, '#3a2226');
      // fangs over the lower lip (not dyed: the layer is tinted white for this people)
      for (const s of [-1, 1]) { c.beginPath(); c.moveTo(CX + s * 21, MOUTH_Y + 2); c.lineTo(CX + s * 13, MOUTH_Y + 2); c.lineTo(CX + s * 17, MOUTH_Y + 15); c.closePath(); c.fillStyle = '#f4efe6'; c.fill(); }
    },
  },
  Werewolf: {
    under(c, r) {
      const f = r.hair.color, fd = shade(f, -0.3), ink = rgba(shade(f, -0.65), 0.85);
      // fur along the cheeks and jaw: flat jagged tufts that wrap to the sides
      for (const s2 of [-1, 1]) {
        c.beginPath(); c.moveTo(CX + s2 * 420, 200);
        const pts = []; for (let i = 0; i <= 9; i++) { const y = 230 + i * 38; pts.push([CX + s2 * (250 - (i % 2 ? 0 : 46) - (y > 420 ? (y - 420) * 0.5 : 0)), y]); }
        for (const pt of pts) c.lineTo(...pt);
        c.lineTo(CX + s2 * 420, 640); c.closePath(); c.fillStyle = f; c.fill(); c.lineWidth = 2.5; c.strokeStyle = ink; c.stroke();
        for (let i = 0; i < 4; i++) taper(c, bez2([CX + s2 * (300 + i * 14), 260 + i * 70], [CX + s2 * (286 + i * 14), 290 + i * 70], [CX + s2 * (270 + i * 14), 300 + i * 70]), (u) => 2.4 * Math.sin(Math.PI * u), ink, 1, 10);
      }
      // a darker mask over the brow ridge and a dark nose tip
      for (const s2 of [-1, 1]) { c.beginPath(); c.ellipse(CX + s2 * EYE_DX, EYE_Y - 34, 70, 30, s2 * 0.15, 0, Math.PI * 2); c.fillStyle = rgba(fd, 0.55); c.fill(); }
      c.beginPath(); c.moveTo(CX - 16, 384); c.quadraticCurveTo(CX, 376, CX + 16, 384); c.quadraticCurveTo(CX, 404, CX - 16, 384); c.fillStyle = '#2a1a14'; c.fill();
    },
    over(c) { for (let i = 0; i < 3; i++) taper(c, bez2([CX + 70 + i * 16, 330], [CX + 92 + i * 16, 360], [CX + 108 + i * 16, 400]), (u) => 3.4 * Math.sin(Math.PI * u), 'rgba(110,50,40,0.75)', 1, 12); },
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
    },
  },
  Orc: {
    under(c, r) {
      const p = '#6a2620';
      c.fillStyle = rgba(p, 0.85); c.fillRect(CX - 190, EYE_Y - 22, 380, 34);
      for (let x = -186; x <= 186; x += 14) { dot(c, CX + x, EYE_Y - 30, 3, rgba(p, 0.85)); dot(c, CX + x + 7, EYE_Y + 20, 3, rgba(p, 0.85)); }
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
      for (const [x, y, rx] of [[-170, 220, 54], [190, 180, 60], [-210, 430, 44], [230, 410, 50], [0, 120, 70], [-420, 320, 70], [420, 300, 70]]) { c.beginPath(); c.ellipse(CX + x, y, rx, rx * 0.62, (x % 7) * 0.2, 0, Math.PI * 2); c.fillStyle = 'rgba(255,250,240,0.16)'; c.fill(); }
      const G = '#8a9a4a';
      const vein = (x, y, a, len, d) => { if (d > 3 || len < 8) return; const x2 = x + Math.cos(a) * len, y2 = y + Math.sin(a) * len; line(c, [[x, y], [x2, y2]], 3.2 - d * 0.7, rgba(G, 0.85)); vein(x2, y2, a - 0.5, len * 0.62, d + 1); vein(x2, y2, a + 0.45, len * 0.6, d + 1); };
      vein(CX - 230, 340, -1.2, 60, 0); vein(CX + 230, 340, -1.95, 60, 0); vein(CX - 120, 420, -0.4, 34, 1); vein(CX + 120, 420, -2.7, 34, 1);
      for (const s of [-1, 1]) { dot(c, CX + s * 160, 330, 4, '#c9a85c'); dot(c, CX + s * 176, 344, 3, '#c9a85c'); }
    },
  },
};
