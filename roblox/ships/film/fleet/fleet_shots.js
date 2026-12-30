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
 "water.read(execFileSync(process.env.HOME+'/w/luau/luau',['--codegen','-O2','splash.luau','-a',...water.plan(s,name,s.rides||'Jaeger',Math.round(+(process.env.AT||0)*24),N)],{cwd:process.env.HOME+'/w',maxBuffer:4e9}),s,name);s.hull={...s.hull,lines:LINES[s.rides||'Jaeger']};water.sea(s,Math.round(+(process.env.AT||0)*24),name);");
swap("'dump.luau'","'dump_'+name+'.luau'");swap("await p.evaluate(()=>{window.lampU","await p.evaluate(water.page);await p.evaluate(()=>{window.lampU");
// the sea is pressed down only inside her planks, so that it meets them where it stands
swap("if(r<2.1){const y1=Math.min(a[i+1],deck(a[i],a[i+2],HS.low));a[i+1]+=(y1-a[i+1])*Math.min(1,(2.1-r)/.9)}","{const X=x*c-z*n,Y=x*n+z*c,Q=HS.lines,u=(-X-Q.bow)/(Q.stern-Q.bow);if(u>-.01&&u<1.01){const p=Math.min(Math.max(u,0),1)*(Q.high.length-1),e=Math.min(Math.floor(p),Q.high.length-2),b=Q.high[e]+(Q.high[e+1]-Q.high[e])*(p-e),d=Math.min(b-(Q.x?Math.abs(Math.abs(Y)-Q.x):Math.abs(Y)),(1.01-Math.abs(u*2-1))*30);if(d>0)a[i+1]=Math.min(a[i+1],deck(a[i],a[i+2],HS.low)-Math.min(d,2)*.6)}}");
swap("shoot(s,T0);await gameWater(","shoot(s,T0);await washIn(s,name);washAt(T0);await gameWater(");
swap(".replace('const p=Math.atan2(f-b'",".replaceAll('*o.v*t','*wayOf(t,o.v)').replace('const p=Math.atan2(f-b'");swap("window.ride=s.ride;","window.ride=s.ride;window.wayOf=(t,v)=>{const R=s.ride,f=t*24,i=Math.max(0,Math.min(R.length-2,Math.floor(f)));return R[i][9]+(R[i+1][9]-R[i][9])*(f-i)};");
swap("n:40,c:6.4","n:s.n||40,c:s.c||6.4");swap("'-a',40,6.4,5,cx","'-a',s.n||40,s.c||6.4,5,cx");
const water=require('./water.js');
// length and beam of every hull, from the game's own config
const {execFileSync:run}=require('child_process');const lu=process.env.HOME+'/w/';const hl='hulls_'+process.pid+'.luau';fs.writeFileSync(lu+hl,"local C=require('./ships/ShipConfig') local o={} for id,h in C.Hulls do table.insert(o,('%q:[%f,%f]'):format(id,h.length,h.beam)) end print('{'..table.concat(o,',')..'}')");
const li="local C=require('./ships/ShipConfig') local o={} for id in C.Hulls do local l=C.lines(id) table.insert(o,('%q:{\"x\":%f,\"bow\":%f,\"stern\":%f,\"high\":[%s]}'):format(id,l.x,l.bow,l.stern,table.concat(l.high,','))) end print('{'..table.concat(o,',')..'}')";fs.appendFileSync(lu+hl,' '+li);
const [HULLS,LINES]=run(lu+'luau/luau',[hl],{cwd:lu}).toString().trim().split('\n').map(l=>JSON.parse(l));
fs.unlinkSync(lu+hl);new Function('require','process','water','HULLS','LINES',src)(require,process,water,HULLS,LINES);
