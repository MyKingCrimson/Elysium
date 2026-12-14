// Elysium race parts: the mesh accessories that set the peoples apart (ears, horns,
// tusks, tails, grafts, growths, beards). Built with three.js, used by the proposal
// renderer and by export.html, which writes one OBJ per mesh for Studio's importer.
//
// Coordinates: three.js, +Y up, the character faces +Z. Head parts are relative to the
// centre of a standard Roblox head of 1.2 studs; hip parts (tails) to the back of the
// waist at (0, 0, -D/2). The exporter turns them into Roblox axes (front = -Z).
//
// Every mesh is tagged with a colour channel; in the game each channel is one MeshPart
// coloured from the look: skin, skinDark, hair, hairTip, part (the part dye), partDark,
// gold, iron, gem, bead, inner.
import * as THREE from 'three';

export const HEAD = { R: 0.62, H: 1.2 };
const lerp = (a, b, t) => a + (b - a) * t;

function tag(mesh, channel) { mesh.userData.channel = channel; return mesh; }

export function tube(points, rf, segs = 48) {
  const curve = new THREE.CatmullRomCurve3(points.map((p) => new THREE.Vector3(...p)));
  const g = new THREE.TubeGeometry(curve, segs, 1, 14, false);
  const pos = g.attributes.position, v = new THREE.Vector3();
  for (let i = 0; i <= segs; i++) {
    const p = curve.getPointAt(i / segs), rad = rf(i / segs);
    for (let j = 0; j <= 14; j++) { const k = i * 15 + j; v.fromBufferAttribute(pos, k).sub(p).multiplyScalar(rad).add(p); pos.setXYZ(k, v.x, v.y, v.z); }
  }
  // close the tip with a small cap
  const tip = new THREE.SphereGeometry(rf(1), 10, 8); tip.translate(...curve.getPointAt(1).toArray());
  const merged = mergeGeos([g.toNonIndexed(), tip.toNonIndexed()]);
  merged.computeVertexNormals();
  return merged;
}

export function flat(drawFn, depth, bevel = 0.012) {
  const s = new THREE.Shape(); drawFn(s);
  const g = new THREE.ExtrudeGeometry(s, { depth, bevelEnabled: true, bevelThickness: bevel, bevelSize: bevel, bevelSegments: 3, curveSegments: 16 });
  g.translate(0, 0, -depth / 2);
  return g;
}

export function mergeGeos(list) {
  const pos = [], nor = [];
  for (const g0 of list) {
    const g = g0.index ? g0.toNonIndexed() : g0;
    if (!g.attributes.normal) g.computeVertexNormals();
    pos.push(...g.attributes.position.array); nor.push(...g.attributes.normal.array);
  }
  const out = new THREE.BufferGeometry();
  out.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  out.setAttribute('normal', new THREE.Float32BufferAttribute(nor, 3));
  return out;
}

function earShape(L, up, drop = 0, notch = false) {
  return (s) => {
    s.moveTo(0, -0.12);
    s.quadraticCurveTo(L * 0.5, -0.12 + drop * 0.5, L, up);
    if (notch) { s.lineTo(L * 0.82, up + 0.02); s.lineTo(L * 0.76, up + 0.07); }
    s.quadraticCurveTo(L * 0.45, 0.2 + drop * 0.3, 0, 0.13);
    s.quadraticCurveTo(-0.03, 0, 0, -0.12);
  };
}

const M = (geo, channel) => tag(new THREE.Mesh(geo), channel);

function earPair(slot, L, up, drop, back, notch) {
  const { R } = HEAD;
  for (const sd of [-1, 1]) {
    const g = new THREE.Group(); g.position.set(sd * R * 0.96, -0.02, -0.06); g.scale.x = sd; g.rotation.y = -sd * back; slot.add(g);
    g.add(M(flat(earShape(L, up, drop, notch), 0.04), 'skin'));
    const inner = M(flat(earShape(L * 0.7, up * 0.7, drop * 0.7), 0.01, 0.004), 'skinDark'); inner.position.set(0.04, 0, 0.03); g.add(inner);
  }
}

