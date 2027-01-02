// What stands on a ship of the fleet besides her model: lit lamps, cold light in ghostwood, people for scale, vapour under a hull that never touches the sea.
window.dress=async(j,s)=>{const k=K,T=k.T,by={};j.traverse(q=>{by[q.name]=q});const o=s.dress||{};if(s.hemiCol)k.hemi.color.set(s.hemiCol);
 const mat=(n,f)=>j.traverse(m=>{if(m.isMesh&&(m.material.name===n||m.name.startsWith(n)||m.parent?.name.startsWith(n)))f(m)});
 mat('Lamp',m=>{m.material=new T.MeshBasicMaterial({color:o.lamp||'#ff5a30'})});mat('Glow',m=>{m.material=new T.MeshBasicMaterial({color:o.window||'#e89a4c'})});
 mat('Panes',m=>{m.material=new T.MeshBasicMaterial({color:o.pane||'#9fc4cc',transparent:true,opacity:.62,side:T.DoubleSide,depthWrite:false})});
 for(const [n,c] of Object.entries(o.tone||{}))mat(n,m=>{m.material.color.setRGB(...c)});
 mat('Sail',m=>{m.receiveShadow=false});
 // what hides the bow or the horizon from the wheel is see-through, by the rule of ShipView.clear
 if(o.clear){const [up,back,bow,deck]=o.clear,inv=j.matrixWorld.clone().invert();j.traverse(m=>{const n=/^(Sail|Mast|Bell|NearArm)/.exec(m.name)||/^(Sail|Mast|Bell|NearArm)/.exec(m.parent?.name||'');if(!m.isMesh||!n)return;
  const b=new T.Box3().setFromObject(m,true).applyMatrix4(inv),c=b.getCenter(new T.Vector3()),q=Math.min(1,Math.max(0,(back-c.z)/(back-bow)));if(c.z<back&&b.min.y<up+5&&b.max.y>up+(deck-up)*q){m.material=m.material.clone();m.material.transparent=true;m.material.opacity=n[1]=="Sail"?.22:n[1]=="NearArm"?.28:.4;m.material.depthWrite=false;m.renderOrder=5}})}
 if(o.sails)mat('Sail',m=>{m.material.color.setRGB(...o.sails)});
 mat('Seam',m=>{m.material=new T.MeshBasicMaterial({color:o.seam||'#a9dcea'});m.castShadow=false});
 if(o.vapour){const c=document.createElement('canvas');c.width=c.height=128;const x=c.getContext('2d'),g=x.createRadialGradient(64,64,0,64,64,64);g.addColorStop(0,'rgba(255,255,255,.55)');g.addColorStop(.5,'rgba(255,255,255,.2)');g.addColorStop(1,'rgba(255,255,255,0)');x.fillStyle=g;x.fillRect(0,0,128,128);const tx=new T.CanvasTexture(c);
  const r=(n,q)=>{const v=Math.sin(n*12.98+q*78.2)*43758.5;return v-Math.floor(v)};for(let i=0;i<120;i++){const z=-150+310*r(i,1),w=(1-Math.pow(Math.abs(z)/170,2))*16,m=new T.Sprite(new T.SpriteMaterial({map:tx,color:o.vapour,transparent:true,opacity:.13+.12*r(i,2),depthWrite:false}));m.scale.set(30+30*r(i,3),3+2.5*r(i,4),1);m.position.set((r(i,5)-.5)*2.3*w,2.2+1.2*r(i,6),z);j.add(m)}}
 if(o.beside){const b=o.beside,q=(await k.glb(b.file)).clone(true);q.traverse(m=>{if(!m.isMesh)return;const n=m.name+' '+(m.parent?.name||''),c=/Sail|Pennant/.test(n)?new T.MeshLambertMaterial({map:m.material.map,side:T.DoubleSide,color:new T.Color(...(b.sails||[.42,.16,.2]))}):null;if(c)m.material=k.fogged(c);else if(/Lamp|Glow/.test(n))m.material=new T.MeshBasicMaterial({color:/Lamp/.test(n)?'#ff5a30':'#e89a4c'});m.castShadow=true});q.rotation.set(0,b.yaw||0,0);q.position.set(...b.at);j.add(q)}
 if(o.wave){const w=o.wave,c=document.createElement('canvas');c.width=c.height=128;const x=c.getContext('2d');const r=(n,q)=>{const v=Math.sin(n*12.98+q*78.2)*43758.5;return v-Math.floor(v)};
  for(let i=0;i<150;i++){const a=r(i,1)*6.283,d=Math.sqrt(r(i,2))*52,R=3+9*r(i,3)*(1-d/60);x.fillStyle='rgba(255,255,255,'+(.35+.5*r(i,4))*(1-d/70)+')';x.beginPath();x.arc(64+Math.cos(a)*d,64+Math.sin(a)*d,R,0,7);x.fill()}const tx=new T.CanvasTexture(c);
  // white water thrown up where the stem cuts in, falling away along both sides
  for(let i=0;i<w.n;i++){const u=Math.pow(r(i,7),1.5),sd=i%2?1:-1,h=w.h*Math.pow(1-u,1.6),m=new T.Sprite(new T.SpriteMaterial({map:tx,color:w.color,transparent:true,opacity:(.75-.45*u)*(.6+.4*r(i,8)),depthWrite:false}));m.material.rotation=r(i,9)*6;const z=w.z0+(w.z1-w.z0)*u,q=w.s*(.35+.6*r(i,3))*(1-.5*u);m.scale.set(q,q*.7,1);m.position.set(sd*(w.b*Math.pow(u,.55)+3+w.s*.25*r(i,5)),w.y+h*r(i,6),z);j.add(m)}}
 if(o.mist){const c=document.createElement('canvas');c.width=c.height=128;const x=c.getContext('2d'),g=x.createRadialGradient(64,64,0,64,64,64);g.addColorStop(0,'rgba(255,255,255,.5)');g.addColorStop(.5,'rgba(255,255,255,.18)');g.addColorStop(1,'rgba(255,255,255,0)');x.fillStyle=g;x.fillRect(0,0,128,128);const tx=new T.CanvasTexture(c),r=(n,q)=>{const v=Math.sin(n*12.98+q*78.2)*43758.5;return v-Math.floor(v)};
  for(let i=0;i<o.mist.n;i++){const a=r(i,1)*6.283,m=new T.Sprite(new T.SpriteMaterial({map:tx,color:o.mist.color,transparent:true,opacity:o.mist.a*(.6+.6*r(i,2)),depthWrite:false}));m.scale.set(120+110*r(i,3),26+26*r(i,4),1);m.position.set(Math.cos(a)*o.mist.b*(1+.5*r(i,5)),(o.mist.y||0)+4+10*r(i,6),Math.sin(a)*o.mist.l*(1+.2*r(i,5)));j.add(m)}}
 // parts her owner has had fitted (ShipView.fit)
 // parts a yard and a hunt have added (ShipView.fit): hers, and those of the ships around her
 const fitOn=async(g,model,ids)=>{for(const f of ['fleet/'+model+'-fits.glb','pp/'+model+'-parts.glb',...(ids.some(i=>/^Work_/.test(i))?['pp/'+model+'-works.glb']:[])]){let q;try{q=(await k.glb(f)).clone(true)}catch(e){continue}for(const m of [...q.children].filter(m=>ids.includes(m.name.replace(/^Fit_/,'').replace(/(Light|Dark|Edge|Glow)$/,'')))){m.traverse(e=>{if(!e.isMesh)return;e.castShadow=true;e.material=/(Light|Glow)$/.test(m.name)?new T.MeshBasicMaterial({color:/Work_/.test(m.name)?'#ff9a48':o.fitLight||'#ff5a30'}):k.fogged(new T.MeshLambertMaterial({map:e.material.map,vertexColors:!!e.geometry.attributes.color,color:new T.Color(1.2,1.15,1.1)}))});g.add(m)}}};
 if(o.fit)await fitOn(j,s.model,o.fit);
 // other ships in the same picture: { model, at, yaw, pitch, roll, fit }
 for(const b of o.others||[]){const g=(await k.glb('fleet/'+b.model+'.glb')).clone(true);g.traverse(m=>{if(!m.isMesh)return;const n=m.name+' '+(m.parent?.name||'');if(/^Furled| Furled/.test(n)){m.visible=false;return}m.castShadow=true;if(/Lamp|Glow/.test(n))m.material=new T.MeshBasicMaterial({color:/Lamp/.test(n)?'#ffb46a':'#ffc878'});else m.material=k.fogged(new T.MeshLambertMaterial({map:m.material.map,side:/Sail/.test(n)?T.DoubleSide:T.FrontSide,vertexColors:!!m.geometry.attributes.color}))});await fitOn(g,b.model,b.fit||[]);let root=j;while(root.parent)root=root.parent;root.add(g);(window.company=window.company||[]).push(()=>{const q=new T.Euler().setFromQuaternion(j.getWorldQuaternion(new T.Quaternion()),'YXZ'),c=Math.cos(q.y),n=Math.sin(q.y),w=j.getWorldPosition(new T.Vector3());g.rotation.set(b.pitch||0,q.y+(b.yaw||0),b.roll||0,'YXZ');g.position.set(w.x+b.at[0]*c+b.at[2]*n,b.at[1],w.z-b.at[0]*n+b.at[2]*c)})}
 // sails taken in, or the mast shot away: it lies over the side, its sail gathered to a wet heap (ShipView, mastFrame)
 if(o.furled){mat('Sail',m=>{m.visible=false})}
 if(o.fallen){const f=o.fallen,g=new T.Group();g.position.set(f.x||0,f.foot,f.z);g.rotation.z=f.turn;j.add(g);const all=[];j.traverse(m=>{if(m.isMesh&&f.parts.includes(m.name)||m.isMesh&&f.parts.includes(m.parent?.name))all.push(m)});for(const m of all){if(/^Sail/.test(m.name)||/^Sail/.test(m.parent.name)){const G=m.geometry=m.geometry.clone(),P=G.attributes.position;for(let i=0;i<P.count;i++){const d=-P.getY(i)/27;P.setX(i,P.getX(i)*.75+(f.sag||3)*Math.sin(d*2.6)*(1+.4*Math.sin(P.getZ(i)*1.1+d*3)));P.setY(i,P.getY(i)*(f.sail||.9))}G.computeVertexNormals()}m.position.x-=f.x||0;m.position.y-=f.foot;m.position.z-=f.z;g.add(m)}mat('RopeStay',m=>{m.visible=false})}
 const L=window.lampU,ls=(o.lights||[]).map(([x,y,z,pw,r,c])=>{const l=new T.PointLight(new T.Color(c||'#ff8f45'),pw,r,1);l.position.set(x,y,z);j.add(l);return l});
 const work=await crewAboard(j,o.crew||[]);window.crewWork=work;
 if(!o.furled)mat('Furled',m=>{m.visible=false});if(o.scale)for(const [n,q] of Object.entries(o.scale))mat(n,m=>{m.scale.y*=q});
 // oars and tiller move as in ShipView (ShipDeck.stroke, TillerTurn): row = { sail, rudder }
 const cl=(x,a=0,b=1)=>Math.min(b,Math.max(a,x)),oar=(t,g,r,sd,B=[.55,.44,.17,.10,.38])=>{const u=(t/3.2)%1;let a=u<.5?u*2:2-u*2;a=a*a*(3-2*a);const wet=cl(u/.06)*cl((.5-u)/.06),p=cl(g)*cl(.7+.1*g-.7*r*sd);return[(B[0]-(B[0]+B[1])*a)*p,B[2]+(B[3]+(B[4]-B[3])*wet-B[2])*p]};
 // a bank: one oar of a side is drawn, the others are the same one further along (ShipView). bank = { locks, drawn, sail, at }
 const bank=[];if(o.bank){const w=o.bank,f=w.locks[w.drawn-1];for(const [n,sd] of[['OarPort',-1],['OarStarboard',1]])w.locks.forEach(l=>{const m=l===f?by[n]:by[n].clone(true);if(m!==by[n]){m.position.add(new T.Vector3(sd*(l[0]-f[0]),0,l[2]-f[2]));by[n].parent.add(m)}bank.push([m,sd])})}
 const BK=[.26,.26,.168,.13,.33],bpull=g=>3*cl((g-.2)/.4)*cl((1.7-g)/.4);
 const R=f=>window.ride[Math.max(0,Math.min(window.ride.length-1,f))]||[0,0,0,0,0],wet=[],v0=s.ship.v;
 // what her hull throws up, from the game's own code (water.js)
 wet.push(t=>{if(window.washAt)washAt(t)});wet.push(()=>{for(const f of window.company||[])f()});
 // the net swings late from its boom (ShipView, swingNet)
 let net;if(o.net){const A=new T.Vector3(5.67,15.4,-.27),ax=new T.Vector3(12.69,19.44,4.32).sub(A).normalize(),H=[];let a=0,sp=0;for(let f=0;f<window.ride.length*1;f++){const r=R(f),pl=new T.Vector3(0,-1,0).applyEuler(new T.Euler(-r[1],0,r[2]));const D=ax.z*pl.x-ax.x*pl.z;if(!f)a=D*.4;for(let i=0;i<4;i++){sp+=((D-a)*5-sp*.7)/96;a+=sp/96}H.push(a)}
  net=['RopeNet','RopeFloats'].map(n=>by[n]).filter(Boolean).map(m=>{const g=new T.Group();g.position.copy(A);j.add(g);m.position.sub(A);g.add(m);return g});net.go=t=>{const a=H[Math.max(0,Math.min(H.length-1,Math.round(t*24)))];for(const g of net)g.quaternion.setFromAxisAngle(ax,a)}}
 const j0=j.position.clone();
 const move=t=>{for(const [m,sd] of bank){const [q,d]=oar(t+(o.bank.at||0),bpull(o.bank.sail),0,sd,BK);m.quaternion.setFromAxisAngle(new T.Vector3(0,1,0),sd*q).multiply(new T.Quaternion().setFromAxisAngle(new T.Vector3(0,0,1),-sd*(d-BK[2])))}
  if(o.row)for(const [n,sd] of[['OarPort',-1],['OarStarboard',1]]){const m=by[n],[s,d]=oar(t+(o.row.at||0),o.row.sail,o.row.rudder||0,sd);m.quaternion.setFromAxisAngle(new T.Vector3(0,1,0),sd*s).multiply(new T.Quaternion().setFromAxisAngle(new T.Vector3(0,0,1),-sd*d))}
   // she runs on in the pull (ShipSim: Surge)
  if(o.row){const d=-1.9*Math.cos(((t+(o.row.at||0))/3.2)*6.2832+.42);j.position.z=j0.z-d*Math.min(1,v0/12)}
  if(net)net.go(t);
 if(o.helm&&by.Tiller)by.Tiller.rotation.y=-.45*o.helm};
 // the scene's own seconds: a slowed part moves her people and oars slowly too
 const real=t=>(R(Math.round(t*24))[10]??t);const was=window.step2;window.step2=(t=0)=>{was(t);move(real(t));for(const w of wet)w(t);j.updateWorldMatrix(true,true);work(t);if(o.each)o.each(t)}};
