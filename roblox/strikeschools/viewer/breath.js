// The stage for BreathFX outside Studio: a hillside, a stand-in drake and a man running ahead of the breath, for scale.
import * as T from './node_modules/three/build/three.module.js';
import {gameView} from './game.js';
const Q=new URLSearchParams(location.search),night=Q.get('night')=='1',view=Q.get('view'),kind=Q.get('kind');
const gl=window.gl=new T.WebGLRenderer({antialias:true,preserveDrawingBuffer:true});gl.setSize(1280,720);gl.toneMapping=T.NoToneMapping;gl.shadowMap.enabled=true;document.body.append(gl.domElement);
const sc=new T.Scene(),cam=new T.PerspectiveCamera(50,1280/720,.1,400);
sc.background=new T.Color('#1b1a2a');sc.fog=new T.Fog('#1b1a2a',60,170);
const sun=new T.DirectionalLight('#ffe6c8',2.2);sun.position.set(-30,34,20);sun.castShadow=true;sun.shadow.mapSize.set(2048,2048);Object.assign(sun.shadow.camera,{left:-50,right:50,top:50,bottom:-50,far:140});sc.add(sun);
const hemi=new T.HemisphereLight('#c9b6cf','#4c5134',1.3);sc.add(hemi);
if(night){sun.color.set('#8090c0');sun.intensity=.35;hemi.color.set('#3a3d60');hemi.groundColor.set('#15150f');hemi.intensity=.7}
const mat=c=>new T.MeshStandardMaterial({color:c,roughness:1,flatShading:true});
const g=new T.PlaneGeometry(300,300,100,100).toNonIndexed();g.rotateX(-Math.PI/2);{const c=[];for(let i=0;i<g.attributes.position.count;i+=3){const v=.85+.3*Math.random(),k=new T.Color('#55663a').multiplyScalar(v);for(let j=0;j<3;j++)c.push(k.r,k.g,k.b)}g.setAttribute('color',new T.Float32BufferAttribute(c,3))}
const ground=new T.Mesh(g,new T.MeshStandardMaterial({vertexColors:true,roughness:1}));ground.receiveShadow=true;sc.add(ground);
const part=(geo,c)=>{const m=new T.Mesh(geo,mat(c));m.castShadow=true;sc.add(m);return m};
const head=part(new T.ConeGeometry(1.5,5,6),'#4b4740'),neck=part(new T.CylinderGeometry(1.1,2.1,1,7),'#4b4740'),body=part(new T.SphereGeometry(6,9,7),'#443f39');body.position.set(-17,8,0);body.scale.set(1.6,1,1);
for(const[x,z]of[[-11,4],[-11,-4],[-23,4],[-23,-4]]){const l=part(new T.CylinderGeometry(1,1.3,8,6),'#3f3a35');l.position.set(x,4,z)}
const man=new T.Group();for(const[w,h,d,y]of[[2,2,1,3],[1.2,1.2,1.2,4.6],[1.6,2,.9,1]]){const m=new T.Mesh(new T.BoxGeometry(w,h,d),mat('#8d6b4a'));m.position.y=y;m.castShadow=true;man.add(m)}sc.add(man);
const eye={'':[16,13,47],hunter:[44,6,16],front:[62,9,-6]}[view]||[16,13,47],look={'':[17,4,0],hunter:[6,5,0],front:[10,5,2]}[view]||[17,4,0];
cam.position.set(...eye);cam.lookAt(...look);
const url='g_breath.json',D=await(await fetch(url)).json();const step=await gameView(T,sc,cam,url,{night,sun,hemi});sc.fog.near=70;sc.fog.far=190;
// the ice points: a wedge that runs up to one corner, as Roblox draws CornerWedgePart
const wedge=new T.BufferGeometry();{const a=[-.5,-.5,-.5],b=[.5,-.5,-.5],c=[.5,-.5,.5],d=[-.5,-.5,.5],e=[.5,.5,-.5];wedge.setAttribute('position',new T.Float32BufferAttribute([a,b,c,a,c,d,a,e,b,b,e,c,c,e,d,d,e,a].flat(),3));wedge.computeVertexNormals()}
const ice=[];const draw=t=>{step(t);const f=D.frames[Math.max(0,Math.min(D.frames.length-1,Math.round(t*D.fps)))];
 (f.ice||[]).forEach((a,i)=>{let o=ice[i];if(!o){o=new T.Mesh(wedge,new T.MeshStandardMaterial({roughness:.25,transparent:true,side:T.DoubleSide,flatShading:true}));o.castShadow=true;sc.add(o);ice.push(o)}o.visible=true;o.material.color.setRGB(a[15],a[16],a[17],T.SRGBColorSpace);o.material.opacity=1-a[18];
  const X=new T.Vector3(...a.slice(3,6)),Y=new T.Vector3(...a.slice(6,9)),Z=new T.Vector3(...a.slice(9,12));o.matrixAutoUpdate=false;o.matrix.makeBasis(X.multiplyScalar(a[12]),Y.multiplyScalar(a[13]),Z.multiplyScalar(a[14])).setPosition(a[0],a[1],a[2])});for(let i=(f.ice||[]).length;i<ice.length;i++)ice[i].visible=false;
 const m=new T.Vector3(...f.mouth.slice(0,3)),w=new T.Vector3(...f.mouth.slice(3));head.position.copy(m).addScaledVector(w,-2.4);head.quaternion.setFromUnitVectors(new T.Vector3(0,1,0),w);
 const s=new T.Vector3(-9,9,0),b=m.clone().addScaledVector(w,-4.5),d=b.clone().sub(s);neck.scale.set(1,d.length(),1);neck.position.copy(s).addScaledVector(d,.5);neck.quaternion.setFromUnitVectors(new T.Vector3(0,1,0),d.normalize());
 const u=Math.max(0,Math.min(1,(t-.5)/2.1)),yaw=(kind=='fire'?-6+57*u*u*(3-2*u)+8:24+30*u)*Math.PI/180;man.position.set(Math.cos(yaw)*24,0,Math.sin(yaw)*24);man.rotation.y=-yaw;
 gl.render(sc,cam)};window.draw=draw;draw(0);window.ready=true;
