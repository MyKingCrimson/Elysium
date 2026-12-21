// Elysium race faces, second look (Dec 21 2026): drawn in the same smooth, curved, tapered
// lines as the modelled hair. Square canvas = the head's Front decal; origin at its centre.
// Four images per head (Marks, Brows, Iris, Face) plus up to two extras.
export const S = 1024;
const INK = '#21130f';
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
  heavy: { p: [[0, 20], [0.3, 13], [0.68, 0], [1, 14]], w: 42 },
};
const EYE = { x: 178, y: 14 };
const BROW = { y: -104, len: 196 };

function eyeCurves(e, wing = 1) {
  const x0 = -e.w / 2, X = ([s, y]) => [x0 + s * e.w, y - e.tilt * s];
  const inn = [x0, 12], out = [e.w / 2, -e.tilt];
  return { inn, out, up: thru([inn, ...e.up.map(X), out]), low: thru([inn, ...e.low.map(X), out]), tip: [out[0] + 36 * wing, out[1] - 22 * wing] };
}
// The upper lash: one shape. Its lower edge is the lid; its upper edge swells towards the outer
// corner, then both run out together into the drawn point.
function lash(c, g, k) {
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
  c.fillStyle = '#141010';
  if (pupil === 'round') disc(c, x, y, R * 0.42, '#141010');
  if (pupil === 'slit') { c.beginPath(); c.moveTo(x, y - R * 0.86); c.quadraticCurveTo(x + R * 0.34, y, x, y + R * 0.86); c.quadraticCurveTo(x - R * 0.34, y, x, y - R * 0.86); c.fill(); }
}
function special(c, x, y, R, kind) {
  if (kind === 'hollow') disc(c, x, y, R, '#ffffff'); // seen through the ring cut out of the black
}
function crownIris(c, x, y, R) { // gold sun, its own colour
  disc(c, x, y, R, '#5a3208'); disc(c, x, y, R - 6, '#c98a1c');
  c.save(); c.beginPath(); c.arc(x, y, R - 6, 0, 7); c.clip();
  c.beginPath(); c.ellipse(x, y + R, R, R * 0.8, 0, 0, 7); c.fillStyle = '#ffd45e'; c.fill();
  c.beginPath(); for (let k = 0; k < 16; k++) { const a = k / 16 * Math.PI * 2 - Math.PI / 2, r = R * (k % 2 ? 0.5 : 0.8); c.lineTo(x + Math.cos(a) * r, y + Math.sin(a) * r); } c.closePath(); c.fillStyle = '#ffe28a'; c.fill();
  c.fillStyle = 'rgba(70,34,6,.45)'; c.fillRect(x - R, y - R, 2 * R, R * 0.8); c.restore(); disc(c, x, y, R * 0.36, '#2a1606');
}

function drawIris(c, f, pupil) {
  const e = { ...EYES[f.eye], ...f.eyeFix };
  if (f.special === 'crown') return;
  for (const s of [-1, 1]) place(c, s, () => {
    const g = eyeCurves(e), [x, y] = irisAt(e, s, f);
    c.save(); opening(c, g); c.clip();
    if (f.special) special(c, x, y, e.R, f.special); else iris(c, x, y, e.R, pupil, s);
    c.restore();
  });
}

