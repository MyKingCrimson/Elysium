// Wounds and the golden thread that sews them shut. Relief is for materials only (frayed cloth, split plate, leather); skin
// stays flat with one thin ink line and a flush, never an opening: nothing here may read as open flesh. Preview of what becomes
// skinned MeshParts in Roblox (greyscale vertex colours only: skin, cloth and metal colours are tints at run time).
import * as THREE from 'three';
export const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v));
export const span = (t, a, b) => clamp((t - a) / (b - a));
export const smooth = (u) => u * u * (3 - 2 * u);
export const easeOut = (u) => 1 - (1 - clamp(u)) ** 3;
export const LIT = new THREE.Color('#FFD275'), HOT = new THREE.Color('#FFF6E0'), VERD = new THREE.Color('#7FB09A');
const INK = new THREE.Color('#1d1013'), PLUM = new THREE.Color('#4a2a30');

// value noise that never repeats along a lip
const hash = (n) => { const s = Math.sin(n * 127.1) * 43758.5453; return s - Math.floor(s); };
const noise = (x, seed) => { const i = Math.floor(x), f = smooth(x - i); return (hash(i + seed * 57) * (1 - f) + hash(i + 1 + seed * 57) * f) * 2 - 1; };
const rough = (x, seed, fine = 1) => noise(x * 3, seed) * 0.6 + noise(x * 7, seed + 3) * 0.3 * (0.4 + 0.6 * fine) + noise(x * 17, seed + 7) * 0.2 * fine;

export function softSprite(size = 128, power = 2) {
  const c = document.createElement('canvas'); c.width = c.height = size; const g = c.getContext('2d'), d = g.createImageData(size, size);
  for (let y = 0; y < size; y++) for (let x = 0; x < size; x++) { const r = Math.hypot(x - size / 2 + .5, y - size / 2 + .5) / size * 2; d.data.set([255, 255, 255, 255 * clamp(1 - r) ** power], (y * size + x) * 4); }
  g.putImageData(d, 0, 0); return new THREE.CanvasTexture(c);
}
const GLOW = softSprite();
const inkOnly = (s) => s < 0 ? 1 : s === 0.2 ? 0.7 : s === 1 ? 0.25 : 0; // on skin only the ink line is drawn, the skin itself shows round it
export const glow = (color, size, opacity = 1) => { const s = new THREE.Sprite(new THREE.SpriteMaterial({ map: GLOW, color, transparent: true, opacity, depthWrite: false, blending: THREE.AdditiveBlending })); s.scale.setScalar(size); return s; };

// The skirt lies flush: its normals turn to the surface's own, so no outline shows where the wound ends.
function easeNormals(geo, row, flat) {
  const n = geo.attributes.normal;
  for (let i = 0; i < n.count; i++) { const j = i % row, k = Math.max(flat, j >= row - 1 ? 1 : j === row - 2 ? 0.6 : 0); if (k) { const x = n.getX(i) * (1 - k), y = n.getY(i) * (1 - k), z = n.getZ(i) * (1 - k) + k, l = Math.hypot(x, y, z) || 1; n.setXYZ(i, x / l, y / l, z / l); } }
  n.needsUpdate = true;
}
// The bruised shadow round an opening (a bruise cell of the ink sheets that are already uploaded).
const STAIN = softSprite(128, 1.3);
const stain = (w, h, strength) => { const m = new THREE.Mesh(new THREE.PlaneGeometry(w, h), new THREE.MeshBasicMaterial({ map: STAIN, color: '#3a1f28', transparent: true, opacity: strength, depthWrite: false })); m.position.z = 0.002; m.userData.full = strength; return m; };

// What each surface does when it opens. lip: how proud the edge stands, curl: how far it folds back, jag: how ragged.
const STUFF = {
  skin: { lip: 0, roll: 0.05, jag: 0.45, fine: 0.5, rough: 0.62, metal: 0, crest: 1, floor: INK },
  cloth: { lip: 0.05, roll: 0.08, jag: 0.5, fine: 1, rough: 0.95, metal: 0, crest: 1.18, floor: INK },
  plate: { lip: 0.085, roll: 0.05, jag: 0.34, fine: 0.8, rough: 0.34, metal: 0.85, crest: 1.7, floor: new THREE.Color('#0b0a0c') },
};

