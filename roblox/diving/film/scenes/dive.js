await import('./world.js');await import('./diver.js');const {T,S,sm,lerp}=K;
const D=(await(await fetch('sites.json')).json()).Jaeger,J=await(await fetch('dive.json')).json(),M=J.marks,FPS=24,Y=D.floor;
K.U.region.value.set('#6F9196');await floorMesh(Y,'#75766A');const g=await K.glb('Jaeger.glb');g.position.y=Y;g.traverse(m=>{if(m.isMesh&&m.material.name==='silt'){m.material=m.material.clone();K.patch(m.material);m.material.color.set('#75766A').multiplyScalar(1.86)}});D.finds=D.finds.map(f=>f[0]==='chest'?['chest',2,1,27,.55]:f);await finds('Jaeger',Y,D.finds);K.mote();K.shaftField(18,14,70,95,125);
const V=await makeDiver(),fr=t=>{const x=Math.max(0,Math.min(J.frames.length-1.001,t*FPS)),i=Math.floor(x);return J.frames[i]},pos=t=>{const F=fr(t).b;return new T.Vector3(F[0],F[1],F[2])};
const smooth=(t,w=.35)=>{const p=new T.Vector3();let n=0;for(let i=-6;i<=6;i++){p.add(pos(t+i*w/6));n++}return p.divideScalar(n)};
const bub=makeBubbles(t=>{const p=V.mouth(fr(t).b);return p.y<-2.5?p:null},1.2,40);const eel=await makeEel(),EJ=await(await fetch('eel.json')).json();
const f1=makeFish(460,u=>[30+Math.cos(u*.22+.42)*26,-57+Math.sin(u*.4+.8)*4,-6+Math.sin(u*.22+.42)*22,11],.8,'#b9cdca',false,6),f2=makeFish(200,u=>[-6+Math.cos(-u*.3)*26,-64+Math.sin(u*.5)*3,28+Math.sin(-u*.3)*28,8],.6,'#c2a383',false,5);
window.lightY=undefined;const hole=new T.Vector3(-17,Y+.2,25);
const END=M.breach+2.2;window.nFrames=Math.floor((END-1.0)*FPS);const T0=1.0;const TAKEN=M.leave+3.1;const gift=(await finds('Jaeger',Y,[['idol',2.0,1.9,27,Math.PI,0]]))[0];const HI=K.hemi.intensity;const HR=new T.Vector3(),GS=.56,QH=new T.Quaternion().setFromEuler(new T.Euler(-Math.PI*.5,0,0)).multiply(new T.Quaternion().setFromAxisAngle(new T.Vector3(0,1,0),Math.PI)),SEAT=new T.Vector3(2.0,Y+.95,27.1),SQ=new T.Quaternion().setFromEuler(new T.Euler(-.25,2.6,.12));
// the game's camera: behind and above, 12.5 studs, turning after the swimmer
const camAt=(t,dist=12.5,el=14)=>{const p=smooth(t,.3),a=smooth(t-.7,.4),b=smooth(t+.5,.4),d=b.clone().sub(a);d.y*=.72;d.normalize();const e=el*Math.PI/180;const back=d.clone().multiplyScalar(-Math.cos(e)*dist);back.y+=Math.sin(e)*dist;return[p.clone().add(back),p.clone().addScaledVector(d,4).add(new T.Vector3(0,.8,0))]};
const v3=(x,y,z)=>new T.Vector3(x,y,z);const mix=(A,B,k)=>[A[0].clone().lerp(B[0],k),A[1].clone().lerp(B[1],k)];
// beside the swimmer and a little above: arms and legs in view. r to the right, b behind, u up
const beside=(t,r,b,u,ahead=2)=>{const p=smooth(t,.4),d=smooth(t+.7,.6).sub(smooth(t-.7,.6));d.y*=.35;d.normalize();const R=v3(-d.z,0,d.x).normalize();return[p.clone().addScaledVector(R,r).addScaledVector(d,-b).add(v3(0,u,0)),p.clone().addScaledVector(d,ahead).add(v3(0,-.4,0))]};
const CH=[2.0,Y+1,27];
const cams=t=>{const q=smooth(t,.4);let c;
 if(t<M.down+3.2){const k=sm(1,M.down+3.2,t);return[...beside(t,lerp(9,8,k),lerp(1,5,k),lerp(2.4,5,k)),58]}
 if(t<M.in-.1){const k=sm(M.down+3.2,M.down+4.6,t);return[...beside(t,lerp(-7.5,-7,k),6.5,lerp(5.2,7.2,sm(M.down+3.2,M.down+4.6,t)*(1-sm(M.mast-.8,M.mast,t))),3),62]}
 if(t<M.hold-.1){const k=sm(M.in-.1,M.hold,t);return[v3(lerp(6.8,6.2,k),lerp(-81.2,-81.8,k),lerp(31,30.4,k)),q.clone().lerp(v3(2,-86,25),.4),62]}
 if(t<M.leave+5.35){const k=sm(M.hold,M.leave+5.3,t),u=sm(TAKEN-.1,TAKEN+.9,t);return[v3(lerp(-3.9,-3.4,k),lerp(-83.7,-83.5,k),lerp(28.4,28.0,k)),v3(2.5,lerp(-86.0,-84.5,u),25.2),60]}
  if(t<EJ.arrive+1.15){const k=t-M.hole;return[v3(-28.2-k*.2,-84.2+k*.15,23.6-k*.15),v3(-16.2,-83.9,21.0),58]}
 if(t<M.last+.35){return[...beside(t,8,5,-1.5,1),62]}
 return[v3(-28,-7.5,20),v3(-36,Math.min(q.y,1)-1,8.5),58]};
