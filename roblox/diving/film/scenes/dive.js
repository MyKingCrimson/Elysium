await import('./world.js');await import('./diver.js');const {T,S,sm,lerp}=K;
const D=(await(await fetch('sites.json')).json()).Jaeger,J=await(await fetch('dive.json')).json(),M=J.marks,FPS=24,Y=D.floor;
K.U.region.value.set('#6F9196');await floorMesh(Y,'#75766A');const g=await K.glb('Jaeger.glb');g.position.y=Y;g.traverse(m=>{if(m.isMesh&&m.material.name==='silt'){m.material=m.material.clone();K.patch(m.material);m.material.color.set('#75766A').multiplyScalar(1.45)}});await finds('Jaeger',Y,D.finds);K.mote();K.shaftField(18,14,70,95,125);
const V=await makeDiver(),fr=t=>{const x=Math.max(0,Math.min(J.frames.length-1.001,t*FPS)),i=Math.floor(x);return J.frames[i]},pos=t=>{const F=fr(t).b;return new T.Vector3(F[0],F[1],F[2])};
const smooth=(t,w=.35)=>{const p=new T.Vector3();let n=0;for(let i=-6;i<=6;i++){p.add(pos(t+i*w/6));n++}return p.divideScalar(n)};
const bub=makeBubbles(t=>{const p=V.mouth(fr(t).b);return p.y<-2.5?p:null},1.2,40);const eel=makeEel();
const f1=makeFish(90,u=>[30+Math.cos(u*.22)*26,-58+Math.sin(u*.4)*5,-6+Math.sin(u*.22)*22,13],.95),f2=makeFish(40,u=>[-6+Math.cos(-u*.3)*22,-66+Math.sin(u*.5)*3,28+Math.sin(-u*.3)*24,8],.7,'#b8a58a');
window.lightY=undefined;const hole=new T.Vector3(-17,Y+1,25);
const END=M.breach+2.2;window.nFrames=Math.floor((END-1.0)*FPS);const T0=1.0;
// the game's camera: behind and above, 12.5 studs, turning after the swimmer
const camAt=(t,dist=12.5,el=14)=>{const p=smooth(t,.3),a=smooth(t-.7,.4),b=smooth(t+.5,.4),d=b.clone().sub(a);d.y*=.72;d.normalize();const e=el*Math.PI/180;const back=d.clone().multiplyScalar(-Math.cos(e)*dist);back.y+=Math.sin(e)*dist;return[p.clone().add(back),p.clone().addScaledVector(d,4).add(new T.Vector3(0,.8,0))]};
const v3=(x,y,z)=>new T.Vector3(x,y,z);const mix=(A,B,k)=>[A[0].clone().lerp(B[0],k),A[1].clone().lerp(B[1],k)];
const cams=t=>{const p=pos(t),q=smooth(t,.4);let c;
 if(t<M.down+3.0){const k=sm(1,M.down+3,t);c=[v3(lerp(64,60,k),lerp(-30,-32,k),lerp(20,16,k)),q.clone().add(v3(0,1,0))];return[...c,58]}
 if(t<M.in-.1){c=camAt(t,13.5,12);return[...c,66]}
 if(t<M.leave+.15){const k=sm(M.in-.1,M.leave,t);c=[v3(lerp(6.5,5.6,k),lerp(-83.4,-83.9,k),lerp(37,35,k)),q.clone().lerp(v3(2.5,-84,14),.35)];return[...c,64]}
 if(t<M.hole+.1){const k=sm(M.leave,M.hole,t);c=[v3(lerp(-4.6,-3.4,k),-84.6+k*.8,lerp(18.2,17.2,k)),v3(2.2,lerp(-86,-85.4,k),24.4)];return[...c,60]}
 if(t<M.up+.9){const k=t-M.hole;c=[v3(-25.0-k*1.2,-84.6+k*.5,15.2-k*.5),v3(lerp(-15.5,-20,sm(.6,1.9,k)),-83.4+Math.max(0,k-1.1)*5,24)];return[...c,60]}
 if(t<M.last+.35){const k=sm(M.up+.9,M.last+.35,t);c=[q.clone().add(v3(10,-13,7)),q.clone().add(v3(0,3.5,0))];return[...c,66]}
 c=[v3(-28,-7.5,20),v3(-36,Math.min(q.y,1)-1,8.5)];return[...c,58]};
const line=(t,b)=>b<=.3?'Your chest is burning.':'';
window.frame=async(i,at)=>{const t=at??T0+i/FPS,f=fr(t),F=f.b;const lit=sm(M.along-1.2,M.along-.4,t);V.set(F,[0,0,0],lit*(1-.75*sm(-40,-12,F[1]))*(.94+.06*Math.sin(t*5.3)));bub.set(t);
 const st=M.out+.42;const p=pos(t);let h=hole.clone().add(v3(-.6+Math.sin(t*.9)*.4,2.2,-1.6)),gape=.15;if(t>st-.75&&t<st){h=hole.clone().add(v3(-.4,4.0,-1.8));gape=.8}const tg=pos(st+.17).add(v3(.9,-1.5,.2));if(t>=st){const k=t<st+.2?sm(st,st+.17,t):1-sm(st+.35,st+1.5,t);const a=hole.clone().add(v3(-.4,4.0,-1.8)),d=tg.clone().sub(hole);if(d.length()>12)d.setLength(12);h=a.lerp(hole.clone().add(d),k);gape=t<st+.2?1:.25}eel.show(t>M.leave+3);eel.set(hole,h,t,gape,p);
 const [c,l,fov]=cams(t);K.look(c.toArray(),l.toArray(),fov);f1.set(t);f2.set(t);window.shadowAt=v3(p.x*.5,Y+10,p.z*.5+5);K.last.uniforms.fade.value=sm(0,.4,t-T0)*(at===undefined?1:1);K.draw(t);
 const depth=Math.max(0,-p.y),br=f.br/55;let pr=null;const hs=M.leave+.5;if(t>M.leave&&t<M.leave+3.2){const w=v3(2.2,Y+4.1,26.6).project(K.cam);pr=['Drowned chest',sm(0,1,(t-hs)/2.6)*0+Math.max(0,Math.min(1,(t-hs)/2.6)),(w.x*.5+.5)*K.W,(-w.y*.5+.5)*K.H]}
 hud({depth,breath:br,cold:.08+t*.012,line:p.y<-1?line(t,br):'',prompt:pr,a:sm(1.6,2.4,t)})};
