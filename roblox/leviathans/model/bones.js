// node shoot.js module w h ss outdir name:t[,name:t...]   |  film: name:from-to-step (seconds)
const {chromium}=require('playwright'),http=require('http'),fs=require('fs'),path=require('path');const [,,m,w,h,ss,out,list]=process.argv;const root='/tmp/L';
const MT={'.js':'text/javascript','.html':'text/html','.json':'application/json','.png':'image/png','.jpg':'image/jpeg'};
const srv=http.createServer((q,r)=>{const f=path.join(root,decodeURIComponent(q.url.split('?')[0]));fs.readFile(f,(e,d)=>{if(e){r.writeHead(404);return r.end()}r.writeHead(200,{'content-type':MT[path.extname(f)]||'application/octet-stream'});r.end(d)})}).listen(0,async()=>{
 const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']});const p=await b.newPage();p.on('console',x=>{const s=x.text();if(!/GPU stall|swiftshader|GL Driver/i.test(s))console.log('>',s.slice(0,1500))});p.on('pageerror',e=>console.log('ERR',e.message));
 await p.goto(`http://localhost:${srv.address().port}/src/index.html?m=${m}&w=${w}&h=${h}&ss=${ss}`);await p.waitForFunction('window.ready',null,{timeout:120000});fs.mkdirSync(out,{recursive:true});
 if(process.env.DBG)await p.evaluate(a=>{globalThis.DBG=1;[globalThis.LI,globalThis.LS]=[+a[0],a[1]]},process.env.DBG);if(process.env.FILM)await p.evaluate(()=>window.S.film(1));
 for(const it of list.split(',')){const [n,r]=it.split(':');let ts=[parseFloat(r||0)],film=false;if(r&&/-/.test(r)){film=true;const [a,z,st]=r.split('-').map(Number);ts=[];for(let k=Math.round(a/st);k<Math.round(z/st);k++)ts.push([k,k*st])}
  for(const t of ts){const [k,tt]=film?t:[0,t];const d=await p.evaluate(async([n,t])=>{await S.frame(n,t);return S.E.bodies.filter(b=>b.mesh.visible&&b.j&&b.j.chains).map(b=>({name:b.name,obj:[...b.obj.elements],D:b.D.map(d=>[...d.elements])}))},[n,tt]);fs.writeFileSync(path.join(out,`${n}_${tt.toFixed(2)}.json`),JSON.stringify(d))}}
 await b.close();srv.close();process.exit(0)});
