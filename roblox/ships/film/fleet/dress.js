// What stands on a ship of the fleet besides her model: lit lamps, cold light in ghostwood, people for scale, vapour under a hull that never touches the sea.
window.dress=async(j,s)=>{const k=K,T=k.T,by={};j.traverse(q=>{by[q.name]=q});const o=s.dress||{};
 const mat=(n,f)=>j.traverse(m=>{if(m.isMesh&&(m.material.name===n||m.name.startsWith(n)||m.parent?.name.startsWith(n)))f(m)});
 mat('Lamp',m=>{m.material=new T.MeshBasicMaterial({color:o.lamp||'#ff5a30'})});mat('Glow',m=>{m.material=new T.MeshBasicMaterial({color:o.window||'#e89a4c'})});
 mat('Panes',m=>{m.material=new T.MeshBasicMaterial({color:o.pane||'#9fc4cc',transparent:true,opacity:.62,side:T.DoubleSide,depthWrite:false})});
 for(const [n,c] of Object.entries(o.tone||{}))mat(n,m=>{m.material.color.setRGB(...c)});
 mat('Sail',m=>{m.receiveShadow=false});
 // what hides the bow or the horizon from the wheel is see-through, by the rule of ShipView.clear
 if(o.clear){const [up,back,bow,deck]=o.clear,inv=j.matrixWorld.clone().invert();j.traverse(m=>{const n=/^(Sail|Mast|Bell)/.exec(m.name)||/^(Sail|Mast|Bell)/.exec(m.parent?.name||'');if(!m.isMesh||!n)return;
  const b=new T.Box3().setFromObject(m,true).applyMatrix4(inv),c=b.getCenter(new T.Vector3()),q=Math.min(1,Math.max(0,(back-c.z)/(back-bow)));if(c.z<back&&b.min.y<up+5&&b.max.y>up+(deck-up)*q){m.material=m.material.clone();m.material.transparent=true;m.material.opacity=n[1]=='Sail'?.22:.4;m.material.depthWrite=false;m.renderOrder=5}})}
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
 const L=window.lampU,ls=(o.lights||[]).map(([x,y,z,pw,r,c])=>{const l=new T.PointLight(new T.Color(c||'#ff8f45'),pw,r,1);l.position.set(x,y,z);j.add(l);return l});
 const work=await crewAboard(j,o.crew||[]);window.crewWork=work;
 mat('Furled',m=>{m.visible=false});if(o.scale)for(const [n,q] of Object.entries(o.scale))mat(n,m=>{m.scale.y*=q});
 // oars and tiller move as in ShipView (ShipDeck.stroke, TillerTurn): row = { sail, rudder }
 const cl=(x,a=0,b=1)=>Math.min(b,Math.max(a,x)),oar=(t,g,r,sd)=>{const u=(t/2.5)%1;let a=u<.5?u*2:2-u*2;a=a*a*(3-2*a);const wet=cl(u/.06)*cl((.5-u)/.06),p=cl(g)*cl(.7+.1*g-.7*r*sd);return[(.40-.76*a)*p,.17+(.19+.17*wet-.17)*p]};
 const move=t=>{if(o.row)for(const [n,sd] of[['OarPort',-1],['OarStarboard',1]]){const m=by[n],[s,d]=oar(t,o.row.sail,o.row.rudder||0,sd);m.quaternion.setFromAxisAngle(new T.Vector3(0,1,0),sd*s).multiply(new T.Quaternion().setFromAxisAngle(new T.Vector3(0,0,1),-sd*d))}
  if(o.helm&&by.Tiller)by.Tiller.rotation.y=-.45*o.helm};
 const was=window.step2;window.step2=(t=0)=>{was(t);move(t);j.updateWorldMatrix(true,true);work(t);if(o.each)o.each(t)}};
