// A broken limb healing under Mend: shaped bone, cords wound round it, three gold bands that pull it straight, then skin that
// closes behind a gold edge, then the sleeve. The hand or foot stays, so a held weapon does too. Two styles: 'cords' (the limb
// fades, violet-ink rope round pale bone) and 'glass' (the limb turns see-through and heals inside, all in gold light).
// Every piece only stretches or slides from its top end, so each can be a skinned MeshPart in Roblox.
import * as THREE from 'three';
import { broken } from './bind.js';
import { clamp, span, smooth, easeOut, LIT, HOT, glow } from './wounds.js';

// Halfway, three gold bands wind round and pull the limb straight (bind.js); the skin closes under them and they sink away.
export const TIME = { away: [0, 0.2], bone: [0.1, 0.72], muscle: [0.5, 1.4], skin: [1.72, 2.16], limb: [2.14, 2.32], all: 2.8 };
const BANDS = { starts: [0.92, 1.12, 1.32], wind: 0.3, pull: 0.12, snap: 1.62, snapped: 1.7, ring: [1.68, 2.1], cool: [2.0, 2.28], sink: [2.28, 2.72], all: 2.8 };
const BONE = new THREE.Color('#E6DCC4'), BONE_LOW = new THREE.Color('#8E7F70'), PLUM = new THREE.Color('#584069'), PLUM_LOW = new THREE.Color('#1E1629'), GOLD_LOW = new THREE.Color('#8A5F22');
const mat = (over = {}) => new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.72, metalness: 0, side: THREE.DoubleSide, ...over });

// a surface over rings (0..rows) and angles (0..around); at(v, a) gives [x, y, z, colour]
function skinned(mesh, rows, around, at) {
  const pos = [], col = [], idx = [], n = around + 1;
  for (let i = 0; i <= rows; i++) for (let j = 0; j <= around; j++) { const [x, y, z, c] = at(i / rows, j / around * Math.PI * 2); pos.push(x, y, z); col.push(c.r, c.g, c.b); }
  for (let i = 0; i < rows; i++) for (let j = 0; j < around; j++) { const a = i * n + j, b = a + n; idx.push(a, a + 1, b, b, a + 1, b + 1); }
  mesh.geometry.dispose(); const g = mesh.geometry = new THREE.BufferGeometry(); g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3)); g.setAttribute('color', new THREE.Float32BufferAttribute(col, 3)); g.setIndex(idx); g.computeVertexNormals();
  const N = g.attributes.normal; for (let i = 0; i <= rows; i++) { const a = i * n, b = a + around, x = N.getX(a) + N.getX(b), y = N.getY(a) + N.getY(b), z = N.getZ(a) + N.getZ(b), l = Math.hypot(x, y, z) || 1; for (const k of [a, b]) N.setXYZ(k, x / l, y / l, z / l); }
}
// the blocky limb's outline: a square with soft corners
const square = (a, half, soft = 7) => { const c = Math.cos(a), s = Math.sin(a), k = (Math.abs(c) ** soft + Math.abs(s) ** soft) ** (-1 / soft); return [c * k * half, s * k * half]; };

