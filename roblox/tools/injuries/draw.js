// Draws the injury textures (flat ink style, transparent background). Used by render.cjs.
// Every texture is S x S; the wound is centred and runs left to right, so the game can turn and place it.
const S = 256;
function rng(seed) { let s = seed >>> 0; return () => ((s = (s * 1664525 + 1013904223) >>> 0) / 4294967296); }
const INK = '#2a0d10', BLOOD = '#7a1218', RAW = '#b5413c', LIP = '#d98d7e', SCAR = '#e9cbbd', GOLD = '#e2b14a';

// centre line of a slash: a shallow arc with a little wander
function spine(r, len, bow) {
  const pts = [];
  for (let i = 0; i <= 24; i++) {
    const t = i / 24, x = (t - 0.5) * len;
    const y = -bow * len * (1 - (2 * t - 1) ** 2) + Math.sin(t * 9 + r() * 6) * 1.6;
    pts.push([x, y, t]);
  }
  return pts;
}
// a lens along the spine: half width w(t) = full * sin(pi t)^p
function lens(ctx, pts, full, p, from, to) {
  const top = [], bot = [];
  for (const [x, y, t] of pts) {
    if (t < from || t > to) continue;
    const u = (t - from) / Math.max(to - from, 1e-3);
    const w = full * Math.pow(Math.sin(Math.PI * u), p) * (0.55 + 0.45 * Math.sin(Math.PI * t)) * (1 + 0.16 * Math.sin(t * 41 + full) + 0.1 * Math.sin(t * 97 + full * 3));
    top.push([x, y - w]); bot.push([x, y + w]);
  }
  if (top.length < 2) return false;
  ctx.beginPath(); ctx.moveTo(...top[0]);
  for (const q of top) ctx.lineTo(...q);
  for (const q of bot.reverse()) ctx.lineTo(...q);
  ctx.closePath(); return true;
}
function slash(ctx, seed, stage) {
  const r = rng(seed), len = 190, bow = 0.06 + r() * 0.05, pts = spine(r, len, bow);
  // stage: 0 fresh, 1 half closed (zipped from the left, stitched), 2 scar
  const open = stage === 0 ? 0 : stage === 1 ? 0.5 : 1.01;
  if (stage < 2) {
    if (lens(ctx, pts, 13, 0.75, open, 1)) { ctx.fillStyle = LIP; ctx.globalAlpha = 0.55; ctx.fill(); ctx.globalAlpha = 1; }
    if (lens(ctx, pts, 9.5, 0.8, open, 1)) { ctx.fillStyle = RAW; ctx.fill(); ctx.lineWidth = 2.2; ctx.strokeStyle = INK; ctx.lineJoin = 'round'; ctx.stroke(); }
    if (lens(ctx, pts, 4.6, 1, open + 0.03, 0.97)) { ctx.fillStyle = BLOOD; ctx.fill(); }
    // a wet glint along the deep part, short ink ticks where the skin pulled, and a little spatter
    ctx.strokeStyle = 'rgba(240,150,140,0.75)'; ctx.lineWidth = 1.3; ctx.lineCap = 'round'; ctx.beginPath();
    let lit = false; for (const [x, y, t] of pts) { if (t < Math.max(open + 0.12, 0.3) || t > 0.72) continue; lit ? ctx.lineTo(x, y - 1.6) : ctx.moveTo(x, y - 1.6); lit = true; } ctx.stroke();
    ctx.strokeStyle = INK; ctx.lineWidth = 1.5;
    for (let i = 0; i < 7; i++) { const t = Math.max(open + 0.05, 0.08 + r() * 0.84), q = pts[Math.round(t * 24)], sgn = r() > 0.5 ? 1 : -1, w = 11 * Math.pow(Math.sin(Math.PI * t), 0.75) + 2; const a = (r() - 0.5) * 0.9; ctx.beginPath(); ctx.moveTo(q[0], q[1] + sgn * w); ctx.lineTo(q[0] + Math.sin(a) * 7, q[1] + sgn * (w + 5 + r() * 5)); ctx.stroke(); }
    ctx.fillStyle = BLOOD;
    for (let i = 0; i < (stage === 0 ? 11 : 4); i++) { const t = Math.max(open, r()), q = pts[Math.round(t * 24)]; ctx.beginPath(); ctx.arc(q[0] + (r() - 0.5) * 26, q[1] + 10 + r() * 34, 0.9 + r() * 1.9, 0, 7); ctx.fill(); }
    // drips
    ctx.strokeStyle = BLOOD; ctx.lineCap = 'round';
    for (let i = 0; i < (stage === 0 ? 3 : 1); i++) {
      const t = Math.max(open + 0.08, 0.3 + r() * 0.5), q = pts[Math.round(t * 24)], l = 14 + r() * 26;
      ctx.lineWidth = 3.2; ctx.beginPath(); ctx.moveTo(q[0], q[1] + 4); ctx.lineTo(q[0] + (r() - 0.5) * 3, q[1] + l); ctx.stroke();
      ctx.beginPath(); ctx.arc(q[0], q[1] + l + 2, 2.6, 0, 7); ctx.fillStyle = BLOOD; ctx.fill();
    }
  }
  if (stage > 0) {
    // the closed part: a pale seam, with gold stitches while it is still closing
    const to = stage === 1 ? open : 1;
    ctx.strokeStyle = SCAR; ctx.lineWidth = stage === 1 ? 3 : 2.4; ctx.lineCap = 'round'; ctx.globalAlpha = stage === 1 ? 0.95 : 0.8;
    ctx.beginPath(); let first = true;
    for (const [x, y, t] of pts) { if (t > to || t < 0.03) continue; first ? ctx.moveTo(x, y) : ctx.lineTo(x, y); first = false; }
    ctx.stroke(); ctx.globalAlpha = 1;
    if (stage === 1) {
      ctx.strokeStyle = GOLD; ctx.lineWidth = 2.6;
      for (let i = 2; i < 24 * to; i += 3) { const [x, y] = pts[i]; ctx.beginPath(); ctx.moveTo(x - 2.5, y - 7); ctx.lineTo(x + 2.5, y + 7); ctx.stroke(); }
      const [sx, sy] = pts[Math.round(24 * to)];
      const g = ctx.createRadialGradient(sx, sy, 0, sx, sy, 16); g.addColorStop(0, 'rgba(255,236,170,0.95)'); g.addColorStop(1, 'rgba(255,220,120,0)');
      ctx.fillStyle = g; ctx.beginPath(); ctx.arc(sx, sy, 16, 0, 7); ctx.fill();
    }
  }
}
function stab(ctx, seed, stage) {
  const r = rng(seed), k = stage === 0 ? 1 : stage === 1 ? 0.55 : 0;
  if (k > 0) {
    ctx.save(); ctx.rotate(r() * 3);
    const blob = (rad, wob) => { ctx.beginPath(); for (let i = 0; i <= 20; i++) { const a = i / 20 * 6.2832, rr = rad * (1 + wob * Math.sin(a * 3 + seed) + wob * 0.6 * Math.sin(a * 5)); const x = Math.cos(a) * rr * 1.25, y = Math.sin(a) * rr * 0.8; i ? ctx.lineTo(x, y) : ctx.moveTo(x, y); } ctx.closePath(); };
    blob(26 * k, 0.1); ctx.fillStyle = LIP; ctx.globalAlpha = 0.55; ctx.fill(); ctx.globalAlpha = 1;
    blob(19 * k, 0.12); ctx.fillStyle = RAW; ctx.fill(); ctx.lineWidth = 2.2; ctx.strokeStyle = INK; ctx.stroke();
    blob(11 * k, 0.1); ctx.fillStyle = BLOOD; ctx.fill();
    ctx.restore();
    ctx.strokeStyle = BLOOD; ctx.lineCap = 'round'; ctx.lineWidth = 3.4;
    const l = (30 + r() * 30) * k; ctx.beginPath(); ctx.moveTo(1, 8 * k); ctx.lineTo(2, l); ctx.stroke(); ctx.beginPath(); ctx.arc(2, l + 2, 2.8, 0, 7); ctx.fillStyle = BLOOD; ctx.fill();
  }
  if (stage > 0) {
    ctx.strokeStyle = stage === 1 ? GOLD : SCAR; ctx.lineWidth = 2.6; ctx.lineCap = 'round'; ctx.globalAlpha = stage === 1 ? 1 : 0.8;
    for (const a of [0.5, 2.1, 3.7]) { ctx.beginPath(); ctx.moveTo(Math.cos(a) * 3, Math.sin(a) * 3); ctx.lineTo(Math.cos(a) * 15, Math.sin(a) * 12); ctx.stroke(); }
    ctx.globalAlpha = 1;
  }
}
function bruise(ctx, seed, stage) {
  // mottled patches with soft uneven edges; stage 0 dark purple, 1 fading, 2 yellow-green ghost
  const r = rng(seed);
  const cols = [['#3a2350', '#5a3468', '#6f3f58'], ['#5e4a63', '#7a5a66', '#8a8250'], ['#9a9458', '#a89a62', '#8f8a52']][stage];
  const alpha = [0.62, 0.45, 0.28][stage];
  for (let i = 0; i < 9; i++) {
    const a = r() * 6.28, d = r() * 34, x = Math.cos(a) * d * 1.2, y = Math.sin(a) * d * 0.85, rad = 26 + r() * 34;
    const g = ctx.createRadialGradient(x, y, rad * 0.15, x, y, rad);
    const c = cols[i % 3];
    g.addColorStop(0, c + Math.round(alpha * 255).toString(16).padStart(2, '0')); g.addColorStop(0.65, c + Math.round(alpha * 150).toString(16).padStart(2, '0')); g.addColorStop(1, c + '00');
    ctx.fillStyle = g; ctx.beginPath(); ctx.arc(x, y, rad, 0, 7); ctx.fill();
  }
  if (stage === 0) { // a few broken-vessel specks
    ctx.fillStyle = 'rgba(96,20,40,0.55)';
    for (let i = 0; i < 14; i++) { const a = r() * 6.28, d = r() * 40; ctx.beginPath(); ctx.arc(Math.cos(a) * d, Math.sin(a) * d * 0.8, 1.2 + r() * 1.6, 0, 7); ctx.fill(); }
  }
}
function crack(ctx, seed, stage) {
  // fracture lines across the skin; stage 1 = sealed with gold
  const r = rng(seed);
  const walk = (x, y, a, n, w) => { ctx.beginPath(); ctx.moveTo(x, y); for (let i = 0; i < n; i++) { a += (r() - 0.5) * 1.1; x += Math.cos(a) * 15; y += Math.sin(a) * 15; ctx.lineTo(x, y); if (i === 2 && w > 2) { ctx.stroke(); walk(x, y, a + (r() > 0.5 ? 0.9 : -0.9), 3, w * 0.6); ctx.beginPath(); ctx.moveTo(x, y); } } ctx.lineWidth = w; ctx.stroke(); };
  ctx.lineCap = 'round'; ctx.lineJoin = 'round';
  ctx.strokeStyle = stage === 0 ? INK : stage === 1 ? GOLD : SCAR; ctx.globalAlpha = stage === 2 ? 0.6 : 1;
  for (const a of [0.3, 2.3, 4.2]) walk(0, 0, a + r() * 0.5, 5, stage === 0 ? 3.4 : 2.6);
  ctx.globalAlpha = 1;
}
function blackeye(ctx, seed, stage) {
  // a swollen dark ring round the eye socket; the eye itself stays the face's own drawing, so the middle is left clear
  const r = rng(seed), cols = [['#33203f', '#5b2f55'], ['#5d4a5e', '#857a52'], ['#9a9458', '#a89a62']][stage], alpha = [0.7, 0.45, 0.25][stage];
  for (let i = 0; i < 16; i++) {
    const a = i / 16 * 6.2832 + r() * 0.3, low = Math.sin(a) > 0 ? 1.25 : 0.8; // heavier under the eye
    const x = Math.cos(a) * 46, y = Math.sin(a) * 30 * low, rad = (18 + r() * 12) * low, c = cols[i % 2];
    const g = ctx.createRadialGradient(x, y, 2, x, y, rad); const hex = (v) => Math.round(v * 255).toString(16).padStart(2, '0');
    g.addColorStop(0, c + hex(alpha)); g.addColorStop(0.6, c + hex(alpha * 0.55)); g.addColorStop(1, c + '00'); ctx.fillStyle = g; ctx.beginPath(); ctx.arc(x, y, rad, 0, 7); ctx.fill();
  }
  if (stage === 0) { ctx.strokeStyle = 'rgba(42,13,16,0.7)'; ctx.lineWidth = 2; ctx.lineCap = 'round'; ctx.beginPath(); ctx.ellipse(0, 10, 40, 22, 0, 0.35, 2.8); ctx.stroke(); }
}
function graze(ctx, seed, stage) {
  // a scrape: a patch of thin parallel scratches, some beaded with blood
  const r = rng(seed); ctx.lineCap = 'round';
  for (let i = 0; i < 11; i++) {
    const y = -34 + i * 6.5 + (r() - 0.5) * 3, x0 = -70 + r() * 30, l = 60 + r() * 70;
    ctx.strokeStyle = stage === 0 ? (i % 3 ? RAW : BLOOD) : stage === 1 ? LIP : SCAR; ctx.globalAlpha = stage === 0 ? 0.95 : stage === 1 ? 0.8 : 0.55; ctx.lineWidth = stage === 0 ? 1.4 + r() * 1.6 : 1.4;
    ctx.beginPath(); ctx.moveTo(x0, y); ctx.quadraticCurveTo(x0 + l / 2, y - 4 + r() * 3, x0 + l, y - 7); ctx.stroke();
    if (stage === 0 && r() > 0.55) { ctx.fillStyle = BLOOD; ctx.beginPath(); ctx.arc(x0 + l * r(), y - 3, 2 + r() * 1.5, 0, 7); ctx.fill(); }
  }
  ctx.globalAlpha = 1;
  if (stage === 0) { const g = ctx.createRadialGradient(0, -6, 10, 0, -6, 90); g.addColorStop(0, 'rgba(190,80,70,0.28)'); g.addColorStop(1, 'rgba(190,80,70,0)'); ctx.globalCompositeOperation = 'destination-over'; ctx.fillStyle = g; ctx.beginPath(); ctx.ellipse(0, -6, 92, 52, -0.05, 0, 7); ctx.fill(); ctx.globalCompositeOperation = 'source-over'; }
}
// what the wound does to what is worn over it. Drawn light so the game can tint it with the garment's or plate's colour.
function tear(ctx, seed) {
  const r = rng(seed), pts = spine(r, 200, 0.07);
  if (lens(ctx, pts, 19, 0.6, 0, 1)) { ctx.fillStyle = 'rgba(40,28,24,0.9)'; ctx.fill(); }
  ctx.strokeStyle = '#ffffff'; ctx.lineWidth = 1.6; ctx.lineCap = 'round';
  for (let i = 1; i < 24; i++) { const [x, y, t] = pts[i], w = 19 * Math.pow(Math.sin(Math.PI * t), 0.6); for (const sgn of [-1, 1]) { const l = 4 + r() * 9; ctx.beginPath(); ctx.moveTo(x, y + sgn * w); ctx.lineTo(x + (r() - 0.5) * 6, y + sgn * (w + l)); ctx.stroke(); } }
}
function rent(ctx, seed) {
  const r = rng(seed), pts = spine(r, 196, 0.06);
  if (lens(ctx, pts, 8, 0.7, 0, 1)) { ctx.fillStyle = '#141011'; ctx.fill(); }
  ctx.strokeStyle = '#ffffff'; ctx.lineWidth = 2.4; ctx.lineCap = 'round'; ctx.beginPath();
  pts.forEach(([x, y, t], i) => { const w = 8 * Math.pow(Math.sin(Math.PI * t), 0.7) + 2; i ? ctx.lineTo(x, y - w) : ctx.moveTo(x, y - w); }); ctx.stroke();
}
function dent(ctx, seed) {
  const g = ctx.createRadialGradient(-6, -6, 4, 0, 0, 58); g.addColorStop(0, 'rgba(10,8,8,0.6)'); g.addColorStop(0.7, 'rgba(10,8,8,0.25)'); g.addColorStop(1, 'rgba(10,8,8,0)');
  ctx.fillStyle = g; ctx.beginPath(); ctx.ellipse(0, 0, 60, 48, 0.3, 0, 7); ctx.fill();
  ctx.strokeStyle = 'rgba(255,255,255,0.7)'; ctx.lineWidth = 2.4; ctx.beginPath(); ctx.ellipse(0, 0, 52, 40, 0.3, 0.3, 2.2); ctx.stroke();
}
const KINDS = { Slash: [slash, 3, 3], Stab: [stab, 2, 3], Bruise: [bruise, 3, 3], Crack: [crack, 2, 3], BlackEye: [blackeye, 2, 3], Graze: [graze, 2, 3], Tear: [tear, 2, 1], Rent: [rent, 2, 1], Dent: [dent, 1, 1] };
const STAGE = ['Fresh', 'Closing', 'Healed'];
function list() { const out = []; for (const [k, [, variants, stages]] of Object.entries(KINDS)) for (let v = 1; v <= variants; v++) for (let s = 0; s < stages; s++) out.push({ name: k + v + (stages > 1 ? '_' + STAGE[s] : ''), kind: k, v, s }); return out; }
function draw(canvas, item) { canvas.width = canvas.height = S; const ctx = canvas.getContext('2d'); ctx.translate(S / 2, S / 2); KINDS[item.kind][0](ctx, item.v * 7919 + 13, item.s); }
if (typeof module !== 'undefined') module.exports = { list };
