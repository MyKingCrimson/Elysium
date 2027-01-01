// node scene.js <job.json> <folder with node_modules/three> <out.jpg>
const {chromium}=require('playwright'),http=require('http'),fs=require('fs'),path=require('path');const[,,job,three,out]=process.argv;
const srv=http.createServer((q,s)=>{const u=q.url.split('?')[0];const f=u=='/job.json'?job:u.startsWith('/three/')?path.join(three,'node_modules',u):path.join(__dirname,u);s.setHeader('content-type',f.endsWith('js')?'text/javascript':f.endsWith('json')?'application/json':'text/html');fs.createReadStream(f).on('error',()=>{s.statusCode=404;s.end()}).pipe(s)}).listen(0,async()=>{
 const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});const p=await b.newPage();
 p.on('pageerror',e=>console.log('ERR',e.message));p.on('console',m=>{if(!/GPU stall|GL Driver/.test(m.text()))console.log(m.text().slice(0,300))});
 await p.goto(`http://localhost:${srv.address().port}/scene.html`);await p.waitForFunction('window.done',{timeout:90000});const d=await p.evaluate('window.done');fs.writeFileSync(out,Buffer.from(d.pic.split(',')[1],'base64'));console.log('goal on the picture',JSON.stringify(d.at));await b.close();srv.close()});
