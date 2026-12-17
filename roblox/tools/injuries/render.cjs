// node render.cjs <out dir> : writes one PNG per injury texture and a preview sheet (preview.jpg).
const { chromium } = require('playwright'); const fs = require('fs'); const path = require('path');
(async () => {
  const out = process.argv[2]; fs.mkdirSync(out, { recursive: true });
  const b = await chromium.launch(); const p = await b.newPage({ viewport: { width: 1500, height: 1000 }, deviceScaleFactor: 2 });
  await p.setContent('<body style="margin:0;background:#1b1917"><script>' + fs.readFileSync(path.join(__dirname, 'draw.js'), 'utf8') + '</script></body>');
  const items = await p.evaluate(() => list());
  for (const it of items) {
    const url = await p.evaluate((it) => { const c = document.createElement('canvas'); draw(c, it); return c.toDataURL('image/png'); }, it);
    fs.writeFileSync(path.join(out, it.name + '.png'), Buffer.from(url.split(',')[1], 'base64'));
  }
  await p.evaluate(fs.readFileSync(path.join(__dirname, 'sheet.js'), 'utf8'));
  await p.screenshot({ path: path.join(out, 'preview.jpg'), type: 'jpeg', quality: 88 });
  await b.close(); console.log(items.length, 'textures');
})();
