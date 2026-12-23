// A broken body part and the golden bands that bind it straight: the preview of what Mend does to breaks. Cuts are sewn,
// breaks are bound. No bone, no muscle, nothing red: a crooked dark line, three bands, one short pull, a faint line.
import * as THREE from 'three';
import { clamp, span, smooth, easeOut, LIT, HOT, VERD, glow } from './wounds.js';

export const TIME = { starts: [0.0, 0.42, 0.84], wind: 0.4, pull: 0.16, snap: 1.4, snapped: 1.5, ring: [1.46, 1.95], cool: [1.6, 1.95], sink: [2.0, 2.55], all: 2.8 };
const INK = new THREE.Color('#171013');

// a strip with a raised middle along path points { p, n (out), w (half width) }
function strip(geo, pts, thick) {
  const pos = [], col = [], run = [], idx = [], up = new THREE.Vector3(), d = new THREE.Vector3(), rows = [[-1, 0, 0.12], [-0.84, 1, 0.95], [-0.6, 0.35, 0.22], [0, 0.95, 1], [0.6, 0.35, 0.22], [0.84, 1, 0.95], [1, 0, 0.12]];
  pts.forEach((q, i) => {
    d.copy(pts[Math.min(i + 1, pts.length - 1)].p).sub(pts[Math.max(i - 1, 0)].p).normalize(); up.crossVectors(q.n, d).normalize();
    for (const [s, h, c] of rows) { pos.push(q.p.x + up.x * s * q.w + q.n.x * h * thick, q.p.y + up.y * s * q.w + q.n.y * h * thick, q.p.z + up.z * s * q.w + q.n.z * h * thick); col.push(c, c, c); run.push(i / (pts.length - 1)); }
    if (i) for (let j = 0; j < 6; j++) { const a = (i - 1) * 7 + j, b = i * 7 + j; idx.push(a, b, a + 1, b, b + 1, a + 1); }
  });
  geo.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3)); geo.setAttribute('color', new THREE.Float32BufferAttribute(col, 3)); geo.setAttribute('run', new THREE.Float32BufferAttribute(run, 1)); geo.setIndex(idx); geo.computeVertexNormals();
}
// the light a band carries itself follows its relief too, or the grooves fill up
const relief = (m) => { m.onBeforeCompile = (s) => { s.fragmentShader = s.fragmentShader.replace('#include <emissivemap_fragment>', '#include <emissivemap_fragment>\n totalEmissiveRadiance *= vColor.rgb * vColor.rgb; totalEmissiveRadiance += vec3(1.0, 0.9, 0.66) * 0.6 * exp(-pow((vRun - uShine) * 9.0, 2.0));').replace('#include <common>', '#include <common>\n varying float vRun; uniform float uShine;'); s.uniforms.uShine = SHINE; s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\n attribute float run; varying float vRun;').replace('#include <begin_vertex>', '#include <begin_vertex>\n vRun = run;'); }; return m; };
const SHINE = { value: -1 };
const metal = () => relief(new THREE.MeshStandardMaterial({ vertexColors: true, color: LIT.clone(), roughness: 0.4, metalness: 0.25, emissive: LIT.clone(), emissiveIntensity: 0.12, transparent: true, side: THREE.DoubleSide }));

// The way round a blocky limb: front middle, round the four sides, back to the front. half = half its thickness.
function round(half, s, gap) {
  const a = half + gap, r = 0.07 + gap, flat = a - r, side = flat * 2, bend = Math.PI / 2 * r, total = 4 * (side + bend); let q = (s * total + side / 2) % total, k = 0;
  while (q >= side + bend) { q -= side + bend; k++; }
  let x, z, nx = 0, nz = 1; if (q < side) { x = -flat + q; z = a; } else { const t = (q - side) / r; x = flat + Math.sin(t) * r; z = flat + Math.cos(t) * r; nx = Math.sin(t); nz = Math.cos(t); }
  for (let i = 0; i < k; i++) { [x, z] = [z, -x]; [nx, nz] = [nz, -nx]; }
  return [new THREE.Vector3(x, 0, z), new THREE.Vector3(nx, 0, nz)];
}
// One wedge of the seal's script: a broad head that runs out into a tail.
function wedge(size) {
  const s = new THREE.Shape(); s.moveTo(-0.42, 0.5); s.quadraticCurveTo(0, 0.24, 0.42, 0.5); s.quadraticCurveTo(0.1, 0.16, 0.015, -1.7); s.lineTo(-0.015, -1.7); s.quadraticCurveTo(-0.1, 0.16, -0.42, 0.5);
  const g = new THREE.ExtrudeGeometry(s, { depth: 0.12, bevelEnabled: true, bevelSize: 0.05, bevelThickness: 0.07, bevelSegments: 1 }); g.scale(size, size, size); g.deleteAttribute('uv'); const n = g.attributes.position.count; g.setAttribute('color', new THREE.Float32BufferAttribute(new Float32Array(n * 3).fill(1), 3)); g.setAttribute('run', new THREE.Float32BufferAttribute(new Float32Array(n).fill(0.5), 1)); return new THREE.Mesh(g, metal());
}

// kind limb: bands go round it. kind trunk: bands lie flat across the spot. bend(k 0..1) turns the body part itself.
export function broken({ kind = 'limb', half = 0.5, at = 0, gap = 0.3, wide = 0.047, length = 0.95, bend = () => {}, from = [2.6, 2.2, 2.6], bands = 3, ink = true, time = TIME }) {
  const g = new THREE.Group(), limb = kind === 'limb'; g.position.y = at;
  const inkMat = new THREE.MeshBasicMaterial({ color: INK, transparent: true, side: THREE.DoubleSide, depthWrite: false }), line = new THREE.Mesh(new THREE.BufferGeometry(), inkMat), rimMat = new THREE.MeshBasicMaterial({ color: '#ffffff', transparent: true, opacity: 0.16, side: THREE.DoubleSide, depthWrite: false }), rim = new THREE.Mesh(new THREE.BufferGeometry(), rimMat); g.add(rim, line);
  // the break: long steps to and fro, straightened by k
  const zig = [[0, 0.03], [0.13, 0.07], [0.24, -0.035], [0.31, -0.02], [0.45, -0.12], [0.52, 0.045], [0.68, 0.09], [0.79, -0.01], [0.88, 0.015], [1, -0.05]], side = (u) => { let k = 0; while (k < zig.length - 2 && u > zig[k + 1][0]) k++; const v = (u - zig[k][0]) / (zig[k + 1][0] - zig[k][0]); return zig[k][1] + (zig[k + 1][1] - zig[k][1]) * v; }, front = limb ? half + 0.006 : 0.006;
  function crack(mesh, crooked, off, thick) {
    const pos = [], idx = [], N = 90;
    for (let i = 0; i <= N; i++) {
      const u = i / N, w = thick * Math.sin(Math.PI * u) ** 0.7 * (1 + 0.12 * Math.sin(i * 0.9) + 0.3 * Math.sin(i * 0.31 + 1));
      const x = side(u) * (0.1 + 0.9 * crooked) * 1.3 + off, y = (0.5 - u) * length + off * 0.6; pos.push(x - w, y, front, x + w, y, front); if (i) idx.push(i * 2 - 2, i * 2, i * 2 - 1, i * 2, i * 2 + 1, i * 2 - 1);
    }
    for (const [u, dx, dy] of crooked > 0.05 ? [[0.45, -0.13, -0.05], [0.68, 0.12, 0.07]] : []) { const x = side(u) * (0.1 + 0.9 * crooked) * 1.3 + off, y = (0.5 - u) * length + off * 0.6, n = pos.length / 3, k = crooked; pos.push(x, y + thick * 0.7, front, x, y - thick * 0.7, front, x + dx * k, y + dy * k, front); idx.push(n, n + 1, n + 2); }
    mesh.geometry.dispose(); mesh.geometry = new THREE.BufferGeometry(); mesh.geometry.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3)); mesh.geometry.setIndex(idx);
  }
  const place = [-0.3, 0.3, 0].map((y) => y * gap / 0.3), lean = limb ? [0.05, 0.035, -0.045] : [0.06, 0.05, -0.05];
  const list = Array.from({ length: bands }, (_, i) => {
    const band = new THREE.Mesh(new THREE.BufferGeometry(), metal()), tail = new THREE.Mesh(new THREE.BufferGeometry(), new THREE.MeshBasicMaterial({ color: LIT.clone().lerp(HOT, 0.4), transparent: true })), haze = new THREE.Mesh(new THREE.BufferGeometry(), new THREE.MeshBasicMaterial({ color: LIT, transparent: true, opacity: 0.16, depthWrite: false, blending: THREE.AdditiveBlending })), lock = wedge(wide * 3.1), spark = glow(HOT, 0.3, 0);
    band.castShadow = true; g.add(band, tail, haze, lock, spark); return { band, tail, haze, lock, spark, y: bands === 1 ? 0 : place[i], lean: lean[i] };
  });
  const hoop = new THREE.Mesh(new THREE.BufferGeometry(), new THREE.MeshBasicMaterial({ color: LIT.clone().lerp(HOT, 0.3), transparent: true, side: THREE.DoubleSide, depthWrite: false })), lamp = new THREE.PointLight(LIT, 0, 4, 1.8); lamp.position.set(0.3, 0, half + 0.7); g.add(hoop, lamp);
  const src = new THREE.Vector3(...from);
  function bandPoint(b, s, loose) {
    if (limb) { const [p, n] = round(half, s, 0.012 + 0.13 * loose); p.y = b.y + b.lean * p.x / half + 0.05 * loose * Math.sin(s * 9); return { p, n, w: wide * (0.75 + 0.25 * Math.min(1, s * 8, (1 - s) * 8)) }; }
    const x = (s - 0.5) * half * 2, k = smooth(clamp(Math.min(s, 1 - s) * 9)); return { p: new THREE.Vector3(x, b.y + b.lean * x / half, 0.014 - 0.045 * (1 - k) + 0.16 * loose * Math.sin(Math.PI * s)), n: new THREE.Vector3(0, 0, 1), w: wide * (0.85 + 0.15 * k) };
  }
  g.play = (t) => {
    const open = t == null || t < 0, T = time, sink = open ? 0 : smooth(span(t, ...T.sink)); let straight = 0;
    list.forEach((b, i) => {
      const t0 = T.starts[i], q = open ? 0 : easeOut(span(t, t0, t0 + T.wind)), tight = open ? 0 : smooth(span(t, t0 + T.wind * 0.75, t0 + T.wind + T.pull)); straight += tight * 0.2;
      const on = q > 0.01 && sink < 1; b.band.visible = on; b.tail.visible = b.haze.visible = on && q < 0.995; b.lock.visible = tight > 0.02 && sink < 1; b.spark.visible = on;
      if (!on) return;
      const n = Math.max(6, Math.round(110 * q)), P = [], loose = (1 - tight) - 0.3 * sink; for (let k = 0; k <= n; k++) P.push(bandPoint(b, q * 0.999 * k / n, Math.max(-0.2, loose))); b.band.geometry.dispose(); b.band.geometry = new THREE.BufferGeometry(); strip(b.band.geometry, P, 0.017 * (1 - sink));
      const head = P[P.length - 1].p, m = b.band.material; m.opacity = b.lock.material.opacity = 1 - span(sink, 0.1, 1); b.band.castShadow = sink < 0.1;
      const cool = span(t, ...T.cool), hot = Math.max(1 - tight, 1 - Math.abs(t - T.snapped) / 0.14, 0); for (const x of [m, b.lock.material]) { x.color.copy(LIT).lerp(VERD, cool); x.emissive.copy(LIT).lerp(HOT, hot * 0.5).lerp(VERD, cool); x.emissiveIntensity = 0.1 + 0.3 * hot - 0.04 * cool; }
      if (b.tail.visible) {
        const back = src.clone().setY(src.y + b.y), mid = back.clone().lerp(head, 0.55); mid.y += 0.35; mid.z += 0.25; const start = q * 0.9, C = new THREE.QuadraticBezierCurve3(back, mid, head.clone()), pts = Array.from({ length: 24 }, (_, k) => C.getPoint(start + (1 - start) * k / 23)), curve = new THREE.CatmullRomCurve3(pts);
        for (const [mesh, r] of [[b.tail, 0.02], [b.haze, 0.055]]) { mesh.geometry.dispose(); mesh.geometry = new THREE.TubeGeometry(curve, 40, r, 6, false); const a = mesh.geometry.attributes.position, c = new THREE.Vector3(); for (let r0 = 0; r0 <= 40; r0++) { curve.getPointAt(r0 / 40, c); const k = (r0 / 40) ** 0.6; for (let j = 0; j <= 6; j++) { const e = r0 * 7 + j; a.setXYZ(e, c.x + (a.getX(e) - c.x) * k, c.y + (a.getY(e) - c.y) * k, c.z + (a.getZ(e) - c.z) * k); } } }
      }
      b.spark.position.copy(head); b.spark.position.z += 0.03; b.spark.material.opacity = q < 0.995 ? 0.9 : 0.9 * (1 - span(t, t0 + T.wind, t0 + T.wind + 0.2));
      // the wedge is pressed in where the two ends meet
      const c = limb ? new THREE.Vector3(0, b.y, half + 0.03) : new THREE.Vector3(0.02, b.y, 0.035); if (!limb) c.y += b.lean * c.x / half; c.z += 0.25 * (1 - tight) - 0.06 * sink; b.lock.position.copy(c); b.lock.scale.setScalar(0.6 + 0.4 * tight); b.lock.rotation.z = b.lean * 0.6 + 1.57 * (limb && i === 1 ? -1 : 1);
    });
    SHINE.value = open ? -1 : -0.2 + 1.4 * span(t, T.snapped - 0.02, T.snapped + 0.32);
    const kick = open ? 0 : span(t, T.snap, T.snapped); straight = Math.min(1, straight + 0.4 * smooth(kick)); const over = open ? 0 : Math.max(0, 1 - Math.abs(t - T.snapped - 0.03) / 0.09) * 0.14; bend(1 - straight - over);
    const healed = open ? 0 : span(t, 1.5, 2.4); crack(line, 1 - straight, 0, 0.02 * (1 - 0.55 * healed)); line.visible = rim.visible = ink; crack(rim, 1 - straight, 0.017, 0.011); inkMat.opacity = 0.95 - 0.7 * healed; rimMat.opacity = 0.2 * (1 - healed);
    const w = open ? 0 : span(t, ...T.ring), e = easeOut(w); hoop.visible = w > 0 && w < 1;
    if (hoop.visible) { hoop.geometry.dispose(); const R = limb ? half * 1.45 + 0.2 * e : 0.22 + 0.42 * e; hoop.geometry = new THREE.RingGeometry(R - (limb ? 0.09 : 0.05) * (1 - w) - 0.015, R, 72); hoop.rotation.x = limb ? -Math.PI / 2 + 0.12 : 0; hoop.position.z = limb ? 0 : 0.06; hoop.material.opacity = 1 - w ** 2; }
    lamp.intensity = open ? 0 : 0.9 * Math.max(0, 1 - Math.abs(t - T.snapped) / 0.3) + 0.35 * span(t, T.starts[0], T.starts[0] + 0.2) * (1 - span(t, T.snapped + 0.1, T.snapped + 0.7));
  };
  g.play(null); return g;
}
