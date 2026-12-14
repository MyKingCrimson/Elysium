// Elysium race export: face layer PNGs, race part OBJs and the generated
// roblox/src/shared/RaceLookData.lua, all from races.js, faces.js and parts.js.
// Run from this folder:  npm install  then  node export.cjs [--crop 720]
// Needs Playwright with a Chromium (it draws with the browser's canvas and three.js).
const http = require('http');
const fs = require('fs');
const path = require('path');
const { chromium } = require('playwright');

const HERE = __dirname;
const ROBLOX = path.resolve(HERE, '..', '..');
const OUT_FACES = path.join(ROBLOX, 'assets', 'races', 'faces');
const OUT_PARTS = path.join(ROBLOX, 'assets', 'races', 'parts');
const OUT_LUA = path.join(ROBLOX, 'src', 'shared', 'RaceLookData.lua');
const OUT_IDS = path.join(ROBLOX, 'src', 'shared', 'RaceAssetIds.lua');
const THREE = path.join(path.dirname(require.resolve('three')), 'three.module.min.js');
const crop = process.argv.includes('--crop') ? process.argv[process.argv.indexOf('--crop') + 1] : '720';

const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.cjs': 'text/javascript' };
function serve() {
  return new Promise((ok) => {
    const srv = http.createServer((req, res) => {
      const url = decodeURIComponent(req.url.split('?')[0]);
      const file = url === '/three.module.min.js' ? THREE : path.join(HERE, path.normalize(url));
      if (!file.startsWith(HERE) && file !== THREE) { res.writeHead(403); return res.end(); }
      fs.readFile(file, (err, data) => {
        if (err) { res.writeHead(404); return res.end(); }
        res.writeHead(200, { 'Content-Type': TYPES[path.extname(file)] || 'application/octet-stream' }); res.end(data);
      });
    });
    srv.listen(0, '127.0.0.1', () => ok(srv));
  });
}

const lua = (v, ind = '') => {
  if (v && typeof v === 'object' && !Array.isArray(v) && Object.values(v).every((x) => x === undefined || x === null || typeof x !== 'object' || (Array.isArray(x) && x.every((y) => typeof y !== 'object')))) {
    return '{ ' + Object.entries(v).filter(([, x]) => x !== undefined && x !== null).map(([k, x]) => `${k} = ${lua(x, ind)}`).join(', ') + ' }';
  }
  if (Array.isArray(v) && v.some((x) => x && typeof x === 'object')) return '{\n' + v.map((x) => `${ind}\t${lua(x, ind + '\t')},`).join('\n') + '\n' + ind + '}';
  if (Array.isArray(v)) return '{ ' + v.map((x) => lua(x, ind)).join(', ') + ' }';
  if (v && typeof v === 'object') {
    const inner = Object.entries(v).filter(([, x]) => x !== undefined && x !== null)
      .map(([k, x]) => `${ind}\t${/^[A-Za-z_]\w*$/.test(k) ? k : `["${k}"]`} = ${lua(x, ind + '\t')},`).join('\n');
    return '{\n' + inner + '\n' + ind + '}';
  }
  if (typeof v === 'string') return /^#[0-9a-fA-F]{6}$/.test(v) ? `Color3.fromHex("${v}")` : JSON.stringify(v);
  if (typeof v === 'number') return String(parseFloat(v.toFixed(4)) || 0);
  return String(v);
};