// A cut. length and width in studs; base = the colour it is cut into. close(u) per slice comes from the seam front.
export function gash({ length = 1, width = 0.1, base = '#c08a68', stuff = 'skin', seed = 1, stitches = 7, bow = 0.05, under = null, lift = 1 }) {
  const S = { ...STUFF[stuff] }, N = 72, baseC = new THREE.Color(base), g = new THREE.Group(), D = length; S.lip *= lift; S.roll *= lift; // D: noise is laid out in studs, so a short cut is not a comb
  const PROFILE = 9, geo = new THREE.BufferGeometry();
  const pos = new Float32Array((N + 1) * PROFILE * 2 * 3), col = new Float32Array(pos.length / 3 * 4), idx = [];
  for (let side = 0; side < 2; side++) for (let i = 0; i < N; i++) for (let j = 0; j < PROFILE - 1; j++) {
    const a = side * (N + 1) * PROFILE + i * PROFILE + j, b = a + PROFILE; side ? idx.push(a, a + 1, b, b, a + 1, b + 1) : idx.push(a, b, a + 1, b, b + 1, a + 1); // both sides face outward
  }
  geo.setAttribute('position', new THREE.BufferAttribute(pos, 3)); geo.setAttribute('color', new THREE.BufferAttribute(col, 4)); geo.setIndex(idx); // the fourth value fades the skirt into the surface
  const mat = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: S.rough, metalness: S.metal, side: THREE.DoubleSide, transparent: true, polygonOffset: true, polygonOffsetFactor: -2 });
  const mesh = new THREE.Mesh(geo, mat); mesh.castShadow = mesh.receiveShadow = stuff !== 'skin'; mesh.material.depthWrite = stuff !== 'skin'; mesh.renderOrder = stuff === 'skin' ? 1 : 0; g.add(mesh);
  const centre = (u) => bow * (1 - u * u) + 0.018 * D * rough(u * 1.6 * D, seed + 11, 0);
  const taper = (u) => Math.max(0, 1 - Math.abs(u + (stuff === 'skin' ? 0.12 * (1 - u * u) : 0)) ** 1.9) ** 0.8;
  const c = new THREE.Color(), dark = new THREE.Color(), lightIn = new THREE.Color(), underC = new THREE.Color(under || 0);
  // Cloth and leather tear in an L: the lower edge runs fairly straight, the upper one jumps up where a flap was pulled out.
  const flapAt = [-0.34, 0.1, 0.5], peak = (u) => u < flapAt[0] || u > flapAt[2] ? 0 : u < flapAt[1] ? (u - flapAt[0]) / (flapAt[1] - flapAt[0]) : 1 - (u - flapAt[1]) / (flapAt[2] - flapAt[1]);
  const halfWidth = (u, side) => stuff === 'cloth' ? width * (side ? 0.13 : 0.15 + 0.72 * peak(u) ** 0.8) * taper(u) * (1 + (side ? 0.5 : 0.34) * rough(u * 5 * D + 9, seed + side * 5, 1)) : width / 2 * taper(u) * (1 + S.jag * rough(u * 4 * D + 9, seed + side * 5, S.fine)) * (side ? 0.82 : 1.1);
  // state: seam(u) 0 open .. 1 shut, light 0..1 inside, flat 0..1 the ridge sinks back into the skin
  let state = { seam: () => 0, light: 0, flat: 0, scar: 0 };
  function rebuild() {
    let p = 0, q = 0;
    for (let side = 0; side < 2; side++) for (let i = 0; i <= N; i++) {
      const u = i / N * 2 - 1, k = state.seam(u), tp = taper(u), w = halfWidth(u, side) * (1 - k), y0 = centre(u), sg = side ? -1 : 1;
      const jag = (side ? 0.75 : 1.1) * (1 + 0.45 * rough(u * 4 * D, seed + 20 + side * 3, S.fine));
      const h = S.lip * Math.sqrt(tp) * jag * (1 - 0.62 * k) * (1 - state.flat), roll = S.roll * (0.35 + 0.65 * tp) * (1 - 0.35 * k), crest = 0.034 * (1 - 0.5 * k);
      const row = [[0, 0.004, -1], [w * 0.5, 0.006, -0.9], [w * 0.86, h * 0.35, -0.55], [w + 0.004, h * 0.8, 0.2], [w + 0.016, h, 1], [w + crest, h * 0.9, 0.9], [w + crest + roll * 0.35, h * 0.5, 0.62], [w + crest + roll * 0.7, h * 0.14, 0.45], [w + crest + roll, 0.001, 0]];
      const fresh = (1 - state.flat) * tp;
      for (const [y, z, s] of row) {
        pos[p] = u * length / 2; pos[p + 1] = y0 + sg * y; pos[p + 2] = z;
        if (s < 0) { c.copy(S.floor).lerp(PLUM, (1 + s) * 1.2); if (under) c.lerp(underC, 0.9 * (0.55 + 0.45 * Math.min(1, w / (width * 0.4))) * (s === -1 ? 1 : s === -0.9 ? 0.8 : 0.25)); c.lerp(lightIn.copy(LIT).lerp(HOT, 0.15), state.light * (s === -1 ? 0.26 : s === -0.9 ? 0.14 : 0.05)); if (stuff === 'skin') c.lerp(baseC, 0.12); c.lerp(baseC, state.flat); }
        else {
          // the lip: a dark bitten edge, a crest that catches the light, then back to the plain surface
          c.copy(baseC); const edge = s === 0.2 ? 0.7 : 0, shade = s === 1 ? S.crest : s === 0.62 ? 0.84 : s === 0.45 ? 0.9 : 1;
          dark.copy(stuff === 'skin' ? PLUM : S.floor); c.multiplyScalar(1 + (shade - 1) * fresh); c.lerp(dark, Math.max(edge * fresh, stuff === 'skin' ? s * 0.16 * fresh : 0) * (1 - 0.5 * k));
          if (s >= 0.2 && s <= 1) c.lerp(LIT, state.light * (s === 0.2 ? 0.6 : 0.1));
          if (state.scar && (s === 0.2 || s === 1)) c.lerp(new THREE.Color(0xffffff), 0.22 * state.scar * tp);
        }
        col[q] = c.r; col[q + 1] = c.g; col[q + 2] = c.b; col[q + 3] = stuff === 'skin' ? inkOnly(s) : s === 0 ? 0 : s === 0.45 ? 0.5 : s === 0.62 ? 0.95 : 1; q += 4; p += 3;
      }
    }
    geo.attributes.position.needsUpdate = geo.attributes.color.needsUpdate = true; geo.computeVertexNormals(); easeNormals(geo, PROFILE, state.flat); drawFrays(); drawFlap();
  }
  const frays = [];
  if (stuff === 'cloth') for (let i = 0; i < 9; i++) {
    const u = i > 5 ? [-0.2, 0.16, 0.36][i - 6] : -0.72 + i * 0.27 + 0.05 * noise(i * 3.3, seed), side = i % 2, m = new THREE.Mesh(new THREE.BufferGeometry(), new THREE.MeshStandardMaterial({ color: baseC.clone().multiplyScalar(1.15), roughness: 1 }));
    m.castShadow = true; g.add(m); frays.push({ m, u, across: i > 5, sg: side ? -1 : 1, side, reach: 0.35 + 0.5 * hash(i + seed), lean: noise(i * 7.7, seed + 2) * 0.09 });
  }
  function drawFrays() {
    for (const f of frays) {
      const w = halfWidth(f.u, f.side) * (1 - state.seam(f.u)), y = centre(f.u), x = f.u * length / 2; f.m.visible = w > 0.012; if (!f.m.visible) continue;
      const a = new THREE.Vector3(x, y + f.sg * (w + 0.01), 0.04), b = f.across ? new THREE.Vector3(x + f.lean * 1.6, y - f.sg * halfWidth(f.u, 1 - f.side) * (1 - state.seam(f.u)), 0.045) : new THREE.Vector3(x + f.lean, y + f.sg * w * (1 - f.reach), 0.012), m = a.clone().lerp(b, 0.5); m.z = 0.06; if (f.across) m.x += f.lean;
      f.m.geometry.dispose(); f.m.geometry = new THREE.TubeGeometry(new THREE.CatmullRomCurve3([a, m, b]), 8, 0.0045, 4, false);
    }
  }
  // the flap: hinged on the lower edge, it hangs over the front and folds back up over the hole as the seam closes
  const FU = 18, FV = 12, flapGeo = new THREE.BufferGeometry(), flapPos = new Float32Array((FU + 1) * (FV + 1) * 3), flapMat = new THREE.MeshStandardMaterial({ color: baseC.clone(), roughness: S.rough, side: THREE.DoubleSide, transparent: true }), flap = stuff === 'cloth' ? new THREE.Mesh(flapGeo, flapMat) : null;
  if (flap) { const f = []; for (let i = 0; i < FU; i++) for (let j = 0; j < FV; j++) { const a = i * (FV + 1) + j, b = a + FV + 1; f.push(a, b, a + 1, b, b + 1, a + 1); } flapGeo.setAttribute('position', new THREE.BufferAttribute(flapPos, 3)); flapGeo.setIndex(f); flap.castShadow = flap.receiveShadow = true; g.add(flap); }
  function drawFlap() {
    if (!flap) return;
    const shut = smooth(state.seam(0.08)), turn = 2.98 * (1 - shut); let p = 0;
    for (let i = 0; i <= FU; i++) {
      const u = flapAt[0] + (flapAt[2] - flapAt[0]) * i / FU, long = width * 0.8 * peak(u) ** 0.8 * (1 + 0.22 * rough(u * 7 * D, seed + 41)); let y = centre(u) - halfWidth(u, 1) * (1 - shut), z = 0.012;
      for (let j = 0; j <= FV; j++) { const v = j / FV, a = turn * Math.min(1, v * 3.2 + 0.1); flapPos[p] = (u + 0.05 * v * (1 - shut)) * length / 2; flapPos[p + 1] = y; flapPos[p + 2] = z * (1 - state.flat) + 0.01 + 0.012 * (1 - shut) * Math.sin(v * 5 + u * 9) * v; p += 3; y += Math.cos(a) * long / FV; z += Math.sin(a) * long / FV; }
    }
    flapGeo.attributes.position.needsUpdate = true; flapGeo.computeVertexNormals(); flapMat.color.copy(baseC).multiplyScalar(0.7 + 0.24 * shut);
  }
  const mark = stuff === 'skin' ? stain(length * 1.15, width * 3 + 0.16, 0.34) : stain(length * 1.1, width * 1.9 + 0.1, 0.4); mark.position.y = bow * 0.6; g.add(mark);
  // the thread: over one lip, across, over the other; it starts loose and is pulled tight behind the needle
  const threadMat = new THREE.MeshBasicMaterial({ color: LIT.clone() }), thread = new THREE.Mesh(new THREE.BufferGeometry(), threadMat), haze = new THREE.Mesh(new THREE.BufferGeometry(), new THREE.MeshBasicMaterial({ color: LIT, transparent: true, opacity: 0, depthWrite: false, blending: THREE.AdditiveBlending })); g.add(thread); thread.add(haze);
  const needle = glow(HOT, 0.2, 0), core = glow(HOT, 0.09, 0), inner = glow(LIT, 0.9, 0); inner.scale.set(length * 1.4, length * 0.8, 1); g.add(needle, core, inner);
  const lamp = new THREE.PointLight(LIT, 0, 4, 2); lamp.position.z = 0.35; g.add(lamp);
  const pts = [];
  for (let k = 0; k <= stitches; k++) pts.push(k / stitches * 1.76 - 0.88);
  function threadPoint(q, loose) { // q 0..1 along the whole thread
    const f = q * stitches, k = Math.min(stitches - 1, Math.floor(f)), v = f - k, u = pts[k] + (pts[k + 1] - pts[k]) * v;
    const swing = Math.cos(f * Math.PI * 2 / 1) , w = halfWidth(u, swing > 0 ? 0 : 1) * (1 - state.seam(u)), out = w + 0.055 + 0.03 * loose(u);
    const h = S.lip * Math.sqrt(taper(u)) * (1 - 0.62 * state.seam(u)) * (1 - state.flat);
    const arch = Math.sin(f * Math.PI * 2) ; // over the wound on the way out, under the skin on the way back
    return new THREE.Vector3(u * length / 2, centre(u) + swing * out, arch > 0 ? h * 0.9 + 0.014 + arch * (0.012 + 0.09 * loose(u)) : 0.008 + arch * 0.05);
  }
  // t = seconds since the strands reached it; null = an open wound
  g.play = (t) => {
    const T = { run: 0.42, pull: [0.12, 0.62], flash: 0.68, cool: [0.72, 1.25], sink: [1.15, 1.7] };
    if (t == null || t < 0) { state = { seam: () => 0, light: 0, flat: 0, scar: 0 }; rebuild(); mat.opacity = flapMat.opacity = 1; if (flap) flap.visible = flap.castShadow = true; mark.material.opacity = mark.userData.full; thread.visible = false; needle.material.opacity = core.material.opacity = inner.material.opacity = 0; lamp.intensity = 0; return; }
    mark.material.opacity = mark.userData.full * (1 - span(t, 0.3, 1.1)); mat.opacity = 1 - span(t, stuff === 'skin' ? 1.9 : 0.75, stuff === 'skin' ? 2.8 : 1.25); mesh.castShadow = stuff !== 'skin' && t < 1.2; flapMat.opacity = 1 - span(t, 0.42, 0.68); if (flap) { flap.visible = t < 0.68; flap.castShadow = t < 0.42; }
    const front = -1.3 + 2.6 * smooth(span(t, ...T.pull)), light = span(t, 0, 0.1) * (1 - span(t, 0.6, 0.95));
    state = { seam: (u) => smooth(span(front - u, -0.05, 0.42)), light, flat: smooth(span(t, 0.75, 1.6)), scar: span(t, 0.8, 1.3) * (1 - 0.55 * span(t, 1.6, 2.4)) };
    rebuild();
    const head = easeOut(span(t, 0, T.run)) * 0.999, sink = span(t, ...T.sink), loose = (u) => 1 - state.seam(u);
    thread.visible = head > 0.01 && sink < 1;
    if (thread.visible) {
      const n = Math.max(8, Math.round(head * stitches * 18)), P = []; for (let i = 0; i <= n; i++) P.push(threadPoint(head * i / n, loose));
      const path = new THREE.CatmullRomCurve3(P); thread.geometry.dispose(); thread.geometry = new THREE.TubeGeometry(path, n * 2, 0.0078 * (1 - sink), 6, false); haze.geometry.dispose(); haze.geometry = new THREE.TubeGeometry(path, n * 2, 0.02, 6, false); haze.material.opacity = 0.2 * (1 - span(t, 0.7, 1.05));
      const wave = 1 - Math.abs(span(t, 0.62, 0.8) - 0.5) * 2;
      threadMat.color.copy(LIT).lerp(HOT, Math.max(wave, 0.25 * (1 - span(t, 0.8, 1)))).lerp(VERD, span(t, ...T.cool)); thread.position.z = -0.05 * sink;
      const at = P[P.length - 1]; needle.position.copy(at); core.position.copy(at); needle.position.z = core.position.z = Math.max(at.z, 0.04);
    }
    const on = t < T.run ? 1 : 1 - span(t, T.run, T.run + 0.12); needle.material.opacity = 0.9 * on; core.material.opacity = on;
    const burst = Math.max(0, 1 - Math.abs(t - T.flash) / 0.12);
    inner.material.opacity = 0.04 * light + 0.15 * burst; inner.position.z = 0.05; lamp.intensity = 0.15 * light + 0.35 * burst;
  };
  const inside = under ? gash({ length: length * 0.32, width: Math.min(0.03, width * 0.11), base: under, seed: seed + 31, stitches: 3, bow: 0.012 }) : null, playCloth = g.play; // the cut in the body, seen through the tear, closes first
  if (inside) { inside.position.set(length * 0.03, bow + width * 0.2, 0.012); inside.rotation.z = 0.12; g.add(inside); g.play = (t) => { inside.play(t == null ? null : t * 1.35); inside.visible = t == null || t < 0.62; playCloth(t == null ? null : t - 0.25); }; }
  g.play(null); g.lengthOf = length; return g;
}