const STEPS = (() => { const P = [], N = 2000; let l = 0, q = null; for (let i = 0; i <= N; i++) { const a = i / N * Math.PI * 2, p = square(a, 1, 14); if (q) l += Math.hypot(p[0] - q[0], p[1] - q[1]); P.push([l, a]); q = p; } return (u) => { const w = u * l; let lo = 0, hi = N; while (hi - lo > 1) { const m = (lo + hi) >> 1; if (P[m][0] < w) lo = m; else hi = m; } return P[lo][1] + (P[hi][1] - P[lo][1]) * (w - P[lo][0]) / (P[hi][0] - P[lo][0] || 1); }; })();
const outline = (u, half) => square(STEPS(((u % 1) + 1) % 1), half, 14);
// One bone from (x, y0) to (x, y1). Its two knuckles keep their shape; the shaft between them grows.
function bone({ light = false, x = 0, z = 0, x1 = x, y0, y1, r, knob, flat = 0.8, bow = 0 }) {
  const mesh = new THREE.Mesh(new THREE.BufferGeometry(), light ? new THREE.MeshBasicMaterial({ vertexColors: true, side: THREE.DoubleSide }) : mat({ roughness: 0.6 })), c = new THREE.Color(), len = y0 - y1, cap = Math.min(knob * 1.5, len * 0.34); mesh.castShadow = mesh.receiveShadow = !light;
  mesh.userData.draw = (k) => {
    mesh.visible = k > 0.01; if (!mesh.visible) return; const now = cap * 2 + (len - cap * 2) * k, start = smooth(clamp(k * 6));
    skinned(mesh, 44, 24, (v, a) => {
      // rows are shared out: a third to each knuckle, a third to the shaft
      const d = v < 0.36 ? v / 0.36 * cap : v > 0.64 ? now - (1 - v) / 0.36 * cap : cap + (now - cap * 2) * (v - 0.36) / 0.28, e = Math.min(d, now - d) / cap, u = d / now;
      const lobe = 0.7 + 0.4 * Math.abs(Math.cos(a)) ** 1.3 - 0.12 * Math.abs(Math.sin(a)) ** 3, end = e >= 1 ? 0 : Math.sin(Math.PI * clamp(0.3 + 0.7 * e)) ** 1.1, tip = Math.sqrt(1 - (1 - clamp(e * 2.6)) ** 2);
      const ridge = 0.06 * Math.cos(a * 3 + 1.2 + u * 2), R = (r * (1 + ridge + 0.16 * Math.abs(u - 0.5) * 2) * clamp(0.3 + e * 1.5) + (knob - r) * lobe * end) * tip * start;
      c.copy(light ? GOLD_LOW : BONE_LOW).lerp(light ? HOT : BONE, clamp(0.35 + 0.65 * Math.min(1, R / r) - 0.35 * (e < 1 ? Math.abs(Math.sin(a)) ** 6 * end : 0) + ridge * 2 - (light ? 0.35 * (1 - Math.abs(Math.sin(a * 0.5 + 0.8))) : 0))); return [x + (x1 - x) * u * k + bow * Math.sin(Math.PI * u) + Math.cos(a) * R, y0 - d, z + Math.sin(a) * R * flat, c];
    });
    return new THREE.Vector3(x + (x1 - x) * k, y0 - now, z);
  };
  return mesh;
}
// One cord: a two-ply rope, as thick at its ends as in its middle, wound round the bone. lean(point) bends it with the limb.
function cord({ a0, turn, y0, y1, half, fat, light, lean }) {
  const mesh = new THREE.Mesh(new THREE.BufferGeometry(), light ? new THREE.MeshBasicMaterial({ vertexColors: true, side: THREE.DoubleSide }) : mat({ roughness: 0.85 })), c = new THREE.Color(); mesh.castShadow = mesh.receiveShadow = !light;
  const path = (v, off = 0) => { const a = a0 + off + turn * (v - 0.5), [x, z] = square(a, half * 0.68, 4); return [x, y0 + (y1 - y0) * v, z, a]; };
  mesh.userData.draw = (k) => {
    mesh.visible = k > 0.01; if (!mesh.visible) return;
    skinned(mesh, 90, 16, (w, t) => {
      const v = w * k, [x, y, z, a] = path(v), tip = k < 1 ? clamp((1 - w) * 16) ** 0.5 : 1, ply = Math.abs(Math.cos(t - v * 30)), R = fat * (0.72 + 0.28 * ply) * tip, o = Math.cos(t) * R, q = Math.sin(t) * R, nx = Math.cos(a), nz = Math.sin(a), lit = clamp(0.1 + 0.6 * ply + 0.3 * Math.cos(t));
      if (light) c.copy(GOLD_LOW).lerp(LIT, lit); else c.copy(PLUM_LOW).lerp(PLUM, lit); return [...lean(x + nx * o - nz * q, y), z + nz * o + nx * q, c];
    });
    const [x, y, z] = path(k); return new THREE.Vector3(...lean(x, y), z + fat);
  };
  const gold = mesh.userData.gold = new THREE.Mesh(new THREE.BufferGeometry(), new THREE.MeshBasicMaterial({ vertexColors: true, transparent: true })); // the thread between two cords
  mesh.userData.thread = (k) => { gold.visible = k > 0.02; if (!gold.visible) return;
    skinned(gold, 60, 6, (w, t) => { const v = w * k, [x, y, z, a] = path(v, Math.PI / 8), R = 0.014, d = fat * 0.5, hot = clamp((w - 0.75) * 4) * (k < 1 ? 1 : 0); c.copy(LIT).lerp(HOT, hot); return [...lean(x + Math.cos(a) * (d + Math.cos(t) * R), y), z + Math.sin(a) * (d + Math.cos(t) * R) + Math.sin(t) * R * Math.cos(a), c]; }); };
  return mesh;
}

