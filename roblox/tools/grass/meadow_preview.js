// Drawn preview of the meadow grass at game scale: today's grass against the new one, on the same land.
//   node roblox/tools/grass/meadow_preview.js <out_dir> <scene:version[:seconds]> ...
//   scenes: meadow, far, road, wood, awe, and the regions valley, dry, coast, heath, marsh, ash     versions: before, after
//   a third part makes a clip instead of a still: frames <out_dir>/<scene>-<version>/0000.jpg ... at 24 a second
// Needs <out_dir>/new.json (make_meadow_meshes.py) and old.json (the live meshes, same layout).
// Every grass part here obeys what a Roblox part can do: one rigid position, tilt, size and colour each,
// no bending inside a mesh. Prints parts, triangles and how many parts move. It shows look and counts,
// not frame rate, and the light is a simple stand-in for Roblox's.
const fs = require('fs'), path = require('path')
const { chromium } = require('playwright')
const [out, ...jobs] = process.argv.slice(2)
const W = 1600, H = 900

function page() { // runs in the browser
  const cv = document.createElement('canvas'); const SS = window.SS || 2
  cv.width = 1600 * SS; cv.height = 900 * SS
  const gl = cv.getContext('webgl2', { antialias: false, preserveDrawingBuffer: true })
  const small = document.createElement('canvas'); small.width = 1600; small.height = 900
  const fract = v => v - Math.floor(v), clamp = (v, a, b) => Math.min(b, Math.max(a, v)), mix = (a, b, t) => a + (b - a) * t
  const ss = (a, b, v) => { const q = clamp((v - a) / (b - a), 0, 1); return q * q * (3 - 2 * q) }
  const mixc = (a, b, t) => a.map((v, i) => v + (b[i] - v) * t), rgb = (r, g, b) => [r / 255, g / 255, b / 255]
  const h2 = (i, j, s) => fract(Math.sin(i * 127.1 + j * 311.7 + s * 74.7) * 43758.5453)
  function noise(x, z, s) { // about -0.5 to 0.5
    const i = Math.floor(x), j = Math.floor(z), f = x - i, g = z - j, u = f * f * (3 - 2 * f), v = g * g * (3 - 2 * g)
    return mix(mix(h2(i, j, s), h2(i + 1, j, s), u), mix(h2(i, j + 1, s), h2(i + 1, j + 1, s), u), v) - .5
  }
  const fbm = (x, z, s) => noise(x, z, s) + .5 * noise(x * 2.1, z * 2.1, s + 3) + .25 * noise(x * 4.3, z * 4.3, s + 7)
  function rngOf(seed) { let a = seed >>> 0; return () => { a = a + 0x6D2B79F5 | 0; let t = Math.imul(a ^ a >>> 15, 1 | a); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296 } }

  // ---- land: facets of about 90 studs, one colour each, like the map's -------------------------------
  const FACET = 90, N = 17
  let S // the scene
  const rawH = (x, z) => { const d = Math.hypot(x, z); return (26 * noise(x / 260, z / 260, 3.1) + 9 * noise(x / 120, z / 120, 8.2)) * (S.flat || 1) + ss(500, 1500, d) * (S.rim ?? 120) * (noise(x / 420, z / 420, 5) + .55) }
  const roadD = (x, z) => S.road ? Math.abs(x - 13 - 9 * Math.sin(z / 60) - z * .10) / 1.02 : 1e9
  let cor
  function corners() { cor = new Map(); for (let i = -N; i <= N; i++) for (let j = -N; j <= N; j++) { const x = i * FACET + 52 * noise(i * 1.7, j * 1.3, 5), z = j * FACET + 52 * noise(i * 1.1, j * 1.9, 6); cor.set(i * 1000 + j, [x, rawH(x, z), z]) } }
  const C = (i, j) => cor.get(i * 1000 + j)
  function facets(i, j) { const a = C(i, j), b = C(i + 1, j), c = C(i, j + 1), d = C(i + 1, j + 1); return d && a && b && c ? [[a, c, b], [b, c, d]] : [] }
  function inT(t, x, z) {
    const [a, b, c] = t, d = (b[2] - c[2]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[2] - c[2])
    const u = ((b[2] - c[2]) * (x - c[0]) + (c[0] - b[0]) * (z - c[2])) / d, v = ((c[2] - a[2]) * (x - c[0]) + (a[0] - c[0]) * (z - c[2])) / d
    return u >= -1e-6 && v >= -1e-6 && u + v <= 1 + 1e-6 ? u * a[1] + v * b[1] + (1 - u - v) * c[1] : null
  }
  function groundY(x, z) { const I = Math.floor(x / FACET), J = Math.floor(z / FACET); for (let i = I - 1; i <= I + 1; i++) for (let j = J - 1; j <= J + 1; j++) for (const t of facets(i, j)) { const y = inT(t, x, z); if (y != null) return y } return null }
  const bare = (x, z) => roadD(x, z) < 6.4 || S.rocks.some(r => Math.hypot(x - r[0], z - r[1]) < r[2] * .8)

  // ---- colours -----------------------------------------------------------------------------------------
  const OLDG = rgb(117, 133, 90)
  // colours of each region's grass, taken from its GrassBiomes set and made deeper: deep, fresh, dry, seed heads, shade
  const LANDS = {
    meadow: { c: [rgb(62, 88, 48), rgb(98, 122, 62), rgb(130, 126, 74), rgb(166, 150, 104), rgb(50, 82, 62)], tall: 1, stands: 1, flowers: 1 },
    valley: { c: [rgb(60, 92, 50), rgb(98, 126, 66), rgb(118, 130, 74), rgb(172, 164, 104), rgb(48, 86, 58)], tall: 1.15, stands: .7, flowers: 3.2 },
    dry: { c: [rgb(102, 102, 64), rgb(134, 124, 82), rgb(154, 134, 92), rgb(176, 154, 112), rgb(88, 94, 64)], tall: .85, stands: 1.8, flowers: .8, heads: [rgb(176, 128, 196), rgb(240, 212, 92)] },
    coast: { c: [rgb(58, 88, 68), rgb(86, 116, 82), rgb(112, 124, 90), rgb(150, 150, 112), rgb(50, 80, 66)], tall: .62, stands: .15, flowers: 1.2, heads: [rgb(236, 160, 190), rgb(248, 248, 242)] },
    heath: { c: [rgb(84, 88, 58), rgb(112, 104, 72), rgb(130, 92, 116), rgb(150, 108, 138), rgb(70, 80, 62)], tall: .7, stands: .5, flowers: 5, heads: [rgb(176, 110, 172), rgb(150, 94, 160), rgb(198, 140, 196)] },
    marsh: { c: [rgb(44, 74, 56), rgb(74, 100, 66), rgb(94, 108, 66), rgb(134, 122, 82), rgb(40, 68, 58)], tall: 1.35, stands: 1.3, flowers: .5, heads: [rgb(238, 206, 70), rgb(246, 246, 236)] },
    ash: { c: [rgb(112, 108, 94), rgb(132, 126, 108), rgb(146, 138, 120), rgb(164, 154, 134), rgb(100, 98, 88)], tall: .7, stands: .3, flowers: 0, sparse: .5 },
  }
  let deep, fresh, olive, gold, cool, land_
  const shadeOf = (x, z) => S.trees.reduce((m, t) => Math.max(m, 1 - ss(t[2] * .5, t[2] * 1.5, Math.hypot(x - t[0], z - t[1]))), 0)
  const tallness = (x, z) => clamp(.5 + 1.15 * fbm(x / 62, z / 62, 21) + .35 * noise(x / 14, z / 14, 23), 0, 1) // 0 lawn, 1 tall stand
  function newColour(x, z, tall) { // one smooth field for grass and ground alike
    let c = mixc(deep, fresh, clamp(.5 + 1.0 * fbm(x / 130, z / 130, 41) + .7 * noise(x / 23, z / 23, 47), 0, 1))
    c = mixc(c, olive, .85 * ss(.0, .45, fbm(x / 150, z / 150, 43) + .3 * noise(x / 30, z / 30, 48)))
    c = mixc(c, gold, .42 * ss(.66, .95, tall))
    return mixc(c, cool, .65 * shadeOf(x, z))
  }
  const nearRoad = (x, z) => 1 - ss(6, 15, roadD(x, z))

  // ---- instances: [mesh] -> list of 13 floats: base xyz, width, height, yaw, up x, up z, colour rgb, sway, phase
  let inst, stats
  const put = (m, x, y, z, w, h, yaw, ux, uz, c, sway) => { (inst[m] = inst[m] || []).push(x, y, z, w, h, yaw, ux, uz, c[0], c[1], c[2], sway, 0) }
  function lay(x, z, s, splits, fn, uneven = .6) { // a patch on the ground, split where it does not fit
    const o = s * .42, y = groundY(x, z); if (y == null) return
    const p = [[-o, -o], [-o, o], [o, -o], [o, o]].map(([a, b]) => bare(x + a, z + b) ? null : groundY(x + a, z + b))
    const mean = p.includes(null) ? 0 : (p[0] + p[1] + p[2] + p[3]) / 4
    if (p.includes(null) || bare(x, z) || Math.abs(y - mean) > uneven) { if (splits > 0) for (const a of [-1, 1]) for (const b of [-1, 1]) lay(x + a * s / 4, z + b * s / 4, s / 2, splits - 1, fn, uneven); return }
    const gx = (p[2] + p[3] - p[0] - p[1]) / (4 * o), gz = (p[1] + p[3] - p[0] - p[2]) / (4 * o), l = Math.hypot(gx, 1, gz)
    fn(x, Math.min(y, mean) - .08, z, s, -gx / l, -gz / l)
  }
  const wob = (d, x, z) => d * (1 - .22 * clamp(noise(x / 16 * .21, z / 16 * .21, 3.7) * 1.6, -1, 1))

  function today(P) { // GrassSystem + GrassCarpet at High, meadow rules
    const R = 88, FAR = 200, T = 16, lod = [[.42, 1, 1, 0], [.62, .55, .94, .08], [.8, .28, .86, .18], [9, .1, .76, .3]]
    const n = Math.ceil(FAR * 1.1 / T), ci = Math.floor(P[0] / T), cj = Math.floor(P[1] / T)
    for (let cx = ci - n; cx <= ci + n; cx++) for (let cz = cj - n; cz <= cj + n; cz++) {
      const mx = (cx + .5) * T, mz = (cz + .5) * T, d = wob(Math.hypot(mx - P[0], mz - P[1]), mx, mz), r = rngOf(cx * 7919 + cz * 104729)
      if (d < R) {
        const [, keep, hm, tint] = lod.find(l => d / R <= l[0])
        for (let k = 0; k < 160 * keep; k++) {
          const x = (cx + r()) * T, z = (cz + r()) * T, lush = clamp(Math.sin(x * .11) * Math.cos(z * .09) * .7 + .5, 0, 1)
          let h = .9 + .7 * r() ** 1.4, w = 1.4 + .8 * r(), kr = r(), q = r(), q2 = r(), warm = r(), kind = 'sprig' + (1 + Math.floor(r() * 3)); h *= 1 + .3 * lush; w *= 1 + .25 * lush
          let c = mixc(OLDG, rgb(190, 200, 110), .04 + warm * .14); const bright = .86 + .26 * r(); c = c.map(v => Math.min(1, v * bright))
          if (lush > .7 && kr < .4) { kind = 'tall' + (1 + (r() > .5)); h = 1.5 + .8 * q; w = .7 + .4 * q2; c = mixc(c, rgb(196, 182, 112), .3) } else if (lush < .32 && kr < .45) { kind = 'clover' + (1 + (r() > .5)); h = .3 + .2 * q; w = 1.2 + .7 * q2 }
          const y = groundY(x, z); if (y == null || bare(x, z)) continue
          put(kind, x, y - .15 - h * (1 - hm), z, w, h, r() * 6.283, 0, 0, mixc(c, OLDG, tint), d < 54 ? 1 : 0)
        }
      }
      if (d < FAR) {
        const far = d > R * 1.02, k = far ? 2 : 3, s = T / k
        const [show, tint] = d < R * .42 ? [.62, 0] : d < R * .62 ? [.76, .04] : d < R * .8 ? [.88, .08] : d < FAR * .7 ? [1, .12] : d < FAR * .86 ? [.75, .35] : [.45, .65]
        for (let i = 0; i < k; i++) for (let j = 0; j < k; j++) lay(cx * T + (i + .5) * s, cz * T + (j + .5) * s, s, far ? 2 : 1, (x, y, z, w, ux, uz) => {
          const c = mixc(OLDG, rgb(190, 200, 110), .11).map(v => v * (.95 + .06 * r()))
          put((far ? 'carpetfar' : 'carpet') + (1 + (r() > .5)), x, y, z, w * 1.16, (1.05 + .35 * r()) * show, r() * 6.283, ux, uz, mixc(c, OLDG, tint), 0)
        })
      }
    }
  }

  // The new grass. Rings (studs): clumps to 46, sward to 104, broad to 250, horizon to 760.
  const RING = { clump: 46, sward: 104, broad: 250, horizon: 760 }
  function meadow(P) {
    const lit = (c, k) => { const g = c[0] * .3 + c[1] * .6 + c[2] * .1; return c.map(v => Math.min(1, mix(v, g, .16) * k)) } // the mesh darkens its roots, so parts are set brighter
    function cells(T, from, to, fn, seed) {
      const n = Math.ceil(to * 1.15 / T), ci = Math.floor(P[0] / T), cj = Math.floor(P[1] / T)
      for (let cx = ci - n; cx <= ci + n; cx++) for (let cz = cj - n; cz <= cj + n; cz++) {
        const mx = (cx + .5) * T, mz = (cz + .5) * T, d = wob(Math.hypot(mx - P[0], mz - P[1]), mx, mz); if (d < from || d >= to) continue
        fn(cx * T, cz * T, d, rngOf(cx * 7919 + cz * 104729 + seed))
      }
    }
    const thin = (x, z) => land_.sparse && noise(x / 11, z / 11, 77) + .5 + .9 * noise(x / 2.3, z / 2.3, 78) > land_.sparse
    const yaw = r => (r() - .5) * 1.1
    const height = (x, z, t) => (.72 + 1.0 * t) * (1 - .38 * nearRoad(x, z)) * (1 - .3 * shadeOf(x, z)) * (S.tall || 1)
    cells(8, 0, RING.clump, (x0, z0, d, r) => { // moving clumps, thinner outward where the sward takes over
      const k = Math.round(37 * mix(1, .45, ss(24, 46, d)))
      for (let i = 0; i < k; i++) {
        const x = x0 + r() * 8, z = z0 + r() * 8, y = groundY(x, z), t = tallness(x, z), q = r(), v = r(), v2 = r(), v3 = r(); if (y == null || bare(x, z) || thin(x, z)) continue
        const h = 1.75 * height(x, z, t) * (.8 + .4 * q)
        put(d < 26 ? 'Clump' + (1 + Math.floor(v * 3)) : 'Tuft' + (1 + (v > .5)), x, y - .1, z, 2.3 + .7 * v2, h, yaw(r), 0, 0, lit(newColour(x, z, t), 1.62 * (.9 + .2 * v3)), 1)
      }
    }, 1)
    cells(16, 0, RING.sward, (x0, z0, d, r) => {
      for (let i = 0; i < 3; i++) for (let j = 0; j < 3; j++) lay(x0 + (i + .5 + (r() - .5) * .2) * 16 / 3, z0 + (j + .5 + (r() - .5) * .2) * 16 / 3, 16 / 3, 1, (x, y, z, w, ux, uz) => {
        if (thin(x, z)) return
        const t = tallness(x, z); put('Sward' + (1 + (r() > .5)), x, y, z, w * 1.2, 1.5 * height(x, z, t) * mix(.84, 1, ss(20, 60, d)) * (.9 + .2 * r()), yaw(r), ux, uz, lit(newColour(x, z, t), 1.62 * (.95 + .1 * r())), d > 40 ? .55 : .3)
      })
    }, 2)
    cells(20, RING.sward, RING.broad, (x0, z0, d, r) => {
      for (let i = 0; i < 2; i++) for (let j = 0; j < 2; j++) lay(x0 + (i + .5) * 10, z0 + (j + .5) * 10, 10, 2, (x, y, z, w, ux, uz) => {
        if (thin(x, z)) return
        const t = tallness(x, z); put('Broad' + (1 + (r() > .5)), x, y, z, w * 1.22, 1.75 * height(x, z, t) * (.9 + .2 * r()), yaw(r), ux, uz, lit(newColour(x, z, t), 1.6 * (.96 + .08 * r())), d < 170 ? .4 : 0)
      })
    }, 3)
    cells(32, RING.broad, RING.horizon, (x0, z0, d, r) => lay(x0 + 16, z0 + 16, 32, 1, (x, y, z, w, ux, uz) => {
      const t = tallness(x, z); put('Horizon' + (1 + (r() > .5)), x, y, z, w * 1.16, 1.7 * height(x, z, t) * mix(1, 1.4, ss(300, 700, d)), yaw(r), ux, uz, lit(newColour(x, z, t), 1.3), 0)
    }, 1.6), 4)
    cells(8, 0, RING.broad * .8, (x0, z0, d, r) => { // tall patches with seed heads
      for (let i = 0; i < 4; i++) { const x = x0 + r() * 8, z = z0 + r() * 8, t = tallness(x, z), q = r(), y = groundY(x, z)
        if (y == null || bare(x, z) || nearRoad(x, z) > .3 || shadeOf(x, z) > .4 || q > land_.stands * ss(.54, .85, t) * (d > 100 ? .5 : 1)) continue
        put('Stand' + (1 + (r() > .5)), x, y - .12, z, 4.2 + r(), (2.5 + .6 * r()) * (S.tall || 1), yaw(r), 0, 0, lit(mixc(newColour(x, z, t), gold, .35), 1.45), d < 46 ? 1 : d < 120 ? .5 : 0) }
    }, 5)
  }

  function flowers(P, isNew) { // the drawn heads of today, as small discs (both versions the same rule)
    const cols = [rgb(246, 232, 120), rgb(250, 250, 244), rgb(196, 140, 230), rgb(236, 120, 150), rgb(130, 170, 240)]
    const r = rngOf(99); for (let k = 0; k < 26000; k++) {
      const x = P[0] + (r() - .5) * 150, z = P[1] + (r() - .5) * 150, q = r(), q2 = r(), v = r(); if (q > .8 * land_.flowers * ss(.1, .3, fbm(x / 13, z / 13, 31.7) - .07) || bare(x, z)) continue
      const y = groundY(x, z), t = tallness(x, z), i = Math.floor(h2(Math.floor(x / 28), Math.floor(z / 28), q2 < .28 ? 2 : 1) * (land_.heads || cols).length)
      put('head', x, y, z, .46, (isNew ? 1.35 * (.72 + 1.0 * t) * (1 - .38 * nearRoad(x, z)) : 1.1) * (.9 + .3 * v) + .15, v * 6, 0, 0, (land_.heads || cols)[i], 1)
    }
  }

  // ---- props: plain triangles, flat shaded ----------------------------------------------------------------
  let tris
  const tri = (a, b, c, col) => tris.push([a, b, c, col])
  function blob(cx, cy, cz, rx, ry, col, seed, rz = rx) { // a low-poly crown or stone
    const A = 9, B = 5, p = (i, j) => { const a = i / A * 6.283 + j * .35, b = (j / B - .5) * Math.PI, k = 1 + .22 * (h2(i % A, j, seed) - .5); return [cx + Math.cos(a) * Math.cos(b) * rx * k, cy + Math.sin(b) * ry * k, cz + Math.sin(a) * Math.cos(b) * rz * k] }
    for (let j = 0; j < B; j++) for (let i = 0; i < A; i++) { tri(p(i, j), p(i, j + 1), p(i + 1, j), col); tri(p(i + 1, j), p(i, j + 1), p(i + 1, j + 1), col) }
  }
  function post(a, b, r0, r1, col, n = 7) { for (let i = 0; i < n; i++) { const p = (c, r, k) => [c[0] + Math.cos(k / n * 6.283) * r, c[1], c[2] + Math.sin(k / n * 6.283) * r]; const q = [p(a, r0, i), p(a, r0, i + 1), p(b, r1, i), p(b, r1, i + 1)]; tri(q[0], q[2], q[1], col); tri(q[1], q[2], q[3], col) } }
  function box(c, s, col, yaw = 0) { const cs = Math.cos(yaw), sn = Math.sin(yaw), v = (x, y, z) => { const a = x * s[0] / 2, b = z * s[2] / 2; return [c[0] + a * cs - b * sn, c[1] + y * s[1] / 2, c[2] + a * sn + b * cs] }
    for (const [a, b, d, e] of [[[-1, -1, -1], [-1, 1, -1], [1, 1, -1], [1, -1, -1]], [[1, -1, 1], [1, 1, 1], [-1, 1, 1], [-1, -1, 1]], [[-1, -1, 1], [-1, 1, 1], [-1, 1, -1], [-1, -1, -1]], [[1, -1, -1], [1, 1, -1], [1, 1, 1], [1, -1, 1]], [[-1, 1, -1], [-1, 1, 1], [1, 1, 1], [1, 1, -1]]]) { tri(v(...a), v(...b), v(...d), col); tri(v(...a), v(...d), v(...e), col) } }
  function tree([x, z, r], k) { const y = groundY(x, z) - .5, h = r * 1.25, r0 = r * .11, col = [rgb(58, 92, 48), rgb(70, 104, 50), rgb(52, 84, 54), rgb(176, 122, 48)][k % 7 == 3 ? 3 : k % 3]
    post([x, y, z], [x + r * .1, y + h, z], r0 * 1.5, r0 * .8, rgb(74, 54, 42)); blob(x, y + h * 1.05, z, r * .95, r * .34, col, k); blob(x + r * .45, y + h * 1.32, z + r * .1, r * .62, r * .28, col.map(v => v * 1.08), k + 1); blob(x - r * .4, y + h * 1.38, z - r * .2, r * .58, r * .26, col.map(v => v * 1.12), k + 2); blob(x, y + h * 1.62, z, r * .45, r * .2, col.map(v => v * 1.16), k + 3) }
  function person(x, z, yaw) { const y = groundY(x, z), b = (dx, dy, s, c, dz = 0) => box([x + dx * Math.cos(yaw) - dz * Math.sin(yaw), y + dy, z + dx * Math.sin(yaw) + dz * Math.cos(yaw)], s, c, yaw); const steel = rgb(150, 156, 164), red = rgb(122, 40, 40), skin = rgb(196, 160, 128)
    for (const s of [-.5, .5]) { b(s, 1, [.95, 2, 1], rgb(62, 50, 44)); b(s * 3, 3, [.95, 2, 1], steel) } b(0, 3, [2, 2, 1], steel); b(0, 2.6, [2.3, 3.4, .2], red, -.65); b(0, 4.6, [1.2, 1.2, 1.2], skin); b(0, 5, [1.35, .7, 1.35], rgb(52, 36, 30)) }
  function arch(x, z, s) { const y = groundY(x, z), st = rgb(158, 150, 138); for (const e of [-1, 1]) for (let k = 0; k < (e < 0 ? 13 : 9); k++) { const t = k / 13, bend = t > .45 ? (t - .45) ** 1.6 * 34 : 0; box([x + e * (11 - bend * .55) * s, y + (k * 4.2 + 2) * s, z], [(6.4 + h2(k, e, 3)) * s, 4.3 * s, (6 + h2(k, e, 4)) * s], st.map(v => v * (.9 + .2 * h2(k, e, 1)))) } }

  // ---- GL -------------------------------------------------------------------------------------------------
  const COMMON = `#version 300 es
  precision highp float; precision highp int;
  uniform mat4 VP; uniform vec3 eye, sunD, sunC, amb, fogA, fogB; uniform float fogN, fogF, fogM, t; uniform vec4 crown[48]; uniform int nCrown;
  uniform vec2 push; 
  float shade(vec3 p){ float s=1.; for(int i=0;i<nCrown;i++){ vec3 o=crown[i].xyz-p; o.y*=2.2; vec3 d=normalize(sunD*vec3(1.,2.2,1.)); float k=dot(o,d); if(k<0.) continue; s=min(s,smoothstep(.72,1.12,length(o-d*k)/crown[i].w)); } return s; }
  vec3 fogC(vec3 v){ float s=pow(max(dot(v,sunD),0.),5.); return mix(fogA,fogB,s); }
  vec3 fin(vec3 c, vec3 p){ vec3 v=p-eye; float d=length(v); float f=fogM*(1.-exp(-pow(max(d-fogN,0.)/fogF,1.25))); return mix(c,fogC(v/d),f); }
  float h2(vec2 p){ return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
  float vn(vec2 p){ vec2 i=floor(p),f=fract(p); f=f*f*(3.-2.*f); return mix(mix(h2(i),h2(i+vec2(1,0)),f.x),mix(h2(i+vec2(0,1)),h2(i+vec2(1,1)),f.x),f.y); }
  float gust(vec2 p){ vec2 q=vec2(p.x-t*WINDSPD, p.y+p.x*.18); float g=vn(vec2(q.x/46.,q.y/120.)); float g2=vn(vec2(q.x/17.,q.y/40.)+7.); return smoothstep(.42,.86,g*.78+g2*.3); }`.replace('WINDSPD', '26.')
  const VS = COMMON + `
  layout(location=0) in vec3 v; layout(location=1) in vec3 n; layout(location=2) in vec3 c;
  layout(location=3) in vec3 at; layout(location=4) in vec3 whY; layout(location=5) in vec2 up; layout(location=6) in vec4 col; out vec3 o;
  vec3 tilt(vec3 p, vec2 u){ float l=length(u); if(l<1e-4) return p; float s=sin(l),k=cos(l); vec3 a=vec3(u.y,0.,-u.x)/l; return p*k+cross(a,p)*s+a*dot(a,p)*(1.-k); }
  uniform float old;
  void main(){ float cs=cos(whY.z),sn=sin(whY.z); vec3 p=vec3(v.x*whY.x,v.y*whY.y,v.z*whY.x); 
    p=vec3(p.x*cs-p.z*sn,p.y,p.x*sn+p.z*cs); vec3 m=vec3(n.x*cs-n.z*sn,n.y,n.x*sn+n.z*cs);
    float ph=h2(at.xz)*6.28; float g=gust(at.xz); vec2 w;
    if(old>.5) w=vec2(.10+.07*sin(t*1.7-at.x*.12+ph*.3)+.13*g,.03*sin(t*2.3+ph))*col.a;
    else w=(vec2(.05+.34*g+.05*sin(t*2.1-at.x*.14+ph*.25)*(.4+g),.05*sin(t*2.9+ph)*(.3+g)))*col.a;
    vec2 a=at.xz-push; float d=length(a); if(col.a>.9&&d<3.6) w+=normalize(a+.001)*(1.-d/3.6)*1.0;
    vec2 u=vec2(asin(clamp(up.x,-.9,.9)),asin(clamp(up.y,-.9,.9)))+w; p=tilt(p,u); m=normalize(tilt(m,u)); p+=at;
    float s=shade(at); o=fin(col.rgb*c*(amb*(.8+.2*m.y)+sunC*max(dot(m,sunD),0.)*s),p); gl_Position=VP*vec4(p,1.); }`
  const FS = `#version 300 es
  precision highp float; in vec3 o; out vec4 f; void main(){ f=vec4(pow(clamp(o,0.,1.),vec3(1.)),1.); }`
  const VG = COMMON + `layout(location=0) in vec3 v; layout(location=1) in vec3 n; layout(location=2) in vec3 c; out vec3 p,m,k; void main(){ p=v;m=n;k=c; gl_Position=VP*vec4(v,1.); }`
  const FG = COMMON + `in vec3 p,m,k; out vec4 f; uniform float ground; void main(){ vec3 n=normalize(m); f=vec4(fin(k*(amb*(.8+.2*n.y)+sunC*max(dot(n,sunD),0.)*(ground>.5?shade(p):1.)),p),1.); }`
  const VSKY = `#version 300 es
  layout(location=0) in vec3 v; out vec2 q; void main(){ q=v.xy; gl_Position=vec4(v.xy,.9999,1.); }`
  const FSKY = COMMON + `in vec2 q; out vec4 f; uniform vec3 F,R,U,skyT,skyC; uniform vec2 k; void main(){ vec3 d=normalize(F+R*q.x*k.x+U*q.y*k.y); float h=max(d.y,0.); vec3 c=mix(fogC(d),skyT,1.-exp(-h*3.4)); 
   vec2 w=d.xz/(h+.12)*1.5; float a=0.,s=.5; vec2 z=w+vec2(t*.01,3.); for(int i=0;i<5;i++){a+=s*vn(z); z=z*2.03+5.; s*=.5;} float cl=smoothstep(.46,.72,a)*smoothstep(.02,.16,h); c=mix(c,mix(skyC,vec3(1.),smoothstep(.5,.85,a)*.6),cl*.8);
   float s2=max(dot(d,sunD),0.); c+=fogB*pow(s2,60.)*.35; f=vec4(min(c,1.),1.); }`
  function prog(v, f) { const p = gl.createProgram(); for (const [t, s] of [[gl.VERTEX_SHADER, v], [gl.FRAGMENT_SHADER, f]]) { const o = gl.createShader(t); gl.shaderSource(o, s); gl.compileShader(o); if (!gl.getShaderParameter(o, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(o)); gl.attachShader(p, o) } gl.linkProgram(p); if (!gl.getProgramParameter(p, gl.LINK_STATUS)) throw new Error(gl.getProgramInfoLog(p)); const u = {}; for (let i = 0; i < gl.getProgramParameter(p, gl.ACTIVE_UNIFORMS); i++) { const n = gl.getActiveUniform(p, i).name; u[n.replace('[0]', '')] = gl.getUniformLocation(p, n) } return { p, u } }
  const PG = prog(VS, FS), PL = prog(VG, FG), PS = prog(VSKY, FSKY)
  const buf = a => { const b = gl.createBuffer(); gl.bindBuffer(gl.ARRAY_BUFFER, b); gl.bufferData(gl.ARRAY_BUFFER, new Float32Array(a), gl.STATIC_DRAW); return b }
  const attr = (i, n, st, off, div) => { gl.enableVertexAttribArray(i); gl.vertexAttribPointer(i, n, gl.FLOAT, false, st * 4, off * 4); gl.vertexAttribDivisor(i, div) }
  const HEAD = { v: [], n: [], c: [], tris: 0 }; for (let i = 0; i < 6; i++) { const a = i / 6 * 6.283, b = (i + 1) / 6 * 6.283; HEAD.v.push(0, 1, 0, Math.cos(b) * .5, .88, Math.sin(b) * .5, Math.cos(a) * .5, .88, Math.sin(a) * .5); for (let k = 0; k < 3; k++) { HEAD.n.push(0, 1, 0); HEAD.c.push(...(k ? [1, 1, 1] : [.95, .8, .4])) } HEAD.tris++ }
  let layers, land, props, sky, crowns

  const LIGHT = {
    day: { sun: [.5, .62, .35], sunC: [.66, .63, .55], amb: [.56, .59, .62], fogA: [.70, .77, .84], fogB: [.86, .87, .84], skyT: [.24, .56, .72], skyC: [.80, .80, .90], N: 90, F: 900, M: .8 },
    awe: { sun: [.22, .20, 1], sunC: [1.7, 1.42, .92], amb: [.29, .33, .36], fogA: [.66, .62, .68], fogB: [1, .95, .78], skyT: [.60, .56, .70], skyC: [.86, .80, .84], N: 34, F: 420, M: .97 },
  }
  const TREES = (n, seed, x0, x1, z0, z1, r0, r1, ok = () => true) => { const r = rngOf(seed), o = []; for (let k = 0; k < 4000 && o.length < n; k++) { const x = mix(x0, x1, r()), z = mix(z0, z1, r()), R = mix(r0, r1, r()); if (ok(x, z) && !o.some(t => Math.hypot(t[0] - x, t[1] - z) < (t[2] + R) * .62)) o.push([x, z, R]) } return o }
  const SCENES = { // eye: x, height above ground, z; at: the point looked at, height above the eye's
    meadow: () => ({ light: 'day', me: [5, 4], eye: [-5, 7, -15], look: [2, -7, 40], fov: 56, trees: TREES(22, 5, -260, 300, 130, 420, 16, 26), rocks: [[17, 22, 3], [20, 26, 1.8]] }),
    far: () => ({ light: 'day', me: [0, 0], eye: [-5, 17, -26], look: [12, -13, 60], fov: 60, rim: 160, trees: TREES(26, 8, -520, 520, 240, 900, 18, 30), rocks: [] }),
    road: () => ({ light: 'day', me: [5, 6], eye: [1, 6.5, -14], look: [9, -8, 40], fov: 58, road: 1, trees: TREES(30, 12, -150, 190, 40, 330, 15, 24, (x, z) => roadD(x, z) > 24), rocks: [[-6, 14, 2.4], [25, 34, 3]] }),
    wood: () => ({ light: 'day', me: [2, 4], eye: [-3, 6.5, -14], look: [8, -6, 40], fov: 60, trees: TREES(44, 31, -130, 160, 14, 260, 13, 22, (x, z) => Math.abs(x - 6 - z * .1) > 13), rocks: [[-12, 12, 2.6]] }),
    awe: () => ({ light: 'awe', me: [-10, 14], eye: [-2, 7.5, -40], look: [6, .5, 60], fov: 48, flat: .8, rim: 260, tall: .7, trees: [], rocks: [], arch: [52, 250, 1.55] }),
  }
  for (const k of ['valley', 'dry', 'coast', 'heath', 'marsh', 'ash']) SCENES[k] = () => ({ light: 'day', land: k, me: [5, 6], eye: [-4, 8, -15], look: [4, -9, 40], fov: 56, trees: [], rocks: [[-9, 20, 2.4]], rim: 190 })
  window.setup = (name, version, OLD, NEW) => {
    S = { trees: [], rocks: [] }; S = SCENES[name].call(null) // road trees ask roadD, which reads S
    if (name === 'road') { S = { trees: [], rocks: [], road: 1 }; S = SCENES[name]() }
    land_ = LANDS[S.land || 'meadow']; [deep, fresh, olive, gold, cool] = land_.c; if (S.land) S.tall = land_.tall
    corners(); inst = {}; tris = []; const isNew = version === 'after', M = { ...OLD, ...NEW, head: HEAD }
    isNew ? meadow(S.me) : today(S.me); if (S.light !== 'awe') flowers(S.me, isNew)
    stats = { parts: 0, triangles: 0, moving: 0, by: {} }
    layers = Object.entries(inst).map(([m, a]) => {
      const n = a.length / 13, vao = gl.createVertexArray(), me = M[m]; gl.bindVertexArray(vao)
      buf(me.v); attr(0, 3, 3, 0, 0); buf(me.n); attr(1, 3, 3, 0, 0); buf(me.c); attr(2, 3, 3, 0, 0)
      buf(a); attr(3, 3, 13, 0, 1); attr(4, 3, 13, 3, 1); attr(5, 2, 13, 6, 1); attr(6, 4, 13, 8, 1)
      if (m !== 'head') { stats.parts += n; stats.triangles += n * me.tris; stats.by[m] = n; for (let i = 0; i < n; i++) if (a[i * 13 + 11] > 0) stats.moving++ }
      return { vao, n, count: me.tris * 3 }
    })
    layers.old = !isNew
    const flatBuf = (list, smooth) => { const a = []; for (const [p, q, r, c] of list) { const u = [q[0] - p[0], q[1] - p[1], q[2] - p[2]], v = [r[0] - p[0], r[1] - p[1], r[2] - p[2]]; let n = [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]]; const l = Math.hypot(...n) || 1; n = n.map(k => k / l); if (smooth && n[1] < 0) n = n.map(k => -k); [p, q, r].forEach((w, i) => a.push(...w, ...n, ...(Array.isArray(c[0]) ? c[i] : c))) } const vao = gl.createVertexArray(); gl.bindVertexArray(vao); buf(a); attr(0, 3, 9, 0, 0); attr(1, 3, 9, 3, 0); attr(2, 3, 9, 6, 0); return { vao, count: a.length / 9 } }
    // ground: today one colour per facet; new: the same facets in the grass's own colour, taken at the facet's middle
    const L = []
    for (let i = -N; i < N; i++) for (let j = -N; j < N; j++) facets(i, j).forEach((t, k) => { const mx = (t[0][0] + t[1][0] + t[2][0]) / 3, mz = (t[0][2] + t[1][2] + t[2][2]) / 3; const v = .95 + .1 * h2(i, j, k); L.push([...t, isNew ? mixc(newColour(mx, mz, tallness(mx, mz) * .6), deep, .1).map(q => q * mix(.98, 1.08, ss(120, 700, Math.hypot(mx, mz)))) : OLDG.map(q => q * v)]) })
    land = flatBuf(L, true)
    S.trees.forEach(tree); S.rocks.forEach(([x, z, r], k) => blob(x, groundY(x, z) + r * .25, z, r, r * .7, rgb(136, 134, 128), k + 9))
    if (S.road) for (let z = -60; z < 420; z += 3) for (let k = -6; k < 6; k++) { const at = (z, k) => { const x = 13 + 9 * Math.sin(z / 60) + z * .10 + k * 1.05; return [x, groundY(x, z) + .16, z] }; const c = (Math.abs(k + .5) < 2 ? rgb(176, 146, 74) : rgb(118, 92, 66)).map(v => v * (.8 + .35 * h2(z, k, 7))); tri(at(z, k), at(z + 3, k), at(z, k + 1), c); tri(at(z, k + 1), at(z + 3, k), at(z + 3, k + 1), c) }
    if (S.arch) arch(...S.arch); person(S.me[0], S.me[1], .1)
    props = flatBuf(tris, false)
    sky = gl.createVertexArray(); gl.bindVertexArray(sky); buf([-1, -1, 0, 3, -1, 0, -1, 3, 0]); attr(0, 3, 3, 0, 0)
    crowns = S.trees.map(([x, z, r]) => [x, groundY(x, z) + r * 1.5, z, r]).sort((a, b) => Math.hypot(a[0], a[2]) - Math.hypot(b[0], b[2])).slice(0, 48).flat()
    return stats
  }
  window.frame = (t, q) => {
    const L = LIGHT[S.light], e = [S.eye[0], groundY(S.eye[0], S.eye[2]) + S.eye[1], S.eye[2]], nr = v => { const l = Math.hypot(...v); return v.map(k => k / l) }, X = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]], D = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
    const F = nr([S.look[0] - e[0], S.look[1], S.look[2] - e[2]]), R = nr(X([0, 1, 0], F)), U = X(F, R), f = 1 / Math.tan(S.fov * Math.PI / 360), as = 16 / 9, n = .4, fa = 3500
    const V = [R[0], U[0], F[0], 0, R[1], U[1], F[1], 0, R[2], U[2], F[2], 0, -D(R, e), -D(U, e), -D(F, e), 1], P = [f / as, 0, 0, 0, 0, f, 0, 0, 0, 0, (fa + n) / (fa - n), 1, 0, 0, -2 * fa * n / (fa - n), 0]
    const VP = Array(16).fill(0); for (let c = 0; c < 4; c++) for (let r = 0; r < 4; r++) for (let k = 0; k < 4; k++) VP[c * 4 + r] += P[k * 4 + r] * V[c * 4 + k]
    const sun = nr(L.sun)
    const use = ({ p, u }) => { gl.useProgram(p); gl.uniformMatrix4fv(u.VP, false, VP); const v3 = (k, v) => u[k] && gl.uniform3fv(u[k], v), v1 = (k, v) => u[k] && gl.uniform1f(u[k], v); v3('eye', e); v3('sunD', sun); v3('sunC', L.sunC); v3('amb', L.amb); v3('fogA', L.fogA); v3('fogB', L.fogB); v1('fogN', L.N); v1('fogF', L.F); v1('fogM', L.M); v1('t', t); if (u.nCrown) { gl.uniform1i(u.nCrown, crowns.length / 4); if (crowns.length) gl.uniform4fv(u.crown, crowns) } if (u.push) gl.uniform2fv(u.push, S.me); v3('F', F); v3('R', R); v3('U', U); v3('skyT', L.skyT); v3('skyC', L.skyC); if (u.k) gl.uniform2f(u.k, as / f, 1 / f); return u }
    gl.viewport(0, 0, cv.width, cv.height); gl.enable(gl.DEPTH_TEST); gl.depthFunc(gl.LEQUAL); gl.clearColor(0, 0, 0, 1); gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT)
    let u = use(PL); gl.uniform1f(u.ground, 0); gl.bindVertexArray(props.vao); gl.drawArrays(gl.TRIANGLES, 0, props.count); gl.uniform1f(u.ground, 1); gl.bindVertexArray(land.vao); gl.drawArrays(gl.TRIANGLES, 0, land.count)
    gl.enable(gl.CULL_FACE); gl.cullFace(gl.FRONT); u = use(PG); gl.uniform1f(u.old, layers.old ? 1 : 0); for (const l of layers) { gl.bindVertexArray(l.vao); gl.drawArraysInstanced(gl.TRIANGLES, 0, l.count, l.n) } gl.disable(gl.CULL_FACE)
    use(PS); gl.bindVertexArray(sky); gl.drawArrays(gl.TRIANGLES, 0, 3)
    const g = small.getContext('2d'); g.imageSmoothingQuality = 'high'; g.drawImage(cv, 0, 0, 1600, 900); return small.toDataURL('image/jpeg', q || .93)
  }
}