// A stab: torn petals round a hole. The thread runs round it once and draws it shut like a purse.
export function stab({ radius = 0.1, base = '#c08a68', stuff = 'skin', seed = 2, petals = 3 }) {
  const S = STUFF[stuff], N = 60, RINGS = 9, g = new THREE.Group(), baseC = new THREE.Color(base), geo = new THREE.BufferGeometry();
  const pos = new Float32Array((N + 1) * RINGS * 3), col = new Float32Array(pos.length / 3 * 4), idx = [];
  for (let i = 0; i < N; i++) for (let j = 0; j < RINGS - 1; j++) { const a = i * RINGS + j, b = a + RINGS; idx.push(a, a + 1, b, b, a + 1, b + 1); }
  geo.setAttribute('position', new THREE.BufferAttribute(pos, 3)); geo.setAttribute('color', new THREE.BufferAttribute(col, 4)); geo.setIndex(idx);
  const mesh = new THREE.Mesh(geo, new THREE.MeshStandardMaterial({ vertexColors: true, roughness: S.rough, metalness: S.metal, side: THREE.DoubleSide, transparent: true, polygonOffset: true, polygonOffsetFactor: -2 })); mesh.castShadow = mesh.receiveShadow = stuff !== 'skin'; mesh.material.depthWrite = stuff !== 'skin'; mesh.renderOrder = stuff === 'skin' ? 1 : 0; g.add(mesh);
  const c = new THREE.Color();
  const rim = (a, k, tw) => { const b = a + tw, tear = 1.15 * Math.max(0, Math.cos(b)) ** 7 * 0.75 + Math.max(0, Math.cos(b - 2.5)) ** 9 * 0.62 + Math.max(0, Math.cos(b - 4.1)) ** 10 * 0.4; return radius * (0.55 + tear + 0.12 * noise(Math.cos(b) * 2 + 5, seed) + 0.08 * noise(Math.sin(b) * 3 + 9, seed)) * (1 - k); };
  let st = { k: 0, light: 0, flat: 0, scar: 0, tw: 0 };
  function rebuild() {
    let p = 0, q = 0;
    for (let i = 0; i <= N; i++) {
      const a = (i % N) / N * Math.PI * 2, r = rim(a, st.k, 0), petal = clamp(rim(a, 0, 0) / radius - 0.6), h = S.lip * (0.75 + 0.5 * (1 - petal)) * (1 - 0.55 * st.k) * (1 - st.flat), fresh = 1 - st.flat;
      const row = [[0, 0.004, -1], [r * 0.5, 0.005, -0.92], [r * 0.85, h * 0.35, -0.55], [r + 0.004, h * 0.82, 0.2], [r + 0.017, h, 1], [r + 0.036, h * 0.85, 0.9], [r + 0.07, h * 0.45, 0.62], [r + 0.105, h * 0.13, 0.45], [r + 0.14, -0.003, 0]];
      for (const [d, z, s] of row) {
        const tw = a + st.tw * clamp(1 - d / (radius * 2.2)); pos[p] = Math.cos(tw) * d * 1.1; pos[p + 1] = Math.sin(tw) * d; pos[p + 2] = z;
        if (s < 0) c.copy(S.floor).lerp(PLUM, (1 + s) * 1.2).lerp(LIT, st.light * (0.5 - s * 0.35)).lerp(baseC, st.flat);
        else { c.copy(baseC).multiplyScalar(1 + ((s === 1 ? S.crest : s === 0.62 ? 0.84 : 1) - 1) * fresh); c.lerp(stuff === 'skin' ? PLUM : S.floor, Math.max(s === 0.2 ? 0.7 : 0, stuff === 'skin' ? s * 0.26 : 0) * fresh); if (s >= 0.2) c.lerp(LIT, st.light * (s === 0.2 ? 0.55 : 0.1)); if (st.scar && s === 1) c.lerp(new THREE.Color(0xffffff), 0.2 * st.scar); }
        col[q] = c.r; col[q + 1] = c.g; col[q + 2] = c.b; col[q + 3] = stuff === 'skin' ? inkOnly(s) * (1 - 0.8 * st.flat) : s === 0 ? 0 : 1; q += 4; p += 3;
      }
    }
    geo.attributes.position.needsUpdate = geo.attributes.color.needsUpdate = true; geo.computeVertexNormals(); easeNormals(geo, RINGS, st.flat);
  }
  const threadMat = new THREE.MeshBasicMaterial({ color: LIT.clone() }), thread = new THREE.Mesh(new THREE.BufferGeometry(), threadMat), needle = glow(HOT, 0.2, 0), inner = glow(LIT, radius * 9, 0), lamp = new THREE.PointLight(LIT, 0, 4, 2);
  lamp.position.z = 0.35; g.add(thread, needle, inner, lamp);
  g.play = (t) => {
    if (t == null || t < 0) { st = { k: 0, light: 0, flat: 0, scar: 0, tw: 0 }; rebuild(); thread.visible = false; needle.material.opacity = inner.material.opacity = 0; lamp.intensity = 0; return; }
    const k = smooth(span(t, 0.28, 0.62)), light = span(t, 0, 0.1) * (1 - span(t, 0.55, 0.9)), sink = span(t, 1.15, 1.7), burst = Math.max(0, 1 - Math.abs(t - 0.68) / 0.12);
    st = { k, light, flat: smooth(span(t, 0.75, 1.6)), scar: span(t, 0.8, 1.3) * (1 - 0.55 * span(t, 1.6, 2.4)), tw: 1.1 * k }; rebuild();
    const head = easeOut(span(t, 0, 0.36)), W = petals * 2, n = Math.max(10, Math.round(150 * head)), P = [];
    for (let i = 0; i <= n; i++) { const q = i / n * head, a = q * Math.PI * 2 * 1.08 - 1.2, d = rim(a, k, 0) + 0.045 + 0.02 * Math.sin(q * W * Math.PI), o = Math.sin(q * W * Math.PI * 2); P.push(new THREE.Vector3(Math.cos(a + st.tw * 0.5) * d * 1.1, Math.sin(a + st.tw * 0.5) * d, S.lip * (1 - st.flat) * 0.7 + 0.012 + o * (0.02 + 0.03 * (1 - k)))); }
    thread.visible = head > 0.02 && sink < 1; if (thread.visible) { thread.geometry.dispose(); thread.geometry = new THREE.TubeGeometry(new THREE.CatmullRomCurve3(P), n * 2, 0.0105 * (1 - sink), 6, false); needle.position.copy(P[P.length - 1]); }
    threadMat.color.copy(LIT).lerp(HOT, burst).lerp(VERD, span(t, 0.72, 1.25)); thread.position.z = -0.05 * sink;
    needle.material.opacity = 0.9 * (1 - span(t, 0.36, 0.48)); inner.material.opacity = 0.08 * light + 0.18 * burst; inner.position.z = 0.05; lamp.intensity = 0.18 * light + 0.35 * burst;
  };
  const mark = stain(radius * 4.6, radius * 4.2, stuff === 'skin' ? 0.4 : 0.7), play = g.play; g.add(mark); g.play = (t) => { play(t); mark.material.opacity = mark.userData.full * (t == null ? 1 : 1 - span(t, 0.3, 1.1)); };
  g.play(null); return g;
}

