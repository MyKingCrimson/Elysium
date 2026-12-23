// THREE_DIR=... node geo.cjs MODEL_DIR GEO.json RIG.json : the FieldKeeper's FBX files as lists for film.cjs and clip.py; RIG.json also takes the skin bones as pieces.
const http=require('http'),fs=require('fs'),path=require('path');const {chromium}=require('playwright');
const [,,dir,out,rigOut]=process.argv;
(async()=>{const rig=JSON.parse(fs.readFileSync(path.join(dir,'FieldKeeper.json')));
const srv=http.createServer((q,r)=>{const u=q.url.startsWith('/three/')?path.join(process.env.THREE_DIR,q.url.slice(7)):q.url.startsWith('/model/')?path.join(dir,path.basename(q.url)):path.join(__dirname,'geo.html');r.setHeader('content-type',u.endsWith('.js')?'text/javascript':u.endsWith('.html')?'text/html':'application/octet-stream');fs.createReadStream(u).on('error',()=>{r.statusCode=404;r.end()}).pipe(r)}).listen(0);
const b=await chromium.launch(),pg=await b.newPage();pg.on('console',m=>m.type()=='error'&&console.error(m.text()));pg.on('pageerror',e=>console.error(e));
await pg.goto('http://127.0.0.1:'+srv.address().port+'/');await pg.waitForFunction('window.ready');
const geo=await pg.evaluate(([f,r])=>read(f,r),[fs.readdirSync(dir).filter(f=>f.endsWith('.fbx')),rig]);await b.close();srv.close();
const missing=Object.keys(rig.parts).filter(n=>!geo[n]);if(missing.length)console.error('not in the FBX files: '+missing);
fs.writeFileSync(out,JSON.stringify(geo));
for(const[n,q]of Object.entries(rig.bones))rig.parts[n]={parent:q.parent,pivot:q.pivot,centre:q.pivot};
fs.writeFileSync(rigOut,JSON.stringify(rig));
console.log(Object.keys(geo).length,'pieces,',Object.values(geo).reduce((s,g)=>s+g.i.length/3,0),'triangles; skin bones in',Object.keys(geo).filter(n=>geo[n].w).map(n=>n+' '+Object.keys(geo[n].w).length).join(', '))})();
