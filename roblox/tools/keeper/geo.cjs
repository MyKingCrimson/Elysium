// [MODEL=Stooper] THREE_DIR=... node geo.cjs MODEL_DIR GEO.json [Body Head] : the FieldKeeper's skinned meshes (or its lighter ones: BodyMid HeadMid, BodyFar HeadFar) as lists for film.cjs and clip.py.
const http=require('http'),fs=require('fs'),path=require('path');const {chromium}=require('playwright');
const [,,dir,out,...want]=process.argv;
(async()=>{const rig=JSON.parse(fs.readFileSync(path.join(dir,(process.env.MODEL||'FieldKeeper')+'.json')));
const srv=http.createServer((q,r)=>{const u=q.url.startsWith('/three/')?path.join(process.env.THREE_DIR,q.url.slice(7)):q.url.startsWith('/model/')?path.join(dir,path.basename(q.url)):path.join(__dirname,'geo.html');r.setHeader('content-type',u.endsWith('.js')?'text/javascript':u.endsWith('.html')?'text/html':'application/octet-stream');fs.createReadStream(u).on('error',()=>{r.statusCode=404;r.end()}).pipe(r)}).listen(0);
const b=await chromium.launch(),pg=await b.newPage();pg.on('console',m=>m.type()=='error'&&console.error(m.text()));pg.on('pageerror',e=>console.error(e));
await pg.goto('http://127.0.0.1:'+srv.address().port+'/');await pg.waitForFunction('window.ready');
const geo=await pg.evaluate(([l,r])=>read(l,r),[want.length?want:['Body','Head'],rig]);await b.close();srv.close();
fs.writeFileSync(out,JSON.stringify(geo));
for(const[n,g]of Object.entries(geo))console.log(n,g.i.length/3,'triangles,',g.bones.length,'bones')})();
