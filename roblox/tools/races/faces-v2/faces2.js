// Elysium race faces, second look (Dec 21 2026): drawn in the same smooth, curved, tapered
// lines as the modelled hair. Square canvas = the head's Front decal; origin at its centre.
// Four images per head (Marks, Brows, Iris, Face) plus up to two extras.
export const S = 1024;
const INK = '#21130f';
const TONES = {
  fair: { line: '#34150f', lip: '#3a1410', gain: 1, pale: 'rgba(255,214,184,.10)', lid: 'rgba(255,214,184,.11)', under: 1 },
  deep: { line: '#150504', lip: '#120403', gain: 1.45, pale: 'rgba(214,148,120,.27)', lid: 'rgba(232,160,122,.18)', under: 1.2, lipW: 1.25 },
};
let T = TONES.fair; // the tone being drawn
const hex = (h) => [1, 3, 5].map((i) => parseInt(h.slice(i, i + 2), 16));
export const rgba = (h, a) => `rgba(${hex(h).join(',')},${a})`;
export const shade = (h, k) => '#' + hex(h).map((v) => Math.round(k < 0 ? v * (1 + k) : v + (255 - v) * k).toString(16).padStart(2, '0')).join('');
const lerp = (a, b, t) => a + (b - a) * t;
const ease = (t) => t * t * (3 - 2 * t);

// Catmull-Rom through points: u 0..1
export const thru = (P) => (u) => {
  const n = P.length - 1, x = Math.min(n - 1e-6, Math.max(0, u * n)), i = Math.floor(x), t = x - i;
  const p = (k) => (k < 0 ? [2 * P[0][0] - P[1][0], 2 * P[0][1] - P[1][1]] : k > n ? [2 * P[n][0] - P[n - 1][0], 2 * P[n][1] - P[n - 1][1]] : P[k]);
  const [a, b, c, d] = [p(i - 1), p(i), p(i + 1), p(i + 2)];
  return [0, 1].map((j) => 0.5 * (2 * b[j] + (c[j] - a[j]) * t + (2 * a[j] - 5 * b[j] + 4 * c[j] - d[j]) * t * t + (3 * b[j] - a[j] - 3 * c[j] + d[j]) * t * t * t));
};
export const bez = (a, b, c, d) => (u) => { const v = 1 - u; return [0, 1].map((j) => v * v * v * a[j] + 3 * v * v * u * b[j] + 3 * v * u * u * c[j] + u * u * u * d[j]); };
// thickness through points [u, w], smooth between them
const prof = (P) => (u) => { for (let i = 1; i < P.length; i++) if (u <= P[i][0]) { const [a, x] = P[i - 1], [b, y] = P[i]; return lerp(x, y, ease((u - a) / (b - a))); } return P[P.length - 1][1]; };
// One inked stroke: a filled shape along fn, w(u) thick; side 0 = centred, -1 / 1 = grows to one side
function ink(c, fn, w, col, side = 0, n = 64) {
  const A = [], B = [];
  for (let i = 0; i <= n; i++) {
    const u = i / n, [x, y] = fn(u), p = fn(Math.max(0, u - 0.01)), q = fn(Math.min(1, u + 0.01));
    let nx = -(q[1] - p[1]), ny = q[0] - p[0]; const L = Math.hypot(nx, ny) || 1; nx /= L; ny /= L;
    const t = w(u), a = side === 0 ? 0.5 : side > 0 ? 0 : 1;
    A.push([x - nx * t * a, y - ny * t * a]); B.push([x + nx * t * (1 - a), y + ny * t * (1 - a)]);
  }
  c.beginPath(); A.forEach((p, i) => (i ? c.lineTo(...p) : c.moveTo(...p))); B.reverse().forEach((p) => c.lineTo(...p)); c.closePath();
  c.fillStyle = col; c.fill();
}
const disc = (c, x, y, r, col) => { c.beginPath(); c.arc(x, y, r, 0, 7); c.fillStyle = col; c.fill(); };
const poly = (c, fn, n = 60) => { for (let i = 0; i <= n; i++) c.lineTo(...fn(i / n)); };

// --- Parts of a face --------------------------------------------------------------------------
// Eye shapes. All in a right-hand eye's frame: x from the nose outwards, y down.
// up: upper lid through [share of the width, height]; low: lower lid; tilt: outer corner raised.
export const EYES = {
  almond: { w: 178, tilt: 8, up: [[0.2, -40], [0.52, -58], [0.82, -38]], low: [[0.28, 24], [0.62, 34], [0.86, 18]], R: 44 },
  sharp: { w: 196, tilt: 24, up: [[0.2, -30], [0.5, -47], [0.8, -40]], low: [[0.28, 19], [0.6, 22], [0.85, 2]], R: 41 },
  round: { w: 172, tilt: 4, up: [[0.18, -46], [0.5, -67], [0.82, -46]], low: [[0.26, 28], [0.6, 40], [0.86, 22]], R: 53 },
  hooded: { w: 184, tilt: 6, up: [[0.18, -30], [0.5, -37], [0.84, -27]], low: [[0.28, 24], [0.6, 32], [0.86, 17]], R: 44, crease: 0.4 },
  droop: { w: 180, tilt: -10, up: [[0.2, -46], [0.46, -58], [0.8, -34]], low: [[0.3, 26], [0.66, 38], [0.88, 27]], R: 45 },
  narrow: { w: 192, tilt: 12, up: [[0.2, -25], [0.52, -34], [0.82, -26]], low: [[0.28, 16], [0.6, 20], [0.86, 8]], R: 38 },
};
// Brow shapes: the middle line, from the inner end outwards, and how thick the ink is along it.
export const BROWS = {
  soft: { p: [[0, 6], [0.3, -9], [0.64, -16], [1, 8]], w: 27 },
  straight: { p: [[0, -1], [0.35, -5], [0.7, -7], [1, 9]], w: 29 },
  angled: { p: [[0, 19], [0.32, 3], [0.68, -17], [1, -1]], w: 31 },
  arched: { p: [[0, 4], [0.34, -13], [0.66, -24], [1, 9]], w: 26 },
  worried: { p: [[0, -19], [0.3, -15], [0.66, -3], [1, 15]], w: 27 },
  heavy: { p: [[0, 20], [0.3, 13], [0.68, 0], [1, 14]], w: 42 },
};
const EYE = { x: 178, y: 14 };
const BROW = { y: -104, len: 196 };

function eyeCurves(e, wing = 1) {
  const x0 = -e.w / 2, X = ([s, y]) => [x0 + s * e.w, y - e.tilt * s];
  const inn = [x0, 12], out = [e.w / 2, -e.tilt];
  return { inn, out, up: thru([inn, ...e.up.map(X), out]), low: thru([inn, ...e.low.map(X), out]), tip: [out[0] + 36 * wing, out[1] - 22 * wing] };
}
// Three upper lashes. Most faces wear plain or soft; the drawn-out wing is for about a third.
const LASHES = {
  plain: { w: [[0, 2], [0.16, 15], [0.6, 20], [0.86, 17], [1, 5]], over: 5 }, // one strong even line that stops at the corner
  soft: { w: [[0, 0.5], [0.3, 6], [0.62, 13], [0.88, 9], [1, 0.5]], over: 9, hairs: [[0.74, 15], [0.88, 19]] }, // light at both ends, two short lashes
};
function lash(c, g, k, type) {
  if (type === 'wing') return winged(c, g, k);
  const Q = LASHES[type], o = g.out, end = g.up(0.985), L = Math.hypot(o[0] - end[0], o[1] - end[1]) || 1, d = [(o[0] - end[0]) / L, (o[1] - end[1]) / L];
  const line = (u) => { if (u <= 0.94) return g.up(u / 0.94); const q = (u - 0.94) / 0.06 * Q.over; return [o[0] + d[0] * q, o[1] + d[1] * q]; };
  ink(c, g.up, () => 4, INK); // closes the seam to the eye
  ink(c, line, prof(Q.w.map(([u, w]) => [u, w * k])), INK, -1, 90);
  for (const [u, l] of Q.hairs || []) { const [x, y] = g.up(u); ink(c, bez([x - 4, y - 8], [x + l * 0.3, y - 11], [x + l * 0.8, y - 13 - l * 0.4], [x + l * 1.15, y - 12 - l]), (q) => 10 * (1 - q), INK); }
}
// The wing: its lower edge is the lid; its upper edge swells towards the outer corner, then both
// run out together into the drawn point.
function winged(c, g, k) {
  const w = prof([[0, 1], [0.2, 11 * k], [0.55, 18 * k], [0.88, 25 * k]]), top = [], end = 0.88;
  for (let i = 0; i <= 80; i++) {
    const u = i / 80 * end, p = g.up(u), a = g.up(Math.max(0, u - 0.02)), b = g.up(u + 0.02), L = Math.hypot(b[0] - a[0], b[1] - a[1]);
    top.push([p[0] + (b[1] - a[1]) / L * w(u), p[1] - (b[0] - a[0]) / L * w(u)]);
  }
  const l = top[80], q = top[74], t = g.tip, o = g.out, d = Math.hypot(l[0] - q[0], l[1] - q[1]), h = Math.min(15, Math.hypot(t[0] - l[0], t[1] - l[1]) * 0.45);
  c.beginPath(); c.moveTo(...g.inn); for (const p of top) c.lineTo(...p);
  c.quadraticCurveTo(l[0] + (l[0] - q[0]) / d * h, l[1] + (l[1] - q[1]) / d * h, ...t);
  c.quadraticCurveTo(o[0] + (t[0] - o[0]) * 0.45, o[1] + 5, o[0] - 2, o[1] + 4);
  for (let i = 60; i >= 0; i--) c.lineTo(...g.up(i / 60)); c.closePath(); c.fillStyle = INK; c.fill();
}
// shut in a smile: one arched stroke, with two short lashes
function shutEye(c, e, k) {
  const L = bez([-e.w * 0.47, 22], [-e.w * 0.26, -34], [e.w * 0.24, -38], [e.w * 0.52, 14]);
  if (T === TONES.deep) ink(c, (u) => { const p = L(u); return [p[0], p[1] + 11]; }, prof([[0, 0.5], [0.5, 14], [1, 0.5]]), T.pale, 1); // lifts the lid off dark skin
  ink(c, L, prof([[0, 1], [0.3, 15 * k], [0.7, 19 * k], [1, 1]]), INK, 0, 90);
  for (const [u, l] of [[0.8, 20], [0.92, 22]]) { const [x, y] = L(u); ink(c, bez([x - 4, y - 2], [x + l * 0.4, y - 3], [x + l * 0.9, y - 5], [x + l * 1.4, y - 14]), (q) => 9 * (1 - q), INK); }
  ink(c, bez([-e.w * 0.2, 44], [-e.w * 0.05, 34], [e.w * 0.12, 34], [e.w * 0.26, 42]), prof([[0, 0.5], [0.5, 5], [1, 0.5]]), rgba(INK, 0.3));
}
function opening(c, g) { c.beginPath(); c.moveTo(...g.inn); poly(c, g.up); for (let i = 60; i >= 0; i--) c.lineTo(...g.low(i / 60)); c.closePath(); }
const place = (c, side, fn, dx = 0, dy = 0) => { c.save(); c.translate(side * (EYE.x + dx), EYE.y + dy); c.scale(side, 1); fn(); c.restore(); };
// where the iris sits in the eye's own frame: a touch towards the nose, tucked under the upper lid
const irisAt = (e, side, f) => [-3 + side * (f.glance || 0), (f.eyeY ?? 0) - 6 - e.tilt * 0.45];

