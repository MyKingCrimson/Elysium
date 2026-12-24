// node shot.cjs <page> <query> <outdir> t[:angle] ...   one JPEG per time
const { chromium } = require('playwright'); const fs = require('fs'), path = require('path');
(async () => {
  const [page, query, out, ...times] = process.argv.slice(2); fs.mkdirSync(out, { recursive: true });
  const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--allow-file-access-from-files', '--enable-unsafe-swiftshader'] });
  const p = await b.newPage({ viewport: { width: 1280, height: 720 } });
  p.on('pageerror', e => console.log('err', e.message)); p.on('console', m => m.type() === 'error' && console.log(m.text()));
  await p.goto(`file://${path.resolve(page)}?${query}`); await p.waitForFunction(() => document.title === 'ready', null, { timeout: 60000 });
  let i = 0;
  for (const s of times) { const [t, a] = s.split(':').map(Number); const url = await p.evaluate(([t, a]) => { window.renderAt(t, a || 0); return document.querySelector('canvas').toDataURL('image/jpeg', 0.92); }, [t, a]); fs.writeFileSync(`${out}/${String(i++).padStart(4, '0')}.jpg`, Buffer.from(url.split(',')[1], 'base64')); }
  await b.close();
})();