function sphere(r, x, y, z, channel, sx = 1, sy = 1, sz = 1) {
  const m = M(new THREE.SphereGeometry(r, 16, 12), channel); m.position.set(x, y, z); m.scale.set(sx, sy, sz); return m;
}

// Each builder fills a group (the slot) and returns it. dims = body scales (unit for export).
export const SHAPES = {
  // --- Dwarf
  Beard_Full(slot) {
    const { R, H } = HEAD;
    slot.add(sphere(1, 0, -H * 0.5, R * 0.62, 'hair', R * 0.92, 0.48, 0.34));
    const tip = M(new THREE.ConeGeometry(0.36, 0.5, 24), 'hair'); tip.rotation.x = Math.PI; tip.scale.z = 0.55; tip.position.set(0, -H * 0.84, R * 0.72); slot.add(tip);
    for (const s of [-1, 1]) {
      const mu = M(new THREE.CapsuleGeometry(0.06, 0.2, 6, 12), 'hair'); mu.rotation.z = s * 1.2; mu.position.set(s * 0.14, -H * 0.16, R * 1.0); slot.add(mu);
      for (let i = 0; i < 3; i++) slot.add(sphere(0.07, s * 0.2, -H * 0.85 - i * 0.12, R * 0.82, 'hair'));
      const ring = M(new THREE.CylinderGeometry(0.065, 0.065, 0.06, 14), 'gold'); ring.position.set(s * 0.2, -H * 0.85 - 0.06, R * 0.82); slot.add(ring);
    }
  },
  // --- High Elf
  Ears_Long(slot) { earPair(slot, 0.62, 0.32, 0, 0.45); },
  Circlet_Seer(slot) {
    const { R, H } = HEAD;
    const t = M(new THREE.TorusGeometry(R * 1.04, 0.022, 10, 64), 'gold'); t.rotation.x = Math.PI / 2; t.position.y = H * 0.2; slot.add(t);
    const gem = M(new THREE.OctahedronGeometry(0.06), 'gem'); gem.scale.y = 1.5; gem.position.set(0, H * 0.13, R * 1.06); slot.add(gem);
    for (const s of [-1, 1]) slot.add(sphere(0.022, s * 0.12, H * 0.16, R * 1.03, 'gold'));
  },
  // --- Swampborn Elf
  Ears_Droop(slot) {
    const { R } = HEAD;
    earPair(slot, 0.52, -0.18, -0.25, 0.35, true);
    for (const s of [-1, 1]) for (let i = 0; i < 3; i++) slot.add(sphere(0.03, s * R * 1.0, -0.2 - i * 0.07, -0.02, i === 1 ? 'gem' : 'bead'));
  },
  // --- Werewolf
  Ears_Wolf(slot) {
    const { R, H } = HEAD;
    for (const sd of [-1, 1]) {
      const g = new THREE.Group(); g.position.set(sd * R * 0.55, H * 0.42, -0.05); g.rotation.z = -sd * 0.28; slot.add(g);
      g.add(M(flat((s) => { s.moveTo(-0.19, 0); s.quadraticCurveTo(-0.12, 0.3, 0.02, 0.48); s.quadraticCurveTo(0.12, 0.26, 0.19, 0); s.lineTo(-0.19, 0); }, 0.07), 'hair'));
      const inner = M(flat((s) => { s.moveTo(-0.1, 0.04); s.quadraticCurveTo(-0.06, 0.22, 0.01, 0.34); s.quadraticCurveTo(0.07, 0.2, 0.1, 0.04); s.lineTo(-0.1, 0.04); }, 0.01, 0.004), 'inner');
      inner.position.z = 0.05; g.add(inner);
      for (let i = 0; i < 4; i++) { const tuft = M(new THREE.ConeGeometry(0.02, 0.12, 6), 'hairTip'); tuft.position.set(-0.05 + i * 0.035, 0.08 + i * 0.02, 0.06); tuft.rotation.z = 0.3 - i * 0.2; g.add(tuft); }
    }
  },
  Tail_Wolf(slot) {
    slot.add(M(tube([[0, 0, 0], [0.25, -0.3, -0.35], [0.55, -0.8, -0.45], [0.7, -1.2, -0.3]], (t) => 0.1 + 0.13 * Math.sin(t * Math.PI * 0.85)), 'hair'));
    slot.add(M(tube([[0.68, -1.1, -0.33], [0.72, -1.35, -0.22], [0.7, -1.55, -0.12]], (t) => lerp(0.13, 0.03, t), 20), 'hairTip'));
  },
  // --- Tiefling
  Horns_Ram(slot) {
    const { R, H } = HEAD;
    for (const sd of [-1, 1]) {
      const pts = [];
      for (let i = 0; i <= 12; i++) { const a = -0.3 + (i / 12) * Math.PI * 1.55; const rad = 0.36 - i * 0.012; pts.push([sd * (R * 0.6 + i * 0.035), H * 0.36 + Math.sin(a) * rad + 0.12, -0.08 + Math.cos(a) * rad * 0.9 - 0.22]); }
      pts[0] = [sd * R * 0.45, H * 0.38, 0.05];
      slot.add(M(tube(pts, (t) => lerp(0.15, 0.03, t) * (1 + 0.09 * Math.sin(t * 60)), 80), 'part'));
    }
  },
  Horns_Swept(slot) {
    const { R, H } = HEAD;
    for (const sd of [-1, 1]) slot.add(M(tube([[sd * R * 0.42, H * 0.4, 0.12], [sd * R * 0.55, H * 0.62, -0.05], [sd * R * 0.6, H * 0.72, -0.4], [sd * R * 0.58, H * 0.66, -0.75]], (t) => lerp(0.11, 0.02, t) * (1 + 0.07 * Math.sin(t * 50)), 60), 'part'));
  },
  Tail_Spade(slot) {
    slot.add(M(tube([[0, 0, 0], [0.35, -0.4, -0.4], [0.8, -0.9, -0.35], [0.95, -1.25, 0.05], [1.05, -1.4, 0.3]], (t) => lerp(0.06, 0.025, t)), 'skin'));
    const spade = M(flat((s) => { s.moveTo(0, 0.2); s.quadraticCurveTo(0.14, 0.04, 0.05, -0.04); s.lineTo(0, 0.02); s.lineTo(-0.05, -0.04); s.quadraticCurveTo(-0.14, 0.04, 0, 0.2); }, 0.02), 'skinDark');
    spade.position.set(1.07, -1.48, 0.36); spade.rotation.set(Math.PI, 0.6, 0.3); slot.add(spade);
  },
  // --- Orc
  Ears_Orc(slot) {
    const { R } = HEAD;
    earPair(slot, 0.24, 0.12, 0, 0.3);
    for (const sd of [-1, 1]) for (let i = 0; i < 2; i++) { const ring = M(new THREE.TorusGeometry(0.04, 0.009, 6, 16), 'gold'); ring.position.set(sd * (R * 0.98 + 0.07 + i * 0.06), -0.04 + i * 0.03, -0.06); ring.rotation.y = Math.PI / 2; slot.add(ring); }
  },
  Tusks_Curved(slot) {
    const { R, H } = HEAD;
    for (const sd of [-1, 1]) slot.add(M(tube([[sd * 0.2, -H * 0.3, R * 0.85], [sd * 0.23, -H * 0.2, R * 1.0], [sd * 0.27, -H * 0.06, R * 1.0]], (t) => lerp(0.055, 0.015, t), 20), 'part'));
  },
  // --- Aesir
  Graft_Antler(slot) {
    const { R, H } = HEAD;
    slot.add(M(tube([[-R * 0.7, H * 0.32, -0.02], [-R * 0.95, H * 0.62, -0.05], [-R * 1.15, H * 0.95, -0.1], [-R * 1.2, H * 1.25, -0.22]], (t) => lerp(0.08, 0.025, t) * (1 + 0.06 * Math.sin(t * 40))), 'part'));
    slot.add(M(tube([[-R * 1.0, H * 0.72, -0.06], [-R * 0.75, H * 0.92, -0.02], [-R * 0.62, H * 1.06, 0.02]], (t) => lerp(0.045, 0.015, t), 20), 'part'));
    slot.add(M(tube([[-R * 1.13, H * 0.95, -0.1], [-R * 1.4, H * 1.08, -0.12], [-R * 1.5, H * 1.22, -0.12]], (t) => lerp(0.04, 0.014, t), 20), 'part'));
    const band = M(new THREE.CylinderGeometry(0.1, 0.1, 0.1, 18), 'iron'); band.position.set(-R * 0.78, H * 0.42, -0.03); band.rotation.z = 0.5; slot.add(band);
    for (let i = 0; i < 4; i++) { const a = i / 4 * Math.PI * 2; slot.add(sphere(0.018, -R * 0.78 + Math.cos(a) * 0.09, H * 0.42 + 0.02, -0.03 + Math.sin(a) * 0.09, 'gold')); }
  },
  // --- Vanir
  Growth_Leaves(slot) {
    const { R, H } = HEAD;
    for (const sd of [-1, 1]) {
      for (let i = 0; i < 3; i++) {
        const leaf = M(flat((s) => { s.moveTo(0, 0); s.quadraticCurveTo(0.09, 0.14, 0, 0.34); s.quadraticCurveTo(-0.09, 0.14, 0, 0); }, 0.008, 0.004), i === 1 ? 'part' : 'partDark');
        leaf.position.set(sd * R * 0.98, H * 0.12 + i * 0.03, -0.02 - i * 0.14);
        leaf.rotation.set(-0.4 - i * 0.1, 0, -sd * (0.5 + i * 0.25)); slot.add(leaf);
        const rib = M(tube([[0, 0.01, 0.006], [0, 0.17, 0.008], [0, 0.31, 0.006]], (t) => lerp(0.006, 0.002, t), 8), 'inner');
        leaf.add(rib);
      }
      slot.add(sphere(0.035, sd * R * 0.98, H * 0.22, 0.12, 'gold'));
    }
  },
};