// The iris, light so the eye colour dyes it: dark above, light below, a dark rim, the pupil.
function iris(c, x, y, R, pupil, side) {
  c.save(); c.beginPath(); c.arc(x, y, R, 0, 7); c.clip();
  c.fillStyle = '#b4b4b4'; c.fillRect(x - R, y - R, 2 * R, 2 * R);
  c.beginPath(); c.moveTo(x - R, y - R); c.lineTo(x + R, y - R); c.lineTo(x + R, y - 1); c.quadraticCurveTo(x, y + R * 0.34, x - R, y - 1); c.closePath(); c.fillStyle = '#6e6e6e'; c.fill();
  c.beginPath(); c.ellipse(x, y + R * 0.92, R * 0.8, R * 0.56, 0, 0, 7); c.fillStyle = '#ffffff'; c.fill();
  c.restore();
  c.beginPath(); c.arc(x, y, R - 3, 0, 7); c.lineWidth = 7; c.strokeStyle = '#343434'; c.stroke();
  const P = '#141010';
  c.fillStyle = P;
  if (pupil === 'round') disc(c, x, y, R * 0.42, P);
  if (pupil === 'slit') { c.beginPath(); c.moveTo(x, y - R * 0.86); c.quadraticCurveTo(x + R * 0.34, y, x, y + R * 0.86); c.quadraticCurveTo(x - R * 0.34, y, x, y - R * 0.86); c.fill(); }
  if (pupil === 'goat') { c.beginPath(); c.roundRect(x - R * 0.66, y - R * 0.19, R * 1.32, R * 0.4, R * 0.19); c.fill(); }
}
const spokes = (c, x, y, n, r1, r2, turn = 0) => { c.beginPath(); for (let k = 0; k < n * 2; k++) { const a = k / n * Math.PI - Math.PI / 2 + turn, r = k % 2 ? r2 : r1; c.lineTo(x + Math.cos(a) * r, y + Math.sin(a) * r); } c.closePath(); };

// The eyes of the rarer faces: what the eye colour dyes. side: -1 / 1.
const SPECIAL = {
  hollow: (c, x, y, R) => disc(c, x, y, R * 1.4, '#ffffff'), // seen through the ring cut out of the black
  voidstar: (c, x, y, R) => disc(c, x, y, R * 1.4, '#ffffff'), // seen through the star cut out of the black
  ghost: (c, x, y, R) => disc(c, x, y, R, '#ffffff'),
  glare: (c, x, y, R, s) => iris(c, x, y, R, 'round', s),
  teary: (c, x, y, R, s) => iris(c, x, y, R, 'round', s),
  star: (c, x, y, R, s) => iris(c, x, y, R, 'round', s),
  mismatch: (c, x, y, R, s) => s < 0 && iris(c, x, y, R, 'round', s),
  scar: (c, x, y, R, s) => s > 0 && iris(c, x, y, R, 'round', s),
  dull: (c, x, y, R) => { disc(c, x, y, R, '#4a4a4a'); disc(c, x, y, R - 6, '#a6a6a6'); disc(c, x, y, R * 0.42, '#141010'); },
  pinpoint: (c, x, y, R) => { disc(c, x, y, R, '#3a3a3a'); disc(c, x, y, R - 5, '#d8d8d8'); disc(c, x, y, R * 0.36, '#141010'); },
  cross: (c, x, y, R) => { disc(c, x, y, R, '#2c2c2c'); disc(c, x, y, R - 5, '#f2f2f2'); c.fillStyle = '#141010'; for (const t of [0, Math.PI / 2]) { c.save(); c.translate(x, y); c.rotate(t); c.beginPath(); c.moveTo(-R * 0.28, -R); c.lineTo(R * 0.28, -R); c.lineTo(R * 0.15, 0); c.lineTo(R * 0.28, R); c.lineTo(-R * 0.28, R); c.lineTo(-R * 0.15, 0); c.closePath(); c.save(); c.clip(); disc(c, 0, 0, R - 1, '#141010'); c.restore(); c.restore(); } },
  spiral: (c, x, y, R) => { disc(c, x, y, R, '#343434'); disc(c, x, y, R - 5, '#ffffff'); ink(c, (u) => { const a = -0.4 + u * Math.PI * 3, q = R * (0.1 + 0.68 * u); return [x + Math.cos(a) * q, y + Math.sin(a) * q]; }, prof([[0, 9], [0.4, 14], [0.8, 14], [1, 2]]), '#1c1618', 0, 140); },
  eclipse: (c, x, y, R) => { disc(c, x, y, R, '#1c1618'); disc(c, x, y, R - 4, '#ffffff'); disc(c, x, y, R - 21, '#0d0a0c'); },
  lotus: (c, x, y, R) => { disc(c, x, y, R, '#1e1a1c'); disc(c, x, y, R - 5, '#4a4a4a'); for (let k = 0; k < 5; k++) { c.save(); c.translate(x, y); c.rotate(k / 5 * Math.PI * 2); c.beginPath(); c.moveTo(0, -R * 0.08); c.quadraticCurveTo(R * 0.56, -R * 0.56, 0, -R * 0.96); c.quadraticCurveTo(-R * 0.56, -R * 0.56, 0, -R * 0.08); c.fillStyle = '#ffffff'; c.fill(); c.restore(); } disc(c, x, y, R * 0.17, '#1e1a1c'); },
  fierce: (c, x, y, R, s) => { iris(c, x, y, R, 'none', s); c.beginPath(); c.arc(x, y, R - 7, 0, 7); c.fillStyle = 'rgba(255,255,255,.5)'; c.fill(); c.beginPath(); c.moveTo(x, y - R * 0.95); c.quadraticCurveTo(x + R * 0.27, y, x, y + R * 0.95); c.quadraticCurveTo(x - R * 0.27, y, x, y - R * 0.95); c.fillStyle = '#141010'; c.fill(); },
};
// The first two are cut out of a black eye; the crown is painted in its own gold; a shut eye has none.
const NO_IRIS = { crown: true, shut: true };
const BLACK_EYE = { hollow: true, voidstar: true };
function crownIris(c, x, y, R) { // a crown of points around the pupil, in its own gold
  disc(c, x, y, R, '#3d2106'); disc(c, x, y, R - 5, '#7d4508');
  spokes(c, x, y, 8, R * 0.95, R * 0.47); c.fillStyle = '#ffd552'; c.fill();
  spokes(c, x, y, 8, R * 0.72, R * 0.42); c.fillStyle = '#fff0b0'; c.fill();
  disc(c, x, y, R * 0.36, '#3d2106'); disc(c, x, y, R * 0.27, '#160b04');
}
// one eye that keeps its own colour while the other takes the dye
function ownIris(c, x, y, R, col, pupil, side) {
  const m = new OffscreenCanvas(240, 240), k = m.getContext('2d'); iris(k, 120, 120, R, pupil, side);
  const t = new OffscreenCanvas(240, 240), q = t.getContext('2d'); q.drawImage(m, 0, 0); q.globalCompositeOperation = 'multiply'; q.fillStyle = col; q.fillRect(0, 0, 240, 240); q.globalCompositeOperation = 'destination-in'; q.drawImage(m, 0, 0);
  c.drawImage(t, x - 120, y - 120);
}
// the Aesir's gilded eye with its mark
function runeEye(c, x, y, R) {
  c.fillStyle = '#e2b553'; c.fillRect(-200, -200, 400, 400); c.beginPath(); c.ellipse(0, 46, 120, 44, 0, 0, 7); c.fillStyle = '#f7dc92'; c.fill();
  const P = '#5a3a10'; ink(c, (u) => [x, y - R * 0.86 + u * R * 1.7], prof([[0, 3], [0.5, 9], [1, 3]]), P); for (const k of [-0.42, 0.06]) for (const q of [-1, 1]) ink(c, bez([x, y + R * (k + 0.3)], [x + q * R * 0.2, y + R * (k + 0.16)], [x + q * R * 0.3, y + R * k], [x + q * R * 0.5, y + R * (k - 0.1)]), prof([[0, 7], [1, 2]]), P);
}
const eyeOf = (f) => ({ ...EYES[f.eye], ...f.eyeFix });
const solidEyes = (f, pupil) => !f.special && (pupil === 'glow' || pupil === 'none');

