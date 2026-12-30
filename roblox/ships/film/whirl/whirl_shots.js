// node whirl_shots.js name... : a ship in the great whirlpool. The water is the sea thread's own (dump.luau, strokes.luau), the ship's path the game's own rules (ride.luau).
// Copy this folder into ~/w/film (ride.luau and strokes.luau into ~/w), serve ~/w/film on 8123. N=<frames> writes 24 a second into f_<name>/.
const fs=require('fs');const {execFileSync}=require('child_process');const {chromium}=require('playwright');const S=require('./whirl_scenes.js');
const HOME=process.env.HOME,WD=HOME+'/w',LU=WD+'/luau/luau',W=+(process.env.W||1200),H=+(process.env.H||675),N=+(process.env.N||0),o={cwd:WD,maxBuffer:4e9};
const BAKE='/home/user/Elysium/roblox/ships/film/night/bake.py';const MID=[9770,2260];
const track=a=>execFileSync(LU,['-O2',a[0]=='pair'?'whirl_pair.luau':'whirl_ride.luau','-a',...(a[0]=='pair'?a.slice(1):a)].map(String),o).toString().trim().split('\n').map(l=>{const v=l.split(' ');return v.slice(0,12).map(Number).concat(v[12])});
(async()=>{const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']});
const game=fs.readFileSync('game.js','utf8').replace("uniform vec2 gridC;uniform float ring;'","uniform vec2 gridC;uniform float ring;'");
for(const name of process.argv.slice(2)){const s=S[name],T0=+(process.env.AT||s.at||0),nf=N||1;
const ships=s.ships.map(q=>({...q,trk:track(q.ride)}));const f0=Math.round(T0*24),pose=(q,i)=>q.trk[Math.min(q.trk.length-1,f0+i+Math.round((q.late||0)*24))];
const sunA=s.az*Math.PI/180,sunE=s.el*Math.PI/180,sun=[Math.cos(sunA)*Math.cos(sunE),Math.sin(sunE),Math.sin(sunA)*Math.cos(sunE)];
const cam=[];let sy=null,tl=null; // eye and aim of every frame
for(let i=0;i<nf;i++){const p=pose(ships[0],i);let e,a;if(s.wheel){const [up,back,pitch]=s.wheel,c=Math.cos(p[4]),n=Math.sin(p[4]);const y=p[2];sy=sy===null?y:sy+(y-sy)*.12;const R=Math.hypot(p[1]-MID[0],p[3]-MID[1]),kk=Math.max(0,Math.min(1,(1500-R)/500));tl=tl===null?(p[5]||0):tl+(Math.max(-.35,Math.min(.35,p[5]||0))-tl)*.064;const ln=(tl-.1)*kk;e=[p[1]+n*back,sy+up-back*Math.tan(ln),p[3]+c*back];const P=pitch+ln;a=[e[0]-n*100,e[1]+Math.tan(P)*100,e[2]-c*100]}
 else if(s.both){const q=pose(ships[1],i),[out,up,side,ay]=s.both,m=[(p[1]+q[1])/2,(p[2]+q[2])/2,(p[3]+q[3])/2],r=Math.hypot(m[0]-MID[0],m[2]-MID[1]),ux=(m[0]-MID[0])/r,uz=(m[2]-MID[1])/r;e=[m[0]+ux*out-uz*side,m[1]+up,m[2]+uz*out+ux*side];a=[m[0],m[1]+ay,m[2]]}
 else if(s.post){const [t,out,up,side]=s.post,q=ships[0].trk[Math.round(t*24)],r=Math.hypot(q[1]-MID[0],q[3]-MID[1]),ux=(q[1]-MID[0])/r,uz=(q[3]-MID[1])/r;e=[q[1]+ux*out-uz*side,q[2]+up,q[3]+uz*out+ux*side];a=[p[1],Math.max(p[2],q[2]-45)+18,p[3]]} // stands still where she goes over
 else if(s.beside){const [out,up,fwd,ay,af]=s.beside,c=Math.cos(p[4]),n=Math.sin(p[4]);e=[p[1]-n*fwd+c*out,p[2]+up,p[3]-c*fwd-n*out];a=[p[1]-n*(af||0),p[2]+ay,p[3]-c*(af||0)]}
 else{e=[MID[0]+s.eye[0],s.eye[1],MID[1]+s.eye[2]];a=[MID[0]+s.aim[0],s.aim[1],MID[1]+s.aim[2]]}cam.push([e,a])}
const p=await b.newPage();p.on('pageerror',e=>console.log('ERR',e.message));p.on('console',m=>{if(m.type()=='error')console.log(m.text().slice(0,500))});
await p.exposeFunction('bakeCrew',j=>{fs.writeFileSync(name+'.crew.json',j);execFileSync('python3',[BAKE,name+'.crew.json',name+'.crew']);return fs.readFileSync(name+'.crew').toString('base64')});
await p.exposeFunction('water',i=>{const [e]=cam[i],q=pose(ships[0],i),k=pose(ships[s.wake||0],i),c=s.near?[(e[0]+q[1])/2,(e[2]+q[3])/2]:[e[0]*.5+q[1]*.5,e[2]*.5+q[3]*.5],t=100+T0+i/24;
 fs.writeFileSync(name+'.w',execFileSync(LU,['--codegen','-O2','dump.luau','-a',s.n||64,s.c||6.4,5,...(s.mid||c),t,1/24,1,0,.5,1,0,k[1],k[3],k[4],k[14]||0,...e,s.hour,...sun,0,0,s.grey||0,''].map(String),o));
 fs.writeFileSync(name+'.st',execFileSync(LU,['--codegen','-O2','strokes.luau','-a',t,...e].map(String),o));return 1});
await p.exposeFunction('wrecks',i=>execFileSync(LU,['wrecks.luau','-a',String(100+T0+i/24)],o).toString().trim().split('\n').map(l=>l.split(' ').map(Number)));
fs.writeFileSync(name+'.csv',execFileSync(LU,['fartiles.luau','-a',MID[0]+(s.mid?0:0),MID[1],100+T0,...cam[0][0],s.hour,...sun,s.grey||0,0].map(String),o));
await p.goto(`http://localhost:8123/index.html?w=${W}&h=${H}`);await p.waitForFunction('window.ready');
for(const f of ['round2.js','crew.js','dress.js?'+Math.random()])await p.addScriptTag({url:f});await p.addScriptTag({content:game});await p.addScriptTag({url:'whirl_page.js?'+Math.random()});
const shots=ships.map(q=>({file:q.file,hull:q.hull,scale:q.scale,dress:q.dress,sails:q.sails,poses:Array.from({length:nf},(_,i)=>pose(q,i))}));
const res=await p.evaluate(([s,name,shots,cam,nf,T0])=>whirl(s,name,shots,cam,nf,T0),[s,name,shots,cam,nf,T0]);
const D='f_'+name;if(N){fs.rmSync(D,{recursive:true,force:true});fs.mkdirSync(D)}
for(let i=0;i<nf;i++){const u=await p.evaluate(i=>frame(i),i);fs.writeFileSync(N?D+'/'+String(i).padStart(4,'0')+'.jpg':'v_'+name+'.jpg',Buffer.from(u.split(',')[1],'base64'))}
fs.writeFileSync(name+'.trk.json',JSON.stringify(shots.map(q=>q.poses)));await p.close();console.log(name)}
await b.close()})()