(async () => {
  const srv = await serve();
  const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  const page = await browser.newPage();
  page.on('pageerror', (e) => console.error('page error:', e.message));
  await page.goto(`http://127.0.0.1:${srv.address().port}/export.html?crop=${crop}`);
  await page.waitForSelector('body[data-done]', { state: 'attached', timeout: 120000 });
  const result = await page.evaluate(() => window.EXPORT);
  await browser.close(); srv.close();

  // the race data as plain values, read straight from races.js
  const { RACES, FIXED, DEFAULT_LIP } = await import(path.join(HERE, 'races.js'));
  fs.mkdirSync(OUT_FACES, { recursive: true }); fs.mkdirSync(OUT_PARTS, { recursive: true });
  // start clean so images of removed layers or styles do not linger
  for (const d of [OUT_FACES, OUT_PARTS]) for (const f of fs.readdirSync(d)) fs.unlinkSync(path.join(d, f));
  const races = {};
  for (const r of RACES) if (result.styles.find((st) => st.id === r.look.face)?.grade !== 'Common') throw new Error(`${r.id}: default face must be a Common face style`);
  let pngs = 0, objs = 0, tris = 0;
  for (const im of result.styleImages) { fs.writeFileSync(path.join(OUT_FACES, im.name + '.png'), Buffer.from(im.png.split(',')[1], 'base64')); pngs++; }
  for (const rr of result.races) {
    const r = RACES.find((x) => x.id === rr.id);
    const faces = rr.faces.map((f) => {
      if (f.png) { fs.writeFileSync(path.join(OUT_FACES, f.name + '.png'), Buffer.from(f.png.split(',')[1], 'base64')); pngs++; }
      return { name: f.name, layer: f.layer, tint: f.tint || undefined, style: f.style || undefined, eyesOnly: f.eyesOnly };
    });
    const slots = rr.slots.map((s) => ({
      slot: s.slot, anchor: s.anchor, optional: s.optional || undefined,
      shapes: s.shapes.map((sh) => ({
        shape: sh.shape,
        meshes: sh.meshes.map((m) => { fs.writeFileSync(path.join(OUT_PARTS, m.name + '.obj'), m.obj); objs++; tris += m.tris; return { name: m.name, channel: m.channel, size: m.size, offset: m.offset }; }),
      })),
    }));
    races[r.id] = {
      build: r.build,
      scale: { Height: r.h, Width: r.w, Depth: r.d, Head: r.head, BodyType: r.bodyType, Proportion: r.proportion },
      skins: r.skins, lip: r.lip || DEFAULT_LIP, face: r.look.face, eyes: r.eyePalette, brows: r.browPalette, marks: r.markPalette,
      partDyes: r.parts && r.parts.dye, furFromBrow: (r.parts && r.parts.furFromBrow) || undefined,
      faces, slots,
    };
  }
  const header = `--!strict
-- GENERATED by roblox/tools/races/export.cjs from races.js, faces.js and parts.js. Do not edit:
-- change the sources and export again. Static data for RaceBodies (ReplicatedStorage.RaceLookData).
-- Faces: one Decal per layer, image id from RaceAssetIds by name; a layer with style = true names a
-- shared face style image, Face_<style id>_<name>. FaceStyles: the faces a character can roll (grade
-- = how rare; eyes = special eyes replacing the pupil; share = style whose brows and mouth it uses).
-- FaceExtras: picked extras (scars, paint, piercings), image Extra_<id>, dyed from ExtraColors.
-- Parts: MeshParts named as the
-- mesh, in ReplicatedStorage.RaceParts; size and offset in studs for a 1.2-stud head (Head anchor)
-- or from the back of the waist (Waist anchor), Roblox axes. Face crop: ${result.crop} wrap px.
`;
  const body = `return {\n\tFixed = ${lua(FIXED, '\t')},\n\tFaceStyles = ${lua(result.styles, '\t')},\n\tGradeWeights = ${lua(result.gradeWeights, '\t')},\n\tFaceExtras = ${lua(result.extras, '\t')},\n\tExtraColors = ${lua(result.extraColors, '\t')},\n\tRaces = ${lua(races, '\t')},\n}\n`;
  fs.writeFileSync(OUT_LUA, header + '\n' + body);
  // asset ids: keep every id already filled in, add new names as 0 (not uploaded)
  const old = fs.existsSync(OUT_IDS) ? fs.readFileSync(OUT_IDS, 'utf8') : '';
  const known = Object.fromEntries([...old.matchAll(/\["?(\w+)"?\]\s*=\s*(\d+)/g)].map((m) => [m[1], m[2]]));
  const names = [...result.styleImages.map((im) => im.name), ...result.races.flatMap((rr) => rr.faces.filter((f) => f.png).map((f) => f.name))];
  fs.writeFileSync(OUT_IDS, `--!strict
-- Elysium race face images: Roblox asset id per face layer (0 = not uploaded yet; RaceBodies then
-- draws the old part-built eyes). Filled in after the upload in Studio; export.cjs keeps the ids
-- already here and adds new layer names as 0. ReplicatedStorage.RaceAssetIds.

return {
\tFaces = {
${names.map((n) => `\t\t["${n}"] = ${known[n] || 0},`).join('\n')}
\t},
}
`);
  console.log(`wrote ${pngs} face layers, ${objs} part meshes (${tris} triangles), ${path.relative(ROBLOX, OUT_LUA)}`);
})();