// A blunt hit: the flesh swells under a mottled bruise. Healing draws the dark together and lifts it out as motes.
export function bruise({ radius = 0.42, base = '#c08a68', seed = 3, split = false }) {
  const g = new THREE.Group(), N = 96, R = 30, geo = new THREE.BufferGeometry(), baseC = new THREE.Color(base);
  const pos = new Float32Array((N + 1) * (R + 1) * 3), col = new Float32Array(pos.length / 3 * 4), idx = [];
  for (let i = 0; i < N; i++) for (let j = 0; j < R; j++) { const a = i * (R + 1) + j, b = a + R + 1; idx.push(a, a + 1, b, b, a + 1, b + 1); }
  geo.setAttribute('position', new THREE.BufferAttribute(pos, 3)); geo.setAttribute('color', new THREE.BufferAttribute(col, 4)); geo.setIndex(idx);
  const mesh = new THREE.Mesh(geo, new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.55, side: THREE.DoubleSide, transparent: true })); mesh.receiveShadow = true; g.add(mesh);
  const n2 = (x, y, s) => { const i = Math.floor(x), j = Math.floor(y), f = smooth(x - i), h = smooth(y - j), q = (a, b) => hash(a * 13.7 + b * 71.3 + s); return (q(i, j) * (1 - f) + q(i + 1, j) * f) * (1 - h) + (q(i, j + 1) * (1 - f) + q(i + 1, j + 1) * f) * h; };
  const c = new THREE.Color(), DEEP = new THREE.Color('#3b2436'), MID = new THREE.Color('#6d4350'), OLD = new THREE.Color('#8f8152');
  function rebuild(heal, light, front) {
    let p = 0, q = 0; const up = 0.075 * (1 - smooth(heal));
    for (let i = 0; i <= N; i++) for (let j = 0; j <= R; j++) {
      const a = (i % N) / N * Math.PI * 2, d = j / R, edge = radius * (0.92 + 0.12 * Math.sin(a * 2 + seed) + 0.06 * Math.sin(a * 3 + 1)), x = Math.cos(a) * d * edge * 1.15, y = Math.sin(a) * d * edge;
      pos[p] = x; pos[p + 1] = y; pos[p + 2] = j === R ? -0.002 : 0.003 + up * (1 - d * d) ** 1.6 * (1 + 0.25 * (n2(x * 9, y * 9, seed) - 0.5));
      const m = n2(x * 7 + 5, y * 7, seed) * 0.55 + n2(x * 17, y * 17 + 3, seed) * 0.3 + n2(x * 40, y * 40, seed) * 0.15, fall = 1 - smooth(clamp(d * 1.05 + 0.5 * (n2(x * 5 + 9, y * 5, seed + 4) - 0.5) * d));
      let k = clamp((m * 1.7 - 0.3) * (0.25 + fall) * smooth(clamp((1 - d) * 3.5)) * 1.3) ; const gone = smooth(span(d, front - 0.22, front)); k *= 1 - gone;
      c.copy(baseC).lerp(OLD, clamp(fall * 0.5 * (1 - gone) * (1 - k))).lerp(MID, clamp(k * 1.5)).lerp(DEEP, clamp(k * 1.5 - 0.62));
      c.lerp(LIT, light * Math.exp(-(((d - front) / 0.09) ** 2)) * 0.9 * clamp((1 - d) * 6));
      col[q] = c.r; col[q + 1] = c.g; col[q + 2] = c.b; col[q + 3] = smooth(clamp((1 - d) * 2.2)) * clamp(0.3 + k * 1.3 + light); q += 4; p += 3;
    }
    geo.attributes.position.needsUpdate = geo.attributes.color.needsUpdate = true; geo.computeVertexNormals(); easeNormals(geo, R + 1, 0);
  }
  const cut = split ? gash({ length: radius * 0.75, width: 0.045, base: '#75505a', seed: seed + 9, stitches: 4, bow: 0.02, lift: 0.45 }) : null; if (cut) { cut.position.z = 0.068; g.add(cut); }
  const lamp = new THREE.PointLight(LIT, 0, 4, 2), inner = glow(LIT, radius * 2, 0); lamp.position.z = 0.4; inner.position.z = 0.1; g.add(lamp, inner);
  const motes = Array.from({ length: 16 }, (_, i) => { const m = glow(LIT, 0.07, 0); g.add(m); return { m, a: i * 2.4, d: (0.25 + 0.75 * hash(i + seed)) * radius, at: 0.15 + 0.5 * (1 - (0.25 + 0.75 * hash(i + seed))) }; });
  g.play = (t) => {
    if (t == null || t < 0) { rebuild(0, 0, 2); mesh.material.opacity = 1; cut?.play(null); lamp.intensity = 0; inner.material.opacity = 0; motes.forEach((o) => o.m.material.opacity = 0); return; }
    const front = 1.15 * (1 - smooth(span(t, 0.05, 0.85))), light = span(t, 0, 0.12) * (1 - span(t, 0.8, 1.0)), burst = Math.max(0, 1 - Math.abs(t - 0.84) / 0.12);
    rebuild(span(t, 0.2, 1.1), light, front); mesh.material.opacity = 1 - span(t, 0.95, 1.25); if (cut) { cut.play(t * 1.15); cut.position.z = 0.068 * (1 - smooth(span(t, 0.2, 1.1))); cut.visible = t < 1.2; }
    lamp.intensity = 0.2 * light + 0.28 * burst; inner.material.opacity = 0.08 * light + 0.18 * burst;
    for (const o of motes) { const f = span(t, o.at, o.at + 0.7); o.m.material.opacity = f > 0 && f < 1 ? Math.sin(f * Math.PI) * 0.9 : 0; o.m.position.set(Math.cos(o.a) * o.d * (1 - 0.4 * f), Math.sin(o.a) * o.d + 0.5 * f * f, 0.05 + 0.35 * f); }
  };
  g.play(null); return g;
}