// limb: { top, joint, end } heights of the shoulder or hip, elbow or knee, wrist or ankle; last = lower end. worn(k 0..1) shows the real limb.
export function regrow({ top, joint, wrist, half = 0.49, skin, leg = false, worn, bend = () => {}, style = 'cords' }) {
  const g = new THREE.Group(), knobs = half * (leg ? 0.36 : 0.32), light = style === 'glass', last = wrist, spark = [glow(HOT, 0.34, 0), glow(HOT, 0.34, 0)];
  const bones = [[bone({ light, y0: top - 0.02, y1: joint + 0.0, r: half * (leg ? 0.23 : 0.2), knob: knobs, bow: leg ? 0.03 : 0.015 })],
    leg ? [bone({ light, x: 0.03, y0: joint - 0.01, y1: wrist, r: half * 0.19, knob: knobs * 0.88 }), bone({ light, x: -0.19, x1: -0.15, y0: joint - 0.1, y1: wrist, r: half * 0.085, knob: half * 0.17, bow: -0.03 })]
      : [bone({ light, x: -0.1, x1: -0.13, y0: joint - 0.01, y1: wrist, r: half * 0.13, knob: half * 0.2, bow: -0.03 }), bone({ light, x: 0.13, x1: 0.12, y0: joint - 0.02, y1: wrist, r: half * 0.115, knob: half * 0.175, bow: 0.05 })]];
  const below = new THREE.Group(), hung = new THREE.Group(); below.position.y = joint; hung.position.y = -joint; below.add(hung); g.add(below); bones.forEach((set, s) => set.forEach((b) => (s ? hung : g).add(b)));
  let tilt = 0, slip = 0; const lean = (x, y) => { const d = joint - y; if (d <= -0.12) return [x, y]; const k = smooth(clamp((d + 0.12) / 0.24)), a = tilt * k, c = Math.cos(a), q = Math.sin(a); return [x * c + d * q + slip * k, joint + x * q - d * c]; };
  const strands = Array.from({ length: 8 }, (_, i) => { const m = cord({ a0: i / 8 * Math.PI * 2 + 0.2, turn: 1.5, y0: top - 0.02, y1: wrist + 0.01, half, fat: light ? 0.045 : 0.1, light, lean }); g.add(m, m.userData.gold); return { m, i }; });
  // skin: a sleeve of the limb's own colour with a toothed lower edge, like wedge marks, and gold along it
  const tone = new THREE.Color(skin), hide = new THREE.Mesh(new THREE.BufferGeometry(), mat({ roughness: 0.75 })), rim = new THREE.Mesh(new THREE.BufferGeometry(), new THREE.MeshBasicMaterial({ vertexColors: true, transparent: true })), haze = new THREE.Mesh(new THREE.BufferGeometry(), new THREE.MeshBasicMaterial({ vertexColors: true, transparent: true, opacity: 0.1, depthWrite: false, blending: THREE.AdditiveBlending })); hide.castShadow = hide.receiveShadow = true; g.add(hide, rim, haze, ...spark);
  const tooth = (a, k) => { const u = a / (Math.PI * 2) * 8, i = Math.floor(u), f = u - i, h = 0.6 + 0.4 * Math.sin(i * 2.4 + 1); return Math.max(0, 1 - Math.abs(f - 0.5) * 2.6) ** 1.2 * h * 0.13 * Math.sin(Math.PI * clamp(k)) ** 0.4; };
  const bands = broken({ half: half + 0.005, at: joint + (leg ? 0.02 : -0.02), wide: 0.046,  time: BANDS, from: [-2.6, 1.6, 3.2], bend: (k) => { tilt = (leg ? 0.36 : -0.5) * k; slip = (leg ? -0.08 : 0.1) * k; below.rotation.z = tilt; below.position.x = slip; bend(tilt, slip); } }); g.add(bands);
  const lamp = new THREE.PointLight(LIT, 0, 4, 1.8); g.add(lamp);
  g.play = (t) => {
    const T = TIME, on = t != null && t >= 0 && t < T.all; bands.play(t); bands.children[0].visible = bands.children[1].visible = !on || light || t < 0.05 || t > T.limb[1]; [...bones.flat(), ...strands.flatMap(({ m }) => [m, m.userData.gold]), ...spark, hide, rim, haze].forEach((m) => { m.visible = on; }); lamp.intensity = 0; if (!on) { worn(1, false); return; }
    const kb = span(t, ...T.bone), km = span(t, ...T.muscle), ks = smooth(span(t, ...T.skin)), kl = smooth(span(t, ...T.limb)), away = smooth(span(t, ...T.away)); worn(light ? 1 - 0.84 * away * (1 - kl) : Math.max(1 - away, kl), light && kl < 1);
    const heads = [], covered = ks >= 0.999;
    bones.forEach((set, s) => set.forEach((b, i) => { const from = s * 0.4 + i * 0.06, k = easeOut(span(kb, from, from + 0.5)), h = b.userData.draw(covered ? 0 : k); if (h && k < 0.99 && kb < 1) heads.push(s ? h.sub(new THREE.Vector3(0, joint, 0)).applyEuler(below.rotation).add(below.position) : h); }));
    strands.forEach(({ m, i }) => { const from = ((i * 3) % 8) * 0.05, k = easeOut(span(km, from, from + 0.6)), h = m.userData.draw(covered ? 0 : k); m.userData.thread(covered ? 0 : k); if (h && k > 0.02 && k < 0.97 && h.z > 0) heads.push(h); });
    spark.forEach((p, i) => { const h = heads[i]; p.material.opacity = h ? 0.75 : 0; if (h) p.position.copy(h); });
    const front = top + 0.02 + (last - top - 0.02) * ks, edge = (a) => Math.max(last, front - tooth(a, ks)); hide.visible = ks > 0.01 && kl < 1; rim.visible = haze.visible = ks > 0.01 && !covered;
    if (hide.visible) {
      const c = new THREE.Color(); skinned(hide, 14, 192, (v, a) => { const lip = 1 - 0.02 * clamp((v - 0.9) * 10), [x, z] = v === 1 && covered ? [0, 0] : outline(a / 6.28318, half * 0.985 * lip), e = edge(a), y = v === 1 && covered ? e : top + (e - top) * Math.min(1, v * (covered ? 14 / 13 : 1)); c.copy(tone).lerp(LIT, covered ? 0 : 0.4 * clamp((v - 0.8) * 5) ** 2); return [x, y, z, c]; });
      for (const [m, r] of [[rim, 0.012], [haze, 0.045]]) if (rim.visible) skinned(m, 6, 192, (v, a) => { const [x, z] = outline(a / 6.28318, half * 0.985 + Math.cos(v * 6.283) * r); c.copy(LIT).lerp(HOT, 0.35); return [x, edge(a) + Math.sin(v * 6.283) * r, z, c]; });
      
    }
    lamp.position.set(0.3, ks > 0 ? front : (heads[0] ? heads[0].y : 0), half + 0.8); lamp.intensity = 0.7 * span(t, 0, 0.2) * (1 - span(t, 2.1, 2.4));
  };
  g.play(null); return g;
}