function drawIris(c, f, pupil) {
  const e = eyeOf(f);
  if (NO_IRIS[f.special]) return;
  for (const s of [-1, 1]) place(c, s, () => {
    const g = eyeCurves(e), [x, y] = irisAt(e, s, f);
    c.save(); opening(c, g); c.clip();
    if (f.special) SPECIAL[f.special](c, x, y, e.R, s);
    else if (solidEyes(f, pupil)) { // no pupil: light from within (glow), or one flat stone colour (none)
      const glow = pupil === 'glow'; c.fillStyle = glow ? '#c4c4c4' : '#bcbcbc'; c.fillRect(-200, -200, 400, 400);
      c.beginPath(); c.ellipse(x, y + 12, e.w * (glow ? 0.4 : 0.36), glow ? 40 : 30, 0, 0, 7); c.fillStyle = glow ? '#ffffff' : '#ededed'; c.fill();
      if (!glow) { c.beginPath(); c.ellipse(x, y + 26, e.w * 0.25, 20, 0, 0, 7); c.fillStyle = '#ffffff'; c.fill(); }
    } else if (pupil === 'rune') { if (s > 0) iris(c, x, y, e.R, 'round', s); }
    else iris(c, x, y, e.R, pupil, s);
    c.restore();
  });
}

// Everything undyed: whites, lids, lashes, the light in the eye, nose, mouth, one accent.
// tone 'deep' is the same drawing with its own lines for dark skins: near-black warm ink, and a
// lighter stroke under the lip and beside the nose.
function drawFace(c, f, pupil, tone) {
  T = TONES[tone] || TONES.fair;
  const e = eyeOf(f), k = f.lash ?? 1, sp = f.special, solid = solidEyes(f, pupil), black = BLACK_EYE[sp];
  for (const s of [-1, 1]) {
    const own = (sp === 'mismatch' && s > 0) || (sp === 'scar' && s < 0) || (!sp && pupil === 'rune' && s < 0); // this eye keeps its own colour
    if (sp === 'shut') { place(c, s, () => shutEye(c, e, k)); continue; }
    place(c, s, () => {
      const g = eyeCurves(e, f.wing), [x, y] = irisAt(e, s, f), R = e.R;
      // the lid: one pale flat plane over the lashes, which keeps the eye readable on dark skin
      const cr = (e.crease ?? 1), crease = thru([[g.inn[0] + 14, -16 - 12 * cr], ...e.up.map(([q, yy]) => [g.inn[0] + q * e.w, yy - 15 - 9 * cr - e.tilt * q]), [g.out[0] + 6, -e.tilt - 24 - 6 * cr]]);
      c.beginPath(); c.moveTo(...g.inn); poly(c, crease); for (let i = 60; i >= 0; i--) c.lineTo(...g.up(i / 60)); c.closePath(); c.fillStyle = T.lid; c.fill();
      c.save(); opening(c, g); c.clip();
      // whites, with a hole for the dyed iris below
      const holed = !black && !own && !NO_IRIS[sp];
      if (!solid) {
        c.beginPath(); c.rect(-200, -200, 400, 400); if (holed) { c.moveTo(x + R - 2, y); c.arc(x, y, R - 2, 0, Math.PI * 2, true); }
        c.fillStyle = black ? '#100b0d' : sp === 'ghost' ? '#dfe6e8' : '#f4ece0'; c.fill();
      }
      if (sp === 'ghost') { disc(c, x, y, R, 'rgba(236,242,243,.62)'); disc(c, x, y, R * 0.62, 'rgba(240,245,246,.6)'); } // the colour is only a breath of it
      if (black) { // the dye shines through the black
        c.globalCompositeOperation = 'destination-out';
        const G = c.createRadialGradient(x, y, R * 0.6, x, y, R * 1.25); G.addColorStop(0, 'rgba(0,0,0,0)'); G.addColorStop(0.08, 'rgba(0,0,0,.26)'); G.addColorStop(0.35, 'rgba(0,0,0,.17)'); G.addColorStop(1, 'rgba(0,0,0,0)');
        if (sp === 'hollow') { // one thin broken ring, its light fading outwards
          c.fillStyle = G; c.fillRect(x - 100, y - 100, 200, 200);
          for (const [a0, a1, w] of [[0.1, 2.2, 7], [3.05, 5.35, 6]]) ink(c, (u) => { const a = lerp(a0, a1, u); return [x + Math.cos(a) * R * 0.64, y + Math.sin(a) * R * 0.64]; }, prof([[0, 0.5], [0.22, w], [0.8, w], [1, 0.5]]), '#000', 0, 40);
        } else { // a four-pointed star
          disc(c, x, y, R * 0.5, 'rgba(0,0,0,.2)'); spokes(c, x, y, 4, R * 0.96, R * 0.2); c.fillStyle = '#000'; c.fill();
        }
        c.globalCompositeOperation = 'source-over';
        if (sp === 'voidstar') for (const [dx, dy, q] of [[-48, 10, 3.5], [50, -8, 4], [34, 14, 2.6], [-30, -20, 2.6]]) disc(c, x + dx, y + dy, q, '#cfc6e6');
      }
      if (sp === 'crown') crownIris(c, x, y, R);
      if (sp === 'mismatch' && own) ownIris(c, x, y, R, '#9fd0ea', 'round', s);
      if (sp === 'scar' && own) { disc(c, x, y, R, '#9aa6ab'); disc(c, x, y, R - 6, '#cfd8da'); disc(c, x, y + 4, R * 0.5, '#dfe6e7'); }
      if (!sp && own) runeEye(c, x, y, R);
      // the lid's flat shadow over the top of the eye
      if (!black) ink(c, g.up, prof([[0, 6], [0.5, 19], [1, 12]]), 'rgba(58,32,40,.34)', 1);
      if (sp === 'glare') { c.fillStyle = 'rgba(24,14,14,.8)'; c.fillRect(-200, -200, 400, 200 + y + 3); } // shadowed to the middle of the eye
      if (sp === 'teary') ink(c, (u) => g.low(0.04 + 0.92 * u), prof([[0, 3], [0.5, 15], [1, 3]]), 'rgba(196,228,240,.85)', -1);
      c.restore();
      lash(c, g, k, f.lashType || 'plain');
      ink(c, (u) => g.low(0.04 + u * 0.94), prof([[0, 2], [0.5, 4], [1, 4]]), rgba(INK, 0.34));
      // crease: one short light stroke
      ink(c, (u) => crease(0.24 + 0.62 * u), prof([[0, 0.5], [0.5, 5.5], [1, 0.5]]), rgba(INK, 0.4));
      // lower line: short and light, under the outer half
      ink(c, (u) => { const p = g.low(0.5 + 0.48 * u); return [p[0], p[1] + 2]; }, prof([[0, 0.5], [0.6, 6], [1, 4]]), rgba(INK, 0.62), 1);
      // on dark skin the black eye needs a thin lighter edge, or it melts into the face
      if (black && T === TONES.deep) { ink(c, g.low, prof([[0, 1], [0.5, 6], [1, 2]]), 'rgba(206,140,112,.62)', -1); ink(c, g.up, prof([[0, 1], [0.5, 4.5], [1, 1.5]]), 'rgba(206,140,112,.5)', 1); }
      if (f.bags > 2) ink(c, (u) => g.low(0.08 + 0.8 * u), prof([[0, 0.5], [0.5, 30], [1, 0.5]]), 'rgba(84,48,74,.3)', 1); // nights without sleep
      if (f.bags) ink(c, (u) => { const p = g.low(0.16 + 0.5 * u); return [p[0], p[1] + 20]; }, prof([[0, 0.5], [0.5, 5 * f.bags], [1, 0.5]]), rgba(INK, 0.32));
      if (sp === 'teary') { const [tx, ty] = g.low(0.72); c.beginPath(); c.moveTo(tx, ty + 4); c.quadraticCurveTo(tx + 13, ty + 24, tx, ty + 32); c.quadraticCurveTo(tx - 13, ty + 24, tx, ty + 4); c.fillStyle = '#d3ebf4'; c.fill(); }
    });
    // the light sits on the same side in both eyes
    const e2 = irisAt(e, s, f), hx = s * EYE.x + s * e2[0], hy = EYE.y + e2[1], R = e.R;
    const LIGHT = '#fffaf2', dark = black || solid || own && sp !== 'mismatch' || sp === 'ghost' || sp === 'dull' || sp === 'spiral' || sp === 'lotus' || sp === 'cross';
    if (!dark) {
      c.save(); c.translate(s * EYE.x, EYE.y); c.scale(s, 1); opening(c, eyeCurves(e)); c.scale(s, 1); c.translate(-s * EYE.x, -EYE.y); c.clip();
      if (sp === 'star') { spokes(c, hx - R * 0.24, hy - R * 0.2, 4, R * 0.66, R * 0.17); c.fillStyle = LIGHT; c.fill(); spokes(c, hx + R * 0.44, hy + R * 0.4, 4, R * 0.32, R * 0.09); c.fill(); }
      else if (sp === 'glare') disc(c, hx - R * 0.3, hy + R * 0.34, R * 0.12, LIGHT);
      else {
        c.beginPath(); c.ellipse(hx - R * 0.36, hy - R * 0.2, R * (sp === 'teary' ? 0.33 : 0.25), R * (sp === 'teary' ? 0.27 : 0.2), -0.6, 0, 7); c.fillStyle = LIGHT; c.fill();
        disc(c, hx + R * 0.4, hy + R * 0.44, R * (sp === 'teary' ? 0.17 : 0.09), 'rgba(255,250,242,.9)');
      }
      c.restore();
    }
  }
  if (sp === 'scar') { // an old healed line, a shade paler than the skin
    const L = bez([-150, -128], [-166, -60], [-184, 60], [-196, 128]);
    ink(c, L, prof([[0, 0.5], [0.5, 19], [1, 0.5]]), soft(0.34)); ink(c, L, prof([[0, 0.5], [0.5, 11], [1, 0.5]]), T === TONES.deep ? 'rgba(206,150,126,.9)' : 'rgba(255,236,222,.8)');
  }
  if (f.own) f.own(c, f);
  else { // nose and mouth, a little larger than sketched
    c.save(); c.translate(0, 145); c.scale(1.22, 1.22); c.translate(0, -145); NOSES[f.nose || 'tip'](c); c.restore();
    c.save(); c.translate(0, 240); c.scale(1.26, 1.27); c.translate(0, -240); MOUTHS[f.mouth || 'calm'](c); c.restore();
  }
  if (f.frown) for (const s of [-1, 1]) ink(c, bez([s * 20, -118], [s * 13, -100], [s * 12, -84], [s * 18, -68]), prof([[0, 0.5], [0.5, 6.5 * f.frown], [1, 0.5]]), rgba(INK, 0.38));
}

