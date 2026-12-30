// THREE_DIR=... node film.cjs OUT(.mp4|.jpg) '{"files":["before.json","after.json"],"names":["Before","After"],"w":640,"h":640,"az":35,"stills":[..],"cols":4,"range":[0,100],"step":2,"fps":30}' (az 0 = from behind; "wear":[...] = dressed bodies from dress.py; "azs":[...] = one camera a panel; "dyes":[{kind:colour}] = one dye a panel)
const http=require('http'),fs=require('fs'),path=require('path'),{execFileSync}=require('child_process');const {chromium}=require('playwright');
const [,,out,js]=process.argv,o={w:640,h:640,step:2,fps:30,...JSON.parse(js)};
(async()=>{const srv=http.createServer((q,r)=>{const u=q.url.startsWith('/three/')?path.join(process.env.THREE_DIR,q.url.slice(7)):path.join(__dirname,'cloth.html');r.setHeader('content-type',u.endsWith('.js')?'text/javascript':'text/html');fs.createReadStream(u).on('error',()=>r.end()).pipe(r)}).listen(0);
const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']}),pg=await b.newPage();pg.on('pageerror',e=>console.error(e));await pg.goto('http://127.0.0.1:'+srv.address().port+'/');await pg.waitForFunction('window.ready');
const list=o.files.map((f,i)=>({...JSON.parse(fs.readFileSync(f)),wear:o.wear&&o.wear[i]?JSON.parse(fs.readFileSync(o.wear[i])):null}));await pg.evaluate(([l,o])=>setup(l,o),[list,o]);
let fr=o.stills;if(!fr){fr=[];const[a,z]=o.range||[0,list[0].frames.length];for(let f=a;f<z;f+=o.step)fr.push(f)}
const dir=fs.mkdtempSync('/tmp/cloth-');let i=0;for(const f of fr)fs.writeFileSync(`${dir}/${String(i++).padStart(5,'0')}.jpg`,Buffer.from((await pg.evaluate(([f,o])=>draw(f,o),[f,o])).split(',')[1],'base64'));
await b.close();srv.close();
const font='/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',txt=(t,x,y,en)=>`drawtext=fontfile=${font}:text='${t}':x=${x}:y=${y}:fontsize=26:fontcolor=0xE9E3D9:borderw=3:bordercolor=0x14110F${en?`:enable='${en}'`:''}`;
const vf=(o.names||[]).map((n,k)=>txt(n,k*o.w+20,18));
if(out.endsWith('.mp4')){const a0=(o.range||[0])[0];(list[0].marks||[]).forEach((m,k)=>{const s=Math.ceil((m[0]-a0)/o.step),e=Math.ceil(((list[0].marks[k+1]||[1e9])[0]-a0)/o.step);if(m[1]&&e>0)vf.push(txt(m[1],20,o.h-50,`gte(n,${s})*lt(n,${e})`))});
 execFileSync('ffmpeg',['-y','-v','error','-framerate',''+o.fps,'-i',dir+'/%05d.jpg','-vf',vf.join(',')||'null','-c:v','libx264','-crf','20','-preset','fast','-pix_fmt','yuv420p','-movflags','+faststart',out])}
else execFileSync('ffmpeg',['-y','-v','error','-i',dir+'/%05d.jpg','-vf',[...vf,`tile=${o.cols||4}x${Math.ceil(fr.length/(o.cols||4))}:padding=4`].join(','),'-frames:v','1','-q:v','3',out]);
fs.rmSync(dir,{recursive:true})})();
