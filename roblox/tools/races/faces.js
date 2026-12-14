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

const CX = 1024, EYE_Y = 292, EYE_DX = 104, MOUTH_Y = 440;
const INK = '#1d1512';

function almond(c, x, y, w, h, side) {
  c.beginPath();
  c.moveTo(x - w / 2, y + h * 0.1);
  c.bezierCurveTo(x - w / 3, y - h * 0.62, x + w / 3, y - h * 0.62, x + w / 2, y - h * 0.05 * side);
  c.bezierCurveTo(x + w / 3, y + h * 0.5, x - w / 3, y + h * 0.5, x - w / 2, y + h * 0.1);
  c.closePath();
}

// Face layers. In the game each is one Decal on the head, stacked in this order;
// tinted layers are drawn in white/grey so Decal.Color3 can dye them.
export const LAYERS = ['Shade', 'MarksUnder', 'Brows', 'Whites', 'Iris', 'Shine', 'Mouth', 'MarksOver'];
export const TINTED = { Brows: 'brow', Iris: 'eye', MarksUnder: 'mark', MarksOver: 'mark' };

const eyeBox = (r, side) => { const e = r.eyes; return { e, x: CX + side * EYE_DX, y: EYE_Y, w: e.big ? 74 : 68, h: e.big ? 56 : 50 }; };
const hasIris = (p) => p !== 'none' && p !== 'glow' && p !== 'blank';

function eyeWhites(c, r, side) {
  const { e, x, y, w, h } = eyeBox(r, side);
  if (!hasIris(e.pupil) && e.pupil !== 'blank') return;
  almond(c, x, y, w, h, side); c.fillStyle = '#f3eee6'; c.fill();
}

function eyeIris(c, r, side, dye) {
  const { e, x, y, w, h } = eyeBox(r, side);
  const col = dye ? e.iris : '#ffffff';
  c.save(); almond(c, x, y, w, h, side); c.clip();
  const ix = x - side * 6, iy = y + 2;
  if (e.pupil === 'glow') {
    const g = c.createRadialGradient(ix, iy, 2, ix, iy, 34); g.addColorStop(0, '#ffffff'); g.addColorStop(0.4, col); g.addColorStop(1, shade(col, -0.35));
    c.fillStyle = g; c.fillRect(x - 40, y - 40, 80, 80);
  } else if (e.pupil === 'none') {
    const g = c.createRadialGradient(x, y - 4, 2, x, y, 38); g.addColorStop(0, shade(col, 0.5)); g.addColorStop(0.6, col); g.addColorStop(1, shade(col, -0.4));
    c.fillStyle = g; c.fillRect(x - 40, y - 40, 80, 80);
  } else if (hasIris(e.pupil)) {
    const R = e.pupil === 'big' ? 24 : 19;
    const g = c.createRadialGradient(ix, iy + 4, 2, ix, iy, R); g.addColorStop(0, shade(col, 0.25)); g.addColorStop(0.7, col); g.addColorStop(1, shade(col, -0.45));
    dot(c, ix, iy, R, g);
    for (let a = 0; a < 12; a++) { const t = a / 12 * Math.PI * 2; line(c, [[ix + Math.cos(t) * 8, iy + Math.sin(t) * 8], [ix + Math.cos(t) * (R - 3), iy + Math.sin(t) * (R - 3)]], 1.2, rgba(shade(col, -0.3), 0.6)); }
    if (e.pupil === 'round') dot(c, ix, iy, 8, INK);
    if (e.pupil === 'slit') { c.beginPath(); c.ellipse(ix, iy, 3.5, 17, 0, 0, Math.PI * 2); c.fillStyle = INK; c.fill(); }
    if (e.pupil === 'goat') { c.beginPath(); c.roundRect(ix - 15, iy - 4, 30, 8, 4); c.fillStyle = INK; c.fill(); }
  }
  c.restore();
}