const soft = (a) => rgba(T.line, Math.min(1, a * T.gain));
const NOSES = {
  tip: (c) => { ink(c, bez([-20, 132], [-8, 142], [12, 142], [22, 129]), prof([[0, 0.5], [0.5, 9], [1, 0.5]]), T.pale); ink(c, bez([-24, 145], [-10, 154], [12, 155], [27, 141]), prof([[0, 0.5], [0.6, 9], [1, 1]]), soft(0.58)); },
  side: (c) => { ink(c, bez([8, 78], [10, 108], [20, 122], [14, 140]), prof([[0, 0.5], [0.7, 9], [1, 1]]), T.pale); ink(c, bez([17, 82], [21, 110], [34, 126], [27, 142]), prof([[0, 0.5], [0.7, 7], [1, 3]]), soft(0.54)); ink(c, bez([-14, 150], [-4, 157], [12, 156], [26, 143]), prof([[0, 0.5], [0.6, 7.5], [1, 2]]), soft(0.56)); },
  broad: (c) => { ink(c, bez([-20, 134], [-8, 144], [10, 144], [22, 134]), prof([[0, 0.5], [0.5, 11], [1, 0.5]]), T.pale); ink(c, bez([-14, 150], [-6, 158], [8, 158], [15, 150]), prof([[0, 1], [0.5, 9], [1, 1]]), soft(0.48)); for (const s of [-1, 1]) ink(c, bez([s * 34, 122], [s * 47, 130], [s * 47, 146], [s * 31, 150]), prof([[0, 0.5], [0.5, 8], [1, 1.5]]), soft(0.56)); },
};
// the line of the lips, its corners a little heavier, and the short shadow below the lip
const lips = (c, P, w = 1, under = [0, 0, 1]) => {
  const fn = thru(P);
  ink(c, fn, (u) => w * (T.lipW || 1) * Math.sqrt(1 - (1 - Math.min(1, Math.min(u, 1 - u) / 0.2)) ** 2) * (8 + 3 * Math.cos(u * Math.PI * 4)), rgba(T.lip, 0.92), 0, 90);
  const [ux, uy, ul] = under; ink(c, bez([-38 * ul + ux, 263 + uy], [-16 * ul + ux, 271 + uy], [18 * ul + ux, 271 + uy], [38 * ul + ux, 262 + uy]), prof([[0, 0.5], [0.5, 12 * T.under], [1, 0.5]]), T.pale); ink(c, bez([-42 * ul + ux, 277 + uy], [-18 * ul + ux, 285 + uy], [20 * ul + ux, 285 + uy], [42 * ul + ux, 276 + uy]), prof([[0, 0.5], [0.5, 8], [1, 0.5]]), soft(0.3));
};
const MOUTHS = {
  calm: (c) => lips(c, [[-92, 236], [-46, 243], [-6, 240], [36, 243], [94, 232]]),
  smile: (c) => lips(c, [[-102, 218], [-56, 241], [-2, 250], [54, 241], [108, 214]], 1, [2, 8, 1]),
  smirk: (c) => lips(c, [[-84, 243], [-38, 247], [10, 244], [62, 230], [110, 202]], 1.05, [2, 4, 0.9]),
  firm: (c) => lips(c, [[-98, 254], [-54, 240], [0, 235], [48, 239], [92, 250]], 1.15, [0, 0, 0.95]),
  straight: (c) => lips(c, [[-104, 240], [-54, 239], [0, 241], [54, 238], [106, 237]], 1.12, [0, -2, 1.05]),
  wide: (c) => lips(c, [[-128, 226], [-72, 242], [-4, 245], [66, 240], [132, 218]], 1.05, [2, 2, 1.15]),
  crooked: (c) => lips(c, [[-104, 249], [-58, 241], [-8, 243], [46, 236], [98, 219]], 1.1, [-4, 0, 0.95]),
  open: (c) => { // lips just apart, a dark gap and the edge of the upper teeth
    const up = thru([[-86, 236], [-44, 231], [0, 235], [44, 230], [90, 232]]), lo = thru([[-86, 236], [-46, 249], [0, 254], [48, 248], [90, 232]]);
    c.save(); c.beginPath(); poly(c, up); for (let i = 60; i >= 0; i--) c.lineTo(...lo(i / 60)); c.closePath(); c.fillStyle = '#4a1d1a'; c.fill(); c.clip();
    ink(c, (u) => { const p = up(0.14 + 0.72 * u); return [p[0], p[1] + 3]; }, prof([[0, 1], [0.5, 10], [1, 1]]), '#eadfce', 1); c.restore();
    ink(c, up, prof([[0, 1], [0.1, 8], [0.5, 6], [0.9, 8], [1, 1]]), rgba(T.lip, 0.9)); ink(c, lo, prof([[0, 1], [0.5, 3.5], [1, 1]]), rgba(T.lip, 0.6));
    ink(c, bez([-34, 274], [-14, 282], [18, 282], [36, 273]), prof([[0, 0.5], [0.5, 11 * T.under], [1, 0.5]]), T.pale); ink(c, bez([-38, 287], [-16, 294], [18, 294], [40, 286]), prof([[0, 0.5], [0.5, 8], [1, 0.5]]), soft(0.3));
  },
  scowl: (c) => lips(c, [[-130, 262], [-74, 243], [0, 236], [72, 242], [128, 257]], 1.35, [0, 4, 1.2]),
  sad: (c) => lips(c, [[-80, 253], [-44, 242], [-2, 238], [40, 242], [78, 251]], 1, [0, -2, 0.85]),
  grin: (c) => { // an open smile: the upper teeth, a dark mouth, the tongue
    const up = thru([[-112, 214], [-56, 230], [0, 234], [58, 229], [116, 210]]), lo = thru([[-112, 214], [-66, 262], [0, 284], [68, 260], [116, 210]]);
    c.save(); c.beginPath(); poly(c, up); for (let i = 60; i >= 0; i--) c.lineTo(...lo(i / 60)); c.closePath(); c.fillStyle = '#4a1d1a'; c.fill(); c.clip();
    c.beginPath(); c.ellipse(2, 290, 52, 26, 0, 0, 7); c.fillStyle = '#b4645a'; c.fill(); ink(c, (u) => up(0.04 + 0.92 * u), prof([[0, 4], [0.5, 19], [1, 4]]), '#f1e7d6', 1); c.restore();
    ink(c, up, prof([[0, 2], [0.1, 10], [0.5, 8], [0.9, 10], [1, 2]]), rgba(T.lip, 0.95)); ink(c, lo, prof([[0, 1], [0.5, 7], [1, 1]]), rgba(T.lip, 0.85));
  },
  proud: (c) => lips(c, [[-78, 234], [-32, 242], [0, 237], [34, 241], [92, 222]], 1.05, [2, 0, 0.9]),
  bared: (c) => {
    const up = thru([[-100, 250], [-52, 227], [0, 224], [56, 223], [104, 242]]), lo = thru([[-100, 250], [-54, 264], [0, 262], [56, 262], [104, 242]]);
    c.beginPath(); poly(c, up); for (let i = 60; i >= 0; i--) c.lineTo(...lo(i / 60)); c.closePath(); c.fillStyle = '#f1e7d6'; c.fill();
    ink(c, thru([[-86, 250], [-44, 246], [0, 243], [46, 243], [90, 243]]), () => 4, rgba(T.lip, 0.55)); ink(c, up, prof([[0, 2], [0.1, 11], [0.5, 9], [0.9, 11], [1, 2]]), rgba(T.lip, 0.95)); ink(c, lo, prof([[0, 2], [0.5, 7], [1, 2]]), rgba(T.lip, 0.9));
  },
};

