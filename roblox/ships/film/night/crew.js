// The people of Siren's End as jointed figures (town-people figures, taken apart by unpose.py). Poses in the people thread's own terms:
// R, L = shoulder [pitch, yaw in, spread], RE, LE = elbow, UT = trunk, HD = head, RL, LL = hip, RK, LK = knee; negative pitch = forward. Front -Z.
window.crewFigure=async(who,mat,o={})=>{const T=K.T,rad=Math.PI/180,j=await(await fetch(who+'.json')).json(),a=new Float32Array(await(await fetch(who+'.bin')).arrayBuffer()),n=j.n;
 const map=await new T.TextureLoader().loadAsync(who+'.jpg');map.colorSpace=T.SRGBColorSpace;map.anisotropy=4;const m=mat(map,o.tint);
 const {h,w}=j,B={},G=new T.Group(),nd=(p,x,y,z)=>{const g=new T.Group();g.userData.at=[x,y,z];g.position.set(x,y,z);p.add(g);return g};
 // joint groups sit on their pivots; the meshes keep figure space, so each is moved back by its pivot
 const hip=nd(G,0,3*h,0),ut=nd(hip,0,0,0),hd=nd(ut,0,1.75*h,0),J={LowerTorso:[hip,[0,3*h,0]],UpperTorso:[ut,[0,3*h,0]],Head:[hd,[0,4.75*h,0]]};
 for(const[k,s]of[['L',-1],['R',1]]){const sh=nd(ut,s*1.45*w,1.35*h,0),el=nd(sh,s*.05*w,-.85*h,0),le=nd(hip,s*.5*w,-.4*h,0),kn=nd(le,0,-1.1*h,0);
  J['UpperArm'+k]=[sh,[s*1.45*w,4.35*h,0]];J['LowerArm'+k]=J['Hand'+k]=[el,[s*1.5*w,3.5*h,0]];J['UpperLeg'+k]=[le,[s*.5*w,2.6*h,0]];J['LowerLeg'+k]=J['Foot'+k]=[kn,[s*.5*w,1.5*h,0]];
  B['S'+k]=sh;B['E'+k]=el;B['H'+k]=le;B['K'+k]=kn;const hand=nd(el,0,-1.15*h,0);B['hand'+k]=hand}
 Object.assign(B,{hip,ut,hd});
 for(const[p,st,c]of j.parts){if(!c)continue;const g=new T.BufferGeometry();g.setAttribute('position',new T.BufferAttribute(a.slice(st*3,(st+c)*3),3));g.setAttribute('normal',new T.BufferAttribute(a.slice(n*3+st*3,n*3+(st+c)*3),3));g.setAttribute('uv',new T.BufferAttribute(a.slice(n*6+st*2,n*6+(st+c)*2),2));
  const q=new T.Mesh(g,m),[jt,at]=J[p];q.position.set(-at[0],-at[1],-at[2]);q.castShadow=q.receiveShadow=true;q.frustumCulled=false;jt.add(q)}
 // in Roblox axes a forward pitch is +x; `yaw in` turns the arm towards the middle
 const limb=(g,v,s)=>{g.rotation.order='YZX';g.rotation.set(-v[0]*rad,s*v[1]*rad,s*v[2]*rad)};
 const rest={UT:[0,0,0],HD:[0,0,0],R:[0,0,3],L:[0,0,3],RE:-6,LE:-6,RL:[0,0,2],LL:[0,0,2],RK:0,LK:0,drop:0};
 return{g:G,B,h,pose(p){p={...rest,...p};ut.rotation.set(-p.UT[0]*rad,p.UT[2]*rad,0);hd.rotation.set(-p.HD[0]*rad,p.HD[2]*rad,0);
  for(const[k,s]of[['L',-1],['R',1]]){limb(B['S'+k],p[k],s);B['E'+k].rotation.x=-p[k+'E']*rad;limb(B['H'+k],p[k+'L'],s);B['K'+k].rotation.x=-p[k+'K']*rad}
  hip.position.y=3*h-p.drop}}};
