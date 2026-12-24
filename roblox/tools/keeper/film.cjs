// THREE_DIR=... MODEL_DIR=(the folder with FieldKeeper_Body_*.png and FieldKeeper_Eye_*.png) node film.cjs OUT(.mp4|.jpg) SCENE.json GEO.json '{"w":720,"h":720,"az":25,"el":6,"dist":19,"ty":4.2,"dark":0,"stills":[0,30],"cols":4,"range":[0,100]}'
// A scene with several models (`groups`: model, names, pivots, copies) takes one GEO.json for each, with commas between.
// streak: [[inner, outer], ...], the trail a fast limb leaves (streakBy: how strong; streakFrom: studs a frame that count as fast; streakReach: studs from the outer part to the tip).
// after: the part the camera goes along with (from above only; ride: 1 = up and down with it too, ty then counts from it; steady: pictures before and after that it averages).
// to: where the camera ends (az, el, dist, tx, ty, tz); pull: 1 = it draws back evenly to the eye, from something small to something huge; label: one caption; fps: pictures a second (60).
const http=require('http'),fs=require('fs'),path=require('path'),{execFileSync}=require('child_process');const {chromium}=require('playwright');
const [,,out,sf,gf,js]=process.argv,o={w:720,h:720,...JSON.parse(js||'{}')};
(async()=>{const srv=http.createServer((q,r)=>{const u=q.url.startsWith('/three/')?path.join(process.env.THREE_DIR,q.url.slice(7)):q.url.startsWith('/model/')?path.join(process.env.MODEL_DIR,path.basename(q.url)):path.join(__dirname,'keeper.html');r.setHeader('content-type',u.endsWith('.js')?'text/javascript':u.endsWith('.png')?'image/png':'text/html');fs.createReadStream(u).on('error',()=>r.end()).pipe(r)}).listen(0);
const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});const pg=await b.newPage();pg.on('pageerror',e=>console.error(e));await pg.goto('http://127.0.0.1:'+srv.address().port+'/');await pg.waitForFunction('window.ready');
const d=JSON.parse(fs.readFileSync(sf));await pg.evaluate(([d,g,o])=>setup(d,g,o),[d,(gf.includes(',')||d.groups)?gf.split(',').map(g=>JSON.parse(fs.readFileSync(g))):JSON.parse(fs.readFileSync(gf)),o]);
let fr=o.stills;if(!fr){fr=[];const[a,z]=o.range||[0,d.frames.length];for(let f=a;f<z;f+=o.step||1)fr.push(f)}
const dir=fs.mkdtempSync('/tmp/keep-');let i=0;for(const f of fr){const c=(o.cuts||[]).filter(c=>f>=c.from).pop()||{};const p=o.to?{}:c;if(o.to){const k=i/Math.max(fr.length-1,1),e=k*k*(3-2*k),r=o.to.dist/o.dist,q=o.pull?(r**e-1)/(r-1):e;for(const n in o.to)p[n]=o[n]+(o.to[n]-o[n])*q}const u=await pg.evaluate(([f,o])=>draw(f,o),[f,{...o,...p}]);fs.writeFileSync(`${dir}/${String(i++).padStart(5,'0')}.jpg`,Buffer.from(u.split(',')[1],'base64'))}
await b.close();srv.close();
const font='/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',vf=[];const a0=(o.range||[0])[0];
if(o.label)vf.push(`drawtext=fontfile=${font}:text='${o.label}':x=20:y=18:fontsize=26:fontcolor=0xE9E3D9:borderw=3:bordercolor=0x14110F`);
else if(!o.stills)(d.marks||[]).forEach((m,k)=>{if(!m[1])return;const s=m[0]-a0,e=((d.marks[k+1]||[1e9])[0])-a0;if(e>0)vf.push(`drawtext=fontfile=${font}:text='${(o.names||{})[m[1]]||m[1]}':x=20:y=18:fontsize=26:fontcolor=0xE9E3D9:borderw=3:bordercolor=0x14110F:enable='gte(n,${s})*lt(n,${e})'`)});
if(out.endsWith('.mp4'))execFileSync('ffmpeg',['-y','-v','error','-framerate',String(o.fps||60),'-i',dir+'/%05d.jpg','-vf',vf.join(',')||'null','-c:v','libx264','-crf','20','-preset','fast','-pix_fmt','yuv420p','-movflags','+faststart',out]);
else execFileSync('ffmpeg',['-y','-v','error','-i',dir+'/%05d.jpg','-vf',`tile=${o.cols||4}x${Math.ceil(fr.length/(o.cols||4))}:padding=4`,'-frames:v','1','-q:v','3',out]);
fs.rmSync(dir,{recursive:true})})();
