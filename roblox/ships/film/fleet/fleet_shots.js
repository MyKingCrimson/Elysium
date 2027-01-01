// node fleet_shots.js name... : the ships of the fleet on the painted sea (fleet_scenes.js). It is film/night/shots.js with another ship under it: her size, how deep she sits, no crew of the Jaeger.
// Copy film/night/shots.js and this folder into ~/w/film and the ships (model/finish.py) into ~/w/film/fleet/, serve it on 8123.
const fs=require('fs');let src=fs.readFileSync(process.env.SHOTS||'shots.js','utf8');
const swap=(a,b)=>{if(!src.includes(a))throw Error('not found: '+a.slice(0,60));src=src.split(a).join(b)};
swap("require('./voyage_scenes.js')","require('./fleet_scenes.js')");
swap("await p.goto(","await p.route('**/jaeger.glb',async r=>r.fulfill({path:'fleet/'+s.model+'.glb'}));await p.goto(");
swap(".replace('const p=Math.atan2(f-b'","[`replaceAll`]('*49*','*HS.l*').replace('*14.2*','*HS.b*').replace(').8-2.6','').replace('o.sz,120)','o.sz,window.SHADE||120)').replace('emissive:new T.Color(.07,.012,.02)','vertexColors:true').replace('color:new T.Color(1.3,1.15,1.2)','color:new T.Color(1.25,1.25,1.25)').replace('q.material.color.setRGB(2.3,2.0,1.75)','q.material.color.setRGB(2.1,1.9,1.7)').replace('.replace','.replace').replace('const p=Math.atan2(f-b'");
swap("y=R[0];p=R[1];q=R[2]","y=R[0]*HS.k+HS.up;p=R[1]*HS.k;q=R[2]*HS.k");
swap("(x*c-z*n)/48","(x*c-z*n)/HS.l");swap("(x*n+z*c)/14;","(x*n+z*c)/HS.b;");swap("deck(a[i],a[i+2],5)","deck(a[i],a[i+2],HS.low)");
swap("window.ride=s.ride;","window.ride=s.ride;window.HS=s.hull;window.SHADE=s.shade;");
swap("await voyage({ship,...v});","await dress(ship,s);if(!window.crewWork)window.crewWork={load:async()=>{}};");
swap("'voyage.js?'+Math.random()","'dress.js?'+Math.random()");
// the water round her, from the game's own code (water.js); a picture is 1/24 of the page's time, whatever the clock of the scene does (pace)
swap("execFileSync(process.env.HOME+'/w/luau/luau',['-O2','ride.luau','-a',s.ship.x,s.ship.z,s.ship.yaw,s.ship.v,s.t,s.long||1,s.rough||1,s.rides||'Jaeger'].map(String),{cwd:process.env.HOME+'/w'}).toString().trim().split('\\n').map(l=>l.split(' ').map(Number));",
 "water.read(execFileSync(process.env.HOME+'/w/luau/luau',['--codegen','-O2','splash.luau','-a',...water.plan(s,name,s.rides||'Jaeger',Math.round(+(process.env.AT||0)*24),N),...(process.env.FLOW?['','flow'].slice(1):[])],{cwd:process.env.HOME+'/w',maxBuffer:4e9}),s,name);s.hull={...s.hull,lines:LINES[s.rides||'Jaeger']};water.sea(s,Math.round(+(process.env.AT||0)*24),name);");