const line=(t,b)=>b<=.3?'Your chest is burning.':'';
window.frame=async(i,at)=>{const t=at??T0+i/FPS,f=fr(t),F=f.b;const lit=sm(M.along-1.2,M.along-.4,t);V.set(F,[0,0,0],lit*(1-.75*sm(-40,-12,F[1]))*(.94+.06*Math.sin(t*5.3)));bub.set(t);
 // the eel: lies in its hole, comes out in a bend with its mouth open, one snap along an arc, back into the dark
 const p=pos(t);eel.mesh.visible=t>EJ.from+.1&&t>M.hole;if(eel.mesh.visible)eel.play(EJ,t,hole);
 // the find goes from the chest into the hand
 {const u=sm(TAKEN-.12,TAKEN+.12,t),qh=new T.Quaternion(F[39],F[40],F[41],F[38]);const held=qh.clone().multiply(QH);HR.set(0,-.30,-.06).applyQuaternion(qh).add(v3(F[35],F[36],F[37])).sub(v3(0,1.73*GS,0).applyQuaternion(held));gift.position.lerpVectors(SEAT,HR,u);gift.quaternion.copy(SQ).slerp(held,u);gift.visible=t<M.leave+5.4;gift.scale.setScalar(GS*(1-sm(5.05,5.4,t-M.leave)))}
 {const d=t>M.in-.1&&t<M.up+1.5?1:0;K.lamp.intensity*=1+d*1.5;window.fill=t>M.hole+.1&&d?2.0:d?1.7:1}
 const [c,l,fov]=cams(t);K.look(c.toArray(),l.toArray(),fov);window.shyOf=p;f1.set(t);f2.set(t);window.shadowAt=v3(p.x*.5,Y+10,p.z*.5+5);K.last.uniforms.fade.value=sm(0,.4,t-T0)*(at===undefined?1:1);K.draw(t);
 const depth=Math.max(0,-p.y),br=f.br/55;let pr=null;const hs=M.leave+.5;if(t>M.leave&&t<M.leave+3.2){const w=v3(2.2,Y+4.1,26.6).project(K.cam);pr=['Drowned chest',sm(0,1,(t-hs)/2.6)*0+Math.max(0,Math.min(1,(t-hs)/2.6)),(w.x*.5+.5)*K.W,(-w.y*.5+.5)*K.H]}
 hud({depth,breath:br,cold:.08+t*.012,line:p.y<-1?line(t,br):'',prompt:pr,a:sm(1.6,2.4,t)})};
