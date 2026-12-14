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
function softSpot(c, x, y, rx, ry, col, a) {
  c.save(); c.translate(x, y); c.scale(1, ry / rx);
  const g = c.createRadialGradient(0, 0, 0, 0, 0, rx); g.addColorStop(0, rgba(col, a)); g.addColorStop(1, rgba(col, 0));
  c.fillStyle = g; c.fillRect(-rx, -rx, rx * 2, rx * 2); c.restore();
}

const CX = 1024, EYE_Y = 292, EYE_DX = 116, MOUTH_Y = 444;
const INK = '#1d1512';

// Eye opening: the inner corner (towards the nose) sits a little lower and sharper than the outer
function almond(c, x, y, w, h, side) {
  const ix = x - side * w / 2, ox = x + side * w / 2, iy = y + h * 0.1, oy = y - h * 0.06;
  c.beginPath();
  c.moveTo(ix, iy);
  c.bezierCurveTo(x - side * w * 0.22, y - h * 0.72, x + side * w * 0.3, y - h * 0.62, ox, oy);
  c.bezierCurveTo(x + side * w * 0.28, y + h * 0.5, x - side * w * 0.2, y + h * 0.48, ix, iy);
  c.closePath();
}

// Face layers. In the game each is one Decal on the head, stacked in this order;
// tinted layers are drawn in white/grey so Decal.Color3 can dye them.
export const LAYERS = ['Shade', 'MarksUnder', 'Brows', 'Whites', 'Iris', 'Shine', 'Mouth', 'MarksOver'];
export const TINTED = { Brows: 'brow', Iris: 'eye', MarksUnder: 'mark', MarksOver: 'mark' };

const eyeBox = (r, side) => { const e = r.eyes; return { e, x: CX + side * EYE_DX, y: EYE_Y, w: e.big ? 92 : 86, h: e.big ? 48 : 44 }; };
const hasIris = (p) => p !== 'none' && p !== 'glow' && p !== 'blank';
const DARK = '#1e0f0a';

function eyeWhites(c, r, side) {
  const { e, x, y, w, h } = eyeBox(r, side);
  if (!hasIris(e.pupil) && e.pupil !== 'blank') return;
  c.save(); almond(c, x, y, w, h, side); c.fillStyle = '#efe8de'; c.fill(); c.clip();
  // corners and the top of the ball fall into shadow
  softSpot(c, x + side * w * 0.5, y, 18, 16, '#8a7a70', 0.45);
  softSpot(c, x - side * w * 0.5, y, 14, 14, '#8a7a70', 0.35);
  c.restore();
  // the pink inner corner
  softSpot(c, x - side * (w / 2 - 3), y + h * 0.1, 5, 4, '#c87a72', 0.8);
}

function eyeIris(c, r, side, dye) {
  const { e, x, y, w, h } = eyeBox(r, side);
  const col = dye ? e.iris : '#ffffff';
  c.save(); almond(c, x, y, w, h, side); c.clip();
  const ix = x - side * 3, iy = y - 1;
  if (e.pupil === 'glow') {
    const g = c.createRadialGradient(ix, iy, 1, ix, iy, 30); g.addColorStop(0, '#ffffff'); g.addColorStop(0.35, col); g.addColorStop(1, shade(col, -0.3));
    c.fillStyle = g; c.fillRect(x - 40, y - 30, 80, 60);
  } else if (e.pupil === 'none') {
    const g = c.createRadialGradient(x, y - 3, 1, x, y, 34); g.addColorStop(0, shade(col, 0.45)); g.addColorStop(0.6, col); g.addColorStop(1, shade(col, -0.45));
    c.fillStyle = g; c.fillRect(x - 40, y - 30, 80, 60);
  } else if (hasIris(e.pupil)) {
    const R = e.pupil === 'big' ? 24 : 20;
    const g = c.createRadialGradient(ix, iy + 3, 1, ix, iy, R); g.addColorStop(0, shade(col, 0.3)); g.addColorStop(0.55, col); g.addColorStop(0.9, shade(col, -0.35)); g.addColorStop(1, shade(col, -0.7));
    dot(c, ix, iy, R, g);
    for (let a = 0; a < 18; a++) { const t = a / 18 * Math.PI * 2; line(c, [[ix + Math.cos(t) * 6, iy + Math.sin(t) * 6], [ix + Math.cos(t) * (R - 2), iy + Math.sin(t) * (R - 2)]], 0.9, rgba(shade(col, a % 2 ? -0.35 : 0.3), 0.5)); }
    if (e.pupil === 'round') dot(c, ix, iy, 7.5, INK);
    if (e.pupil === 'slit') { c.beginPath(); c.ellipse(ix, iy, 3, 17, 0, 0, Math.PI * 2); c.fillStyle = INK; c.fill(); }
    if (e.pupil === 'goat') { c.beginPath(); c.roundRect(ix - 14, iy - 3.5, 28, 7, 3.5); c.fillStyle = INK; c.fill(); }
  }
  c.restore();
}

