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
  if (kind === 'hollow') disc(c, x, y, R * 1.4, '#ffffff'); // seen through the ring cut out of the black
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
// tone 'deep' is the same drawing with its own lines for dark skins: near-black warm ink, and a
// lighter stroke under the lip and beside the nose.
function drawFace(c, f, pupil, tone) {
  T = TONES[tone] || TONES.fair;
  const e = { ...EYES[f.eye], ...f.eyeFix }, k = f.lash ?? 1;
  for (const s of [-1, 1]) {
    place(c, s, () => {
      const g = eyeCurves(e, f.wing), [x, y] = irisAt(e, s, f), R = e.R;
      // the lid: one pale flat plane over the lashes, which keeps the eye readable on dark skin
      const cr = (e.crease ?? 1), crease = thru([[g.inn[0] + 14, -16 - 12 * cr], ...e.up.map(([q, yy]) => [g.inn[0] + q * e.w, yy - 15 - 9 * cr - e.tilt * q]), [g.out[0] + 6, -e.tilt - 24 - 6 * cr]]);
      c.beginPath(); c.moveTo(...g.inn); poly(c, crease); for (let i = 60; i >= 0; i--) c.lineTo(...g.up(i / 60)); c.closePath(); c.fillStyle = T.lid; c.fill();
      // whites, with a hole for the dyed iris below
      c.save(); opening(c, g); c.clip();
      const holed = !f.special;
      c.beginPath(); c.rect(-200, -200, 400, 400); if (holed) { c.moveTo(x + R - 2, y); c.arc(x, y, R - 2, 0, Math.PI * 2, true); }
      c.fillStyle = f.special === 'hollow' ? '#100b0d' : '#f4ece0';
      c.fill();
      if (f.special === 'hollow') { // the dye shines through the black: one thin broken ring, its light fading outwards
        c.globalCompositeOperation = 'destination-out';
        const G = c.createRadialGradient(x, y, R * 0.6, x, y, R * 1.25); G.addColorStop(0, 'rgba(0,0,0,0)'); G.addColorStop(0.08, 'rgba(0,0,0,.26)'); G.addColorStop(0.35, 'rgba(0,0,0,.17)'); G.addColorStop(1, 'rgba(0,0,0,0)');
        c.fillStyle = G; c.fillRect(x - 100, y - 100, 200, 200);
        for (const [a0, a1, w] of [[0.1, 2.2, 7], [3.05, 5.35, 6]]) ink(c, (u) => { const a = lerp(a0, a1, u); return [x + Math.cos(a) * R * 0.64, y + Math.sin(a) * R * 0.64]; }, prof([[0, 0.5], [0.22, w], [0.8, w], [1, 0.5]]), '#000', 0, 40);
        c.globalCompositeOperation = 'source-over';
      }
      if (f.special === 'crown') crownIris(c, x, y, R);
      // the lid's flat shadow over the top of the eye
      if (f.special !== 'hollow') ink(c, g.up, prof([[0, 6], [0.5, 19], [1, 12]]), 'rgba(58,32,40,.34)', 1);
      c.restore();
      // upper lash: one thick curve, heaviest at the outer corner, drawn out into a point
      lash(c, g, k, f.lashType || 'plain');
      ink(c, (u) => { const p = g.low(0.04 + u * 0.94); return p; }, prof([[0, 2], [0.5, 4], [1, 4]]), rgba(INK, 0.34));
      // crease: one short light stroke
      ink(c, (u) => crease(0.24 + 0.62 * u), prof([[0, 0.5], [0.5, 5.5], [1, 0.5]]), rgba(INK, 0.4));
      // lower line: short and light, under the outer half
      ink(c, (u) => { const p = g.low(0.5 + 0.48 * u); return [p[0], p[1] + 2]; }, prof([[0, 0.5], [0.6, 6], [1, 4]]), rgba(INK, 0.62), 1);
      // on dark skin the black eye needs a thin lighter edge, or it melts into the face
      if (f.special === 'hollow' && T === TONES.deep) { ink(c, g.low, prof([[0, 1], [0.5, 6], [1, 2]]), 'rgba(206,140,112,.62)', -1); ink(c, g.up, prof([[0, 1], [0.5, 4.5], [1, 1.5]]), 'rgba(206,140,112,.5)', 1); }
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
    const up = thru([[-86, 236], [-44, 231], [0, 235], [44, 230], [90, 232]]), lo = thru([[-86, 236], [-46, 253], [0, 260], [48, 252], [90, 232]]);
    c.save(); c.beginPath(); poly(c, up); for (let i = 60; i >= 0; i--) c.lineTo(...lo(i / 60)); c.closePath(); c.fillStyle = '#4a1d1a'; c.fill(); c.clip();
    ink(c, (u) => { const p = up(0.14 + 0.72 * u); return [p[0], p[1] + 3]; }, prof([[0, 1], [0.5, 10], [1, 1]]), '#eadfce', 1); c.restore();
    ink(c, up, prof([[0, 1], [0.1, 10], [0.5, 8], [0.9, 10], [1, 1]]), rgba(T.lip, 0.95)); ink(c, lo, prof([[0, 1], [0.5, 5], [1, 1]]), rgba(T.lip, 0.75));
    ink(c, bez([-34, 274], [-14, 282], [18, 282], [36, 273]), prof([[0, 0.5], [0.5, 11 * T.under], [1, 0.5]]), T.pale); ink(c, bez([-38, 287], [-16, 294], [18, 294], [40, 286]), prof([[0, 0.5], [0.5, 8], [1, 0.5]]), soft(0.3));
  },
  scowl: (c) => lips(c, [[-130, 262], [-74, 243], [0, 236], [72, 242], [128, 257]], 1.35, [0, 4, 1.2]),
  proud: (c) => lips(c, [[-78, 234], [-32, 242], [0, 237], [34, 241], [92, 222]], 1.05, [2, 0, 0.9]),
  bared: (c) => {
    const up = thru([[-92, 232], [-46, 226], [0, 230], [48, 224], [96, 226]]), lo = thru([[-92, 232], [-48, 256], [0, 260], [50, 254], [96, 226]]);
    c.beginPath(); poly(c, up); for (let i = 60; i >= 0; i--) c.lineTo(...lo(i / 60)); c.closePath(); c.fillStyle = '#f1e7d6'; c.fill();
    ink(c, thru([[-78, 239], [0, 244], [82, 236]]), () => 4, rgba(T.lip, 0.55)); ink(c, up, prof([[0, 2], [0.1, 11], [0.5, 9], [0.9, 11], [1, 2]]), rgba(T.lip, 0.95)); ink(c, lo, prof([[0, 2], [0.5, 7], [1, 2]]), rgba(T.lip, 0.9));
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
    // the bridge's shaded sides give the muzzle its length
    for (const s of [-1, 1]) ink(c, bez([s * 34, -66], [s * 48, -10], [s * 52, 40], [s * 88, 92]), prof([[0, 0.5], [0.6, 13], [1, 0.5]]), D);
  },
};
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
    const jaw = (s) => bez([0, 224], [s * 40, 258], [s * 118, 226], [s * 172, s > 0 ? 252 : 268]);
    const fang = (s, u, w, l, lean) => { const [x, y] = jaw(s)(u); c.beginPath(); c.moveTo(x - w, y); c.quadraticCurveTo(x - w * 0.7 + lean * 0.3, y + l * 0.6, x + lean, y + l); c.quadraticCurveTo(x + w * 0.9, y + l * 0.45, x + w, y); c.closePath(); c.fillStyle = W; c.fill(); c.lineWidth = 3; c.strokeStyle = rgba(N, 0.55); c.stroke(); };
    fang(1, 0.6, 16, 56, 4); fang(1, 0.78, 9, 24, 2); fang(-1, 0.57, 14, 42, -3);
    for (const s of [-1, 1]) ink(c, jaw(s), prof([[0, 9], [0.5, 11], [0.9, 14], [1, 1]]), N);
    // whisker spots and the shadow under the jaw
    for (const s of [-1, 1]) for (const [x, y] of [[104, 166], [134, 182], [112, 202]]) disc(c, s * x, y, 5.5, rgba(N, 0.5));
    ink(c, bez([-60, 326], [-24, 340], [24, 340], [58, 324]), prof([[0, 0.5], [0.5, 12], [1, 0.5]]), rgba(N, 0.42));
  },
};
// fix: what a people changes on any rolled face. Beast and orc eyes never wear a wing.
export const PEOPLE = {
  Human: {}, HighElf: {},
  Orc: { browW: 1.42, browY: 13, fix: { lashType: 'plain', mouth: 'scowl' } },
  Werewolf: { browW: 1.75, browY: 5, fix: { lashType: 'plain', lash: 1.15 } },
};

