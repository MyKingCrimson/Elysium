// node shot_stage.js <scene folder> <night> <cam> <out prefix> stills|movie <times>
const {chromium}=require('playwright'),http=require('http'),fs=require('fs'),path=require('path');const[,,root,night,cam,out,job,ts]=process.argv;
const types={'.js':'text/javascript','.html':'text/html','.json':'application/json','.png':'image/png'};
const srv=http.createServer((q,s)=>{const f=path.join(root,path.normalize(q.url.split('?')[0]));s.setHeader('content-type',types[path.extname(f)]||'application/octet-stream');fs.createReadStream(f).on('error',()=>{s.statusCode=404;s.end()}).pipe(s)}).listen(0,'127.0.0.1',async()=>{
 const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});const p=await b.newPage({viewport:{width:1280,height:720}});
 p.on('pageerror',e=>console.log('ERR',e.message));p.on('console',m=>{if(/rror/i.test(m.text())&&!/404/.test(m.text()))console.log(m.text().slice(0,600))});
 await p.goto(`http://127.0.0.1:${srv.address().port}/stage.html?night=${night}&cam=${cam}`);await p.waitForFunction('window.ready',{timeout:60000});
 const list=ts.split(',').map(Number);for(let i=0;i<list.length;i++){const d=await p.evaluate(t=>{draw(t);return document.querySelector('canvas').toDataURL('image/jpeg',.93)},list[i]);fs.writeFileSync(job=='movie'?`${out}_${String(i).padStart(4,'0')}.jpg`:`${out}_${list[i].toFixed(2)}.jpg`,Buffer.from(d.split(',')[1],'base64'))}
 process.exit()});
