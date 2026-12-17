const { chromium } = require('playwright'); const fs = require('fs');
(async () => {
  const out = process.argv[2]; fs.mkdirSync(out, { recursive: true });
  const jobs = JSON.parse(process.argv[3]);
  const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--allow-file-access-from-files', '--enable-unsafe-swiftshader'] });
  const p = await b.newPage({ viewport: { width: 640, height: 640 } });
  p.on('pageerror', e => console.log('err', e.message));
  for (const [q, name] of jobs) {
    await p.goto(`file:///tmp/inj/mock/${process.env.PAGE || "chart.html"}?${q}`);
    await p.waitForFunction(() => document.title === 'ready', null, { timeout: 60000 });
    const url = await p.evaluate(() => document.querySelector('canvas').toDataURL('image/jpeg', 0.92));
    fs.writeFileSync(`${out}/${name}.jpg`, Buffer.from(url.split(',')[1], 'base64'));
  }
  await b.close();
})();
