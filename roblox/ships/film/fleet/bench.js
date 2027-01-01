// node bench.js <out.jpg> <scene.json> : models on a plain bench, for looking at parts, wrecks and far versions. Run in ~/w/film (three.js there, served on 8123).
// scene: { w, h, bg, cam:[x,y,z], at:[x,y,z], fov, items:[{ file, at, yaw, scale, only:"regex", hide:"regex", ghost:"regex", tint:{ "regex":[r,g,b] }, sails:0..1, broken:radians, mast:{z,foot}, turn:{ name:[x,y,z radians] } }], people:[[x,y,z]], figures:[[who,x,y,z,yaw]], fog:[from,to] }
const { chromium } = require('playwright'), fs = require('fs');
const s = JSON.parse(fs.readFileSync(process.argv[3], 'utf8'));
(async () => {
  const b = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] }), p = await b.newPage({ viewport: { width: s.w || 1600, height: s.h || 900 } });
  p.on('pageerror', e => console.log('page', e.message)); p.on('console', m => m.type() == 'error' && console.log(m.text()));
  await p.route('**/bench.html', r => r.fulfill({ contentType: 'text/html', body: '<body style="margin:0"><script type="importmap">{"imports":{"three":"/three.module.js"}}</script></body>' }));
  await p.goto('http://localhost:8123/bench.html');
  await p.evaluate(async s => {
    const T = await import('/three.module.js'), { GLTFLoader } = await import('/GLTFLoader.js'), R = new T.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true });
    R.setSize(innerWidth, innerHeight); R.shadowMap.enabled = true; R.shadowMap.type = T.PCFSoftShadowMap; R.toneMapping = T.ACESFilmicToneMapping; R.toneMappingExposure = 1.05; document.body.append(R.domElement);
    const S = new T.Scene(); S.background = new T.Color(s.bg || '#3a3638'); S.add(new T.HemisphereLight('#f4efe8', '#6a6468', 2.1));
    const r = s.reach || 70, L = new T.DirectionalLight('#ffe9cc', 3.1); L.position.set(-60, 90, -70); L.castShadow = true; L.shadow.mapSize.set(4096, 4096); L.shadow.bias = -.0006; L.shadow.normalBias = .06; Object.assign(L.shadow.camera, { left: -r, right: r, top: r, bottom: -r, far: 400 }); S.add(L);
    if (s.floor !== undefined) { const f = new T.Mesh(new T.PlaneGeometry(900, 900), new T.MeshLambertMaterial({ color: s.floorColor || '#4a4547' })); f.rotation.x = -Math.PI / 2; f.position.y = s.floor; f.receiveShadow = true; S.add(f) }
    const ld = new GLTFLoader(), re = q => new RegExp('^(' + q + ')');
    for (const i of s.items) {
      const g = (await ld.loadAsync('/' + i.file)).scene; const name = m => m.name || m.parent?.name || '';
      const pivot = new T.Group(); if (i.broken) { pivot.position.set(0, i.mast.foot, i.mast.z); pivot.rotation.z = i.broken; g.add(pivot) }
      const all = []; g.traverse(m => m.isMesh && all.push(m));
      for (const m of all) {
        const n = name(m); m.castShadow = m.receiveShadow = true; m.material = m.material.clone(); m.material.metalness = 0; m.material.roughness = 1; if (m.material.map) { m.material.map.colorSpace = T.SRGBColorSpace; m.material.map.anisotropy = 8 }
        if (/^(Sail|Far|Rope|Awning)/.test(n)) m.material.side = T.DoubleSide;
        if (/^Lamp|Glow$|Light$/.test(n)) m.material.emissive = new T.Color(i.glow || '#ff9a48'), m.material.emissiveMap = m.material.map, m.material.emissiveIntensity = .9;
        if ((i.only && !re(i.only).test(n)) || (i.hide && re(i.hide).test(n))) m.visible = false;
        if (i.ghost && re(i.ghost).test(n)) m.material.transparent = true, m.material.opacity = .16, m.material.depthWrite = false, m.castShadow = false;
        for (const [k, c] of Object.entries(i.tint || {})) if (re(k + "$|" + k + "[A-Z]").test(n)) m.material.color.setRGB(...c);
        if (/^Sail/.test(n) && i.sails !== undefined) { if (i.sails < .03) m.visible = false; else { m.scale.y = i.sails; m.scale.z = i.sails } }
        if (/^Furled/.test(n) && !(i.sails < .35)) m.visible = false;
        if (i.turn?.[n]) m.rotation.set(...i.turn[n]);
        if (i.broken && (i.falls || []).includes(n)) { m.position.y -= i.mast.foot; m.position.z -= i.mast.z; pivot.add(m) }
      }
      g.rotation.set(i.pitch || 0, i.yaw || 0, i.roll || 0, 'YXZ'); g.position.set(...(i.at || [0, 0, 0])); g.scale.setScalar(i.scale || 1); S.add(g);
    }
    for (const q of s.people || []) for (const [x, y, z, w, h, d] of [[0, 4.95, 0, 1.1, 1.1, 1.1], [0, 3.4, 0, 1.9, 2, 1], [-1.4, 3.4, 0, .9, 2, 1], [1.4, 3.4, 0, .9, 2, 1], [-.5, 1.2, 0, .9, 2.4, 1], [.5, 1.2, 0, .9, 2.4, 1]]) { const m = new T.Mesh(new T.BoxGeometry(w, h, d), new T.MeshLambertMaterial({ color: '#b9ada0' })); m.position.set(q[0] + x, q[1] + y, q[2] + z); m.castShadow = true; S.add(m) }
    for (const [who, x, y, z, yaw] of s.figures || []) { // the game's people (crew.js), standing
      const j = await (await fetch('/' + who + '.json')).json(), a = new Float32Array(await (await fetch('/' + who + '.bin')).arrayBuffer()), n = j.n, m = await new T.TextureLoader().loadAsync('/' + who + '.jpg'); m.colorSpace = T.SRGBColorSpace;
      for (const [, st, c, shown] of j.parts.map(q => [q[0], q[1], q[2], 1])) { const q = new T.BufferGeometry(); q.setAttribute('position', new T.BufferAttribute(a.slice(st * 3, (st + c) * 3), 3)); q.setAttribute('normal', new T.BufferAttribute(a.slice(n * 3 + st * 3, n * 3 + (st + c) * 3), 3)); q.setAttribute('uv', new T.BufferAttribute(a.slice(n * 6 + st * 2, n * 6 + (st + c) * 2), 2)); const e = new T.Mesh(q, new T.MeshLambertMaterial({ map: m, side: T.DoubleSide })); e.castShadow = true; e.position.set(x, y, z); e.rotation.y = yaw || 0; S.add(e) }
    }
    if (s.fog) S.fog = new T.Fog(s.bg, ...s.fog);
    const C = new T.PerspectiveCamera(s.fov || 35, innerWidth / innerHeight, .5, 2000); C.position.set(...s.cam); C.lookAt(...s.at); R.render(S, C); window.shot = R.domElement.toDataURL('image/png');
  }, s);
  fs.writeFileSync(`/tmp/bench${process.pid}.png`, Buffer.from((await p.evaluate(() => shot)).split(',')[1], 'base64')); await b.close();
  require('child_process').execFileSync('python3', ['-c', 'import sys,os;from PIL import Image;Image.open(sys.argv[2]).convert("RGB").save(sys.argv[1],quality=93);os.remove(sys.argv[2])', process.argv[2], `/tmp/bench${process.pid}.png`]);
})();
