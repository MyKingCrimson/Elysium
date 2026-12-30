// node creature.cjs <outdir> <w> <h> name,name@frame@view ...   one JPEG per picture (creature.html)
const { chromium } = require('playwright'); const fs = require('fs'), path = require('path');
(async () => {
  const [out, w, h, ...jobs] = process.argv.slice(2); fs.mkdirSync(out, { recursive: true });
  const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--allow-file-access-from-files', '--enable-unsafe-swiftshader'] }), p = await b.newPage({ viewport: { width: +w, height: +h } });
  p.on('pageerror', (e) => console.log('err', e.message)); p.on('console', (m) => m.type() === 'error' && console.log(m.text()));
  await p.goto(`file://${path.resolve(process.env.PAGE || 'creature.html')}?w=${w}&h=${h}&frames=${process.env.FRAMES || ''}`); await p.waitForFunction(() => document.title === 'ready', null, { timeout: 60000 });
  for (const job of jobs) { const [names, frame, view] = job.split('@'); const url = await p.evaluate(([n, f, v]) => { window.renderAt(n.split(','), +f, v); return document.querySelector('canvas').toDataURL('image/jpeg', 0.93); }, [names, frame, view]); fs.writeFileSync(`${out}/${job.replace(/[,@]/g, '_').slice(0, 90)}.jpg`, Buffer.from(url.split(',')[1], 'base64')); }
  await b.close();
})();
