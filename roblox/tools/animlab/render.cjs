// node render.cjs OUT(.mp4|.jpg) '{"files":["before.json","after.json"],"labels":["Before","After"],"w":640,"h":540,"az":70,"step":1,"slow":1,"range":[0,100],"cols":6,"stills":[..]}'
const http=require('http'),fs=require('fs'),path=require('path'),{spawn,execFileSync}=require('child_process');const {chromium}=require('playwright');
const THREE_DIR=process.env.THREE_DIR,MODELS=process.env.MODELS;const out=process.argv[2],o=JSON.parse(process.argv[3]);
(async()=>{const srv=http.createServer((q,r)=>{const u=q.url.startsWith('/three/')?path.join(THREE_DIR,q.url.slice(7)):path.join(__dirname,'view.html');r.setHeader('content-type',u.endsWith('.js')?'text/javascript':'text/html');fs.createReadStream(u).on('error',()=>r.end()).pipe(r)}).listen(0);
const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});const pg=await b.newPage();pg.on('pageerror',e=>console.error(e));await pg.goto('http://127.0.0.1:'+srv.address().port+'/');await pg.waitForFunction('window.ready');
const list=o.files.map(f=>JSON.parse(fs.readFileSync(f)));o.w=o.w||640;o.h=o.h||540;await pg.evaluate(([l,m,o])=>setup(l,m,o),[list,JSON.parse(fs.readFileSync(MODELS)),o]);
const n=Math.max(...list.map(l=>l.frames.length));let fr=o.stills;if(!fr){fr=[];const[a,z]=o.range||[0,n];for(let f=a;f<z;f+=o.step||1)fr.push(f)}
const dir=fs.mkdtempSync('/tmp/lab-');let i=0;for(const f of fr){const d=await pg.evaluate(([f,o])=>shot(f,o),[f,o]);fs.writeFileSync(`${dir}/${String(i++).padStart(5,'0')}.jpg`,Buffer.from(d.split(',')[1],'base64'))}
await b.close();srv.close();
const font='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf';const T=(t,x,y,s,e)=>`drawtext=fontfile=${font}:text='${t}':x=${x}:y=${y}:fontsize=${s}:fontcolor=0xE9E3D9:borderw=3:bordercolor=0x14110F${e||''}`;
let vf=[];(o.labels||[]).forEach((l,k)=>vf.push(T(l,k*o.w+18,16,26)));
if(o.title)vf.push(T(o.title,18,o.h-44,22));
(o.names||[]).forEach((x,k)=>vf.push(T(x,18,16,o.namesize||22,`:enable='eq(n,${k})'`)));
if(!o.stills&&!o.nomarks){const m=list[list.length-1].marks||[];const a=(o.range||[0])[0];m.forEach((x,k)=>{const s=Math.max(0,(x[0]-a)/(o.step||1)),e=((m[k+1]||[1e9])[0]-a)/(o.step||1);if(e>0)vf.push(T(x[1],`w-tw-18`,o.markrow?50:16,22,`:enable='gte(n,${s})*lt(n,${e})'`))})}
if(!o.stills&&o.holds){const a=(o.range||[0])[0];for(const x of list[0].holds||[])vf.push(T('held pause','(w-tw)/2',o.h-44,22,`:enable='between(n,${(x[0]-a)/(o.step||1)},${(x[1]-a)/(o.step||1)})'`))}
if(!o.stills&&o.parry){const a=(o.range||[0])[0];for(const x of list[0].parry||[]){const e=`:enable='between(n,${(x[0]-a)/(o.step||1)},${(x[1]-a)/(o.step||1)})'`;vf.push(`drawbox=x=0:y=0:w=iw:h=ih:color=0xE8C35A:t=8${e}`,T('parry now','(w-tw)/2',o.h-80,26,e))}}
// strip: the chain in time under the picture: a tick for every contact, gold where the parry pause lies, and a hand that runs along
if(o.strip){const L=list[0],a=(o.range||[0])[0],hit=(L.server||[]).filter(x=>x!=null),end=L.frames.length,X=f=>Math.round(24+(f-hit[0]+34)/(end-hit[0]+34)*(o.w-48)),y=o.h-26,B=(x,w,h,c)=>`drawbox=x=${x}:y=${y-h/2}:w=${Math.max(2,w)}:h=${h}:color=${c}:t=fill`;
vf.push(B(X(hit[0]-34),X(end)-X(hit[0]-34),4,'0x8D8371'));hit.forEach((h,i)=>{const p=(L.parry||[]).some(q=>q[0]-4<=h&&h<=q[1]+6);if(i&&p){vf.push(B(X(hit[i-1])+6,X(h)-X(hit[i-1])-6,14,'0xD9B45C'),T('PAUSE','(w-tw)/2',o.h-116,34,`:enable='between(n,${(hit[i-1]+8-a)/(o.step||1)},${(L.parry.find(q=>q[1]+6>=h)[0]-1-a)/(o.step||1)})'`))}});
hit.forEach(h=>vf.push(B(X(h),6,24,'0xEAE2D2')));const k=(X(end)-X(hit[0]-34))/(end-hit[0]+34);vf.push(`drawtext=fontfile=${font}:text='|':x='${X(hit[0]-34)}+(n*${o.step||1}+${a-hit[0]+34})*${k}':y=${y-17}:fontsize=30:fontcolor=0xE4573D`)}
if(out.endsWith('.mp4'))execFileSync('ffmpeg',['-y','-v','error','-framerate',String((o.fps||60)),'-i',dir+'/%05d.jpg','-vf',vf.concat(o.outfps?['fps='+o.outfps]:[]).join(',')||'null','-c:v','libx264','-crf','20','-preset','fast','-pix_fmt','yuv420p','-movflags','+faststart',out]);
else execFileSync('ffmpeg',['-y','-v','error','-i',dir+'/%05d.jpg','-vf',vf.concat([`tile=${o.cols||4}x${Math.ceil(fr.length/(o.cols||4))}:padding=4`]).join(','),'-frames:v','1','-q:v','3',out]);
fs.rmSync(dir,{recursive:true})})();
