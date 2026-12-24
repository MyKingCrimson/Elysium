// the foam collar of the drawing tool stands up like a curtain where the sea falls away beside the hull: no foam there
{const make=window.collar;window.collar=(n,...r)=>{const c=make(n,...r),set=c.set,R=5;c.set=(...a)=>{set(...a);const g=c.m.geometry.attributes,P=g.position.array,F=g.foam.array,w=n+1;for(let i=0;i<w;i++){let lo=1e9,hi=-1e9;for(let j=0;j<R;j++){const y=P[(j*w+i)*3+1];lo=Math.min(lo,y);hi=Math.max(hi,y)}const k=Math.max(0,Math.min(1,(4.5-(hi-lo))/2.5));for(let j=0;j<R;j++)F[j*w+i]*=k}g.foam.needsUpdate=true};return c}}
// The ship's company at sea, on top of the sea thread's drawing tool: her fitted parts, lantern light, hands on deck, wounds. Runs in the page after openSea.
window.voyage=async(o)=>{const k=K,T=k.T,j=o.ship,by={};j.traverse(q=>{by[q.name]=q});
 for(const n in by)if(/^(Sail|Furled|Pennant)/.test(n))by[n].traverse(m=>{if(m.isMesh)m.material.color=new T.Color(o.cloth||'#551523')}); // the cloth's picture is undyed, ShipConfig.Cloth
 for(const n in by)if(n.startsWith('Mark'))by[n].traverse(m=>{if(m.isMesh){m.material.transparent=true;m.material.depthWrite=false;m.castShadow=false}});
 const info=await(await fetch('jaeger.json')).json();
 for(const n of ['RibBow','RibBowStock','Bolt']){const b=by[n];b.visible=false;info.ports.forEach((z,i)=>{for(const s of[-1,1]){const c=b.clone();c.visible=true;c.position.set(s*(info.portx[i]+.6),5.6,z);c.rotation.y=s>0?Math.PI:0;j.add(c)}})}
 for(const n in by)if(n.startsWith('Furled'))by[n].visible=false;
 const glow=[];const wake=(m,hex)=>{const a=new T.MeshBasicMaterial({color:hex});glow.push([m,m.material,a])};
 if(by.Lamp)by.Lamp.traverse(m=>m.isMesh&&wake(m,0xff5a30));
 by.Glow&&by.Glow.traverse(m=>{if(m.isMesh){m.material.emissive=new T.Color(1,.5,.16);m.material.emissiveMap=m.material.map;m.material.emissiveIntensity=.95}});
 const late=[];const f=(await k.glb(o.fits||'jaeger-fits.glb'));for(const q of[...f.children]){const id=q.name.replace(/^Fit_/,'').replace(/(Light|Dark|Edge)$/,'');if(!o.fit.includes(id))continue;q.traverse(m=>{if(m.isMesh&&q.name.endsWith('Light'))wake(m,id=='RedLantern'?0xff4a24:id=='SeamLantern'?0xbfeaff:0xffe3a0)});j.add(q);if(o.fitAt&&o.fitAt[id])late.push([q,o.fitAt[id]])}
 // Roblox's PointLight: falls evenly to nothing at its range. Same rule on the ship (three.js light, decay 1) and on the water (game.js, lampLight).
 const col=new T.Color(o.lampColor||'#ff8f45'),lights=o.lamps.map(p=>{const l=new T.PointLight(col,0,o.range,0);l.position.set(...p);j.add(l);return l});
 const L=window.lampU;L.lampC.value.set(col.r,col.g,col.b);L.lampR.value=o.range;
 // the hands: Siren's End people at their work (crew.js)
 const work=await crewAboard(j,o.crew||[]);window.crewWork=work;
 // repairs as in the game (ShipConfig.Planks, Boards): a dark hole, then three thick boards nailed over it
 const wood=k.fogged(new T.MeshLambertMaterial({map:by.Deck?.material?.map||null}),'float gk=texture2D(sand,vec2(vW.x+vW.z,vW.y*1.3)/9.).r;diffuseColor.rgb=vec3(.150,.082,.040)*(.62+.8*gk);');
 const dark2=k.fogged(new T.MeshLambertMaterial({color:'#14110f'})),nail=k.fogged(new T.MeshLambertMaterial({color:'#1e1a1a'}));
 const BOARDS=[[[-1.15,-.5,6.4,3.5,.02],[.05,.7,5.2,-2.5,.18],[1.2,-.2,7,1.5,0]],[[-1.2,.6,5.4,-4,0],[-.05,-.6,7.2,2,.16],[1.1,.4,4.8,5.5,.05]]];
 const holes=(o.holes||[]).map(([x,y,z,turn,at,gap,hit],i)=>{const h=new T.Group();h.position.set(x,y,z);h.rotation.y=turn;j.add(h);const sd=Math.sign(x),box=(w,H,d,m,p)=>{const q=new T.Mesh(new T.BoxGeometry(w,H,d),m);q.castShadow=q.receiveShadow=true;p.add(q);return q};
  const bs=BOARDS[(i+1)%2];return{old:bs.map((b,r)=>{const q=box(.2,1.05,2.2+(r+i)%2*1.9,dark2,h);q.position.set(0,b[0],b[1]);return q}),
   ps:bs.map(b=>{const q=box(.62,1.15,b[2],wood,h);q.position.set(sd*(.1+b[4]),b[0],b[1]);q.rotation.x=b[3]*Math.PI/180;box(.74,.26,.26,nail,q).position.set(0,.2,b[2]/2-.55);box(.74,.26,.26,nail,q).position.set(0,-.15,.6-b[2]/2);return q}),at,gap,hit,at0:[x,y,z]}});
 // a bone bolt out of the dark and the splinters it throws, for holes that come during the scene
 const hits=holes.filter(h=>h.hit!==undefined).map((h,i)=>{const pale2=k.fogged(new T.MeshLambertMaterial({color:'#8a6a48'})),pale=k.fogged(new T.MeshLambertMaterial({color:'#cfc6b4'})),sd=Math.sign(h.at0[0]),b=new T.Group();{const shaft=new T.Mesh(new T.CylinderGeometry(.13,.17,5.4,7),k.fogged(new T.MeshLambertMaterial({color:'#4a3423'})));shaft.position.y=1.2;b.add(shaft);const bone=new T.Mesh(new T.ConeGeometry(.42,2.2,6),pale);bone.position.y=-3.3;bone.rotation.x=Math.PI;b.add(bone);for(const a of[0,2.1,4.2]){const q=new T.Mesh(new T.BoxGeometry(.05,1.3,.55),k.fogged(new T.MeshLambertMaterial({color:'#2b2624',side:T.DoubleSide})));q.position.set(Math.sin(a)*.32,3.2,Math.cos(a)*.32);q.rotation.y=a;b.add(q);const w=new T.Mesh(new T.TorusGeometry(.2,.05,5,8),pale2);w.rotation.x=Math.PI/2;w.position.y=-.6-a*.12;b.add(w)}}b.rotation.z=-sd*1.42;j.add(b);
  const chips=[...Array(26)].map((_,n)=>{const r=q=>{const x=Math.sin(n*12.98+q*78.2+i*3.7)*43758.5;return x-Math.floor(x)},m=new T.Mesh(new T.BoxGeometry(.3+.35*r(1),.18,1+2.4*r(2)),pale2);j.add(m);return{m,v:[sd*(7+17*r(3)),4+13*r(4),(r(5)-.5)*20],s:r(6)*9}});const fl=new T.PointLight('#ffb070',0,34,0);fl.position.set(h.at0[0]+sd*5,h.at0[1]+2,h.at0[2]);j.add(fl);return{h,b,chips,sd,fl}});
 const fly=t=>{for(const{h,b,chips,sd,fl}of hits){const u=t-h.hit,[x,y,z]=h.at0;fl.intensity=u<0?0:9*Math.exp(-u*3.6);b.visible=u>-.45;b.position.set(x+sd*(u<0?-u*190+1.6:1.6),y+(u<0?u*-9:0),z);for(const c of chips){c.m.visible=u>0&&u<2.6;const y1=y+c.v[1]*u-20*u*u;c.m.position.set(x+c.v[0]*u*(1-.12*u),y1,z+c.v[2]*u);c.m.rotation.set(c.s*u*2,c.s*u,c.s)}}};
 const lit=t=>o.lit===true?1:o.lit===undefined?0:Math.max(0,Math.min(1,(t-o.lit)/.5));
 const v=new T.Vector3(),was=window.step2;
 window.step2=(t=0)=>{was(t);const a=lit(t),fl=a*(1+.05*Math.sin(t*9.1)+.04*Math.sin(t*23.7));
  for(const [m,off,on] of glow)m.material=a>.4?on:off;
  j.updateWorldMatrix(true,true);lights.forEach((l,i)=>{l.intensity=o.power*fl;l.getWorldPosition(v);L.lampP.value[i].set(v.x,v.y,v.z,o.power*fl/Math.PI*(o.onWater||1))});
  work(t+(o.from||0));
  for(const h of holes){h.old.forEach(p=>p.visible=t>(h.hit??-1));h.ps.forEach((p,i)=>{p.visible=t>h.at+i*(h.gap||.12)})}
  for(const [q,at] of late)q.visible=t>at;
  fly(t);if(o.each)o.each(t,by,T)};
 return by};
