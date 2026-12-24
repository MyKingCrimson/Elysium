// node shot.js <scene folder> path <mode> <frames> <fps> <file>  |  stills|movie <mode> <recording> <night> <view> <out prefix> <times or frame count>
const {chromium}=require('playwright'),http=require('http'),fs=require('fs'),path=require('path');const[,,root,job,mode,...A]=process.argv;
const types={'.js':'text/javascript','.html':'text/html','.json':'application/json','.png':'image/png'};
const srv=http.createServer((q,s)=>{const f=path.join(root,path.normalize(q.url.split('?')[0]));s.setHeader('content-type',types[path.extname(f)]||'text/plain');fs.createReadStream(f).on('error',()=>{s.statusCode=404;s.end()}).pipe(s)}).listen(0,'127.0.0.1',async()=>{
 const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});const p=await b.newPage({viewport:{width:1280,height:720}});
 p.on('pageerror',e=>console.log('ERR',e.message));p.on('console',m=>{if(/ERROR|rror/.test(m.text())&&!/404/.test(m.text()))console.log(m.text().slice(0,400))});
 const go=q=>p.goto(`http://127.0.0.1:${srv.address().port}/${mode.startsWith('breath')?'breath':'i'}.html?kind=${mode.slice(7)}&m=${mode}${q}`).then(()=>p.waitForFunction('window.ready',{timeout:60000}));
 if(job=='path'){await go('');fs.writeFileSync(A[2],JSON.stringify(await p.evaluate(([n,f])=>path(n,f),[+A[0],+A[1]])))}
 else{const[g,night,view,out,ts]=A;await go(`&g=${g}&night=${night}&view=${view}`);const movie=job=='movie';const list=movie?[...Array(+ts).keys()].map(i=>i/60):ts.split(',').map(t=>+t+.5);
  for(let i=0;i<list.length;i++){const d=await p.evaluate(t=>{draw(t);return document.querySelector('canvas').toDataURL('image/jpeg',.92)},list[i]);fs.writeFileSync(movie?`${out}_${String(i).padStart(4,'0')}.jpg`:`${out}_${(list[i]-.5).toFixed(2)}.jpg`,Buffer.from(d.split(',')[1],'base64'))}}
 process.exit()});