// a rounded start, full at a third, then one long taper
const browW = (w) => (u) => w * (u < 0.3 ? Math.sqrt(1 - (1 - Math.min(1, u / 0.07)) ** 2) * lerp(0.7, 1, ease(u / 0.3)) : Math.pow(1 - (u - 0.3) / 0.7, 0.8)) + 0.5;
function drawBrows(c, f, people) {
  const B = BROWS[f.brow], thick = (f.browW || 1) * (people.browW || 1), len = BROW.len * (f.browLen || 1);
  for (const s of [-1, 1]) {
    const lift = (f.browLift || 0) * (s > 0 ? 1 : 0), dy = BROW.y + (f.browY || 0) + (people.browY || 0) - lift;
    c.save(); c.translate(s * EYE.x, EYE.y + dy); c.scale(s, 1);
    const fn = thru(B.p.map(([q, y]) => [-len * 0.5 + q * len, y]));
    // one lock: rounded where it starts, full, then drawn out into a point like a lock of hair
    ink(c, fn, browW(B.w * thick), '#ffffff', 0, 90);
    c.globalCompositeOperation = 'source-atop';
    // its shaded lower edge, so it has the hair's dark-to-light
    ink(c, (u) => { const p = fn(0.03 + u * 0.9); return [p[0], p[1] + B.w * 0.5 * thick * (1 - u * 0.75)]; }, prof([[0, 1], [0.25, B.w * 0.36 * thick], [1, 0.5]]), 'rgba(0,0,0,.24)', -1, 60);
    c.restore();
  }
}

