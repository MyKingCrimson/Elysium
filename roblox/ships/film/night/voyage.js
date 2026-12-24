// the foam collar of the drawing tool stands up like a curtain where the sea falls away beside the hull: no foam there
{const make=window.collar;window.collar=(n,...r)=>{const c=make(n,...r),set=c.set,R=5;c.set=(...a)=>{set(...a);const g=c.m.geometry.attributes,P=g.position.array,F=g.foam.array,w=n+1;for(let i=0;i<w;i++){let lo=1e9,hi=-1e9;for(let j=0;j<R;j++){const y=P[(j*w+i)*3+1];lo=Math.min(lo,y);hi=Math.max(hi,y)}const k=Math.max(0,Math.min(1,(9-(hi-lo))/4));for(let j=0;j<R;j++)F[j*w+i]*=k}g.foam.needsUpdate=true};return c}}
// The ship's company at sea, on top of the sea thread's drawing tool: her fitted parts, lantern light, hands on deck, wounds. Runs in the page after openSea.
window.voyage=async(o)=>{const k=K,T=k.T,j=o.ship,by={};j.traverse(q=>{by[q.name]=q});
 const info=await(await fetch('jaeger.json')).json();
 for(const n of ['RibBow','RibBowStock','Bolt']){const b=by[n];b.visible=false;info.ports.forEach((z,i)=>{for(const s of[-1,1]){const c=b.clone();c.visible=true;c.position.set(s*(info.portx[i]+.6),5.6,z);c.rotation.y=s>0?Math.PI:0;j.add(c)}})}
 for(const n in by)if(n.startsWith('Furled'))by[n].visible=false;
 const glow=[];const wake=(m,hex)=>{const a=new T.MeshBasicMaterial({color:hex});glow.push([m,m.material,a])};
 if(by.Lamp)by.Lamp.traverse(m=>m.isMesh&&wake(m,0xff5a30));
 by.Glow&&by.Glow.traverse(m=>{if(m.isMesh){m.material.emissive=new T.Color(1,.5,.16);m.material.emissiveMap=m.material.map;m.material.emissiveIntensity=.95}});
 const late=[];const f=(await k.glb(o.fits||'jaeger-fits.glb'));for(const q of[...f.children]){const id=q.name.replace(/^Fit_/,'').replace(/(Light|Dark)$/,'');if(!o.fit.includes(id))continue;q.traverse(m=>{if(m.isMesh&&q.name.endsWith('Light'))wake(m,id=='RedLantern'?0xff4a24:id=='SeamLantern'?0xbfeaff:0xffe3a0)});j.add(q);if(o.fitAt&&o.fitAt[id])late.push([q,o.fitAt[id]])}
 // Roblox's PointLight: falls evenly to nothing at its range. Same rule on the ship (three.js light, decay 1) and on the water (game.js, lampLight).
 const col=new T.Color(o.lampColor||'#ff5434'),lights=o.lamps.map(p=>{const l=new T.PointLight(col,0,o.range,0);l.position.set(...p);j.add(l);return l});
 const L=window.lampU;L.lampC.value.set(col.r,col.g,col.b);L.lampR.value=o.range;
 // the hands: plain figures, as in the game (ShipCrew)
 const lam=c=>k.fogged(new T.MeshLambertMaterial({color:c}));const dark=lam('#242127'),skin=lam('#a87c60'),coats=['#a39a8c','#8d8a84','#9a6a5e','#978e7e','#5f6f78'].map(lam);
 const hands=o.hands.map(([x,y,z,yaw,job],i)=>{const g=new T.Group(),c=job=='officer'?lam('#5b2f33'):coats[i%5],b=(w,h,d,x,y,z,m,p=g)=>{const q=new T.Mesh(new T.BoxGeometry(w,h,d),m);q.position.set(x,y,z);q.castShadow=q.receiveShadow=true;p.add(q);return q};
  for(const s of[-1,1])b(.92,2,.95,s*.5,1,0,dark);const up=new T.Group();up.position.y=2;g.add(up);b(2,1.95,1.05,0,.95,0,c,up);b(2.12,1.3,1.2,0,-.25,.05,c,up);b(1.15,1.15,1.15,0,2.55,-.05,skin,up);b(1.35,.95,1.35,0,2.95,.12,c,up);b(2.05,.2,1.1,0,.2,0,dark,up);
  const arms=[-1,1].map(s=>{const a=new T.Group();a.position.set(s*1.46,1.75,0);b(.86,1.9,.9,0,-.85,0,c,a);b(.8,.35,.84,0,-1.9,0,skin,a);up.add(a);return a});
  if(job=='mend'){const h=b(.22,1.9,.22,0,-2.3,-.75,lam('#6a4a30'),arms[1]);h.rotation.x=Math.PI/2;b(.7,.7,1.1,0,-2.3,-1.7,lam('#4a4d55'),arms[1])}
  if(job=='carry'){const p=b(9,.45,1.3,0,3.75,0,lam('#8a6a4a'),up);p.rotation.y=Math.PI/2}
  g.position.set(x,y,z);g.rotation.y=yaw;j.add(g);return{g,up,arms,job,y,x,z,ph:i*1.7}});
 // repairs as in the game (ShipConfig.Planks, ShipCrew mending): a dark hole, then three pale boards over it
 const wood=k.fogged(new T.MeshLambertMaterial({map:by.Deck?.material?.map||null,color:'#a79f94'}),'float gk=texture2D(sand,vec2(vW.x+vW.z,vW.y*1.3)/9.).r;diffuseColor.rgb=vec3(.95,.74,.50)*(.70+.5*gk);');
 const dark2=k.fogged(new T.MeshLambertMaterial({color:'#14110f'}));
 const holes=(o.holes||[]).map(([x,y,z,turn,at],i)=>{const h=new T.Group();h.position.set(x,y,z);h.rotation.y=turn;j.add(h);
  const row=(r,isNew)=>{const m=((i+1+r)%2+2)%2,p=new T.Mesh(new T.BoxGeometry(isNew?.4:.2,1.05,isNew?5.8+m*1.2:2.2+m*1.9),isNew?wood:dark2);p.position.set(isNew?Math.sign(x)*.06:Math.sign(x)*.1,r*1.12,(m-.5)*.8);p.rotation.x=isNew?r*.05:0;p.receiveShadow=true;h.add(p);return p};
  return{old:[-1,0,1].map(r=>row(r,0)),ps:[-1,0,1].map(r=>row(r,1)),at}});
 const lit=t=>o.lit===true?1:o.lit===undefined?0:Math.max(0,Math.min(1,(t-o.lit)/.5));
 const v=new T.Vector3(),was=window.step2;
 window.step2=(t=0)=>{was(t);const a=lit(t),fl=a*(1+.05*Math.sin(t*9.1)+.04*Math.sin(t*23.7));
  for(const [m,off,on] of glow)m.material=a>.4?on:off;
  j.updateWorldMatrix(true,true);lights.forEach((l,i)=>{l.intensity=o.power*fl;l.getWorldPosition(v);L.lampP.value[i].set(v.x,v.y,v.z,o.power*fl/Math.PI*(o.onWater||1))});
  for(const h of hands){const s=Math.sin(t*1.3+h.ph);h.up.rotation.x=.03*s;h.arms.forEach((q,i)=>{q.rotation.x=.12+.04*s});
   if(h.job=='mend'){const c=((t*1.15+h.ph)%1),d=c<.62?c/.62:1-(c-.62)/.38;h.up.rotation.x=-.45;h.arms[1].rotation.x=.9+1.35*d;h.arms[0].rotation.x=1.05}
   else if(h.job=='rail')h.arms.forEach(q=>q.rotation.x=.95);else if(h.job=='helm')h.arms.forEach((q,i)=>q.rotation.x=1.3+.08*Math.sin(t*.9)*(i?1:-1));
   else if(h.job=='carry'){h.arms.forEach(q=>q.rotation.x=2.85);const u=((t+h.ph)/9)%1;h.g.position.z=h.z-26*u;h.g.position.y=h.y+Math.abs(Math.sin(t*5.5))*.18}}
  for(const h of holes)h.ps.forEach((p,i)=>{p.visible=t>h.at+i*.12});
  for(const [q,at] of late)q.visible=t>at;
  if(o.each)o.each(t,by,T)};
 return by};
