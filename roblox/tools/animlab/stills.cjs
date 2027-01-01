#!/usr/bin/env node
// Stills without a browser: draws frames of animlab records as box figures into one SVG.
// node stills.cjs out.svg '{"panels":[{"file":"a.json","frame":12,"label":"Before"}],"az":35,"el":12,"w":300,"h":340,"cols":4,"title":"..."}'
const fs = require("fs"), [out, arg] = process.argv.slice(2), o = JSON.parse(arg);
const SIZE = [[2, .4, 1], [2, 1.6, 1], [1.2, 1.2, 1.2], [1, 1.2, 1], [1, 1.2, 1], [.8, .4, .9], [1, 1.2, 1], [1, 1.2, 1], [.8, .4, .9], [1, 1.2, 1], [1, 1.2, 1], [1, .3, 1], [1, 1.2, 1], [1, 1.2, 1], [1, .3, 1]];
const SKIN = "#d9a77c", SHIRT = "#8c4a33", TROUSERS = "#5d6a7d", COL = [TROUSERS, SHIRT, SKIN, SHIRT, SKIN, SKIN, SHIRT, SKIN, SKIN, TROUSERS, TROUSERS, "#7a5a3a", TROUSERS, TROUSERS, "#7a5a3a"];
const rot = (q, v) => { const [w, x, y, z] = q, [a, b, c] = v, tx = 2 * (y * c - z * b), ty = 2 * (z * a - x * c), tz = 2 * (x * b - y * a); return [a + w * tx + y * tz - z * ty, b + w * ty + z * tx - x * tz, c + w * tz + x * ty - y * tx]; };
let az = (o.az ?? 35) * Math.PI / 180, el = (o.el ?? 12) * Math.PI / 180; const W = o.w || 300, H = o.h || 340, S = o.scale || 42;
// camera looks at the figure from az (0 = from behind, the figure faces -Z), el above
const cam = p => { const x = p[0] * Math.cos(az) + p[2] * Math.sin(az), z = -p[0] * Math.sin(az) + p[2] * Math.cos(az); const y = p[1] * Math.cos(el) - z * Math.sin(el), d = p[1] * Math.sin(el) + z * Math.cos(el); return [x, y, d]; };
const light = [0.35, 0.8, 0.5];
const shade = (hex, k) => "#" + [1, 3, 5].map(i => Math.max(0, Math.min(255, Math.round(parseInt(hex.slice(i, i + 2), 16) * k))).toString(16).padStart(2, "0")).join("");
function boxFaces(pos, q, half, col, faces) {
  const c = [];
  for (const sx of [-1, 1]) for (const sy of [-1, 1]) for (const sz of [-1, 1]) { const r = rot(q, [sx * half[0], sy * half[1], sz * half[2]]); c.push([pos[0] + r[0], pos[1] + r[1], pos[2] + r[2]]); }
  const F = [[0, 1, 3, 2, [-1, 0, 0]], [4, 6, 7, 5, [1, 0, 0]], [0, 4, 5, 1, [0, -1, 0]], [2, 3, 7, 6, [0, 1, 0]], [0, 2, 6, 4, [0, 0, -1]], [1, 5, 7, 3, [0, 0, 1]]];
  for (const f of F) {
    const n = rot(q, f[4]), nc = cam(n);
    if (nc[2] <= 0.02) continue; // faces turned away from the camera
    const pts = f.slice(0, 4).map(i => cam(c[i])), depth = pts.reduce((s, p) => s + p[2], 0) / 4;
    const k = 0.55 + 0.45 * Math.max(0, n[0] * light[0] + n[1] * light[1] + n[2] * light[2]);
    faces.push({ pts, depth, fill: shade(col, k) });
  }
}
let svg = "", n = 0; const cols = o.cols || o.panels.length, rows = Math.ceil(o.panels.length / cols), top = o.title ? 34 : 0;
const cache = {};
for (const p of o.panels) {
  az = (p.az ?? o.az ?? 35) * Math.PI / 180; el = (p.el ?? o.el ?? 12) * Math.PI / 180;
  const J = cache[p.file] || (cache[p.file] = JSON.parse(fs.readFileSync(p.file, "utf8"))), F = J.frames[p.frame], faces = [];
  const F0 = p.origin != null ? J.frames[p.origin] : F, root = [F0[0], 0, F0[2]]; // origin: a frame whose place the picture keeps, so a standing foot stands still
  for (let k = 0; k < 15; k++) { if (p.only && !p.only.includes(k)) continue; const a = F.slice(k * 7, k * 7 + 7); boxFaces([a[0] - root[0], a[1], a[2] - root[2]], a.slice(3), SIZE[k].map(x => x / 2), COL[k], faces); }
  if (p.pair && J.pair) { // the second body of pair_check.luau, already in the world of the first
    const G = J.pair[p.frame];
    for (let k = 0; k < 15; k++) { const b = G.slice(k * 7, k * 7 + 7); boxFaces([b[0] - root[0], b[1], b[2] - root[2]], b.slice(3), SIZE[k].map(x => x / 2), k === 1 || k === 3 || k === 6 ? "#5b6b4a" : COL[k], faces); }
  }
  if (p.with) { // a second figure in the same picture: { file, frame, at: [x, y, z] of its hips, yaw: degrees }
    const J2 = cache[p.with.file] || (cache[p.with.file] = JSON.parse(fs.readFileSync(p.with.file, "utf8"))), G = J2.frames[p.with.frame];
    const h = (p.with.yaw || 0) * Math.PI / 360, qy = [Math.cos(h), 0, Math.sin(h), 0];
    const mul = (q, r) => [q[0] * r[0] - q[1] * r[1] - q[2] * r[2] - q[3] * r[3], q[0] * r[1] + q[1] * r[0] + q[2] * r[3] - q[3] * r[2], q[0] * r[2] - q[1] * r[3] + q[2] * r[0] + q[3] * r[1], q[0] * r[3] + q[1] * r[2] - q[2] * r[1] + q[3] * r[0]];
    for (let k = 0; k < 15; k++) { const b = G.slice(k * 7, k * 7 + 7), d = rot(qy, [b[0] - G[0], b[1] - G[1], b[2] - G[2]]); boxFaces([d[0] + p.with.at[0], d[1] + p.with.at[1], d[2] + p.with.at[2]], mul(qy, b.slice(3)), SIZE[k].map(x => x / 2), k === 1 || k === 3 || k === 6 ? "#5b6b4a" : COL[k], faces); }
  }
  const wp = (a, reach, butt) => { const mid = rot(a.slice(3), [0, (reach - butt) / 2, 0]); boxFaces([a[0] - root[0] + mid[0], a[1] + mid[1], a[2] - root[2] + mid[2]], a.slice(3), [0.07, (reach + butt) / 2, 0.12], "#c9ccd2", faces); };
  if (J.reach > 0 && !p.only) { wp(F.slice(105, 112), J.reach, J.butt); const l = F.slice(112, 119); if (l[3] !== 1 || l[0] !== 0) { if (/Twin|Kali/.test(J.weapon)) wp(l, J.reach, J.butt); } }
  faces.sort((a, b) => a.depth - b.depth);
  const ox = (n % cols) * W, oy = top + Math.floor(n / cols) * H, cx = ox + W / 2, gy = oy + H - 46;
  const P = q => `${(cx + q[0] * S).toFixed(1)},${(gy - (q[1] - (p.floor ?? J.floor ?? 0)) * S).toFixed(1)}`;
  svg += `<clipPath id="c${n}"><rect x="${ox}" y="${oy}" width="${W}" height="${H}"/></clipPath><g clip-path="url(#c${n})">`;
  svg += `<rect x="${ox}" y="${oy}" width="${W}" height="${H}" fill="${p.bad ? "#efe3dc" : "#e7e4dc"}"/>`;
  const g = [[-4, -4], [4, -4], [4, 4], [-4, 4]].map(v => cam([v[0], p.floor ?? J.floor ?? 0, v[1]]));
  svg += `<polygon points="${g.map(P).join(" ")}" fill="#cfc9bb"/>`;
  for (const f of faces) svg += `<polygon points="${f.pts.map(P).join(" ")}" fill="${f.fill}" stroke="#1b1a18" stroke-width="0.6" stroke-linejoin="round"/>`;
  svg += `</g><text x="${ox + 10}" y="${oy + 22}" font-family="sans-serif" font-size="15" font-weight="600" fill="#1b1a18">${p.label || ""}</text>`;
  if (p.note) svg += `<text x="${ox + 10}" y="${oy + H - 12}" font-family="sans-serif" font-size="12.5" fill="#3a3733">${p.note}</text>`;
  n++;
}
const head = o.title ? `<text x="10" y="23" font-family="sans-serif" font-size="17" font-weight="700" fill="#1b1a18">${o.title}</text>` : "";
fs.writeFileSync(out, `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${cols * W} ${top + rows * H}" width="${cols * W}" height="${top + rows * H}"><rect width="100%" height="100%" fill="#f4f1ea"/>${head}${svg}</svg>`);