// --- Peoples ----------------------------------------------------------------------------------
const MARKS = {
  Dwarf(c) { // the beard, dyed like the brows: locks from the ears to the chin, and a moustache over the lip
    const F = '#ffffff', D = 'rgba(0,0,0,.30)', lock = (P, w, d = true) => { const fn = bez(...P); ink(c, fn, prof([[0, w * 0.5], [0.35, w], [1, 0.5]]), F, 0, 60); if (d) ink(c, (u) => { const p = fn(0.12 + 0.8 * u); return [p[0], p[1] + w * 0.16]; }, prof([[0, 0.5], [0.4, w * 0.16], [1, 0.5]]), D); };
    for (const s of [-1, 1]) {
      c.beginPath(); c.moveTo(s * 470, 20); c.bezierCurveTo(s * 400, 60, s * 380, 150, s * 296, 206); c.bezierCurveTo(s * 240, 246, s * 190, 262, s * 150, 286); c.bezierCurveTo(s * 110, 316, s * 50, 318, 0, 306); c.lineTo(0, 470); c.lineTo(s * 260, 470); c.bezierCurveTo(s * 400, 400, s * 460, 260, s * 474, 110); c.closePath(); c.fillStyle = F; c.fill();
      for (const [x0, y0, x1, y1, x2, y2, w] of [[418, 90, 400, 230, 300, 350, 10], [352, 180, 330, 290, 236, 400, 11], [270, 246, 250, 340, 170, 440, 11], [186, 290, 176, 370, 104, 462, 11], [96, 326, 92, 390, 44, 468, 10]]) ink(c, bez([s * x0, y0], [s * x1, y1 - 40], [s * x1, y1], [s * x2, y2]), prof([[0, 0.5], [0.45, w], [1, 0.5]]), D);
      lock([[s * 4, 186], [s * 60, 176], [s * 128, 204], [s * 206, 288]], 46);
      lock([[s * 2, 196], [s * 40, 192], [s * 92, 206], [s * 150, 250]], 30, false);
    }
    ink(c, bez([0, 322], [6, 370], [-6, 420], [0, 468]), prof([[0, 0.5], [0.5, 9], [1, 0.5]]), D);
  },
  Vampire(c) { // two fangs below the lip, and a bruise-violet shade under the eyes
    for (const s of [-1, 1]) {
      ink(c, bez([s * 96, 66], [s * 146, 98], [s * 210, 96], [s * 262, 52]), prof([[0, 0.5], [0.5, 24], [1, 0.5]]), 'rgba(104,70,110,.34)');
      c.beginPath(); c.moveTo(s * 30, 239); c.lineTo(s * 68, 239); c.quadraticCurveTo(s * 63, 274, s * 48, 297); c.quadraticCurveTo(s * 34, 272, s * 30, 239); c.fillStyle = '#ffffff'; c.fill(); c.beginPath(); c.moveTo(s * 67, 246); c.quadraticCurveTo(s * 62, 275, s * 48, 297); c.quadraticCurveTo(s * 35, 272, s * 31, 246); c.lineWidth = 6; c.lineCap = 'round'; c.lineJoin = 'round'; c.strokeStyle = 'rgba(48,16,22,.95)'; c.stroke();
    }
  },
  WoodElf(c) { // living lights: one arc of them on each cheek and three on the brow, joined by a fine stem
    const P = '#dcf4e8', light = (x, y, r) => { disc(c, x, y, r * 2.1, 'rgba(220,244,232,.16)'); disc(c, x, y, r, P); };
    for (const s of [-1, 1]) {
      const L = bez([s * 116, 128], [s * 196, 156], [s * 290, 120], [s * 322, 10]); ink(c, L, prof([[0, 1], [0.5, 5], [1, 1]]), 'rgba(220,244,232,.42)');
      for (const [u, r] of [[0.02, 6], [0.24, 9], [0.46, 13], [0.7, 10], [0.96, 7]]) light(...L(u), r);
    }
    for (const [x, y, r] of [[0, -222, 12], [-52, -206, 8], [52, -206, 8]]) light(x, y, r);
  },
  Tiefling(c) { // a brand: one long point under each eye, and one on the brow
    const M = 'rgba(38,14,16,.86)';
    for (const s of [-1, 1]) { c.beginPath(); c.moveTo(s * 150, 70); c.quadraticCurveTo(s * 178, 84, s * 206, 70); c.quadraticCurveTo(s * 184, 110, s * 180, 196); c.quadraticCurveTo(s * 172, 112, s * 150, 70); c.closePath(); c.fillStyle = M; c.fill(); }
    c.beginPath(); c.moveTo(0, -250); c.quadraticCurveTo(10, -190, 24, -176); c.quadraticCurveTo(8, -164, 0, -118); c.quadraticCurveTo(-8, -164, -24, -176); c.quadraticCurveTo(-10, -190, 0, -250); c.closePath(); c.fillStyle = M; c.fill();
  },
  Aesir(c) { // a made people: one seam mended with gold through the gilded eye, and a rune on the other cheek
    const G = '#d3a548', seam = (P, w = 9) => ink(c, thru(P), prof([[0, 1], [0.3, w], [0.7, w * 0.8], [1, 1]]), G, 0, 80);
    seam([[-232, -330], [-206, -240], [-224, -160], [-204, -96]], 11); seam([[-214, 74], [-238, 130], [-214, 200], [-236, 280], [-196, 370]], 11);
    seam([[-214, 200], [-168, 222], [-150, 262]], 6); seam([[-218, -196], [-268, -214], [-300, -260]], 6); seam([[-230, 262], [-280, 280], [-306, 330]], 6);
    const B = 'rgba(74,110,164,.95)', k = (P) => ink(c, bez(...P), prof([[0, 4], [0.5, 10], [1, 3]]), B);
    k([[232, 84], [230, 120], [232, 160], [230, 196]]); k([[232, 122], [250, 112], [262, 98], [276, 84]]); k([[232, 160], [250, 150], [262, 136], [276, 122]]);
  },
  Vanir(c) { // leaf veins growing in from the temples
    const G = 'rgba(122,142,58,.95)', v = (P, w) => ink(c, bez(...P), prof([[0, w], [0.6, w * 0.6], [1, 0.5]]), G);
    for (const s of [-1, 1]) {
      const q = (P) => P.map(([x, y]) => [s * x, y]);
      v(q([[420, 60], [370, 70], [320, 100], [236, 172]]), 13); v(q([[366, 78], [340, 60], [318, 50], [292, 48]]), 8); v(q([[316, 112], [310, 140], [300, 168], [276, 200]]), 8); v(q([[282, 136], [262, 126], [244, 120], [222, 122]]), 6);
      for (const [x, y, a] of [[292, 48, 3.0], [276, 200, 2.1], [222, 122, 3.0], [236, 172, 2.5]]) { c.save(); c.translate(s * x, y); c.scale(s, 1); c.rotate(a); c.beginPath(); c.moveTo(-4, 0); c.quadraticCurveTo(12, -13, 32, 0); c.quadraticCurveTo(12, 13, -4, 0); c.fillStyle = G; c.fill(); c.restore(); }
    }
  },
  Orc(c) { // a painted band across the eyes, brushed out to points
    ink(c, thru([[-330, 6], [-180, 16], [0, 26], [180, 14], [330, 0]]), prof([[0, 2], [0.12, 50], [0.32, 92], [0.5, 54], [0.68, 92], [0.88, 54], [1, 2]]), 'rgba(255,255,255,.92)', 0, 90); // white: the mark palette dyes it
    // the heavy underlip the tusks grow from
    ink(c, bez([-120, 262], [-60, 300], [60, 300], [120, 262]), prof([[0, 1], [0.5, 13], [1, 1]]), 'rgba(40,40,20,.3)');
  },
  HighElf(c) { // gilded corner lines and a mark on the brow, few and long
    const G = 'rgba(214,170,84,1)';
    for (const s of [-1, 1]) {
      ink(c, bez([s * 286, -8], [s * 318, -30], [s * 336, -70], [s * 330, -118]), prof([[0, 1], [0.35, 11], [1, 1]]), G);
      ink(c, bez([s * 280, 14], [s * 306, 20], [s * 326, 40], [s * 330, 70]), prof([[0, 1], [0.35, 8], [1, 1]]), G);
      c.beginPath(); c.moveTo(s * 178, 78); c.quadraticCurveTo(s * 190, 104, s * 178, 134); c.quadraticCurveTo(s * 166, 104, s * 178, 78); c.fillStyle = G; c.fill();
    }
  },
  Werewolf(c) { // dyed with the fur colour: loose tufts on the cheeks and brow, and a long broad muzzle
    const F = '#ffffff', D = 'rgba(0,0,0,.30)';
    // a patch of fur: smooth where the coat lies flat, uneven gathered points towards the face
    const patch = (P, back) => {
      c.beginPath(); c.moveTo(...P[0][0]);
      P.forEach(([root, tip], i) => { const next = P[i + 1] ? P[i + 1][0] : back[0], m = [(root[0] + tip[0]) / 2, (root[1] + tip[1]) / 2 - 14]; c.quadraticCurveTo(...m, ...tip); c.quadraticCurveTo((tip[0] + next[0]) / 2 + 10, (tip[1] + next[1]) / 2 + 12, ...next); });
      c.bezierCurveTo(...back[1], ...back[2], ...P[0][0]); c.closePath();
      const G = c.createLinearGradient(330, 0, 456, 0); G.addColorStop(0, F); G.addColorStop(1, 'rgba(255,255,255,0)'); c.fillStyle = G; c.fill(); // melts into the skin towards the side of the head
      for (const [root, tip] of P) ink(c, bez([tip[0] + 16, tip[1] - 1], [tip[0] + 40, tip[1] - 12], [root[0] - 14, root[1] + 26], [root[0] + 4, root[1] + 22]), prof([[0, 0.5], [0.4, 7], [1, 0.5]]), D);
    };
    for (const s of [-1, 1]) {
      c.save(); c.scale(s, 1);
      patch([[[440, -226], [352, -150]], [[402, -128], [318, -58]], [[392, -44], [352, 0]]], [[424, 16], [466, -30], [474, -170]]);
      patch([[[430, 44], [296, 92]], [[372, 122], [246, 190]], [[356, 206], [292, 244]], [[350, 260], [206, 344]], [[300, 350], [216, 398]]], [[250, 424], [420, 380], [476, 180]]);
      c.restore();
    }
    // muzzle: from a fork between the brows the bridge runs down, opens into two broad lip pads with
    // a point of fur at each jaw, and narrows to the chin
    const half = [[[30, -150], [58, -176], [74, -206]], [[70, -140], [56, -60], [64, 26]], [[76, 78], [140, 78], [186, 132]], [[214, 166], [222, 206], [246, 236]], [[222, 236], [208, 238], [196, 236]], [[204, 262], [206, 278], [214, 300]], [[190, 298], [166, 296], [146, 288]], [[128, 338], [72, 392], [0, 396]]];
    c.beginPath(); c.moveTo(0, -112); for (const q of half) c.bezierCurveTo(...q.flat()); c.lineTo(0, -112); c.closePath(); c.fillStyle = F; c.fill();
    c.save(); c.scale(-1, 1); c.beginPath(); c.moveTo(-1.5, -112); for (const q of half) c.bezierCurveTo(...q.flat()); c.lineTo(-1.5, 386); c.closePath(); c.fill(); c.restore();
    // loose strokes along the edge of the bridge and the cheeks, so the coat thins out into the skin
    const strands = [[62, -128, 26, -30, 7], [60, -84, 24, -22, 6], [58, -36, 22, -8, 6], [66, 34, 40, 6, 8], [84, 66, 52, 10, 9], [112, 78, 60, 14, 10], [140, 92, 66, 20, 11], [164, 112, 72, 30, 11], [186, 134, 74, 42, 12], [204, 160, 70, 50, 11], [220, 188, 62, 56, 11], [234, 214, 52, 60, 10], [214, 250, 44, 54, 10], [196, 282, 40, 44, 9]];
    for (const s of [-1, 1]) strands.forEach(([x, y, dx, dy, w], i) => {
      const k = i % 2 ? 0.72 : 1, L = (u) => [s * (x - dx * 0.25 + dx * 1.25 * k * u), y - dy * 0.25 + dy * 1.25 * k * u + Math.sin(u * Math.PI) * 6];
      ink(c, L, prof([[0, w], [0.35, w * 0.8], [1, 0.5]]), F);
    });
    // the bridge's shaded sides give the muzzle its length
    for (const s of [-1, 1]) ink(c, bez([s * 34, -66], [s * 48, -10], [s * 52, 40], [s * 88, 92]), prof([[0, 0.5], [0.6, 13], [1, 0.5]]), D);
  },
};
const GROWL = { firm: true, bared: true, straight: true, smirk: true, scowl: true }, GRIN = { smile: true, grin: true, wide: true };
// peoples whose face replaces the shared nose and mouth
const OWN = {
  Werewolf(c, f) {
    const N = '#1d1414', W = '#efe4cf';
    // nose: broad and heavy, with its nostrils cut in at the sides
    c.beginPath(); c.moveTo(0, 78); c.bezierCurveTo(44, 74, 88, 88, 84, 122); c.bezierCurveTo(80, 150, 46, 150, 26, 172); c.quadraticCurveTo(0, 190, -26, 172); c.bezierCurveTo(-46, 150, -80, 150, -84, 122); c.bezierCurveTo(-88, 88, -44, 74, 0, 78); c.closePath(); c.fillStyle = N; c.fill();
    ink(c, bez([-50, 98], [-24, 86], [12, 86], [38, 94]), prof([[0, 0.5], [0.5, 13], [1, 0.5]]), 'rgba(255,240,226,.34)');
    for (const s of [-1, 1]) ink(c, bez([s * 70, 128], [s * 56, 142], [s * 40, 138], [s * 34, 124]), prof([[0, 0.5], [0.5, 8], [1, 0.5]]), 'rgba(255,240,226,.20)');
    ink(c, bez([0, 176], [0, 196], [1, 210], [0, 228]), () => 10, N);
    // the lip line, longer and higher on one side, with the teeth behind it
    // three tempers: a growl, a calm line and a grin, taken from the rolled face's own mouth
    const mood = GRIN[f.mouth] ? 'grin' : GROWL[f.mouth] ? 'growl' : 'calm';
    const jaw = (s) => mood === 'growl' ? bez([0, 224], [s * 40, 258], [s * 118, 226], [s * 172, s > 0 ? 252 : 268]) : mood === 'grin' ? bez([0, 226], [s * 40, 268], [s * 112, 262], [s * 170, s > 0 ? 188 : 204]) : bez([0, 226], [s * 40, 256], [s * 104, 250], [s * 158, s > 0 ? 232 : 236]);
    const fang = (s, u, w, l, lean) => { const [x, y] = jaw(s)(u); c.beginPath(); c.moveTo(x - w, y); c.quadraticCurveTo(x - w * 0.7 + lean * 0.3, y + l * 0.6, x + lean, y + l); c.quadraticCurveTo(x + w * 0.9, y + l * 0.45, x + w, y); c.closePath(); c.fillStyle = W; c.fill(); c.lineWidth = 3; c.strokeStyle = rgba(N, 0.55); c.stroke(); };
    if (mood !== 'calm') { fang(1, 0.6, 16, 56, 4); fang(1, 0.78, 9, 24, 2); }
    fang(-1, 0.57, 14, 42, -3);
    for (const s of [-1, 1]) ink(c, jaw(s), prof([[0, 9], [0.5, 11], [0.9, 14], [1, 1]]), N);
    // whisker spots and the shadow under the jaw
    for (const s of [-1, 1]) for (const [x, y] of [[104, 166], [134, 182], [112, 202]]) disc(c, s * x, y, 5.5, rgba(N, 0.5));
    ink(c, bez([-60, 326], [-24, 340], [24, 340], [58, 324]), prof([[0, 0.5], [0.5, 12], [1, 0.5]]), rgba(N, 0.42));
  },
};
// pupil: the eyes of the people; heavy: thicker, lower brows; noWing: beast and orc eyes wear plain lashes only.
export const PEOPLE = {
  Human: {}, Dwarf: { heavy: true }, Vampire: { pupil: 'slit' }, HighElf: {}, WoodElf: { pupil: 'glow' }, Tiefling: { pupil: 'none' },
  Orc: { heavy: true, noWing: true }, Werewolf: { heavy: true, noWing: true }, Aesir: { pupil: 'rune' }, Vanir: { pupil: 'goat' },
};
const HEAVY = { browW: 1.5, browY: 9 };

