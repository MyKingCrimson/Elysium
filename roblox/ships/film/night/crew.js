// The people of Siren's End as jointed figures (town-people figures, taken apart by unpose.py), thirteen pieces as in the game.
// How they move is not decided here: shots.js lets bake.py run the game's SailorPose.lua for every frame, `work.load` takes the result.
const PIECES=['LowerTorso','UpperTorso','Head','UpperArmL','LowerArmL','UpperArmR','LowerArmR','UpperLegL','LowerLegL','FootL','UpperLegR','LowerLegR','FootR'];
window.crewFigure=async(who,mat,o={})=>{const T=K.T,j=await(await fetch(who+'.json')).json(),a=new Float32Array(await(await fetch(who+'.bin')).arrayBuffer()),n=j.n;
 const map=await new T.TextureLoader().loadAsync(who+'.jpg');map.colorSpace=T.SRGBColorSpace;map.anisotropy=4;const m=mat(map,o.tint);
 const {h,w}=j,G=new T.Group(),B={},P=PIECES.map(p=>{const g=new T.Group(),mine=j.parts.filter(q=>q[2]&&q[0].replace('Hand','LowerArm')==p),box=new T.Box3();
  const ms=mine.map(([,st,c])=>{const q=new T.BufferGeometry();q.setAttribute('position',new T.BufferAttribute(a.slice(st*3,(st+c)*3),3));q.setAttribute('normal',new T.BufferAttribute(a.slice(n*3+st*3,n*3+(st+c)*3),3));q.setAttribute('uv',new T.BufferAttribute(a.slice(n*6+st*2,n*6+(st+c)*2),2));q.computeBoundingBox();box.union(q.boundingBox);return new T.Mesh(q,m)});
  const mid=j.mid?new T.Vector3(...j.mid[p]):box.getCenter(new T.Vector3());for(const q of ms){q.position.copy(mid).negate();q.castShadow=q.receiveShadow=true;q.frustumCulled=false;g.add(q)}
  const s=p=='LowerArmL'?-1:p=='LowerArmR'?1:0;if(s){const f=new T.Group();f.position.set(s*1.5*w-mid.x,2.35*h-mid.y,-mid.z);g.add(f);B[s<0?'handL':'handR']=f}
  g.matrixAutoUpdate=false;G.add(g);return g});
 return{g:G,B,h,w,pose(F,at){P.forEach((g,i)=>{const v=F.subarray(at+i*12,at+i*12+12);g.matrix.set(v[3],v[6],v[9],v[0],v[4],v[7],v[10],v[1],v[5],v[8],v[11],v[2],0,0,0,1);g.matrixWorldNeedsUpdate=true})}}};
window.plate=(name,line)=>{const c=document.createElement('canvas');c.width=512;c.height=128;const g=c.getContext('2d');g.textAlign='center';g.lineJoin='round';g.strokeStyle='rgba(16,13,14,.85)';g.lineWidth=9;g.fillStyle='#e9e0d2';g.font='600 50px Lora,Georgia,serif';g.strokeText(name,256,54);g.fillText(name,256,54);g.font='30px Lora,Georgia,serif';{const w=g.measureText(line).width+28;g.fillStyle='rgba(16,13,14,.72)';g.fillRect(256-w/2,70,w,40)}g.fillStyle='#d8cebf';g.fillText(line,256,98);
 const t=new K.T.CanvasTexture(c);t.colorSpace=K.T.SRGBColorSpace;const s=new K.T.Sprite(new K.T.SpriteMaterial({map:t,depthTest:true,transparent:true,fog:false}));s.scale.set(5.4,1.35,1);return s};