// --- Rolled faces of the pilot ----------------------------------------------------------------
export const FACES = {
  Steady: { eye: 'almond', brow: 'straight', mouth: 'straight', nose: 'tip', lashType: 'plain', eyeFix: { up: [[0.2, -35], [0.52, -49], [0.82, -33]] } },
  Keen: { eye: 'sharp', brow: 'angled', mouth: 'smirk', nose: 'side', browY: 14, lashType: 'wing', wing: 1.35, lash: 1.1 },
  Gentle: { eye: 'round', brow: 'soft', mouth: 'smile', nose: 'tip', browY: -1, browW: 1.12, lashType: 'soft', lash: 1.1 },
  Hollow: { eye: 'almond', brow: 'heavy', mouth: 'firm', nose: 'side', browY: 1, special: 'hollow', bags: true, lashType: 'plain', lash: 0.9 },
  Crowned: { eye: 'hooded', brow: 'arched', mouth: 'wide', nose: 'side', special: 'crown', browY: 2, lashType: 'wing', wing: 1.3, lash: 1.1, browLift: 6, eyeFix: { R: 47, up: [[0.18, -34], [0.5, -46], [0.84, -34]] } },
  Stern: { eye: 'narrow', brow: 'heavy', mouth: 'firm', nose: 'broad', browY: 8, frown: 1, lashType: 'plain' },
  Hooded: { eye: 'hooded', brow: 'arched', mouth: 'crooked', nose: 'side', lashType: 'wing', wing: 1.4 },
};