// Which slots and shapes each people has. anchor: Head or Waist (hips, back).
export const RACE_PARTS = {
  Dwarf: [{ slot: 'Beard', anchor: 'Head', shapes: ['Beard_Full'] }],
  HighElf: [{ slot: 'Ears', anchor: 'Head', shapes: ['Ears_Long'] }, { slot: 'Circlet', anchor: 'Head', shapes: ['Circlet_Seer'], optional: true }],
  WoodElf: [{ slot: 'Ears', anchor: 'Head', shapes: ['Ears_Droop'] }],
  Werewolf: [{ slot: 'Ears', anchor: 'Head', shapes: ['Ears_Wolf'] }, { slot: 'Tail', anchor: 'Waist', shapes: ['Tail_Wolf'] }],
  Tiefling: [{ slot: 'Horns', anchor: 'Head', shapes: ['Horns_Ram', 'Horns_Swept'] }, { slot: 'Tail', anchor: 'Waist', shapes: ['Tail_Spade'] }],
  Orc: [{ slot: 'Ears', anchor: 'Head', shapes: ['Ears_Orc'] }, { slot: 'Tusks', anchor: 'Head', shapes: ['Tusks_Curved'] }],
  Aesir: [{ slot: 'Graft', anchor: 'Head', shapes: ['Graft_Antler'] }],
  Vanir: [{ slot: 'Growth', anchor: 'Head', shapes: ['Growth_Leaves'] }],
};

// Build one shape as a group of channel-tagged meshes
export function buildShape(name) {
  const g = new THREE.Group(); g.name = name; SHAPES[name](g); return g;
}
