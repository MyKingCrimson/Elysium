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
swap("n:40,c:6.4","n:s.n||40,c:s.c||6.4");swap("'-a',40,6.4,5,cx","'-a',s.n||40,s.c||6.4,5,cx");
new Function('require','process',src)(require,process);