function eyeShine(c, r, side) {
  const { e, x, y, w, h } = eyeBox(r, side);
  const ix = x - side * 3, iy = y - 1;
  c.save(); almond(c, x, y, w, h, side); c.clip();
  if (hasIris(e.pupil) || e.pupil === 'glow' || e.pupil === 'none') { dot(c, ix - 6, iy - 7, 4.2, rgba('#ffffff', 0.95)); dot(c, ix + 7, iy + 6, 2, rgba('#ffffff', 0.55)); }
  // the upper lid casts a shadow on the ball
  const lg = c.createLinearGradient(0, y - h * 0.6, 0, y + 2); lg.addColorStop(0, rgba('#2a1a14', 0.5)); lg.addColorStop(1, rgba('#2a1a14', 0));
  c.fillStyle = lg; c.fillRect(x - w, y - h, w * 2, h);
  if (e.lids) { c.fillStyle = rgba(DARK, 0.2); c.fillRect(x - w, y - h, w * 2, h * 0.55); }
  c.restore();
  const ixc = x - side * w / 2, oxc = x + side * w / 2;
  // upper lash line, thick in the middle and thin at the ends
  for (let i = 0; i < 3; i++) {
    c.beginPath(); c.moveTo(ixc + side * 2, y + h * 0.1 - 1);
    c.bezierCurveTo(x - side * w * 0.22, y - h * 0.72 - i * 0.6, x + side * w * 0.3, y - h * 0.62 - i * 0.6, oxc + side * 3, y - h * 0.06 - 1);
    c.lineWidth = [6, 4, 2][i]; c.strokeStyle = rgba(INK, [0.95, 0.6, 0.35][i]); c.lineCap = 'round'; c.stroke();
  }
  line(c, [[oxc, y - h * 0.06], [oxc + side * 8, y - h * 0.32]], 2.5, INK);
  if (r.lashes) for (let i = 0; i < 5; i++) { const t = 0.5 + i * 0.11, px = x + side * w * (t - 0.5), py = y - h * 0.62 + (t - 0.65) * (t - 0.65) * 60; line(c, [[px, py], [px + side * 6, py - 8]], 1.6, INK); }
  // lid crease and socket shadow above it
  curve(c, [ixc + side * 4, y - h * 0.55], [x + side * 4, y - h * (e.lids ? 0.95 : 1.35)], [oxc - side * 2, y - h * 0.6], 2, rgba(DARK, 0.35));
  softSpot(c, x + side * 4, y - h * 1.1, w * 0.6, 14, DARK, 0.12);
  // lower lid: a soft line, faint lashes, a little shadow under the eye
  curve(c, [ixc + side * 6, y + h * 0.3], [x, y + h * 0.66], [oxc - side * 4, y + h * 0.22], 1.6, rgba(INK, 0.4));
  for (let i = 0; i < 4; i++) { const px = x + side * (6 + i * 7); line(c, [[px, y + h * 0.55 - i], [px + side * 2, y + h * 0.55 + 4 - i]], 1, rgba(INK, 0.35)); }
  softSpot(c, x, y + h * 1.0, w * 0.5, 9, DARK, 0.1);
  if (e.lids) curve(c, [ixc, y + h * 0.6], [x, y + h * 1.05], [oxc, y + h * 0.5], 5, rgba('#8a6ab0', 0.3));
}

function brow(c, r, side, dye) {
  const b = r.brow, x = CX + side * EYE_DX, y = EYE_Y - 58, t = (b.tilt || 0) * 4, col = dye ? b.color : '#d9d9d9';
  const inner = [x - side * 46, y + 2 + t], peak = [x + side * 14, y - 10 - (b.arch || 0)], outer = [x + side * 56, y + 2 - t * 0.3];
  const th = b.thick ? 1.5 : 1;
  // a soft base so the brow reads at a distance, then single hairs along it
  c.beginPath(); c.moveTo(...inner); c.quadraticCurveTo(...peak, ...outer); c.lineWidth = 9 * th; c.strokeStyle = rgba(col, 0.45); c.lineCap = 'round'; c.stroke();
  const n = b.bushy ? 44 : 32;
  for (let i = 0; i < n; i++) {
    const u = i / (n - 1), px = (1 - u) * (1 - u) * inner[0] + 2 * (1 - u) * u * peak[0] + u * u * outer[0], py = (1 - u) * (1 - u) * inner[1] + 2 * (1 - u) * u * peak[1] + u * u * outer[1];
    const len = (u < 0.25 ? 12 : 9) * th + (i % 3), ang = u < 0.2 ? -1.35 : -0.35 - u * 0.2;
    const jitter = ((i * 37) % 7 - 3) * 0.6;
    line(c, [[px, py + 3 + jitter * 0.3], [px + side * Math.cos(ang) * len, py + 3 + Math.sin(ang) * len]], u < 0.2 ? 2 : 2.4, rgba(col, 0.95));
  }
}

