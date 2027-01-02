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
swap("'voyage.js?'+Math.random()","'dress.js?'+Math.random(),'player.js?'+Math.random()");swap("if(s.extra)eval(s.extra);","if(s.player){window.theShip=ship;await playerIn(s,s.player);const was=window.step2;window.step2=t=>{was(t);playerAt(t||0)}}if(s.extra)eval(s.extra);");
// the water she throws up, from the game's own code (water.js)
swap("'ride.luau'","'splash.luau'");swap("{cwd:process.env.HOME+'/w'}).toString().trim().split('\\n').map(l=>l.split(' ').map(Number));","{cwd:process.env.HOME+'/w',maxBuffer:4e9}).toString();s.ride=water.read(s.ride,s);{const h=HULLS[s.rides||'Jaeger'];s.length=h[0];water.sea(s,+(process.env.AT||0),h,name)}");
swap("'dump.luau'","'dump_'+name+'.luau'");swap("await p.evaluate(()=>{window.lampU","await p.evaluate(water.page);await p.evaluate(()=>{window.lampU");
swap("s.long||1,s.rough||1,s.rides||'Jaeger'","s.long||1,s.rough||1,s.rides||'Jaeger',3,...s.helm.slice(0,3),(s.dress?.row||s.dress?.bank)?.sail||0,(s.dress?.row||s.dress?.bank)?.at||0");
swap(".replace('const p=Math.atan2(f-b'",".replaceAll('*o.v*t','*wayOf(t,o.v)').replace('const p=Math.atan2(f-b'");swap("window.ride=s.ride;","window.ride=s.ride;window.wayOf=(t,v)=>{const R=s.ride,f=t*24,i=Math.max(0,Math.min(R.length-2,Math.floor(f)));return R[i][9]+(R[i+1][9]-R[i][9])*(f-i)};");
swap("n:40,c:6.4","n:s.n||40,c:s.c||6.4");swap("'-a',40,6.4,5,cx","'-a',s.n||40,s.c||6.4,5,cx");
const water=require('./water.js');
// length and beam of every hull, from the game's own config
const {execFileSync:run}=require('child_process');const lu=process.env.HOME+'/w/';const hl='hulls_'+process.pid+'.luau';fs.writeFileSync(lu+hl,"local C=require('./ships/ShipConfig') local o={} for id,h in C.Hulls do table.insert(o,('%q:[%f,%f]'):format(id,h.length,h.beam)) end print('{'..table.concat(o,',')..'}')");
const [HULLS]=run(lu+'luau/luau',[hl],{cwd:lu}).toString().trim().split('\n').map(l=>JSON.parse(l));
fs.unlinkSync(lu+hl);new Function('require','process','water','HULLS',src)(require,process,water,HULLS);