(async () => {
  const OLD = JSON.parse(fs.readFileSync(path.join(out, 'old.json'))), NEW = JSON.parse(fs.readFileSync(path.join(out, 'new.json')))
  const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] })
  for (const job of jobs) {
    const [scene, version, secs, from, to] = job.split(':'), p = await b.newPage(); p.on('console', m => m.text().includes('GL Driver') || console.log(m.text())); p.on('pageerror', e => console.log('ERR', e.message))
    if (secs) await p.evaluate(() => { window.SS = 1.25 })
    await p.evaluate(page); const st = await p.evaluate(([s, v, o, n]) => window.setup(s, v, o, n), [scene, version, OLD, NEW])
    console.log(scene, version, JSON.stringify(st))
    const save = async (t, f) => fs.writeFileSync(f, Buffer.from((await p.evaluate(t => window.frame(t), t)).split(',')[1], 'base64'))
    const t0 = Date.now()
    if (!secs) await save(+(process.env.AT || 4.2), path.join(out, `${scene}-${version}.jpg`))
    else { const d = path.join(out, `${scene}-${version}`); fs.mkdirSync(d, { recursive: true }); for (let i = +(from || 0); i < +(to || secs * 24); i++) await save(i / 24, path.join(d, String(i).padStart(4, '0') + '.jpg')) }
    console.log('  drawn in', ((Date.now() - t0) / 1000).toFixed(1), 's'); await p.close()
  }
  await b.close()
})()