function lips(c, r, parted) {
  c.save(); c.translate(CX, MOUTH_Y); c.scale(1.3, 1.2); c.translate(-CX, -MOUTH_Y);
  const lip = r.lip || '#8a3a34', y = MOUTH_Y;
  // upper lip with a cupid's bow
  c.beginPath(); c.moveTo(CX - 34, y);
  c.bezierCurveTo(CX - 22, y - 9, CX - 10, y - 11, CX - 3, y - 7); c.lineTo(CX, y - 5); c.lineTo(CX + 3, y - 7);
  c.bezierCurveTo(CX + 10, y - 11, CX + 22, y - 9, CX + 34, y);
  c.bezierCurveTo(CX + 14, y + 1, CX - 14, y + 1, CX - 34, y); c.fillStyle = rgba(lip, 0.55); c.fill();
  // lower lip, fuller, with a highlight
  c.beginPath(); c.moveTo(CX - 30, y + 1);
  c.bezierCurveTo(CX - 18, y + 16, CX + 18, y + 16, CX + 30, y + 1);
  c.bezierCurveTo(CX + 12, y + 4, CX - 12, y + 4, CX - 30, y + 1); c.fillStyle = rgba(lip, 0.42); c.fill();
  softSpot(c, CX - 4, y + 8, 10, 3, '#ffffff', 0.25);
  // the line between, darker at the corners
  c.beginPath(); c.moveTo(CX - 35, y); c.bezierCurveTo(CX - 12, y + (parted ? 4 : 2), CX + 12, y + (parted ? 4 : 2), CX + 35, y);
  c.lineWidth = parted ? 3.4 : 2.4; c.strokeStyle = rgba('#3a1a16', 0.85); c.lineCap = 'round'; c.stroke();
  for (const s of [-1, 1]) softSpot(c, CX + s * 36, y + 1, 5, 4, DARK, 0.4);
  c.restore();
}

function drawLayer(c, r, L, dye) {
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
  if (L === 'Whites') for (const s of [-1, 1]) eyeWhites(c, r, s);
  if (L === 'Iris') for (const s of [-1, 1]) eyeIris(c, r, s, dye);
  if (L === 'Shine') for (const s of [-1, 1]) eyeShine(c, r, s);
  if (L === 'Mouth' && r.mouth !== 'beard') {
    lips(c, r, r.mouth === 'fangs');
    if (r.mouth === 'fangs') for (const s of [-1, 1]) { c.beginPath(); c.moveTo(CX + s * 15, MOUTH_Y + 2); c.lineTo(CX + s * 10, MOUTH_Y + 2); c.lineTo(CX + s * 13, MOUTH_Y + 13); c.closePath(); c.fillStyle = '#f4efe6'; c.fill(); }
  }
  if (L === 'MarksOver' && D.over) D.over(c, r);
}

// Which layers a race actually has (empty ones are not exported)
export function layersFor(r) {
  const D = DETAILS[r.id] || {};
  return LAYERS.filter((L) => (L !== 'MarksUnder' || D.under) && (L !== 'MarksOver' || D.over) && (L !== 'Mouth' || r.mouth !== 'beard'));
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
    over(c) { dot(c, CX + 70, MOUTH_Y - 18, 3.5, '#3a2226'); },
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
      // the rune eye: an Odin-Unit mark over the right eye
      const x = CX - EYE_DX, y = EYE_Y;
      c.save(); almond(c, x, y, 86, 44, -1); c.clip();
      const g = c.createRadialGradient(x, y, 2, x, y, 40); g.addColorStop(0, '#fff3c4'); g.addColorStop(0.5, '#e0b85a'); g.addColorStop(1, '#8a6d33');
      c.fillStyle = g; c.fillRect(x - 40, y - 40, 80, 80);
      line(c, [[x, y - 18], [x, y + 18]], 3, '#5a3e14'); line(c, [[x - 10, y - 8], [x, y - 2], [x + 10, y - 8]], 3, '#5a3e14'); line(c, [[x - 8, y + 10], [x + 8, y + 4]], 3, '#5a3e14');
      c.restore();
      softSpot(c, x, y, 60, 46, '#e0b85a', 0.25);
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