// --- Rolled faces -----------------------------------------------------------------------------
// No two faces of a grade share both eye shape and mouth; about a third wear the winged lash.
const BIG = { w: 184, tilt: 5, up: [[0.18, -48], [0.5, -69], [0.82, -48]], low: [[0.26, 30], [0.6, 42], [0.86, 24]] };
export const FACES = {
  // Common
  Steady: { eye: 'almond', brow: 'straight', mouth: 'straight', nose: 'tip', eyeFix: { up: [[0.2, -35], [0.52, -49], [0.82, -33]] } },
  Keen: { eye: 'sharp', brow: 'angled', mouth: 'smirk', nose: 'side', browY: 14, lashType: 'wing', wing: 1.35, lash: 1.1 },
  Hooded: { eye: 'hooded', brow: 'arched', mouth: 'crooked', nose: 'side', browY: 5, lashType: 'wing', wing: 1.4, lash: 1.15, eyeFix: { up: [[0.18, -18], [0.5, -21], [0.84, -15]] } },
  Bright: { eye: 'round', brow: 'arched', mouth: 'grin', nose: 'tip', browY: -20, browW: 1.05, lashType: 'soft', lash: 1.1 },
  Stern: { eye: 'narrow', brow: 'heavy', mouth: 'scowl', nose: 'broad', browY: 8, frown: 1 },
  Sly: { eye: 'narrow', brow: 'arched', mouth: 'smirk', nose: 'tip', browY: 4, browLift: 26, lashType: 'soft', lash: 1.2, glance: 10 },
  Weary: { eye: 'droop', brow: 'worried', mouth: 'sad', nose: 'broad', browY: 4, bags: 1.4, eyeFix: { up: [[0.2, -34], [0.46, -42], [0.8, -24]] } },
  Proud: { eye: 'sharp', brow: 'arched', mouth: 'wide', nose: 'side', browY: -24, lashType: 'wing', wing: 1.2, eyeFix: { tilt: 14, up: [[0.2, -28], [0.5, -40], [0.82, -31]] } },
  Wary: { eye: 'almond', brow: 'worried', mouth: 'open', nose: 'tip', browY: -8, glance: 17, lashType: 'soft', lash: 1.15 },
  Grim: { eye: 'hooded', brow: 'heavy', mouth: 'straight', nose: 'side', browY: 14, bags: 2, frown: 0.8 },
  Gentle: { eye: 'round', brow: 'soft', mouth: 'smile', nose: 'tip', browY: -1, browW: 1.12, lashType: 'soft', lash: 1.1 },
  // Fine
  Glare: { eye: 'sharp', brow: 'heavy', mouth: 'firm', nose: 'side', browY: 13, special: 'glare', frown: 1, eyeFix: { R: 38 } },
  Sleepless: { eye: 'droop', brow: 'straight', mouth: 'straight', nose: 'broad', browY: 2, special: 'dull', bags: 3, eyeFix: { up: [[0.2, -28], [0.46, -34], [0.8, -20]] } },
  Mismatched: { eye: 'almond', brow: 'soft', mouth: 'crooked', nose: 'side', special: 'mismatch', lashType: 'soft', lash: 1.15 },
  Scarred: { eye: 'narrow', brow: 'angled', mouth: 'crooked', nose: 'broad', browY: 10, special: 'scar', eyeFix: { up: [[0.2, -30], [0.52, -40], [0.82, -31]] } },
  Squint: { eye: 'round', brow: 'soft', mouth: 'smile', nose: 'tip', browY: -14, special: 'shut' },
  Teary: { eye: 'round', brow: 'worried', mouth: 'open', nose: 'tip', browY: -10, special: 'teary', lashType: 'soft', lash: 1.1 },
  // Superior
  Starstruck: { eye: 'round', brow: 'soft', mouth: 'open', nose: 'tip', browY: -24, special: 'star', lashType: 'soft', lash: 1.1, eyeFix: { ...BIG, R: 57 } },
  Pinpoint: { eye: 'round', brow: 'angled', mouth: 'wide', nose: 'side', browY: -2, special: 'pinpoint', eyeFix: { R: 21 } },
  Spiral: { eye: 'droop', brow: 'arched', mouth: 'crooked', nose: 'tip', browY: -12, special: 'spiral', eyeFix: { R: 56 } },
  Hollow: { eye: 'almond', brow: 'heavy', mouth: 'firm', nose: 'side', browY: 1, special: 'hollow', bags: 1, lash: 0.9 },
  Cross: { eye: 'sharp', brow: 'straight', mouth: 'smirk', nose: 'side', browY: 4, special: 'cross', lashType: 'wing', wing: 1.3, eyeFix: { R: 46, up: [[0.2, -36], [0.5, -54], [0.8, -44]] } },
  Ghost: { eye: 'hooded', brow: 'soft', mouth: 'calm', nose: 'side', browY: 4, special: 'ghost', lashType: 'soft' },
  // Masterwork
  Fierce: { eye: 'sharp', brow: 'heavy', mouth: 'bared', nose: 'broad', browY: 3, frown: 1.3, special: 'fierce', lashType: 'wing', wing: 1.5, lash: 1.25 },
  Eclipse: { eye: 'almond', brow: 'heavy', mouth: 'proud', nose: 'side', browY: 4, special: 'eclipse', lashType: 'wing', wing: 1.3, eyeFix: { R: 50 } },
  Lotus: { eye: 'round', brow: 'arched', mouth: 'calm', nose: 'tip', browY: -20, special: 'lotus', lashType: 'wing', wing: 1.1, eyeFix: { R: 56 } },
  // Mythic
  Crowned: { eye: 'hooded', brow: 'arched', mouth: 'wide', nose: 'side', browY: 2, browLift: 6, special: 'crown', lashType: 'wing', wing: 1.3, lash: 1.1, eyeFix: { R: 50, up: [[0.18, -34], [0.5, -46], [0.84, -34]] } },
  Voidstar: { eye: 'sharp', brow: 'angled', mouth: 'straight', nose: 'side', browY: 6, special: 'voidstar', lashType: 'wing', wing: 1.5, lash: 1.1, eyeFix: { up: [[0.2, -36], [0.5, -54], [0.8, -44]] } },
};
export const GRADES = { Common: ['Steady', 'Keen', 'Hooded', 'Bright', 'Stern', 'Sly', 'Weary', 'Proud', 'Wary', 'Grim', 'Gentle'], Fine: ['Glare', 'Sleepless', 'Mismatched', 'Scarred', 'Squint', 'Teary'], Superior: ['Starstruck', 'Pinpoint', 'Spiral', 'Hollow', 'Cross', 'Ghost'], Masterwork: ['Fierce', 'Eclipse', 'Lotus'], Mythic: ['Crowned', 'Voidstar'] };