swap("'dump.luau'","'dump_'+name+(process.env.AT||'')+'.luau'");swap("await p.evaluate(()=>{window.lampU","await p.evaluate(water.page);await p.evaluate(()=>{window.lampU");
// churned water beside a hull is not clear: it opens again over 34 studs. The sea is pressed down only inside her planks, so that it meets them where it stands
swap("if(r<2.1){const y1=Math.min(a[i+1],deck(a[i],a[i+2],HS.low));a[i+1]+=(y1-a[i+1])*Math.min(1,(2.1-r)/.9)}","{const E=shipG.matrixWorld.elements,dy=a[i+1]-q[1],X=x*E[0]+dy*E[1]+z*E[2],Y=x*E[8]+dy*E[9]+z*E[10],up=x*E[4]+dy*E[5]+z*E[6],Q=HS.lines,u=(-X-Q.bow)/(Q.stern-Q.bow);if(window.washAt&&u>-.08&&u<1.08&&Math.abs(Y)<30){const p=Math.min(Math.max(u,0),1)*(Q.high.length-1),e=Math.min(Math.floor(p),Q.high.length-2),L=A=>A[e]+(A[e+1]-A[e])*(p-e),b=L(Q.low)+(L(Q.high)-L(Q.low))*Math.min(Math.max((up-Q.y)/Q.up,-1),1.6),side=Q.x?Math.sign(Y)*Q.x:0,out=Y-side,d=Math.min(b-Math.abs(out),(1-Math.abs(u*2-1))*(Q.stern-Q.bow)/2);if(d>-8.5)gone[i/3]=1,a[i+1]-=3+(d>.5?Math.max(up-HS.low+2,0)/E[5]:0)}}");
swap("d0=0;for(let i=0;i<a.length;i+=3){","d0=0;if(window.skirt){{const E=shipG.matrixWorld.elements,Q=HS.lines;for(let i=0;i<a.length;i+=3){const x=a[i]-q[0],dy=a[i+1]-q[1],z=a[i+2]-q[2],X=x*E[0]+dy*E[1]+z*E[2],Y=x*E[8]+dy*E[9]+z*E[10];const o1=Math.max(Math.abs(Y)-Math.max(...Q.high)-(Q.x||0),0),o2=Math.max(-X-Q.stern,Q.bow+X,0),o3=Math.hypot(o1,o2);if(o3<46){const G=K.attrs().lit,l=G.array[i/3],w0=Math.floor(l+.0005),h=Math.min(Math.max((o3-12)/34,0),1);G.array[i/3]=w0+Math.max(l-w0,0)*h*h*(3-2*h);G.needsUpdate=true}}}skirt(q)}else window.gone=[];for(let i=0;i<a.length;i+=3){");
swap("shoot(s,T0);await gameWater(","shoot(s,T0);await washIn(s);washAt(T0);await gameWater(");
swap(".replace('const p=Math.atan2(f-b'",".replaceAll('*o.v*t','*wayOf(t,o.v)').replace('const p=Math.atan2(f-b'");swap("window.ride=s.ride;","window.ride=s.ride;window.wayOf=(t,v)=>{const R=s.ride,f=t*24,i=Math.max(0,Math.min(R.length-2,Math.floor(f)));return R[i][9]+(R[i+1][9]-R[i][9])*(f-i)};");
swap("n:40,c:6.4","n:s.n||40,c:s.c||6.4");swap("'-a',40,6.4,5,cx","'-a',s.n||40,s.c||6.4,5,cx");
// a still has files of its own, so that several can be made at once
for(const e of ['.w','.csv','.gl','.crew.json','.crew'])src=src.split("name+'"+e+"'").join("TAG+'"+e+"'");swap('const s={...S[name]};',"const s={...S[name]},TAG=name+(process.env.AT?'_'+process.env.AT:'');");swap('[s,name,T0,N]);','[s,TAG,T0,N]);');swap('async([s,name,T0,NF])','async([s,TAG,T0,NF])');
const water=require('./water.js');
// length and beam of every hull, from the game's own config
const {execFileSync:run}=require('child_process');const lu=process.env.HOME+'/w/';const hl='hulls_'+process.pid+'.luau';fs.writeFileSync(lu+hl,"local C=require('./ships/ShipConfig') local o={} for id,h in C.Hulls do table.insert(o,('%q:[%f,%f]'):format(id,h.length,h.beam)) end print('{'..table.concat(o,',')..'}')");
const li="local C=require('./ships/ShipConfig') local o={} for id in C.Hulls do local l=C.lines(id) table.insert(o,('%q:{\"x\":%f,\"bow\":%f,\"stern\":%f,\"y\":%f,\"up\":%f,\"low\":[%s],\"high\":[%s]}'):format(id,l.x,l.bow,l.stern,l.y,l.up,table.concat(l.low,','),table.concat(l.high,','))) end print('{'..table.concat(o,',')..'}')";fs.appendFileSync(lu+hl,' '+li);
const [HULLS,LINES]=run(lu+'luau/luau',[hl],{cwd:lu}).toString().trim().split('\n').map(l=>JSON.parse(l));
fs.unlinkSync(lu+hl);new Function('require','process','water','HULLS','LINES',src)(require,process,water,HULLS,LINES);