// Everything undyed: whites, lids, lashes, the light in the eye, nose, mouth, one accent.
function drawFace(c, f, pupil) {
  const e = { ...EYES[f.eye], ...f.eyeFix }, k = f.lash ?? 1;
  for (const s of [-1, 1]) {
    place(c, s, () => {
      const g = eyeCurves(e, f.wing), [x, y] = irisAt(e, s, f), R = e.R;
      // the lid: one pale flat plane over the lashes, which keeps the eye readable on dark skin
      const cr = (e.crease ?? 1), crease = thru([[g.inn[0] + 14, -16 - 12 * cr], ...e.up.map(([q, yy]) => [g.inn[0] + q * e.w, yy - 15 - 9 * cr - e.tilt * q]), [g.out[0] + 6, -e.tilt - 24 - 6 * cr]]);
      c.beginPath(); c.moveTo(...g.inn); poly(c, crease); for (let i = 60; i >= 0; i--) c.lineTo(...g.up(i / 60)); c.closePath(); c.fillStyle = 'rgba(255,214,184,.11)'; c.fill();
      // whites, with a hole for the dyed iris below
      c.save(); opening(c, g); c.clip();
      const holed = !f.special;
      c.beginPath(); c.rect(-200, -200, 400, 400); if (holed) { c.moveTo(x + R - 2, y); c.arc(x, y, R - 2, 0, Math.PI * 2, true); }
      c.fillStyle = f.special === 'hollow' ? '#100b0d' : '#f4ece0';
      c.fill();
      if (f.special === 'hollow') { // the dyed ring shines through the black
        c.globalCompositeOperation = 'destination-out';
        c.beginPath(); c.arc(x, y, R * 0.6, 0, 7); c.lineWidth = 24; c.strokeStyle = 'rgba(0,0,0,.35)'; c.stroke(); c.lineWidth = 11; c.strokeStyle = '#000'; c.stroke(); disc(c, x, y, R * 0.14, '#000');
        c.globalCompositeOperation = 'source-over';
      }
      if (f.special === 'crown') crownIris(c, x, y, R);
      // the lid's flat shadow over the top of the eye
      if (f.special !== 'hollow') ink(c, g.up, prof([[0, 6], [0.5, 19], [1, 12]]), 'rgba(58,32,40,.34)', 1);
      c.restore();
      // upper lash: one thick curve, heaviest at the outer corner, drawn out into a point
      lash(c, g, k);
      ink(c, (u) => { const p = g.low(0.04 + u * 0.94); return p; }, prof([[0, 2], [0.5, 4], [1, 4]]), rgba(INK, 0.34));
      if (f.lashes) for (const [u, a, l] of [[0.66, 0.75, 20], [0.8, 0.55, 25]]) { const [px, py] = g.up(u); ink(c, bez([px, py - 12], [px + l * a * 0.4, py - 18], [px + l * a, py - 14 - l * 0.6], [px + l * a * 1.5, py - 14 - l]), (q) => 9 * (1 - q), INK); }
      // crease: one short light stroke
      ink(c, (u) => crease(0.24 + 0.62 * u), prof([[0, 0.5], [0.5, 5.5], [1, 0.5]]), rgba(INK, 0.4));
      // lower line: short and light, under the outer half
      ink(c, (u) => { const p = g.low(0.5 + 0.48 * u); return [p[0], p[1] + 2]; }, prof([[0, 0.5], [0.6, 6], [1, 4]]), rgba(INK, 0.62), 1);
      if (f.bags) ink(c, (u) => { const p = g.low(0.16 + 0.5 * u); return [p[0], p[1] + 20]; }, prof([[0, 0.5], [0.5, 5], [1, 0.5]]), rgba(INK, 0.32));
    });
    // the light sits on the same side in both eyes
    const e2 = irisAt(e, s, f), hx = s * EYE.x + s * e2[0], hy = EYE.y + e2[1], R = e.R;
    if (f.special !== 'hollow') {
      c.save(); c.translate(s * EYE.x, EYE.y); c.scale(s, 1); opening(c, eyeCurves(e)); c.scale(s, 1); c.translate(-s * EYE.x, -EYE.y); c.clip();
      c.beginPath(); c.ellipse(hx - R * 0.36, hy - R * 0.2, R * 0.25, R * 0.2, -0.6, 0, 7); c.fillStyle = '#fffaf2'; c.fill();
      disc(c, hx + R * 0.4, hy + R * 0.44, R * 0.09, 'rgba(255,250,242,.85)');
      c.restore();
    }
  }
  if (f.own) f.own(c, f);
  else { // nose and mouth, a little larger than sketched
    c.save(); c.translate(0, 145); c.scale(1.22, 1.22); c.translate(0, -145); NOSES[f.nose || 'tip'](c); c.restore();
    c.save(); c.translate(0, 240); c.scale(1.16, 1.2); c.translate(0, -240); MOUTHS[f.mouth || 'calm'](c); c.restore();
  }
  if (f.frown) for (const s of [-1, 1]) ink(c, bez([s * 20, -118], [s * 13, -100], [s * 12, -84], [s * 18, -68]), prof([[0, 0.5], [0.5, 6.5 * f.frown], [1, 0.5]]), rgba(INK, 0.38));
}

