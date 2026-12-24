// node shots.js name... : pictures and films of the ship's company, drawn with the sea thread's tool (project files sea/viewer, unpacked in ~/w).
// Copy this folder's files and jaeger.glb, jaeger.json, jaeger-fits.glb into ~/w/film, serve it on 8123. N=<frames> writes 24 a second into f_<name>/.
const fs=require('fs');const {execFileSync}=require('child_process');const {chromium}=require('playwright');const S=require('./voyage_scenes.js');
const W=+(process.env.W||1280),H=+(process.env.H||720),N=+(process.env.N||0);
(async()=>{const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']});
const game=fs.readFileSync('game.js','utf8').replace("uniform vec2 gridC;uniform float ring;'","uniform vec2 gridC;uniform float ring;uniform vec4 lampP[2];uniform vec3 lampC;uniform float lampR;vec3 lampLight(vec3 p,vec3 n){vec3 s=vec3(0.);for(int i=0;i<2;i++){vec3 d=lampP[i].xyz-p;float D=length(d);float a=max(1.-D/lampR,0.);s+=lampC*lampP[i].w*a*max(dot(n,d/D)*.7+.3,0.);}return s;}'")
 .replace('vec3 rel=vW-cameraPosition;','li+=lampLight(vW,n);vec3 rel=vW-cameraPosition;').replace('const U={...k.U,','const U={...k.U,...window.lampU,');
for(const name of process.argv.slice(2)){const s=S[name];const p=await b.newPage();p.on('pageerror',e=>console.log('ERR',e.message));p.on('console',m=>{if(m.type()=='error')console.log(m.text().slice(0,500))});
await p.goto(`http://localhost:8123/index.html?w=${W}&h=${H}`);await p.waitForFunction('window.ready');for(const f of['round2.js','crew.js?'+Math.random(),'voyage.js?'+Math.random(),'strand.js','beachview.js','sea.js'])await p.addScriptTag({url:f});await p.addScriptTag({content:game});
const a=s.az*Math.PI/180,e=s.el*Math.PI/180,sun=[Math.cos(a)*Math.cos(e),Math.sin(e),Math.sin(a)*Math.cos(e)];const q=s.ship,c=Math.cos(q.yaw),n=Math.sin(q.yaw),[B,,Sd]=s.helm,T0=+(process.env.AT||0);
const eye=[q.x-c*B-n*Sd,30,q.z+n*B-c*Sd],drift=[c*q.v/24,-n*q.v/24],L=process.env.HOME+'/w/luau/luau',o={cwd:process.env.HOME+'/w',maxBuffer:4e9};
// AT=<seconds>: one still from the middle of the scene
const now=[q.x+c*q.v*T0,q.z-n*q.v*T0];const cx=s.cx??q.x,cz=s.cz??q.z;
const args=['--codegen','-O2','dump.luau','-a',40,6.4,5,cx,cz,s.t+T0,1/24,N||1,0,s.rough||1,1,0,now[0],now[1],Math.PI*1.5+q.yaw,q.v,...eye,s.hour,...sun,...drift,s.grey||0].map(String);
fs.writeFileSync(name+'.w',execFileSync(L,args,o));fs.writeFileSync(name+'.csv',execFileSync(L,['fartiles.luau','-a',cx,cz,s.t,...eye,s.hour,...sun,s.grey||0,0].map(String),o));
await p.evaluate(()=>{window.lampU={lampP:{value:[new K.T.Vector4(),new K.T.Vector4()]},lampC:{value:new K.T.Vector3()},lampR:{value:60}};let sm=null;
 window.shoot=(s,t)=>{const at=K.attrs().position,a=at.array,q=shipPose,y=s.ship.yaw,c=Math.cos(y),n=Math.sin(y),d0=0;for(let i=0;i<a.length;i+=3){const x=a[i]-q[0],z=a[i+2]-q[2],l=(x*c-z*n)/48,w=(x*n+z*c)/14;if(l*l*l*l+w*w<1.1)a[i+1]=Math.min(a[i+1],deck(a[i],a[i+2],5))}at.needsUpdate=true;
  let u=Math.max(0,Math.min(1,t/s.long));u=u*u*(3-2*u);const m=(p,r)=>p+(r-p)*u,h=s.helm.map((v,i)=>m(v,(s.helm2||s.helm)[i])),A=s.at||[60,0],A2=s.at2||A,ah=m(A[0],A2[0]),sd=m(A[1],A2[1]);const [B,U,S,Lk]=h;
  const w=s.stick?q[1]:q[1]*.8+q[4]*.2;sm=sm===null?w:sm+(w-sm)*(s.stick||.10);const ex=q[0]-c*B-n*S,ez=q[2]+n*B-c*S;let hi=-1e9;for(let i=0;i<a.length;i+=3)if(Math.hypot(a[i]-ex,a[i+2]-ez)<14)hi=Math.max(hi,a[i+1]);
  view(ex,Math.max(sm+U,hi+5),ez,q[0]+c*ah-n*sd,sm+Lk,q[2]-n*ah-c*sd,s.fov)}});
const r=await p.evaluate(async([s,name,T0])=>{const k=K;k.U.storm.value=s.storm||0;k.U.cloudK.value=0;const g0=k.glb;let ship;k.glb=async u=>{const r=await g0(u);if(u=='jaeger.glb')ship=r;return r};
 await openSea({sky:s.sky,az:s.az,el:s.el,cx:s.cx??s.ship.x,cz:s.cz??s.ship.z,sx:s.ship.x,sz:s.ship.z,yaw:s.ship.yaw,v:s.ship.v,n:40,c:6.4,low:-900,deep:'#0c1626',...s.o});
 if(s.hemi)k.hemi.intensity=s.hemi;k.sunL.color.set(s.sunCol||'#ffe2b8');const v={...s.voyage};if(v.each)v.each=eval(v.each);await voyage({ship,...v});
 await k.setWater(name+'.w');k.showWater(0);step2(T0);await gameWater({far:name+'.csv',grid:[Math.round((s.cx??s.ship.x)/51.2)*51.2,Math.round((s.cz??s.ship.z)/51.2)*51.2],...s.g});if(s.extra)eval(s.extra);step2(T0);shoot(s,T0);k.U.cloudK.value=0;return k.shot(.95)},[s,name,T0]);
if(N){const D='f_'+name;fs.rmSync(D,{recursive:true,force:true});fs.mkdirSync(D);for(let i=0;i<N;i++){const u=await p.evaluate(([i,s])=>{K.showWater(i);step2(i/24);shoot(s,i/24);return K.shot(.93)},[i,s]);fs.writeFileSync(D+'/'+String(i).padStart(4,'0')+'.jpg',Buffer.from(u.split(',')[1],'base64'))}}
else fs.writeFileSync('v_'+name+(T0?'_'+T0:'')+'.jpg',Buffer.from(r.split(',')[1],'base64'));await p.close()}await b.close()})()