// What each job looks like at t seconds; ph = where this hand is in the work. The game's SailorPose.lua holds the same numbers.
const mix=(a,b,u)=>Array.isArray(a)?a.map((v,i)=>v+(b[i]-v)*u):a+(b-a)*u,ease=u=>u*u*(3-2*u);
window.JOBS={
 helm:(t,ph)=>{const a=Math.sin(t*.55+ph),b=Math.sin(t*1.1+ph);return{R:[-74-20*a,14,4],RE:-26+8*a,L:[-74+20*a,14,4],LE:-26-8*a,UT:[4,0,5*a],HD:[-3,0,-6*a],RL:[-8,0,5],LL:[8,0,5]}},
 // hand over hand on a halyard: one arm reaches up while the other draws down, the weight falls back with each pull
 haul:(t,ph)=>{const c=(t*.62+ph)%1,h=u=>{u=(u+1)%1;return u<.62?ease(u/.62):1-ease((u-.62)/.38)},r=h(c),l=h(c+.5),w=Math.sin((c*2)*2*Math.PI);return{R:mix([-152,6,24],[-50,40,0],r),RE:mix(-14,-78,r),L:mix([-152,6,24],[-50,40,0],l),LE:mix(-14,-78,l),UT:[-5+5*w,0,4*(r-l)],HD:[-16,0,0],RL:[-24,0,6],RK:26,LL:[14,0,6],LK:12,drop:.12+.08*w}},
 look:(t,ph)=>{const a=Math.sin(t*.42+ph);return{R:[-62,30,0],RE:-104,L:[-14,4,10],LE:-22,HD:[-6,0,16*a],UT:[4,0,8*a],LL:[-46,0,4],LK:52}},
 mend:(t,ph)=>{const c=(t*1.15+ph)%1,u=c<.62?ease(c/.62):1-Math.pow((c-.62)/.38,2);return{R:mix([-58,14,4],[-128,6,10],u),RE:mix(-22,-74,u),L:[-66,14,0],LE:-20,UT:[mix(10,0,u),0,mix(5,-6,u)],HD:[8,0,-6],RL:[-20,0,8],RK:26,LL:[12,0,8],LK:10,drop:.1}},
 lamp:(t,ph)=>{const a=Math.sin(t*.9+ph);return{R:[-142+4*a,8,4],RE:-16,L:[-30,16,6],LE:-60,HD:[-22,0,-4],UT:[-4,0,-4],RL:[-4,0,3],LL:[4,0,3]}},
 officer:(t,ph)=>{const a=Math.sin(t*1.3+ph),u=ease(Math.max(0,Math.min(1,(t-(ph||0))/.6)));return{R:mix([0,-4,8],[-84+4*a,-14,0],u),RE:mix(-8,-10+4*a,u),L:[-6,30,12],LE:-62,HD:[2+2*a,0,-12],UT:[0,0,-6],RL:[-4,0,4],LL:[4,0,4]}},
 rail:(t,ph)=>{const a=Math.sin(t*1.1+ph);return{R:[-50,6,6],RE:-26,L:[-50,6,6],LE:-26,UT:[9+2*a,0,0],HD:[-2,0,10*Math.sin(t*.4+ph)],LL:[-10,0,4],RL:[8,0,4]}},
 stand:(t,ph)=>{const a=Math.sin(t*1.2+ph);return{R:[-4+2*a,0,5],RE:-10,L:[-4-2*a,0,5],LE:-10,HD:[0,0,14*Math.sin(t*.37+ph)],UT:[1.5*a,0,0]}}};
window.plate=(name,line)=>{const c=document.createElement('canvas');c.width=512;c.height=128;const g=c.getContext('2d');g.textAlign='center';g.lineJoin='round';g.strokeStyle='rgba(16,13,14,.85)';g.lineWidth=9;g.fillStyle='#e9e0d2';g.font='600 50px Lora,Georgia,serif';g.strokeText(name,256,54);g.fillText(name,256,54);g.font='30px Lora,Georgia,serif';{const w=g.measureText(line).width+28;g.fillStyle='rgba(16,13,14,.72)';g.fillRect(256-w/2,70,w,40)}g.fillStyle='#d8cebf';g.fillText(line,256,98);
 const t=new K.T.CanvasTexture(c);t.colorSpace=K.T.SRGBColorSpace;const s=new K.T.Sprite(new K.T.SpriteMaterial({map:t,depthTest:true,transparent:true,fog:false}));s.scale.set(5.4,1.35,1);return s};
// A halyard: from aloft through both fists, then slack down to a loose coil on the planks. Redrawn every frame, the hands move.
window.halyard=(j,m,top,feet,yaw)=>{const T=K.T,N=26,segs=[...Array(N)].map(()=>{const q=new T.Mesh(new T.CylinderGeometry(.075,.075,1,6),m);q.castShadow=true;j.add(q);return q}),up=new T.Vector3(0,1,0),v=()=>new T.Vector3();
 const fwd=v().set(-Math.sin(yaw),0,-Math.cos(yaw)),side=v().set(-fwd.z,0,fwd.x),coil=feet.clone().addScaledVector(fwd,1.5).addScaledVector(side,.5);
 for(let i=0;i<4;i++){const t=new T.Mesh(new T.TorusGeometry(.95-.13*(i%2)-.05*i,.085,5,22),m);t.rotation.set(Math.PI/2+.05*(i%3-1),.06*(i%2),0);t.position.copy(coil).add(v().set(.12*(i%2),.1+.13*i,.1*((i+1)%2)));t.castShadow=t.receiveShadow=true;j.add(t)}
 return f=>{j.updateWorldMatrix(true,true);const h=[f.B.handL,f.B.handR].map(g=>j.worldToLocal(g.localToWorld(v().set(0,.12,-.1)))).sort((a,b)=>b.y-a.y),[a,b]=h,P=[];
  for(let i=0;i<=10;i++){const u=i/10,p=top.clone().lerp(a,u),s=Math.sin(Math.PI*u);p.y-=.5*s;p.addScaledVector(fwd,.35*s);P.push(p)}
  for(let i=1;i<=4;i++){const u=i/4,p=a.clone().lerp(b,u);p.addScaledVector(fwd,.12*Math.sin(Math.PI*u));P.push(p)}
  const c=new T.CubicBezierCurve3(b,b.clone().add(v().set(0,-1.9,0)).addScaledVector(fwd,.15),coil.clone().addScaledVector(side,1.1).add(v().set(0,1.2,0)),coil.clone().addScaledVector(side,.85).add(v().set(0,.25,0)));
  for(let i=1;i<=12;i++)P.push(c.getPoint(i/12));
  for(let i=0;i<N;i++){const d=P[i+1].clone().sub(P[i]),l=d.length();segs[i].position.copy(P[i]).addScaledVector(d,.5);segs[i].scale.set(1,l*1.03,1);segs[i].quaternion.setFromUnitVectors(up,d.divideScalar(l||1))}}};
