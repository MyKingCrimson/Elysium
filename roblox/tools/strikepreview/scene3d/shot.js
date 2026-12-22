// node shot.js <mode> <fps> <grey 0|1> <outdir>
const {chromium}=require('playwright'),http=require('http'),fs=require('fs');const[,,mode,fps,grey,dir]=process.argv;const port=8200+Math.floor(Math.random()*500);
http.createServer((q,s)=>{const f=__dirname+q.url.split('?')[0];s.setHeader('content-type',f.endsWith('js')?'text/javascript':'text/html');fs.createReadStream(f).on('error',()=>{s.statusCode=404;s.end()}).pipe(s)}).listen(port);
(async()=>{const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});const p=await b.newPage({viewport:{width:1280,height:720}});
p.on('console',m=>{if(!/GL Driver|GPU stall/.test(m.text()))console.log(m.text().slice(0,300))});p.on('pageerror',e=>console.log('ERR',e.message));
await p.goto(`http://localhost:${port}/i.html?m=${mode}&night=${process.env.NIGHT||0}&view=${process.env.VIEW||''}&bv=${process.env.BV||''}`);await p.waitForFunction('window.ready',{timeout:60000});const END=await p.evaluate('END');fs.mkdirSync(dir,{recursive:true});const N=Math.round(END*fps);const st=Date.now();
for(let i=0;i<N;i++){const d=await p.evaluate(([t,g])=>{draw(t);const c=document.querySelector('canvas'),o=window.oc||(window.oc=Object.assign(document.createElement('canvas'),{width:1280,height:720}));const x=o.getContext('2d');x.filter=g?'grayscale(1)':'none';x.drawImage(c,0,0);return o.toDataURL('image/jpeg',.92)},[i/fps,grey=='1']);fs.writeFileSync(`${dir}/${String(i).padStart(4,'0')}.jpg`,Buffer.from(d.split(',')[1],'base64'))}
console.log('frames',N,'ms',Date.now()-st);process.exit()})()
