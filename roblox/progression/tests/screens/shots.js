// node shots.js <folder with page.html> <data.json> <out>: draws the dumped screens
const { chromium } = require('playwright'); const fs = require('fs');
(async () => {
  const [web, data, out] = process.argv.slice(2); const d = JSON.parse(fs.readFileSync(data));
  const b = await chromium.launch();
  for (const run of d.runs) {
    const page = await b.newPage({ viewport: { width: run.w, height: run.h }, deviceScaleFactor: +(process.env.DPR || 1) }); await page.goto(`file://${web}/page.html`);
    await page.evaluate(async n => { window.ART = n; for (const f of ['16px Roman', '16px Merri', '400 16px Build', '600 16px Build']) await document.fonts.load(f); }, d.art);
    for (const s of run.shots) {
      const problems = await page.evaluate(g => show(g, 1), s.guis);
      await page.waitForTimeout(60); await page.screenshot({ path: `${out}/${run.tag}-${s.name}.png` });
      for (const q of problems) console.log(run.tag, s.name, q);
    }
  }
  await b.close();
})();