const soft = (a) => rgba('#34150f', a);
const PALE = 'rgba(255,214,184,.11)'; // the light beside a line: only shows on dark skin, where the ink alone would be lost
const NOSES = {
  tip: (c) => { ink(c, bez([-20, 132], [-8, 142], [12, 142], [22, 129]), prof([[0, 0.5], [0.5, 9], [1, 0.5]]), PALE); ink(c, bez([-24, 145], [-10, 154], [12, 155], [27, 141]), prof([[0, 0.5], [0.6, 9], [1, 1]]), soft(0.58)); },
  side: (c) => { ink(c, bez([8, 78], [10, 108], [20, 122], [14, 140]), prof([[0, 0.5], [0.7, 9], [1, 1]]), PALE); ink(c, bez([17, 82], [21, 110], [34, 126], [27, 142]), prof([[0, 0.5], [0.7, 7], [1, 3]]), soft(0.54)); ink(c, bez([-14, 150], [-4, 157], [12, 156], [26, 143]), prof([[0, 0.5], [0.6, 7.5], [1, 2]]), soft(0.56)); },
  broad: (c) => { ink(c, bez([-20, 134], [-8, 144], [10, 144], [22, 134]), prof([[0, 0.5], [0.5, 11], [1, 0.5]]), PALE); ink(c, bez([-14, 150], [-6, 158], [8, 158], [15, 150]), prof([[0, 1], [0.5, 9], [1, 1]]), soft(0.48)); for (const s of [-1, 1]) ink(c, bez([s * 34, 122], [s * 47, 130], [s * 47, 146], [s * 31, 150]), prof([[0, 0.5], [0.5, 8], [1, 1.5]]), soft(0.56)); },
};
// the line of the lips, its corners a little heavier, and the short shadow below the lip
const lips = (c, P, w = 1, under = [0, 0, 1]) => {
  const fn = thru(P);
  ink(c, fn, (u) => w * Math.sqrt(1 - (1 - Math.min(1, Math.min(u, 1 - u) / 0.2)) ** 2) * (8 + 3 * Math.cos(u * Math.PI * 4)), rgba('#3a1410', 0.9), 0, 90);
  const [ux, uy, ul] = under; ink(c, bez([-38 * ul + ux, 263 + uy], [-16 * ul + ux, 271 + uy], [18 * ul + ux, 271 + uy], [38 * ul + ux, 262 + uy]), prof([[0, 0.5], [0.5, 12], [1, 0.5]]), PALE); ink(c, bez([-42 * ul + ux, 277 + uy], [-18 * ul + ux, 285 + uy], [20 * ul + ux, 285 + uy], [42 * ul + ux, 276 + uy]), prof([[0, 0.5], [0.5, 8], [1, 0.5]]), soft(0.3));
};
const MOUTHS = {
  calm: (c) => lips(c, [[-92, 236], [-46, 243], [-6, 240], [36, 243], [94, 232]]),
  smile: (c) => lips(c, [[-102, 218], [-56, 241], [-2, 250], [54, 241], [108, 214]], 1, [2, 8, 1]),
  smirk: (c) => lips(c, [[-84, 243], [-38, 247], [10, 244], [62, 230], [110, 202]], 1.05, [2, 4, 0.9]),
  firm: (c) => lips(c, [[-98, 254], [-54, 240], [0, 235], [48, 239], [92, 250]], 1.15, [0, 0, 0.95]),
  proud: (c) => lips(c, [[-78, 234], [-32, 242], [0, 237], [34, 241], [92, 222]], 1.05, [2, 0, 0.9]),
  bared: (c) => {
    const up = thru([[-92, 232], [-46, 226], [0, 230], [48, 224], [96, 226]]), lo = thru([[-92, 232], [-48, 256], [0, 260], [50, 254], [96, 226]]);
    c.beginPath(); poly(c, up); for (let i = 60; i >= 0; i--) c.lineTo(...lo(i / 60)); c.closePath(); c.fillStyle = '#f1e7d6'; c.fill();
    ink(c, thru([[-78, 239], [0, 244], [82, 236]]), () => 4, rgba('#3a1410', 0.55)); ink(c, up, prof([[0, 2], [0.1, 11], [0.5, 9], [0.9, 11], [1, 2]]), rgba('#3a1410', 0.95)); ink(c, lo, prof([[0, 2], [0.5, 7], [1, 2]]), rgba('#3a1410', 0.9));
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
  Orc(c) { // a painted band across the eyes, brushed out to points
    ink(c, thru([[-330, 6], [-180, 16], [0, 26], [180, 14], [330, 0]]), prof([[0, 2], [0.12, 50], [0.32, 92], [0.5, 54], [0.68, 92], [0.88, 54], [1, 2]]), 'rgba(132,50,40,.92)', 0, 90);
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
  Werewolf(c) { // dyed with the fur colour: cheek ruffs in locks, a mask, and a real muzzle
    const F = '#ffffff', D = 'rgba(0,0,0,.34)';
    for (const s of [-1, 1]) {
      c.save(); c.scale(s, 1);
      const L = [[430, -250, 330, -168], [450, -150, 310, -62], [460, -40, 300, 52], [460, 70, 282, 160], [450, 170, 262, 262], [420, 262, 224, 352], [360, 345, 170, 420], [280, 420, 90, 470]];
      c.beginPath(); c.moveTo(452, -330); c.quadraticCurveTo(420, -240, 400, -210);
      for (const [x, y, tx, ty] of L) { c.quadraticCurveTo(x - 60, y + 10, tx, ty); c.quadraticCurveTo(tx + 46, ty + 4, tx + 66, ty + 6); }
      c.bezierCurveTo(300, 470, 474, 330, 474, 90); c.bezierCurveTo(478, -80, 462, -200, 452, -330); c.closePath(); c.fillStyle = F; c.fill();
      for (const [x, y, tx, ty] of L.slice(0, 7)) ink(c, bez([tx + 66, ty + 6], [tx + 100, ty], [x + 8, y + 76], [x + 40, y + 40]), prof([[0, 1], [0.4, 9], [1, 1]]), D);
      c.restore();
    }
    // muzzle: a pale wedge from between the eyes, widening round the mouth
    c.beginPath(); c.moveTo(0, -72); c.bezierCurveTo(44, -40, 40, 60, 74, 110); c.bezierCurveTo(150, 140, 168, 232, 96, 286); c.quadraticCurveTo(0, 326, -96, 286); c.bezierCurveTo(-168, 232, -150, 140, -74, 110); c.bezierCurveTo(-40, 60, -44, -40, 0, -72); c.closePath();
    c.fillStyle = 'rgba(255,255,255,.5)'; c.fill();
  },
};
// peoples whose face replaces the shared nose and mouth
const OWN = {
  Werewolf(c, f) {
    const N = '#1d1414';
    c.beginPath(); c.moveTo(-50, 112); c.bezierCurveTo(-30, 94, 30, 94, 50, 112); c.bezierCurveTo(50, 140, 18, 158, 0, 164); c.bezierCurveTo(-18, 158, -50, 140, -50, 112); c.closePath(); c.fillStyle = N; c.fill();
    ink(c, bez([-26, 110], [-12, 104], [6, 104], [20, 108]), prof([[0, 0.5], [0.5, 8], [1, 0.5]]), 'rgba(255,240,226,.4)');
    ink(c, bez([0, 160], [0, 180], [0, 196], [0, 214]), () => 8, N);
    for (const s of [-1, 1]) ink(c, bez([0, 210], [s * 26, 236], [s * 74, 240], [s * 114, 206 + (s > 0 ? -6 : 0)]), prof([[0, 7], [0.5, 9], [0.9, 11], [1, 1]]), N);
    for (const s of [-1, 1]) { c.beginPath(); c.moveTo(s * 52, 234); c.lineTo(s * 76, 231); c.quadraticCurveTo(s * 68, 250, s * 62, 266); c.quadraticCurveTo(s * 56, 250, s * 52, 234); c.fillStyle = '#f6eedf'; c.fill(); }
    ink(c, bez([-34, 262], [-14, 270], [14, 270], [32, 261]), prof([[0, 0.5], [0.5, 9], [1, 0.5]]), soft(0.4));
  },
};
export const PEOPLE = { Human: {}, HighElf: {}, Orc: { browW: 1.42, browY: 13 }, Werewolf: { browW: 1.3, browY: 6 } };

// --- Rolled faces of the pilot ----------------------------------------------------------------
export const FACES = {
  Steady: { eye: 'almond', brow: 'straight', mouth: 'calm', nose: 'tip', wing: 0.45, lash: 0.88 },
  Keen: { eye: 'sharp', brow: 'angled', mouth: 'smirk', nose: 'side', browY: 14, wing: 1.35, lash: 1.1 },
  Gentle: { eye: 'round', brow: 'soft', mouth: 'smile', nose: 'tip', browY: -3, browW: 0.9, lashes: true, wing: 0.9 },
  Hollow: { eye: 'almond', brow: 'heavy', mouth: 'firm', nose: 'side', browY: 10, special: 'hollow', bags: true, wing: 0.4, lash: 0.9 },
  Crowned: { eye: 'hooded', brow: 'arched', mouth: 'proud', nose: 'side', special: 'crown', browY: 2, wing: 1.3, lash: 1.1, browLift: 6, eyeFix: { R: 47, up: [[0.18, -34], [0.5, -46], [0.84, -34]] } },
  Stern: { eye: 'narrow', brow: 'heavy', mouth: 'firm', nose: 'broad', browY: 8, frown: 1, wing: 0.35, lash: 0.88 },
  Hooded: { eye: 'hooded', brow: 'arched', mouth: 'calm', nose: 'side', wing: 1.4 },
};

const FACE_SCALE = 1.07;
export const LAYERS = ['Marks', 'Brows', 'Iris', 'Face'];
export function drawLayer(c, L, faceId, peopleId, pupil = 'round') {
  const f = { ...FACES[faceId] }, pp = PEOPLE[peopleId] || {};
  if (pp.fix) Object.assign(f, pp.fix);
  c.save(); c.translate(S / 2, S / 2); c.scale(FACE_SCALE, FACE_SCALE);
  if (L === 'Marks' && MARKS[peopleId]) MARKS[peopleId](c, f);
  if (L === 'Brows') drawBrows(c, f, pp);
  if (L === 'Iris') drawIris(c, f, pupil);
  if (L === 'Face') drawFace(c, { ...f, own: OWN[peopleId] }, pupil);
  c.restore();
}
// all layers with their dyes, as the game stacks them
export function drawAll(c, faceId, peopleId, dye, pupil) {
  for (const L of LAYERS) {
    const m = new OffscreenCanvas(S, S), x = m.getContext('2d'); drawLayer(x, L, faceId, peopleId, pupil);
    if (dye[L]) { const t = new OffscreenCanvas(S, S), y = t.getContext('2d'); y.drawImage(m, 0, 0); y.globalCompositeOperation = 'multiply'; y.fillStyle = dye[L]; y.fillRect(0, 0, S, S); y.globalCompositeOperation = 'destination-in'; y.drawImage(m, 0, 0); c.drawImage(t, 0, 0); } else c.drawImage(m, 0, 0);
  }
}