window.crewAboard=async(j,list)=>{const T=K.T,out=[],mat=(map,tint)=>K.fogged(new T.MeshLambertMaterial({map,side:T.DoubleSide,color:tint||'#ffffff'})),lam=c=>K.fogged(new T.MeshLambertMaterial({color:c}));
 const rod=(a,b,r,m,p)=>{const d=b.clone().sub(a),q=new T.Mesh(new T.CylinderGeometry(r,r,d.length(),6),m);q.position.copy(a).addScaledVector(d,.5);q.quaternion.setFromUnitVectors(new T.Vector3(0,1,0),d.normalize());q.castShadow=true;p.add(q);return q};
 const V=(...a)=>new T.Vector3(...a),hemp=lam('#5e4a33'),board=K.fogged(new T.MeshLambertMaterial({color:'#4d3526'})),iron=lam('#24201f');
 for(const c of list){const f=await crewFigure(c.who,mat,{tint:c.tint});f.g.position.set(...c.at);f.g.rotation.y=c.yaw||0;j.add(f.g);
  if(c.name){const s=plate(c.name,c.role||'');s.position.set(0,f.h>.9?7.4:6.4,0);f.g.add(s);s.center.set(.5,0);
   s.onBeforeRender=(r,q,cam)=>{const d=s.getWorldPosition(new T.Vector3()).distanceTo(cam.position)*Math.tan(cam.fov*Math.PI/360)*.1;s.scale.set(4*d,d,1);s.updateMatrixWorld()}}
  if(c.job=='haul')c.rope=halyard(j,hemp,V(...(c.to||[c.at[0]*.75,46,c.at[2]+2])),V(...c.at),c.yaw||0);
  // a plank slung over the side on two ropes: somebody stands on it to nail the boards on
  if(c.job=='mend'&&c.stage){const[x,y]=c.at,z=c.mid??c.at[2],sd=Math.sign(x),b=new T.Mesh(new T.BoxGeometry(2.7,.35,c.stage),board);b.position.set(x,y-.18,z);b.castShadow=b.receiveShadow=true;j.add(b);for(const e of[-1,1]){const zz=z+e*(c.stage/2-.7);rod(V(x+sd*.8,y,zz),V(x-sd*1.6,y+8.2,zz),.09,hemp,j);rod(V(x-sd*.8,y,zz),V(x-sd*1.8,y+8.2,zz),.09,hemp,j)}
   // their lantern on the near rope
   const L=new T.Mesh(new T.BoxGeometry(.7,1,.7),new T.MeshBasicMaterial({color:0xff8a44})),lx=x+sd*.6,lz=z-c.stage/2+.7;L.position.set(lx,y+3.6,lz);j.add(L);for(const e of[-.6,.6]){const q=new T.Mesh(new T.BoxGeometry(.95,.18,.95),iron);q.position.set(lx,y+3.6+e,lz);j.add(q)}const p=new T.PointLight('#ff9a5c',c.glow||0,32,0);p.position.set(lx+sd*3.2,y+6,lz+3.4);j.add(p)}
  if(c.job=='mend'&&c.who!='SeWright'){const g=new T.Group();f.B.handR.add(g);rod(V(0,-.15,.7),V(0,-.15,-1.5),.1,lam('#7a5836'),g);const h=new T.Mesh(new T.BoxGeometry(.5,1,.55),iron);h.position.set(0,-.15,-1.5);g.add(h)}
  if(c.job=='lamp'){const g=new T.Group();f.B.handR.add(g);rod(V(0,-.2,0),V(0,-2.1,0),.09,iron,g);const h=new T.Mesh(new T.BoxGeometry(.35,.7,.35),new T.MeshBasicMaterial({color:0xff7a3a}));h.position.set(0,-2.4,0);g.add(h)}
  out.push({f,c})}
 return t=>{for(const{f,c}of out){const p=JOBS[c.job](t,c.ph||0);f.pose(p);if(c.show)f.g.visible=t>=c.show;if(c.rope)c.rope(f)}}};