// A halyard: from aloft straight down through the place where the fists close on it (SailorPose.rope), then slack to a loose coil on the planks.
window.halyard=(j,m,top,feet,yaw,h)=>{const T=K.T,v=(...a)=>new T.Vector3(...a),fwd=v(-Math.sin(yaw),0,-Math.cos(yaw)),side=v(-fwd.z,0,fwd.x),up=v(0,1,0);
 const line=feet.clone().addScaledVector(fwd,1.25*h).addScaledVector(side,.62*h),coil=line.clone().addScaledVector(fwd,.5).addScaledVector(side,.9);
 const a=line.clone().add(v(0,5.4*h,0)),b=line.clone().add(v(0,2.5*h,0)),P=[top,a,b,...new T.CubicBezierCurve3(b,b.clone().add(v(0,-1.7*h,0)),coil.clone().addScaledVector(side,-.9).add(v(0,.9,0)),coil.clone().addScaledVector(side,-.85).add(v(0,.2,0))).getPoints(12).slice(1)];
 const rings=[];for(let i=0;i<6;i++){const t=new T.Mesh(new T.TorusGeometry(.95-.13*(i%2)-.05*i,.085,5,22),m);t.rotation.set(Math.PI/2+.05*(i%3-1),.06*(i%2),0);t.position.copy(coil).add(v(.12*(i%2),.1+.13*i,.1*((i+1)%2)));t.castShadow=t.receiveShadow=true;j.add(t);rings.push(t)}
 for(let i=0;i<P.length-1;i++){const d=P[i+1].clone().sub(P[i]),l=d.length(),q=new T.Mesh(new T.CylinderGeometry(.075,.075,l*1.03,6),m);q.position.copy(P[i]).addScaledVector(d,.5);q.quaternion.setFromUnitVectors(up,d.divideScalar(l));q.castShadow=true;j.add(q)}
 // rope comes down with every pull (SailorPose.run): dark whippings run through the fists, the coil grows
 const dark=K.fogged(new T.MeshLambertMaterial({color:'#2a211b'})),marks=[...Array(5)].map(()=>{const q=new T.Mesh(new T.CylinderGeometry(.115,.115,.5,7),dark);q.castShadow=true;j.add(q);return q});const len=a.distanceTo(top),way=top.clone().sub(a).normalize();
 return(t,ph,t0)=>{const run=x=>{const c=(x+ph*.32)/2.3,i=Math.floor(c),u=Math.max(0,Math.min(1,((c-i)*2.3-.1)/.52));return(i+u*u*(3-2*u))*2.1*h},r=run(t);marks.forEach((q,n)=>{const s=((n*3.2-r)%16+16)%16;if(s<3)q.position.copy(b).add(v(0,s,0)),q.quaternion.identity();else q.position.copy(a).addScaledVector(way,s-2.9*h),q.quaternion.setFromUnitVectors(up,way)});rings.forEach((q,n)=>q.visible=n<2.5+(r-run(t0))/3.4)}};
