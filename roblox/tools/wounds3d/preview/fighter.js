// A blocky fighter in the game's own drawn clothes (roblox/assets/cloth), with joints: the preview's stand-in for a player.
import * as THREE from 'three';
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js';
const load = async (src) => { const i = new Image(); i.src = src; await i.decode(); return i; };
const TORSO = { right: [165, 74, 64, 128], front: [231, 74, 128, 128], left: [361, 74, 64, 128], back: [427, 74, 128, 128], top: [231, 8, 128, 64], bottom: [231, 204, 128, 64] };
const R_LIMB = { left: [19, 355, 64, 128], back: [85, 355, 64, 128], right: [151, 355, 64, 128], front: [217, 355, 64, 128], top: [217, 289, 64, 64], bottom: [217, 485, 64, 64] };
const L_LIMB = { front: [308, 355, 64, 128], left: [374, 355, 64, 128], back: [440, 355, 64, 128], right: [506, 355, 64, 128], top: [308, 289, 64, 64], bottom: [308, 485, 64, 64] };
export async function fighter({ skin = '#b8805e', shirt, legs, hair = '#1b1512', folder = '../cloth/', bareArms = false }) {
  const S = shirt && await load(folder + shirt + '.png'), L = legs && await load(folder + legs + '.png');
  const face = (img, box) => { const c = document.createElement('canvas'); c.width = box[2] * 4; c.height = box[3] * 4; const g = c.getContext('2d'); g.fillStyle = skin; g.fillRect(0, 0, c.width, c.height); if (img) g.drawImage(img, ...box, 0, 0, c.width, c.height); const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 8; return new THREE.MeshStandardMaterial({ map: t, roughness: 0.85 }); };
  const mats = (img, m) => ['left', 'right', 'top', 'bottom', 'front', 'back'].map((k) => face(img, m[k]));
  const box = (size, material) => { const m = new THREE.Mesh(new THREE.BoxGeometry(...size), material); m.castShadow = m.receiveShadow = true; return m; };
  const g = new THREE.Group(), waist = new THREE.Group(), neck = new THREE.Group(), arms = {}, elbows = {}, thighs = {}; g.add(waist); waist.position.y = 2;
  const torso = box([2, 2, 1], mats(S, TORSO)); torso.position.y = 1; waist.add(torso, neck); neck.position.y = 2;
  const skinMat = new THREE.MeshStandardMaterial({ color: skin, roughness: 0.75 }), head = new THREE.Mesh(new RoundedBoxGeometry(1.2, 1.2, 1.2, 5, 0.24), skinMat); head.position.y = 0.6; head.castShadow = head.receiveShadow = true; neck.add(head);
  const hairMat = new THREE.MeshStandardMaterial({ color: hair, roughness: 0.9 }), cap = new THREE.Mesh(new RoundedBoxGeometry(1.28, 0.5, 1.28, 4, 0.2), hairMat); cap.position.set(0, 1.06, -0.03); cap.castShadow = true; const rear = new THREE.Mesh(new RoundedBoxGeometry(1.28, 0.95, 0.4, 4, 0.18), hairMat); rear.position.set(0, 0.72, -0.48); neck.add(cap, rear);
  const fc = document.createElement('canvas'); fc.width = fc.height = 256; const c = fc.getContext('2d'); c.fillStyle = '#1c120e'; c.strokeStyle = '#1c120e'; c.lineCap = 'round';
  for (const s of [-1, 1]) { c.beginPath(); c.ellipse(128 + s * 46, 122, 9, 13, 0, 0, 7); c.fill(); c.lineWidth = 6; c.beginPath(); c.moveTo(128 + s * 26, 98); c.lineTo(128 + s * 66, 92 + 6); c.stroke(); } c.lineWidth = 4; c.beginPath(); c.moveTo(112, 186); c.lineTo(146, 184); c.stroke();
  const ft = new THREE.CanvasTexture(fc); ft.colorSpace = THREE.SRGBColorSpace; const fm = new THREE.Mesh(new THREE.PlaneGeometry(1.1, 1.1), new THREE.MeshStandardMaterial({ map: ft, transparent: true, roughness: 0.8 })); fm.position.set(0, 0.6, 0.603); neck.add(fm);
  for (const side of [-1, 1]) {
    const name = side > 0 ? 'left' : 'right', map = side > 0 ? L_LIMB : R_LIMB;
    const a = new THREE.Group(); a.rotation.order = 'YXZ'; a.position.set(side * 1.5, 1.5, 0); const part = (from) => { const cut = {}; for (const k in map) { const [x, y, w, h] = map[k]; cut[k] = k === 'top' || k === 'bottom' ? map[k] : [x, y + h * from, w, h / 2]; } return bareArms ? skinMat : mats(S, cut); };
    const am = box([1, 1, 1], part(0)), elbow = new THREE.Group(), low = box([0.995, 1.12, 0.995], part(0.5)); elbow.position.y = -0.5; low.position.y = -0.44; elbow.add(low); a.add(am, elbow); waist.add(a); arms[name] = a; elbows[name] = elbow;
    const l = new THREE.Group(); l.position.set(side * 0.5, 2, 0); const lm = box([0.98, 2, 0.98], mats(L, map)); lm.position.y = -1; l.add(lm); g.add(l); thighs[name] = l;
  }
  return { g, waist, neck, arms, elbows, thighs, skin };
}
