// node still.js <mode> <night 0|1> <out prefix> t1 t2 ...
const {chromium}=require('playwright'),http=require('http'),fs=require('fs');const[,,mode,night,pre,...ts]=process.argv;const port=8700+Math.floor(Math.random()*500);
http.createServer((q,s)=>{const f=__dirname+q.url.split('?')[0];s.setHeader('content-type',f.endsWith('js')?'text/javascript':'text/html');fs.createReadStream(f).on('error',()=>{s.statusCode=404;s.end()}).pipe(s)}).listen(port);
(async()=>{const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});const p=await b.newPage({viewport:{width:1280,height:720}});
p.on('pageerror',e=>console.log('ERR',e.message));p.on('console',m=>{if(/ERROR/.test(m.text()))console.log(m.text().slice(0,400))});
await p.goto(`http://localhost:${port}/i.html?m=${mode}&night=${night}&view=${process.env.VIEW||''}&bv=${process.env.BV||''}&brk=${process.env.BRK||''}`);await p.waitForFunction('window.ready');
for(const t of ts){const d=await p.evaluate(t=>{draw(t);return document.querySelector('canvas').toDataURL('image/jpeg',.92)},+t);fs.writeFileSync(`${pre}_${t}.jpg`,Buffer.from(d.split(',')[1],'base64'))}
console.log(JSON.stringify(await p.evaluate('stats()')));process.exit()})()
