const { chromium } = require('playwright'); const fs = require('fs');
(async () => { const [level, mode, out, ...ts] = process.argv.slice(2); fs.mkdirSync(out,{recursive:true});
 const b = await chromium.launch({ args: ['--use-gl=angle','--use-angle=swiftshader','--allow-file-access-from-files','--enable-unsafe-swiftshader'] });
 const p = await b.newPage({ viewport:{width:1280,height:720} }); p.on('pageerror',e=>console.log('err',e.message));
 await p.goto(`file:///tmp/inj/mock/mend3.html?level=${level}&mode=${mode}${process.env.X||""}`); await p.waitForFunction(()=>document.title==='ready',null,{timeout:60000});
 for (const t of ts) { const u = await p.evaluate(t=>{window.renderAt(t);return document.querySelector('canvas').toDataURL('image/jpeg',.92)},Number(t)); fs.writeFileSync(`${out}/${t}.jpg`,Buffer.from(u.split(',')[1],'base64')); }
 await b.close(); })();