// --- Extras: picked freely, up to two, dyed (drawn light) ---------------------------------------
const PAINT = '#f2f2f2';
const healed = (c, P, w) => { const L = bez(...P); ink(c, L, prof([[0, 0.5], [0.5, w * 1.9], [1, 0.5]]), 'rgba(120,78,66,.6)'); ink(c, L, prof([[0, 0.5], [0.5, w], [1, 0.5]]), 'rgba(255,232,216,.95)'); }; // an old scar: pale and closed
const ring = (c, x, y, r, a0, a1, w) => { ink(c, (u) => { const a = lerp(a0, a1, u); return [x + Math.cos(a) * r, y + Math.sin(a) * r]; }, () => w + 5, 'rgba(30,20,18,.75)', 0, 40); ink(c, (u) => { const a = lerp(a0 + 0.08, a1 - 0.08, u); return [x + Math.cos(a) * r, y + Math.sin(a) * r]; }, () => w, '#f4f4f4', 0, 40); };
export const EXTRAS = {
  Freckles(c) { for (const s of [-1, 1]) for (const [x, y, r] of [[92, 104, 5.5], [126, 88, 6.5], [160, 106, 7], [196, 90, 6], [230, 104, 5], [112, 130, 5], [148, 138, 5.5], [184, 130, 5]]) disc(c, s * x + (s > 0 ? 6 : 0), y + (s > 0 ? 4 : 0), r, 'rgba(176,122,92,.72)'); disc(c, -26, 92, 5, 'rgba(176,122,92,.72)'); disc(c, 34, 98, 5, 'rgba(176,122,92,.72)'); },
  CheekScar(c) { healed(c, [[196, 84], [240, 130], [262, 190], [244, 262]], 11); },
  LipScar(c) { healed(c, [[-66, 186], [-52, 220], [-50, 256], [-64, 296]], 10); },
  NoseScar(c) { healed(c, [[-108, 74], [-40, 88], [40, 100], [116, 118]], 11); },
  Bandage(c) { // a strip of linen wound over the nose, its loose end hanging at one cheek
    const E = 'rgba(92,68,48,.7)', top = bez([-226, 78], [-110, 96], [110, 92], [236, 60]), low = bez([-222, 124], [-110, 144], [110, 140], [232, 108]);
    const tail = () => { c.beginPath(); c.moveTo(176, 118); c.quadraticCurveTo(196, 150, 186, 196); c.lineTo(200, 186); c.lineTo(218, 200); c.quadraticCurveTo(232, 150, 214, 110); c.closePath(); };
    tail(); c.fillStyle = '#dccbae'; c.fill(); c.lineWidth = 4; c.lineJoin = 'round'; c.strokeStyle = E; c.stroke();
    c.beginPath(); poly(c, top); for (let i = 60; i >= 0; i--) c.lineTo(...low(i / 60)); c.closePath(); c.fillStyle = '#efe4cf'; c.fill(); c.stroke();
    ink(c, bez([-206, 108], [-90, 112], [30, 128], [150, 96]), prof([[0, 0.5], [0.5, 5], [1, 0.5]]), 'rgba(92,68,48,.5)'); ink(c, bez([-120, 96], [-20, 108], [110, 106], [214, 74]), prof([[0, 0.5], [0.5, 4], [1, 0.5]]), 'rgba(92,68,48,.4)');
  },
  EyeStripes(c) { for (const s of [-1, 1]) for (const x of [150, 200]) ink(c, bez([s * x, 74], [s * (x + 2), 110], [s * (x - 2), 150], [s * (x - 8), 196]), prof([[0, 9], [0.3, 15], [1, 0.5]]), PAINT); },
  WarPaint(c) { // broad, blunt strokes of a flat brush: two on each cheek and one on the brow
    const brush = (P, w) => ink(c, bez(...P), prof([[0, w * 0.82], [0.06, w], [0.9, w * 0.94], [1, w * 0.7]]), PAINT, 0, 40);
    for (const s of [-1, 1]) { brush([[s * 128, 112], [s * 180, 106], [s * 230, 98], [s * 282, 84]], 34); brush([[s * 146, 166], [s * 190, 160], [s * 230, 152], [s * 268, 140]], 34); }
    brush([[0, -250], [0, -210], [0, -180], [0, -142]], 42);
  },
  Tear(c) { const x = -164, y = 86; c.beginPath(); c.moveTo(x, y); c.quadraticCurveTo(x + 24, y + 38, x, y + 54); c.quadraticCurveTo(x - 24, y + 38, x, y); c.fillStyle = PAINT; c.fill(); },
  Runes(c) { // three cuneiform signs: a wedge head drawn out into a stroke
    const wedge = (x, y, a, l) => { c.save(); c.translate(x, y); c.rotate(a); c.beginPath(); c.moveTo(-6, -17); c.quadraticCurveTo(6, 0, -6, 17); c.quadraticCurveTo(14, 7, l, 0); c.quadraticCurveTo(14, -7, -6, -17); c.closePath(); c.fillStyle = PAINT; c.fill(); c.restore(); }, D = Math.PI / 2;
    wedge(226, 112, D, 62); wedge(260, 112, D, 62); wedge(216, 192, 0, 66); wedge(306, 112, D, 104); wedge(326, 142, 0.5, 40);
  },
  NoseRing(c) { ring(c, 0, 176, 17, -0.5, Math.PI + 0.5, 7); },
  BrowRings(c) { for (const [x, y] of [[236, -94], [262, -84]]) ring(c, x, y, 13, -1.9, 1.9, 6); },
  Mole(c) { disc(c, -118, 196, 9, 'rgba(88,56,46,.95)'); },
};
/** The extras painted in white, so a dye shows its true colour; the others bring their own colours. */
export const DYED_EXTRAS = ['EyeStripes', 'WarPaint', 'Tear', 'Runes'];
export function drawExtra(c, id) { T = TONES.fair; c.save(); c.translate(S / 2, S / 2); c.scale(FACE_SCALE, FACE_SCALE); EXTRAS[id](c); c.restore(); }

const FACE_SCALE = 1.07;
export const LAYERS = ['Marks', 'Brows', 'Iris', 'Face'];
export function drawLayer(c, L, faceId, peopleId, tone = 'fair') {
  const pp = PEOPLE[peopleId], f = { ...FACES[faceId], own: OWN[peopleId] }, pupil = pp.pupil || 'round';
  if (pp.noWing) Object.assign(f, { lashType: 'plain', lash: 1.1 });
  c.save(); c.translate(S / 2, S / 2); c.scale(FACE_SCALE, FACE_SCALE);
  if (L === 'Marks' && MARKS[peopleId]) MARKS[peopleId](c, f);
  if (L === 'Brows') drawBrows(c, f, pp.heavy ? HEAVY : {});
  if (L === 'Iris') drawIris(c, f, pupil);
  if (L === 'Face') drawFace(c, f, pupil, tone);
  c.restore();
}
function dyed(c, col, draw) {
  const m = new OffscreenCanvas(S, S); draw(m.getContext('2d'));
  if (!col) return c.drawImage(m, 0, 0);
  const t = new OffscreenCanvas(S, S), y = t.getContext('2d'); y.drawImage(m, 0, 0); y.globalCompositeOperation = 'multiply'; y.fillStyle = col; y.fillRect(0, 0, S, S); y.globalCompositeOperation = 'destination-in'; y.drawImage(m, 0, 0); c.drawImage(t, 0, 0);
}
// all layers with their dyes, as the game stacks them; extras: [[id, colour]]
export function drawAll(c, faceId, peopleId, dye, tone, extras = []) {
  for (const L of LAYERS) dyed(c, dye[L], (x) => drawLayer(x, L, faceId, peopleId, tone));
  for (const [id, col] of extras) dyed(c, col, (x) => drawExtra(x, id));
}

// --- For the game ------------------------------------------------------------------------------
// Roll weight of each grade, split evenly between its faces.
export const GRADE_WEIGHTS = { Common: 58, Fine: 25, Superior: 11, Masterwork: 5, Mythic: 1 };
export const EXTRA_NAMES = { Freckles: 'Freckles', CheekScar: 'Cheek scar', LipScar: 'Lip scar', NoseScar: 'Nose scar', Bandage: 'Bandage', EyeStripes: 'Eye stripes', WarPaint: 'War paint', Tear: 'Tear tattoo', Runes: 'Cheek runes', NoseRing: 'Nose ring', BrowRings: 'Brow rings', Mole: 'Beauty mark' };
export const EXTRA_COLORS = [
  { name: 'Natural', color: '#ffffff' }, { name: 'Ink', color: '#3a3438' }, { name: 'Ochre', color: '#b0563a' },
  { name: 'Woad', color: '#4a6a9a' }, { name: 'Ash', color: '#d8d4cc' }, { name: 'Gold', color: '#d0a850' },
];
// Faces whose eyes glow: the eye colour is lifted to full strength, so dark eyes do not hide the drawing.
const LIT = ['fierce', 'starstruck', 'spiral', 'hollow', 'cross', 'eclipse', 'lotus', 'voidstar'];
export const FACE_STYLES = Object.entries(GRADES).flatMap(([grade, ids]) => ids.map((id) => ({
  id, name: id, grade, ownEyes: FACES[id].special ? true : undefined, noIris: NO_IRIS[FACES[id].special] || undefined, lit: LIT.includes(id.toLowerCase()) || undefined,
})));
export const hasMarks = (people) => !!MARKS[people];
// Which picture of a face a people uses. Faces with eyes of their own replace the people's eyes.
export const irisName = (people, ownEyes) => (ownEyes ? 'Iris_own' : `Iris_${PEOPLE[people].pupil || 'round'}`);
export const browName = (people) => (PEOPLE[people].heavy ? 'BrowsHeavy' : 'Brows');
export const faceName = (people, ownEyes) => {
  const P = PEOPLE[people];
  if (OWN[people]) return `Face_${people}`;
  if (P.noWing) return 'Face_plain';
  if (!ownEyes && (P.pupil === 'glow' || P.pupil === 'none')) return 'Face_solid';
  if (!ownEyes && P.pupil === 'rune') return 'Face_rune';
  return 'Face';
};