const FACE_SCALE = 1.07;
export const LAYERS = ['Marks', 'Brows', 'Iris', 'Face'];
export function drawLayer(c, L, faceId, peopleId, pupil = 'round', tone = 'fair') {
  const f = { ...FACES[faceId] }, pp = PEOPLE[peopleId] || {};
  if (pp.fix) Object.assign(f, pp.fix);
  c.save(); c.translate(S / 2, S / 2); c.scale(FACE_SCALE, FACE_SCALE);
  if (L === 'Marks' && MARKS[peopleId]) MARKS[peopleId](c, f);
  if (L === 'Brows') drawBrows(c, f, pp);
  if (L === 'Iris') drawIris(c, f, pupil);
  if (L === 'Face') drawFace(c, { ...f, own: OWN[peopleId] }, pupil, tone);
  c.restore();
}
// all layers with their dyes, as the game stacks them
export function drawAll(c, faceId, peopleId, dye, pupil, tone) {
  for (const L of LAYERS) {
    const m = new OffscreenCanvas(S, S), x = m.getContext('2d'); drawLayer(x, L, faceId, peopleId, pupil, tone);
    if (dye[L]) { const t = new OffscreenCanvas(S, S), y = t.getContext('2d'); y.drawImage(m, 0, 0); y.globalCompositeOperation = 'multiply'; y.fillStyle = dye[L]; y.fillRect(0, 0, S, S); y.globalCompositeOperation = 'destination-in'; y.drawImage(m, 0, 0); c.drawImage(t, 0, 0); } else c.drawImage(m, 0, 0);
  }
}