function eyeShine(c, r, side) {
  const { e, x, y, w, h } = eyeBox(r, side);
  const ix = x - side * 6, iy = y + 2;
  c.save(); almond(c, x, y, w, h, side); c.clip();
  if (hasIris(e.pupil)) { dot(c, ix - 7, iy - 8, 5.5, '#ffffff'); dot(c, ix + 7, iy + 6, 2.5, rgba('#ffffff', 0.8)); }
  const lg = c.createLinearGradient(0, y - h / 2, 0, y); lg.addColorStop(0, rgba('#2a1a14', 0.35)); lg.addColorStop(1, rgba('#2a1a14', 0));
  c.fillStyle = lg; c.fillRect(x - w, y - h, w * 2, h);
  if (e.lids) { c.fillStyle = rgba('#1e0f0a', 0.16); c.fillRect(x - w, y - h, w * 2, h * 0.72); }
  c.restore();
  c.beginPath(); c.moveTo(x - w / 2 - 2, y + h * 0.1 + (e.lids ? -4 : 0));
  const top = e.lids ? y - h * 0.12 : y - h * 0.47;
  c.bezierCurveTo(x - w / 3, top, x + w / 3, top, x + w / 2 + 2, y - h * 0.05 * side);
  c.lineWidth = e.lash || 7; c.strokeStyle = INK; c.lineCap = 'round'; c.stroke();
  const ox = x + side * (w / 2), oy = side > 0 ? y - h * 0.05 : y + h * 0.1;
  line(c, [[ox, oy], [ox + side * 14, oy - 10]], 5, INK);
  if (r.lashes) for (let i = 0; i < 3; i++) line(c, [[ox - side * i * 9, oy - 6 - i * 3], [ox + side * (8 - i * 9), oy - 20 - i * 2]], 2.5, INK);
  curve(c, [x - w / 2 + 6, y + h * 0.3], [x, y + h * 0.58], [x + w / 2 - 4, y + h * 0.22], 2, rgba(INK, 0.55));
  if (e.lids) curve(c, [x - w / 2, y + h * 0.45], [x, y + h * 0.85], [x + w / 2, y + h * 0.4], 5, rgba('#8a6ab0', 0.35));
}

function brow(c, r, side, dye) {
  const b = r.brow, x = CX + side * EYE_DX, y = EYE_Y - 52, t = (b.tilt || 0) * 4, col = dye ? b.color : '#d9d9d9';
  const inner = [x - side * 34, y + t], outer = [x + side * 38, y - t * 0.3 + 4];
  if (b.bushy) for (let i = 0; i < 9; i++) curve(c, [inner[0] + side * i * 7, inner[1] + 6 + (i % 2) * 3], [inner[0] + side * (i * 7 + 6), inner[1] - 10 - i], [inner[0] + side * (i * 7 + 14), inner[1] - 2 - (i % 3) * 2], 4, col);
  curve(c, inner, [x, y - 12 - (b.arch || 0)], outer, b.thick ? 12 : 8, col);
}

function drawLayer(c, r, L, dye) {
  const D = DETAILS[r.id] || {};
  if (L === 'Shade') {
    softSpot(c, CX - 150, 380, 70, 45, r.blush || '#c4605a', r.blushA ?? 0.16);
    softSpot(c, CX + 150, 380, 70, 45, r.blush || '#c4605a', r.blushA ?? 0.16);
    softSpot(c, CX, 560, 260, 70, '#1e0f0a', 0.12);
    softSpot(c, CX + 8, 372, 16, 26, '#1e0f0a', 0.16);
    curve(c, [CX - 10, 382], [CX + 2, 390], [CX + 12, 382], 2.5, rgba('#1e0f0a', 0.35));
    if (r.mouth !== 'beard') softSpot(c, CX, MOUTH_Y + 14, 22, 8, '#1e0f0a', 0.14);
  }
  if (L === 'MarksUnder' && D.under) D.under(c, r);
  if (L === 'Brows') for (const s of [-1, 1]) brow(c, r, s, dye);
  if (L === 'Whites') for (const s of [-1, 1]) eyeWhites(c, r, s);
  if (L === 'Iris') for (const s of [-1, 1]) eyeIris(c, r, s, dye);
  if (L === 'Shine') for (const s of [-1, 1]) eyeShine(c, r, s);
  if (L === 'Mouth' && r.mouth !== 'beard') {
    curve(c, [CX - 30, MOUTH_Y], [CX, MOUTH_Y + (r.smile ?? 4)], [CX + 30, MOUTH_Y - 2], 4, r.lip || '#5a2a24');
    if (r.mouth === 'fangs') for (const s of [-1, 1]) { c.beginPath(); c.moveTo(CX + s * 18, MOUTH_Y + 1); c.lineTo(CX + s * 13, MOUTH_Y + 1); c.lineTo(CX + s * 16, MOUTH_Y + 15); c.closePath(); c.fillStyle = '#f7f2ea'; c.fill(); }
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
    under(c, r) { softSpot(c, CX + 6, 380, 34, 30, '#c4605a', 0.3); softSpot(c, CX - 140, 360, 60, 40, '#c4605a', 0.22); softSpot(c, CX + 140, 360, 60, 40, '#c4605a', 0.22);
      line(c, [[CX + 160, 230], [CX + 190, 330]], 3, rgba('#1e0f0a', 0.35)); },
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
      c.save(); almond(c, x, y, 68, 50, -1); c.clip();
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