window.crewAboard=async(j,list)=>{const T=K.T,out=[],mat=(map,tint)=>K.fogged(new T.MeshLambertMaterial({map,side:T.DoubleSide,color:tint||'#ffffff'})),lam=c=>K.fogged(new T.MeshLambertMaterial({color:c}));
 const rod=(a,b,r,m,p)=>{const d=b.clone().sub(a),q=new T.Mesh(new T.CylinderGeometry(r,r,d.length(),6),m);q.position.copy(a).addScaledVector(d,.5);q.quaternion.setFromUnitVectors(new T.Vector3(0,1,0),d.normalize());q.castShadow=true;p.add(q);return q};
 const V=(...a)=>new T.Vector3(...a),hemp=lam('#5e4a33'),board=K.fogged(new T.MeshLambertMaterial({color:'#4d3526'})),iron=lam('#24201f');
 for(const c of list){const f=await crewFigure(c.who,mat,{tint:c.tint});f.g.position.set(...c.at);f.g.rotation.y=c.yaw||0;j.add(f.g);
  if(c.name){const s=plate(c.name,c.role||'');s.position.set(0,f.h>.9?7.4:6.4,0);f.g.add(s);s.center.set(.5,0);
   s.onBeforeRender=(r,q,cam)=>{const d=s.getWorldPosition(new T.Vector3()).distanceTo(cam.position)*Math.tan(cam.fov*Math.PI/360)*.1;s.scale.set(4*d,d,1);s.updateMatrixWorld()}}
  if(c.job=='haul')f.rope=halyard(j,hemp,V(...(c.to||[c.at[0]*.75,46,c.at[2]+2])),V(...c.at),c.yaw||0,f.h);
  // a plank slung over the side on two ropes: somebody stands on it to nail the boards on
  if(c.job=='mend'&&c.stage){const[x,y]=c.at,z=c.mid??c.at[2],sd=Math.sign(x),b=new T.Mesh(new T.BoxGeometry(2.7,.35,c.stage),board);b.position.set(x,y-.18,z);b.castShadow=b.receiveShadow=true;j.add(b);for(const e of[-1,1]){const zz=z+e*(c.stage/2-.7);rod(V(x+sd*.8,y,zz),V(x-sd*1.6,y+8.2,zz),.09,hemp,j);rod(V(x-sd*.8,y,zz),V(x-sd*1.8,y+8.2,zz),.09,hemp,j)}
   // their lantern on the near rope
   const L=new T.Mesh(new T.BoxGeometry(.7,1,.7),new T.MeshBasicMaterial({color:0xff8a44})),lx=x+sd*.6,lz=z-c.stage/2+.7;L.position.set(lx,y+3.6,lz);j.add(L);for(const e of[-.6,.6]){const q=new T.Mesh(new T.BoxGeometry(.95,.18,.95),iron);q.position.set(lx,y+3.6+e,lz);j.add(q)}const p=new T.PointLight('#ff9a5c',c.glow||0,32,0);p.position.set(lx+sd*3.2,y+6,lz+3.4);j.add(p)}
  if(c.job=='mend'||c.job=='caulk'){const g=new T.Group();f.B.handR.add(g);rod(V(0,-.15,.7),V(0,-.15,-1.5),.1,lam('#7a5836'),g);const h=new T.Mesh(new T.BoxGeometry(.5,1,.55),iron);h.position.set(0,-.15,-1.5);g.add(h)}
  if(c.job=='scrub'){const g=f.brush=new T.Group();g.matrixAutoUpdate=false;f.g.add(g);rod(V(0,1.7,0),V(0,-2.95,0),.1,lam('#8a6a44'),g);const b=new T.Mesh(new T.BoxGeometry(1.35,.35,.55),board);b.position.set(0,-2.95,0);b.castShadow=true;g.add(b)}
  if(c.job=='lamp'){const g=new T.Group();f.lamp=g;g.position.set(0,0,0);f.g.add(g);rod(V(0,-.2,0),V(0,-2.1,0),.09,iron,g);const h=new T.Mesh(new T.BoxGeometry(.35,.7,.35),new T.MeshBasicMaterial({color:0xff7a3a}));h.position.set(0,-2.4,0);g.add(h)}
  out.push({f,c})}
 let F=null,fps=24,from=0;const n=list.length*156;
 // t in seconds of the scene; between two baked frames the nearer one is taken
 const work=t=>{if(!F)return;const i=Math.max(0,Math.min(F.length/n-1,Math.round((t-from)*fps)));out.forEach(({f,c},q)=>{f.pose(F,i*n+q*156);if(c.show)f.g.visible=t>=c.show;if(f.rope)f.rope(t,c.ph||0,from);
  if(f.brush){f.g.updateMatrixWorld(true);const a=f.g.worldToLocal(f.B.handR.getWorldPosition(V(0,0,0))),b=f.g.worldToLocal(f.B.handL.getWorldPosition(V(0,0,0))),q=new T.Object3D();q.position.copy(a);q.quaternion.setFromUnitVectors(V(0,1,0),b.sub(a).normalize());q.updateMatrix();f.brush.matrix.copy(q.matrix);f.brush.matrixWorldNeedsUpdate=true}
  if(f.lamp){f.g.updateMatrixWorld(true);f.lamp.position.copy(f.g.worldToLocal(f.B.handR.getWorldPosition(V(0,0,0))));f.lamp.rotation.set(.16*Math.sin(t*2.6),0,.2*Math.sin(t*2.1+1))}})};
 // the ship's lean in every frame, felt by everybody aboard, then the game's own movement for it
 work.load=async(frames,at,step)=>{const sway=[],up=V(0,1,0),q=new T.Quaternion();for(let i=0;i<frames;i++){step(i);j.updateWorldMatrix(true,false);j.getWorldQuaternion(q);const u=up.clone().applyQuaternion(q.invert());sway.push([+u.x.toFixed(4),+u.z.toFixed(4)])}
  const b=await window.bakeCrew(JSON.stringify({frames,from:at,times:window.ride&&window.ride[0].length>10?Array.from({length:frames},(_,i)=>window.ride[Math.min(window.ride.length-1,Math.round(at*24)+i)][10]):undefined,sway,crew:list.map(c=>({who:c.who,yaw:c.yaw||0,job:c.job,ph:c.ph||0,to:c.then,when:c.when,brace:c.brace,at:c.at,hold:c.hold}))}));const r=atob(b),a=new Uint8Array(r.length);for(let i=0;i<r.length;i++)a[i]=r.charCodeAt(i);F=new Float32Array(a.buffer);from=at};
 return work};
