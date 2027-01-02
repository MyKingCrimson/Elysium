// Strike preview in a real 3D scene: blocky fighters, swinging sword, fire built the way Roblox builds it
// (Beam ribbon for the cut, ParticleEmitter-style flipbook flames, embers, smoke, one PointLight).
import * as T from './node_modules/three/build/three.module.js';
import {MarchingCubes} from './mc.js'; // copy of three/examples/jsm/objects/MarchingCubes.js with its 'three' import pointed at ./node_modules/three/build/three.module.js
const Q=new URLSearchParams(location.search), MODE=Q.get('m')||'fire', GREY=Q.get('grey')=='1';
let seed=7;const R=()=>{seed=(seed*16807)%2147483647;return seed/2147483647};
const cl=(x,a=0,b=1)=>Math.min(b,Math.max(a,x)),ss=(a,b,x)=>{x=cl((x-a)/(b-a));return x*x*(3-2*x)};
const r=new T.WebGLRenderer({antialias:true,preserveDrawingBuffer:true});r.setSize(1280,720);r.shadowMap.enabled=true;r.shadowMap.type=T.PCFSoftShadowMap;document.body.appendChild(r.domElement);
const NIGHT=Q.get('night')=='1';const SKY=NIGHT?'#1b1a2a':'#8f7f8c';const sc=new T.Scene();sc.background=new T.Color(SKY);sc.fog=new T.Fog(SKY,26,80);
const cam=new T.PerspectiveCamera(40,16/9,.1,200);
const sun=new T.DirectionalLight('#ffd9b0',2.4);sun.position.set(-17,11,7);sun.castShadow=true;sun.shadow.mapSize.set(2048,2048);Object.assign(sun.shadow.camera,{left:-15,right:15,top:15,bottom:-15});sc.add(sun);
const hemi=new T.HemisphereLight('#c9b6cf','#4c5134',1.3);sc.add(hemi);if(NIGHT){sun.color.set('#8090c0');sun.intensity=.25;hemi.color.set('#3a3d60');hemi.groundColor.set('#15150f');hemi.intensity=.5}
const gg=new T.PlaneGeometry(120,90,120,90).toNonIndexed();gg.rotateX(-Math.PI/2);
{const p=gg.attributes.position,m={};for(let i=0;i<p.count;i++){const k=p.getX(i).toFixed(2)+','+p.getZ(i).toFixed(2);if(!(k in m))m[k]=(R()-.5)*.22;p.setY(i,m[k]-.05)}gg.computeVertexNormals()}
{const p=gg.attributes.position,c=[],a=new T.Color('#6f7a48'),b=new T.Color('#7c8450');for(let i=0;i<p.count;i+=3){const q=a.clone().lerp(b,R());for(let k=0;k<3;k++)c.push(q.r,q.g,q.b)}gg.setAttribute('color',new T.Float32BufferAttribute(c,3))}
const ground=new T.Mesh(gg,new T.MeshStandardMaterial({vertexColors:true,roughness:1,flatShading:true}));ground.receiveShadow=true;sc.add(ground);
for(let i=0;i<14;i++){const h=new T.Mesh(new T.ConeGeometry(9+R()*9,6+R()*8,5),new T.MeshStandardMaterial({color:'#75697a',flatShading:true}));h.position.set(-70+i*11,0,-48-R()*12);sc.add(h)}
{const NB=3600,bg=new T.ConeGeometry(.075,.95,3);bg.translate(0,.47,0);const g=new T.InstancedMesh(bg,new T.MeshStandardMaterial({color:'#fff',flatShading:true}),NB);g.receiveShadow=true;const M=new T.Matrix4(),E=new T.Euler(),Qq=new T.Quaternion();
 for(let i=0;i<NB;i++){const x=(R()-.5)*40+1,z=(R()-.6)*30;E.set((R()-.5)*.3,R()*6.3,(R()-.5)*.3);Qq.setFromEuler(E);M.compose(new T.Vector3(x,-.05,z),Qq,new T.Vector3(1,.45+R()*.9,1));g.setMatrixAt(i,M);g.setColorAt(i,new T.Color('#7d8a4c').lerp(new T.Color('#a5a062'),R()))}sc.add(g)}
function fig(face,shirt,trous,skin='#b07a55'){const g=new T.Group(),m=c=>new T.MeshStandardMaterial({color:c,roughness:.95});const b=(w,h,d,c,px,py,pz=0)=>{const o=new T.Mesh(new T.BoxGeometry(w,h,d),m(c));o.position.set(px,py,pz);o.castShadow=true;o.receiveShadow=true;g.add(o);return o};
 g.p={};b(.96,2,.96,trous,-.5,1);b(.96,2,.96,trous,.5,1);b(2,2,1,shirt,0,3);g.p.h=b(1.15,1.15,1.1,skin,0,4.62);b(1.25,.42,1.2,'#1d1817',0,5.2);
 const arm=s=>{const a=new T.Group();a.position.set(s*1.48,3.85,0);const o=new T.Mesh(new T.BoxGeometry(.9,1.2,.95),m(shirt));o.position.y=-.45;const q=new T.Mesh(new T.BoxGeometry(.88,.85,.93),m(skin));q.position.y=-1.45;[o,q].forEach(k=>{k.castShadow=true;a.add(k)});g.add(a);return a};g.p.l=arm(-1);g.p.r=arm(1);g.rotation.y=face;sc.add(g);return g}
const hero=fig(Math.PI/2,'#5b4b52','#2f2a2e');hero.position.set(0,0,0);
const foe=fig(-Math.PI/2,'#8c7a62','#4a3b30');foe.position.set(4.3,0,.4);
// sword in the hero's arm (the arm at local x=-1.48 after facing +x is the near-side arm)
const ARM=hero.p.l;const sword=new T.Group();ARM.add(sword);
{const st=new T.MeshStandardMaterial({color:'#9a9aa2',metalness:.8,roughness:.32}),gr=new T.MeshStandardMaterial({color:'#5a3a2a',roughness:.8});
 const bl=new T.Mesh(new T.BoxGeometry(.2,3.3,.07),st);bl.position.y=-1.95-1.85;bl.castShadow=true;sword.add(bl);
 const gd=new T.Mesh(new T.BoxGeometry(.75,.13,.18),st);gd.position.y=-2.05;sword.add(gd);const hd=new T.Mesh(new T.BoxGeometry(.14,.6,.14),gr);hd.position.y=-1.72;sword.add(hd)}
const HAND=new T.Vector3(0,-2.1,0),TIPL=new T.Vector3(0,-5.5,0);
// ---- swing: the arm turns round a tilted axis through the shoulder
const AX=new T.Vector3(-1,.25,.35).normalize(), BASE=new T.Quaternion().setFromEuler(new T.Euler(-Math.PI/2,0,0));
const IDLE=new T.Quaternion().setFromEuler(new T.Euler(-.35,0,.1));
const T0=.30,TW=.50,TS=.62,TF=.80,TR=1.25; // windup start, strike start, strike end, follow end, recovered
const A0=1.55,A1=-1.3,A2=-1.6;
const CP=.8,CN=3,PULLF=.24,FEND=2*.8+.62+.6;const TILT=[.55,-.6,.1];function armQ(t){if(MODE=='bloodf'){const RX=k=>new T.Quaternion().setFromAxisAngle(new T.Vector3(1,0,0),TILT[k]);const n=(Q.get('brk')=='1'?2:CN);const k=Math.min(n-1,Math.floor(t/CP)),tl=t-k*CP;const sw=(a,k)=>RX(k).multiply(new T.Quaternion().setFromAxisAngle(AX,a)).multiply(BASE);const tq=(tl,k)=>{const u=ss(TF,TR,tl);if(tl<T0)return IDLE.clone();if(tl<TW)return IDLE.clone().slerp(sw(A0,k),ss(T0,TW,tl));if(tl<TS){const x=(tl-TW)/(TS-TW);const e=x<.5?2*x*x:1-2*(1-x)*(1-x);return sw(A0+(A1-A0)*e,k)}if(tl<TF)return sw(A1+(A2-A1)*ss(TS,TF,tl),k);return sw(A2,k).slerp(IDLE,u)};
 if(k>0&&tl<TW)return tq(CP-.001,k-1).slerp(sw(A0,k),ss(0,TW-.03,tl));const te=FEND;if(Q.get('brk')!='1'&&t>te){const at=tq(te-k*CP,k),up=sw(A0+(A1-A0)*PULLF,2);const u=ss(te,te+.32,t);const side=new T.Quaternion().setFromAxisAngle(new T.Vector3(0,1,0),-1.5*Math.sin(Math.PI*u));return side.multiply(at.slerp(up,u)).slerp(IDLE,ss(te+1.35,te+1.75,t))}return tq(tl,k)}
 if(BC){const k=Math.min((Q.get("brk")=="1"?2:CN)-1,Math.floor(t/CP));const tl=t-k*CP;if(k>0&&tl<TW){const sw=a=>new T.Quaternion().setFromAxisAngle(AX,a).multiply(BASE);return armQ1(CP-.001).slerp(sw(A0),ss(0,TW-.03,tl))}const te=(CN-1)*CP+TS+.505;if(Q.get('brk')!='1'&&t>te){const sw=a=>new T.Quaternion().setFromAxisAngle(AX,a).multiply(BASE);const at=armQ1(te-(CN-1)*CP);const up=sw(A0+(A1-A0)*PULLF);const u=ss(te,te+.32,t);const side=new T.Quaternion().setFromAxisAngle(new T.Vector3(0,1,0),-1.5*Math.sin(Math.PI*u));return side.multiply(at.slerp(up,u)).slerp(IDLE,ss(te+.85,te+1.25,t))}return armQ1(tl)}return armQ1(t)}
function armQ1(t){const q=new T.Quaternion();
 if(t<T0)return IDLE.clone();
 const sw=a=>new T.Quaternion().setFromAxisAngle(AX,a).multiply(BASE);
 if(t<TW)return IDLE.clone().slerp(sw(A0),ss(T0,TW,t));
 if(t<TS){const k=(t-TW)/(TS-TW);const e=k<.5?2*k*k:1-2*(1-k)*(1-k);return sw(A0+(A1-A0)*e)}
 if(t<TF)return sw(A1+(A2-A1)*ss(TS,TF,t));
 return sw(A2).slerp(IDLE,ss(TF,TR,t))}
const W=v=>v.clone().applyMatrix4(ARM.matrixWorld);
// ---- noise for the shaders
const NOISE=`float h(vec2 p){return fract(sin(dot(p,vec2(12.9898,78.233)))*43758.5453);}
float vn(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);}
float fbm(vec2 p){float a=.5,s=0.;for(int i=0;i<4;i++){s+=a*vn(p);p*=2.03;a*=.5;}return s;}`;
// ---- the cut: a Beam-like ribbon over the last samples, near-white, gone in ~0.1 s (plain keeps it longer and wider)
const CUTLIFE=MODE=='plain'?.24:.10;const STORM=MODE=='storm';const SEA=MODE=='sea';const HOLY=MODE=='holy';const FLOW=MODE=='flow';
const cutMat=new T.ShaderMaterial({transparent:true,depthWrite:false,blending:T.AdditiveBlending,side:T.DoubleSide,uniforms:{t:{value:0},plain:{value:MODE=='plain'?1:0},storm:{value:MODE=='storm'?1:0},sea:{value:(MODE=='sea'||MODE=='flow')?1:0},holy:{value:(MODE=='holy'||MODE=='blood'||MODE=='bloodc')?1:0}},
 vertexShader:`attribute vec2 q;varying vec2 v;void main(){v=q;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}`,
 fragmentShader:NOISE+`uniform float t,plain,storm,sea,holy;varying vec2 v;void main(){float age=v.x,a=v.y;float life=1.-age;
  if(life<=0.)discard;float edge=pow(a,mix(2.2,1.4,plain));float streak=mix(.75,1.,fbm(vec2(a*mix(9.,14.,plain),age*2.)));
  float al=edge*pow(life,mix(1.6,1.1,plain))*streak*mix(1.,1.15,plain);vec3 c=mix(mix(vec3(1.,.55,.2),vec3(1.,.95,.85),smoothstep(.4,.95,a)),vec3(1.),plain);c=mix(c,mix(vec3(.72,.66,1.),vec3(.97,.96,1.),smoothstep(.4,.95,a)),storm);c=mix(c,mix(vec3(.55,.85,.9),vec3(.95,1.,1.),smoothstep(.4,.95,a)),sea);gl_FragColor=vec4(c*al*mix(1.,.45,storm)*mix(1.,.22,sea)*(1.-holy),1.);}`});
const bodyMat=new T.ShaderMaterial({transparent:true,depthWrite:false,blending:T.CustomBlending,blendSrc:T.OneFactor,blendDst:T.OneMinusSrcAlphaFactor,side:T.DoubleSide,uniforms:{t:{value:0}},
 vertexShader:`attribute vec2 q;attribute float s;varying vec2 v;varying float sx;void main(){v=q;sx=s;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}`,
 fragmentShader:NOISE+`uniform float t;varying vec2 v;varying float sx;void main(){float L=v.x,a=v.y;if(L>=1.)discard;
  float n=fbm(vec2(sx*1.6-t*7.,a*3.));float sh=smoothstep(0.,.55,a)*smoothstep(1.,.8,a);float k=sh*(.45+n*.8);float cut=.25+L*.8;float m=smoothstep(cut,cut+.3,k);if(m<=0.)discard;
  vec3 c=mix(vec3(.42,.06,.02),vec3(1.,.45,.1),smoothstep(.2,.85,a));c=mix(c,vec3(1.,.85,.6),smoothstep(.8,.97,a)*(1.-L));float al=m*.75*(1.-L*.5);gl_FragColor=vec4(c*al,al);}`});
const bodyGeo=new T.BufferGeometry();const bodyM=new T.Mesh(bodyGeo,bodyMat);bodyM.frustumCulled=false;bodyM.renderOrder=1.5;if(MODE=='fire')sc.add(bodyM);
const cutGeo=new T.BufferGeometry();const cut=new T.Mesh(cutGeo,cutMat);cut.frustumCulled=false;sc.add(cut);
// ---- flame particles (flipbook-like eroding puffs), embers, smoke
const PMAX=400;
function quadGeo(){const g=new T.BufferGeometry();const n=PMAX*4;g.setAttribute('position',new T.BufferAttribute(new Float32Array(n*3),3));g.setAttribute('corner',new T.BufferAttribute(new Float32Array(n*2),2));g.setAttribute('pd',new T.BufferAttribute(new Float32Array(n*4),4));g.setAttribute('vel',new T.BufferAttribute(new Float32Array(n*3),3));const id=[];for(let i=0;i<PMAX;i++){const a=i*4;id.push(a,a+1,a+2,a,a+2,a+3)}g.setIndex(id);return g}
const PV=`uniform float widen;attribute vec2 corner;attribute vec4 pd;attribute vec3 vel;varying vec2 vu;varying vec4 d;void main(){d=pd;vu=corner*.5+.5;
 vec3 vd=normalize(cameraPosition-position);vec3 ax=length(vel)>.01?normalize(vel):vec3(0,1,0);ax=normalize(ax-vd*dot(ax,vd)+vec3(0,.001,0));vec3 sd=normalize(cross(ax,vd));
 float sz=pd.z;vec3 w=position+sd*corner.x*sz*widen+ax*(corner.y+.6)*sz*pd.w;gl_Position=projectionMatrix*viewMatrix*vec4(w,1.);}`;
const FLAMEF=NOISE+`uniform float t;uniform float pass;varying vec2 vu;varying vec4 d;void main(){float L=d.x,sd=d.y;vec2 q=vu;q.x=mix(q.x,1.-q.x,step(.5,fract(sd*7.31)));
  q.x+=(fbm(vec2(q.x*2.+sd*9.,q.y*2.-t*3.))-.5)*.55*q.y;
  float n=fbm(vec2(q.x*4.5+sd*17.,q.y*3.2-t*5.5-sd*4.));float n2=fbm(vec2(q.x*9.+sd*3.,q.y*6.-t*8.));
  float shape=clamp(1.-abs(q.x-.5)*2.3,0.,1.);shape=pow(shape,.7)*smoothstep(0.,.15,q.y);
  float f=shape*(1.25-q.y)*1.5-(n*.95+n2*.35)*(.35+q.y*.9);float foot=smoothstep(.0,.4,vu.y);
  float I=f-L*.75-(1.-q.y)*L*.75;if(I<=0.)discard;float m=smoothstep(0.,.3,I)*foot;
  if(pass<.5){vec3 c=mix(vec3(.5,.08,.02),vec3(.95,.32,.06),smoothstep(.0,.4,I));float al=m*.55;gl_FragColor=vec4(c*al,al);}
  else{float core=smoothstep(.1,.75,I)*foot;vec3 c=mix(vec3(.9,.34,.06),vec3(1.,.68,.25),smoothstep(.35,.9,I));c=mix(c,vec3(1.,.92,.75),(1.-smoothstep(0.,.15,L))*smoothstep(.5,.9,I));gl_FragColor=vec4(c*core*.8,1.);}}`;
const flameMat=new T.ShaderMaterial({transparent:true,depthWrite:false,blending:T.CustomBlending,blendSrc:T.OneFactor,blendDst:T.OneMinusSrcAlphaFactor,uniforms:{t:{value:0},pass:{value:0},widen:{value:1.5}},vertexShader:PV,fragmentShader:FLAMEF});
const flameHot=new T.ShaderMaterial({transparent:true,depthWrite:false,blending:T.AdditiveBlending,uniforms:{t:{value:0},pass:{value:1},widen:{value:1}},vertexShader:PV,fragmentShader:FLAMEF});
const emberMat=new T.ShaderMaterial({transparent:true,depthWrite:false,blending:T.AdditiveBlending,uniforms:{t:{value:0},widen:{value:1}},vertexShader:PV,
 fragmentShader:`varying vec2 vu;varying vec4 d;void main(){float r=length(vu-.5)*2.;float a=smoothstep(1.,.0,r);float fl=.6+.4*sin(d.y*40.+d.x*30.);gl_FragColor=vec4(vec3(1.,.62,.25)*a*a*fl*(1.-d.x),1.);}`});
const smokeMat=new T.ShaderMaterial({transparent:true,depthWrite:false,uniforms:{t:{value:0},widen:{value:1}},vertexShader:PV,
 fragmentShader:NOISE+`uniform float t;varying vec2 vu;varying vec4 d;void main(){float r=length(vu-vec2(.5,.45))*2.;float n=fbm(vu*3.+vec2(d.y*9.,-t*1.5));float a=smoothstep(1.,.2,r+n*.5-.2)*sin(3.1416*d.x)*.08;if(a<=0.)discard;gl_FragColor=vec4(vec3(.16,.14,.14),a);}`});
const sets={flame:{mat:flameMat,list:[]},ember:{mat:emberMat,list:[]},smoke:{mat:smokeMat,list:[]}};
for(const k in sets){const s=sets[k];s.geo=quadGeo();s.mesh=new T.Mesh(s.geo,s.mat);s.mesh.frustumCulled=false;sc.add(s.mesh)}
sets.smoke.mesh.renderOrder=1;sets.flame.mesh.renderOrder=2;sets.ember.mesh.renderOrder=4;{const hm=new T.Mesh(sets.flame.geo,flameHot);hm.frustumCulled=false;hm.renderOrder=3;sc.add(hm)}
const glow=new T.PointLight('#ff7a30',0,14,1.4);sc.add(glow);
// ---- storm: bolts that are there in one frame, gone, back in a new shape (pooled Beams in Roblox)
const boltMat=new T.ShaderMaterial({side:T.DoubleSide,transparent:true,depthWrite:false,depthTest:true,blending:T.AdditiveBlending,uniforms:{k:{value:1}},
 vertexShader:`attribute float a;attribute float w;varying float va;varying float vw;void main(){va=a;vw=w;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}`,
 fragmentShader:`uniform float k;varying float va;varying float vw;void main(){float x=abs(va);float core=1.-smoothstep(.05,.14,x);float glow=exp(-x*x*3.5)*.5+exp(-x*x*14.)*.35;
  vec3 c=vec3(.6,.52,1.)*glow*k+vec3(1.,.98,1.)*core*1.5*k*k*k;gl_FragColor=vec4(c,1.);}`});
const boltGeo=new T.BufferGeometry();const boltM=new T.Mesh(boltGeo,boltMat);boltM.frustumCulled=false;boltM.renderOrder=5;if(STORM)sc.add(boltM);
const flash=new T.PointLight('#c8c0ff',0,16,1.2);if(STORM)sc.add(flash);
const arcPts=[];let boltSeed=1;
function frac(pts,rs){let p=pts.map(v=>v.clone());for(const rough of rs){const q=[p[0]];for(let i=0;i<p.length-1;i++){const a=p[i],b=p[i+1],L=a.distanceTo(b);const m=a.clone().lerp(b,.35+R()*.3);m.add(new T.Vector3(R()-.5,R()-.5,R()-.5).multiplyScalar(L*rough*2));q.push(m,b)}p=q}return p}
// continuous camera-facing strip; side vector from the averaged tangent so kinks stay sharp without twisting
function strip(list){const pos=[],aa=[],ww=[],id=[];const cp=cam.position;
 for(const {pts,w0,w1} of list){const n=pts.length-1,k0=pos.length/3;let pn=null;for(let i=0;i<=n;i++){const p=pts[i];const tg=pts[Math.min(i+1,n)].clone().sub(pts[Math.max(i-1,0)]).normalize();
   const nv=tg.clone().cross(cp.clone().sub(p).normalize()).normalize();if(pn&&nv.dot(pn)<0)nv.negate();pn=nv.clone();const wd=w0+(w1-w0)*i/n;
   pos.push(p.x+nv.x*wd,p.y+nv.y*wd,p.z+nv.z*wd,p.x-nv.x*wd,p.y-nv.y*wd,p.z-nv.z*wd);aa.push(1,-1);ww.push(wd,wd);
   if(i<n){const k=k0+i*2;id.push(k,k+1,k+2,k+1,k+3,k+2)}}}
 boltGeo.setAttribute('position',new T.Float32BufferAttribute(pos,3));boltGeo.setAttribute('a',new T.Float32BufferAttribute(aa,1));boltGeo.setAttribute('w',new T.Float32BufferAttribute(ww,1));boltGeo.setIndex(id)}
// safety: ONE hard light flash at contact, then a smooth fade; the bolt never goes dark between shapes (no strobing)
const FL0=TW+.075, SHAPES=[0,.067,.134,.2], BOLTLIFE=.24;
let lastShape=-1,curList=[],contactP=null;const sparks=[];
function storm(t){if(!STORM)return;const rt=t-FL0;
 if(rt<0||rt>.5||arcPts.length<4){boltGeo.setDrawRange(0,0);flash.intensity=0;hemi.intensity=NIGHT?.5:1.3;return}
 let idx=0;SHAPES.forEach((f,i)=>{if(rt>=f)idx=i});const k=Math.max(0,1-rt/BOLTLIFE);
 if(idx!==lastShape&&rt<BOLTLIFE){lastShape=idx;seed=1000+idx*77;const i0=Math.floor(arcPts.length*.3);const base=[];const nb0=4;for(let j=0;j<=nb0;j++)base.push(arcPts[Math.round(i0+(arcPts.length-1-i0)*j/nb0)].clone());
  const main=frac(base,[.32,.22,.05,.03]);main.reverse(); // index 0 = blade end (thick), tail thin
  curList=[{pts:main,w0:.9,w1:.12}];
  // contact point: main-bolt point nearest the foe's front
  let best=null,bd=1e9;for(const p of main){const d=Math.abs(p.x-(foe.position.x-.55))+Math.max(0,Math.abs(p.y-3)-2);if(d<bd){bd=d;best=p}}
  const nb=2+(idx%2);for(let b=0;b<nb;b++){const kind=(b+idx)%3;const lo=main.filter(p=>p.y<4.5);const pool=lo.length>4?lo:main;let st=pool[Math.floor(R()*pool.length*.9)];let end;
   if(kind==2){st=W(TIPL).lerp(W(HAND),.25+R()*.35);end=pool[Math.floor(R()*pool.length)].clone()}
   else if(kind==0)end=new T.Vector3(st.x+(R()-.5)*1.2,0,st.z+(R()-.5)*1.2);else end=new T.Vector3(foe.position.x-.55,Math.max(1,Math.min(4.8,st.y+(R()-.5)*1.5)),foe.position.z+(R()-.5)*.8);
   if(st.distanceTo(end)>3.5)end=st.clone().lerp(end,3.5/st.distanceTo(end));
   curList.push({pts:frac([st,end],[.3,.2,.06]),w0:.36,w1:0});
   if(kind==0&&idx==0)for(let j=0;j<4;j++)sparks.push({p:end.clone().setY(.05),v:new T.Vector3((R()-.5)*5,3+R()*3,(R()-.5)*5),b:rt})}
  if(idx==0&&best&&bd<1.2){contactP=best.clone();contactP.x=foe.position.x-.55}
  strip(curList)}
 // extra pieces drawn this frame: contact star (first 0.12 s) and falling ground sparks (0.35 s)
 const extra=[];if(contactP&&rt<.12){seed=500+idx;for(let j=0;j<5;j++){const d=new T.Vector3(-.3,(R()-.5)*2,(R()-.5)*2).normalize().multiplyScalar(.35+R()*.3);extra.push({pts:frac([contactP,contactP.clone().add(d)],[.25]),w0:.22,w1:0})}}
 for(const sp of sparks){const a=rt-sp.b;if(a<0||a>.35)continue;const p=sp.p.clone().addScaledVector(sp.v,a);p.y-=9*a*a;if(p.y<0)continue;const v=sp.v.clone();v.y-=18*a;extra.push({pts:[p,p.clone().addScaledVector(v,-.025)],w0:.07,w1:.02})}
 strip(rt<BOLTLIFE?curList.concat(extra):extra);boltGeo.setDrawRange(0,Infinity);boltMat.uniforms.k.value=rt<BOLTLIFE?k:.6;
 // light: one hard flash on the contact frame, then a smooth fade over 0.2 s
 const L=rt<.034?1:Math.max(0,1-(rt-.034)/.2)*.55;const c=new T.Vector3();curList[0].pts.forEach(p=>c.add(p));c.divideScalar(curList[0].pts.length);flash.position.copy(c);flash.intensity=26*L;hemi.intensity=(NIGHT?.5:1.3)*(1+.3*L*(rt<.034?1:.3))}
// ---- sea: a breaking wave thrown off the cut. Body pass (tide blue, ~0.6 opacity) then a foam pass on top (two emitters in Roblox).
// cards have round lumps and fingers with blob tips (fire has points, water has round ends); crest overtakes, curls, drops hard,
// lands as a low crown of fingers + a spreading foam patch. No glow, no light; foam keeps a small constant brightness at night.
const SEAF=`uniform float night,pass;varying vec2 vu;varying vec4 vp;
 float h1(float x){return fract(sin(x*91.7)*43758.5453);}
 float h(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
 float n(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);}
 float smin(float a,float b,float k){float r=clamp(.5+.5*(b-a)/k,0.,1.);return mix(b,a,r)-k*r*(1.-r);}
 float cap(vec2 p,vec2 a,vec2 b,float r){vec2 pa=p-a,ba=b-a;float t=clamp(dot(pa,ba)/dot(ba,ba),0.,1.);return length(pa-ba*t)-r;}
 // lumpy sheet + nf fingers reaching toward +y with round blobs on the tips
 float wave(vec2 q,float sd,float nf,float base,float reach){float d=length(q/vec2(.8,.5)-vec2(0.,base/.5))*.5-.5*.5;
  for(int i=0;i<8;i++){if(float(i)>=nf)break;float fi=float(i);float x=-.72+1.44*(fi+.5)/nf+(h1(sd*13.+fi)-.5)*.12;float y=reach*(.55+.45*h1(sd*7.+fi*3.1));float r=.09+.06*h1(sd*3.+fi);
   d=smin(d,cap(q,vec2(x,base),vec2(x,y),r),.12);d=smin(d,length(q-vec2(x,y))-r*1.45,.05);}
  return d+(n(q*2.2+sd*9.)-.5)*.22+(n(q*5.+sd*3.)-.5)*.03;}
 void main(){float kind=vp.x,sd=vp.y,fade=vp.z,nfg=vp.w;vec2 q=vu*2.-1.;
  vec3 tide=mix(vec3(.24,.54,.68),vec3(.13,.30,.42),night),deep=mix(vec3(.10,.28,.42),vec3(.05,.13,.22),night),foamc=mix(vec3(.94,.97,.96),vec3(.70,.76,.82),night);
  float lace=smoothstep(.25,.65,n(vu*3.+sd*5.)*.7+n(vu*7.+sd)*.3);
  if(kind<.5||kind>.5&&kind<1.5){ // 0 card, 1 crown (fingers up from the ground)
   float d=kind<.5?wave(q,sd,nfg,-.1,.85):wave(vec2(q.x,q.y),sd,7.,-.75,.75);float inside=smoothstep(.02,-.02,d);if(inside<.01)discard;
   if(pass<.5){vec3 c=mix(deep,tide,smoothstep(-.8,.4,q.y));float al=.62*inside*fade;gl_FragColor=vec4(c*al,al);}
   else{float zone=smoothstep(-.2,-.02,d)*smoothstep(-.1,.35,q.y)+smoothstep(.45,.8,q.y)*.6;float fm=inside*clamp(zone,0.,1.)*lace;float al=.92*fm*fade;gl_FragColor=vec4(foamc*al,al);}
   return;}
  if(kind<2.5){ // 2 foam patch on the ground
   if(pass<.5)discard;float d=length(q)+(n(q*3.+sd*4.)-.5)*.45;float fm=(1.-smoothstep(.55,.95,d))*lace*(.5+.5*smoothstep(.2,.8,d));float al=.8*fm*fade;gl_FragColor=vec4(foamc*al,al);return;}
  // 3 drop: round, solid tide blue with a hard highlight; foam pass adds a thin bright rim
  float d=length(q);float inside=smoothstep(1.,.85,d);if(inside<.01)discard;
  if(pass<.5){float spec=smoothstep(.32,.18,length(q-vec2(-.3,.35)));vec3 c=mix(tide,vec3(1.),spec);float al=.85*inside*fade;gl_FragColor=vec4(c*al,al);}
  else discard;}`;
const SEAV=`attribute vec2 uv0;attribute vec4 pr;varying vec2 vu;varying vec4 vp;void main(){vu=uv0;vp=pr;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}`;
const mkSea=pass=>new T.ShaderMaterial({transparent:true,depthWrite:false,side:T.DoubleSide,blending:T.CustomBlending,blendSrc:T.OneFactor,blendDst:T.OneMinusSrcAlphaFactor,uniforms:{night:{value:NIGHT?1:0},pass:{value:pass}},vertexShader:SEAV,fragmentShader:SEAF});
const seaGeo=new T.BufferGeometry();const seaBody=new T.Mesh(seaGeo,mkSea(0)),seaFoam=new T.Mesh(seaGeo,mkSea(1));for(const m of[seaBody,seaFoam]){m.frustumCulled=false;if(SEA)sc.add(m)}seaBody.renderOrder=2.5;seaFoam.renderOrder=2.6;
const water=[];let seaAcc=0,seaArc=0,seaCaught=0;const G=24;
const nK=k=>water.filter(o=>o.k==k).length;
function seaDrop(p,v,big){if(nK('drop')>=15)return;const sz=[.12,.22,.35][big==null?Math.floor(R()*3):big];if(nK('drop')>=12)return;water.push({k:'drop',p:p.clone(),v:v.clone(),age:0,life:2,w:sz,sd:R()})}
// the airborne water is ONE surface: columns along the cut, each a 6-point cross-section that rises, curls forward and falls as a curtain.
// In Roblox: 3 modelled wave-crescent MeshParts (rising, curling, falling) swapped and scaled along the arc.
const cols=[];const NS=6;const toFoe=foe.position.clone().sub(hero.position).setY(0).normalize();
function seaEmit(t,hand,tip,ph,pt,vel){if(!SEA||!ph||t<TW||t>TS+.01)return;const dist=tip.distanceTo(pt);seaArc+=dist;
 if(seaArc>2.2){const base=hand.clone().lerp(tip,.92);const out=tip.clone().sub(hero.position).setY(0);const F=toFoe.clone(); /* curl toward the target, the same for every viewer */
  const rad=tip.clone().sub(hand).normalize();const U=rad.multiplyScalar(.6).add(new T.Vector3(0,.15,.55)).normalize(); /* rise partly out of the swing plane (fixed side) so it has a face from behind too */cols.push({t0:t,b:base,F,U,s:seaArc,landed:0,sd:R(),pts:[]})}
 if(!seaCaught){for(let k=0;k<=10;k++){const p=hand.clone().lerp(tip,.5+k*.05);if(p.x>foe.position.x-1.1&&p.y>.5&&p.y<5.2&&Math.abs(p.z-foe.position.z)<.9){seaCaught=1;
   for(let j=0;j<4;j++)seaDrop(new T.Vector3(foe.position.x-.6,2.1+R()*1.4,foe.position.z+(R()-.5)*1.2),new T.Vector3(-3-R()*4,1+R()*3,(R()-.5)*6));break}}}}
// section of one column at age a: base thrown slightly forward, sheet grows, lip curls over (curl runs along the cut because columns are born in order)
function section(c,a){const L=3.2*Math.min(1,a/.09)*(.9+.12*c.sd)+ (.55*Math.sin(c.s*.78+1.3)+.25*Math.sin(c.s*1.9+.4))*Math.min(1,a/.09),cu=3.3*smooth(.03,.15,a),fall=a>.14?.5*G*6*(a-.14)*(a-.14):0;
 const b=c.b.clone().addScaledVector(c.F,1.8*a+1.2*Math.max(0,a-.1));b.y+=Math.min(a,.14)*1.0-fall;const up=c.U;const P=[];let p=b.clone();P.push(p.clone());
 for(let j=1;j<NS;j++){const u=(j-.5)/(NS-1);const th=cu*Math.pow(Math.max(0,(u-.25)/.75),1.3);const d=up.clone().multiplyScalar(Math.cos(th)).addScaledVector(c.F,Math.sin(th)*1.1);p.addScaledVector(d,L/(NS-1));P.push(p.clone())}
 return P}
function smooth(e0,e1,x){const t=Math.min(1,Math.max(0,(x-e0)/(e1-e0)));return t*t*(3-2*t)}
function seaStep(){const add=[];const t=simT;
 for(const c of cols){const a=t-c.t0;if(a>.55)continue;c.pts=section(c,a);
  if(!c.fl&&a>.14&&R()<.35){c.fl=1;const lip=c.pts[NS-1];seaDrop(lip,c.F.clone().multiplyScalar(3+R()*2).add(new T.Vector3((R()-.5)*2,1+R()*1.5,(R()-.5)*2)))}
  if(!c.landed&&a>.1&&c.pts.some(q=>q.y<=.05)){c.landed=1;const g=c.pts[NS-1].clone().setY(0);
   if(nK('crown')<4&&!water.concat(add).some(o=>o.k=='crown'&&o.p.distanceTo(g)<1.3)){add.push({k:'crown',p:g,v:new T.Vector3(),age:0,life:.34,w:2.4,sd:R()});seaDrop(g.clone().setY(.4),new T.Vector3((R()-.5)*4,3+R()*2.5,(R()-.5)*4))}
   if(!water.concat(add).some(o=>o.k=='patch'&&o.p.distanceTo(g)<1.8)&&water.concat(add).filter(o=>o.k=='patch').length<3)add.push({k:'patch',p:g.clone().setY(.04),v:new T.Vector3(),age:0,life:.45,w:2,sd:R()})}}
 for(const o of water){o.age+=DT;
  if(false){}
  else if(o.k=='drop'){o.v.y-=G*DT;o.p.addScaledVector(o.v,DT);if(o.p.y<.05&&o.v.y<0)o.dead=1}}
 for(let i=water.length-1;i>=0;i--){const o=water[i];if(o.dead||o.age>o.life)water.splice(i,1)}water.push(...add)}
const waveMat=new T.ShaderMaterial({transparent:true,depthWrite:false,side:T.DoubleSide,blending:T.CustomBlending,blendSrc:T.OneFactor,blendDst:T.OneMinusSrcAlphaFactor,uniforms:{night:{value:NIGHT?1:0}},
 vertexShader:`attribute vec4 ws;varying vec4 vw;void main(){vw=ws;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}`,
 fragmentShader:`uniform float night;varying vec4 vw;
  float h(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
  float n(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);}
  void main(){float s=vw.x,u=vw.y,a=vw.z,e=vw.w; // s studs along the cut, u 0 base..1 lip, a column age, e studs to the nearer end of the sweep
   vec3 tide=mix(vec3(.30,.60,.74),vec3(.15,.33,.46),night),deep=mix(vec3(.04,.17,.30),vec3(.02,.08,.15),night),foamc=mix(vec3(.95,.98,.97),vec3(.72,.78,.84),night);
   // value: dark hollow just under the lip, lightening toward the base
   float hol=smoothstep(.3,.62,u)*(1.-smoothstep(.8,.92,u));vec3 c=mix(tide,deep,hol);c=mix(c,tide*1.15,(1.-smoothstep(0.,.35,u))*.5);
   // 8-10 curved flow streaks, light and dark, sliding along the sweep
   float st1=smoothstep(.74,.9,n(vec2(s*.45-a*6.,u*6.+s*.25)));float st2=smoothstep(.76,.92,n(vec2(s*.4-a*5.+9.,u*7.-s*.2)));c=mix(c,c*1.35+.06,st1*.55);c=mix(c,c*.55,st2*.5);
   // ragged base thinning to nothing; ends of the sweep taper to a point
   float base=smoothstep(.02,.22,u+(n(vec2(s*2.5,1.))-.5)*.18);float tip=1.-smoothstep(e*.55-.05,e*.55+.05,u-.02);
   // lip: before the break a ragged edge; after it, longer round-ended fingers, blue with a white tip
   float br=smoothstep(.10,.16,a);float sw=s*.9+1.2*n(vec2(s*.5,3.));float cell=floor(sw);float fx=fract(sw)-.5;float rw=.12+.1*h(vec2(cell,2.));
   float cutU=.72+.05*n(vec2(s*3.,1.));float tipU=.86+.13*h(vec2(cell,1.));
   float fing=(1.-smoothstep(rw-.04,rw,length(vec2(fx,max(0.,u-tipU+rw*.4)*1.5))))*step(.35,h(vec2(cell,5.)));
   float edgeU=.93+.06*n(vec2(s*1.7,4.));float lipCut=mix(step(u,edgeU),max(step(u,cutU),fing*step(u,tipU+.08)),br);
   float body=lipCut*base*tip;if(body<.01)discard;
   // foam: wide uneven lip band + 5-7 long torn tongues spilling down the front along the flow
   float lace=smoothstep(.32,.6,n(vec2(s*1.8,u*4.))*.6+n(vec2(s*4.5,u*9.))*.4);
   float wid=.12+.22*n(vec2(s*.35,7.));float band=smoothstep(.93-wid-.25*br,.93-wid*.5-.2*br,u);
   float tq=s*.38-(1.-u)*(.9+.5*(1.-u))+.5*n(vec2(s*.3,u*1.2));float tid=floor(tq);float tx=abs(fract(tq)-.5);float tlen=.15+.45*h(vec2(tid,9.));float spl=smoothstep(.45,.6,n(vec2(s*3.,u*6.)))*(1.-smoothstep(tlen,tlen+.25,u));
   float tongue=(1.-smoothstep(.03,.07+.06*u,tx))*smoothstep(.85-tlen*1.4,.85-tlen*1.2,u)*(1.-band)*(1.-spl*.8)*step(.25,h(vec2(tid,4.)));
   float ftip=fing*br*smoothstep(tipU-.12,tipU,u);
   float foam=clamp(band*lace*1.2+tongue*lace*.9+ftip,0.,1.);
   float fade=1.-smoothstep(.42,.5,a);
   float bodyA=mix(.5,.85,hol);float al=clamp(bodyA*body+foam*.4,0.,1.)*fade;vec3 col=mix(c,foamc,foam);gl_FragColor=vec4(col*al,al);}`});
const waveGeo=new T.BufferGeometry();const waveM=new T.Mesh(waveGeo,waveMat);waveM.frustumCulled=false;waveM.renderOrder=2.4;if(SEA)sc.add(waveM);
function seaBuild(){if(!SEA)return;
 {const t=simT;const live=cols.filter(c=>t-c.t0<.5&&c.pts.length);const pos=[],ws=[],id=[];const s0=live.length?live[0].s:0,s1=cols.length?cols[cols.length-1].s:0;const fin=simT>TS+.01;
  live.forEach((c,i)=>{const a=t-c.t0;const e=Math.min(c.s-cols[0].s,fin?s1-c.s:9);c.pts.forEach((p,j)=>{pos.push(p.x,p.y,p.z);ws.push(c.s,j/(NS-1),a,e)});if(i){const b0=(i-1)*NS,b1=i*NS;for(let j=0;j<NS-1;j++)id.push(b0+j,b1+j,b0+j+1,b0+j+1,b1+j,b1+j+1)}});
  waveGeo.setAttribute('position',new T.Float32BufferAttribute(pos,3));waveGeo.setAttribute('ws',new T.Float32BufferAttribute(ws,4));waveGeo.setIndex(id)}const pos=[],uv=[],pr=[],id=[];const cp=cam.position;
 for(const o of water){const k0=pos.length/3;let A,B,c=o.p.clone();const g=o.age/o.life;let kind=0,fade=1;
  if(o.k=='card'){const sp=o.v.length();const ax=sp>.01?o.v.clone().divideScalar(sp):new T.Vector3(0,1,0);const side=ax.clone().cross(cp.clone().sub(o.p).normalize()).normalize();
   const sz=o.w*(.55+.45*Math.min(1,o.age/.08));A=ax.multiplyScalar(sz*.6);B=side.multiplyScalar(sz*.62);fade=1-Math.max(0,(g-.75)/.25)}
  else if(o.k=='crown'){kind=1;const up=Math.min(1,o.age/.1)*(1-.5*Math.max(0,(o.age-.12)/.22));const side=new T.Vector3(0,1,0).cross(cp.clone().sub(o.p).normalize()).normalize();
   const hgt=o.w*.55*up;c=o.p.clone().setY(hgt*.5);A=new T.Vector3(0,hgt*.5,0);B=side.multiplyScalar(o.w*.5);fade=1-Math.max(0,(g-.6)/.4)}
  else if(o.k=='patch'){kind=2;const r=o.w*(.4+.6*Math.sqrt(g));A=new T.Vector3(0,0,r);B=new T.Vector3(r,0,0);fade=1-g*g}
  else{kind=3;const sp=o.v.length();const ax=sp>.01?o.v.clone().divideScalar(sp):new T.Vector3(0,1,0);const side=ax.clone().cross(cp.clone().sub(o.p).normalize()).normalize();A=ax.multiplyScalar(o.w*.5*(1+Math.min(.8,sp*.04)));B=side.multiplyScalar(o.w*.5)}
  for(const [sx,sy] of [[-1,-1],[1,-1],[1,1],[-1,1]]){const p=c.clone().addScaledVector(A,sy).addScaledVector(B,sx);pos.push(p.x,p.y,p.z);uv.push((sx+1)/2,(sy+1)/2)}
  for(let j=0;j<4;j++)pr.push(kind,o.sd,fade,o.nf==null?0:o.nf);id.push(k0,k0+1,k0+2,k0,k0+2,k0+3)}
 seaGeo.setAttribute('position',new T.Float32BufferAttribute(pos,3));seaGeo.setAttribute('uv0',new T.Float32BufferAttribute(uv,2));seaGeo.setAttribute('pr',new T.Float32BufferAttribute(pr,4));seaGeo.setIndex(id)}
// ---- holy: the cut is drawn, then HANGS dead still and slowly brightens (no flash), then opens into 5-7 broad soft shafts
// that fade upward with a few slow gold motes. Three nested soft layers: white core, pale gold, wide faint gold (Mend cast gold #FFD275).
const HG='vec3(1.,.824,.459)';
const holyMat=new T.ShaderMaterial({transparent:true,depthWrite:false,side:T.DoubleSide,blending:T.AdditiveBlending,uniforms:{k:{value:0}},
 vertexShader:`attribute vec2 hv;varying vec2 vh;void main(){vh=hv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}`,
 fragmentShader:`uniform float k;varying vec2 vh;void main(){float x=vh.x,e=vh.y; // x across -1..1, e = end taper 0..1
  vec3 g=${HG};float core=exp(-x*x*158.),mid=exp(-x*x*10.),wide=exp(-x*x*2.6)*(1.-smoothstep(.55,1.,abs(x))); // narrow core so gold shows round it; the wide layer reaches 0 at the border
  vec3 c=vec3(1.)*core*.56+mix(g,vec3(1.),.3)*mid*.6+g*wide*.45;gl_FragColor=vec4(c*k*e,1.);}`});
const holyGeo=new T.BufferGeometry();const holyM=new T.Mesh(holyGeo,holyMat);holyM.frustumCulled=false;holyM.renderOrder=4;if(HOLY)sc.add(holyM);
// shafts: 5 straight, parallel, evenly spaced on the ground across the view and centred on the target, all leaning the same 8 degrees.
// They swell while the cut dims (one 0.2 s handover), hold, then let go together with the dark rising from the ground as one soft edge.
const shaftMat=new T.ShaderMaterial({transparent:true,depthWrite:false,side:T.DoubleSide,blending:T.AdditiveBlending,uniforms:{sw:{value:0},fr:{value:-9},day:{value:NIGHT?0:1}},
 vertexShader:`attribute vec4 sv;varying vec4 vs;void main(){vs=sv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}`,
 fragmentShader:`uniform float sw,fr,day;varying vec4 vs;void main(){float x=vs.x,y=vs.y,H=vs.z,a=vs.w; // x across -1..1, y in studs from the foot
  vec3 gc=mix(${HG},vec3(1.,.72,.3),day*.6);float prof=exp(-x*x*3.)*(1.-smoothstep(.5,1.,abs(x)));
  float vert=smoothstep(0.,1.5,y)*(1.-smoothstep(H-4.,H,y))*smoothstep(fr,fr+2.5,y);
  gl_FragColor=vec4(gc*prof*vert*sw*a,1.);}`});
const shaftGeo=new T.BufferGeometry();const shaftM=new T.Mesh(shaftGeo,shaftMat);shaftM.frustumCulled=false;shaftM.renderOrder=4.5;if(HOLY)sc.add(shaftM);
const moteMat=new T.ShaderMaterial({transparent:true,depthWrite:false,blending:T.AdditiveBlending,
 vertexShader:`attribute vec3 mv;varying vec3 vm;void main(){vm=mv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}`,
 fragmentShader:`varying vec3 vm;void main(){float r=length(vm.xy);float d=exp(-r*r*5.)*(1.-smoothstep(.7,1.,r));gl_FragColor=vec4(${HG}*d*vm.z*.5,1.);}`});
const moteGeo=new T.BufferGeometry();const moteM=new T.Mesh(moteGeo,moteMat);moteM.frustumCulled=false;moteM.renderOrder=4.6;if(HOLY)sc.add(moteM);
const holyLight=new T.PointLight('#ffd275',0,14,1.3);if(HOLY)sc.add(holyLight);
const holyPts=[];const HC=TW+.075,HOLD=.15,HHAND=.2,REL=.35,RELT=.45;let shafts=null;const motes=[];
function holyRec(t,hand,tip){if(HOLY&&t>=TW&&t<=TS+.005&&Math.floor(t*240)%2==0)holyPts.push({p:hand.clone().lerp(tip,.88),t})}
function holyBuild(t){if(!HOLY)return;const rt=t-HC;
 // band: drawn at .7, slow rise to 1 over the hold, then dims as ONE line over the 0.2 s handover
 const k=rt<0?.7:rt<HOLD?.7+.3*smooth(0,HOLD,rt):Math.max(0,1-smooth(HOLD,HOLD+HHAND,rt));holyMat.uniforms.k.value=k;
 const pts=holyPts.filter(h=>h.t<=t).map(h=>h.p);const n=pts.length;const pos=[],hv=[],id=[];const cp=cam.position;const W=1.25;
 if(n>2&&k>0){let pn=null;for(let i=0;i<n;i++){const p=pts[i],tg=pts[Math.min(i+1,n-1)].clone().sub(pts[Math.max(i-1,0)]).normalize();const nv=tg.clone().cross(cp.clone().sub(p).normalize()).normalize();if(pn&&nv.dot(pn)<0)nv.negate();pn=nv.clone();
   const e=Math.min(1,i/4)*Math.min(1,(n-1-i)/6);for(const sg of[1,-1]){pos.push(p.x+nv.x*W*sg,p.y+nv.y*W*sg,p.z+nv.z*W*sg);hv.push(sg,e)}if(i<n-1){const b=i*2;id.push(b,b+1,b+2,b+1,b+3,b+2)}}}
 holyGeo.setAttribute('position',new T.Float32BufferAttribute(pos,3));holyGeo.setAttribute('hv',new T.Float32BufferAttribute(hv,2));holyGeo.setIndex(id);
 // the spacing line is set once at the hit, for this viewer
 if(!shafts&&rt>=.12){seed=4242;shafts=[];const d=foe.position.clone().sub(cp).setY(0).normalize();const side=new T.Vector3(0,1,0).cross(d).normalize();
  const tilt=8*Math.PI/180;const axis=new T.Vector3(0,1,0).multiplyScalar(Math.cos(tilt)).addScaledVector(side,Math.sin(tilt));const wdir=side.clone().multiplyScalar(Math.cos(tilt)).addScaledVector(new T.Vector3(0,1,0),-Math.sin(tilt));
  // uneven gaps (1.2, 1.6, 1.4, 2.1); the middle one stands on the target and leads; the group sits 1 stud away from the attacker
  const away=side.dot(foe.position.clone().sub(hero.position))>0?1:-1;const offs=[-2.8,-1.6,0,1.4,3.5],str=[.14,.24,.35,.24,.14];
  for(let j=0;j<5;j++){const foot=foe.position.clone().addScaledVector(side,offs[j]+away).addScaledVector(d,.4+(R()-.5)*.6).setY(-.2);
   shafts.push({foot,axis,wdir,w:j==2?1.1:(.5+R()*1.1)/2,H:j==2?11:8+R()*2,a:str[j]})}
  for(let j=0;j<6;j++){const p=foe.position.clone().addScaledVector(side,(R()-.5)*5).setY(1+R()*3);motes.push({p,v:new T.Vector3(0,.5+R()*.4,0).addScaledVector(side,(R()-.5)*.2),t0:HC+HOLD+R()*.15,s:.07+R()*.04})}}
 const sw=smooth(.12,.3,rt);shaftMat.uniforms.sw.value=sw;
 // release: all together, the dark rises from the ground up as one soft edge
 const fr=-2.5+smooth(REL,REL+RELT,rt)*13.5;shaftMat.uniforms.fr.value=fr;
 const sp=[],sv=[],sid=[];
 if(shafts&&sw>0&&fr<12)for(const sh of shafts){const k0=sp.length/3;
  for(const [sx,sy] of [[-1,0],[1,0],[1,1],[-1,1]]){const q=sh.foot.clone().addScaledVector(sh.wdir,sx*sh.w).addScaledVector(sh.axis,sy*sh.H);sp.push(q.x,q.y,q.z);sv.push(sx,sy*sh.H,sh.H,sh.a)}sid.push(k0,k0+1,k0+2,k0,k0+2,k0+3)}
 shaftGeo.setAttribute('position',new T.Float32BufferAttribute(sp,3));shaftGeo.setAttribute('sv',new T.Float32BufferAttribute(sv,4));shaftGeo.setIndex(sid);
 const mp=[],mv=[],mid=[];
 for(const m of motes){const a=t-m.t0;if(a<0||a>.7)continue;const q=m.p.clone().addScaledVector(m.v,a);const right=new T.Vector3().setFromMatrixColumn(cam.matrixWorld,0),up=new T.Vector3().setFromMatrixColumn(cam.matrixWorld,1);const k0=mp.length/3;
  const al=smooth(0,.12,a)*(1-smooth(.4,.7,a));for(const [sx,sy] of [[-1,-1],[1,-1],[1,1],[-1,1]]){const r=q.clone().addScaledVector(right,sx*m.s).addScaledVector(up,sy*m.s);mp.push(r.x,r.y,r.z);mv.push(sx,sy,al)}mid.push(k0,k0+1,k0+2,k0,k0+2,k0+3)}
 moteGeo.setAttribute('position',new T.Float32BufferAttribute(mp,3));moteGeo.setAttribute('mv',new T.Float32BufferAttribute(mv,3));moteGeo.setIndex(mid);
 // warm light on faces: slow rise through the hold, eases down with the handover, goes out with the release (never a flash)
 const L=rt<0?.3:rt<HOLD?.3+.7*smooth(0,HOLD,rt):(1-.55*sw)*(1-smooth(REL,REL+RELT+.15,rt));if(n>2){const c=new T.Vector3();pts.forEach(p=>c.add(p));c.divideScalar(n);holyLight.position.copy(c)}holyLight.intensity=12*L}
// ---- flow test (sea, movement only): a heavy water ribbon on a leash. Nodes are born at the tip 0.05 s behind it with ~40% of tip speed,
// keep moving along the sweep after the sword stops (overshoot), are joined by soft springs (stretch thin / bunch thick), fall under gravity
// from +0.12 s (thin parts fall faster), pour along the ground; a swell runs tail->head; the tail empties first.
// Roblox: Beams between ~8 moving attachments with scrolling textures, springs on the client for nearby strikes only.
const FC=TW+.075;let fArc=0;
// three strips (body 60% + two thin ones) born 0.02-0.04 s apart with different drag, so they separate, cross and rejoin
const STRIPS=[{share:.6,delay:0,drag:6,off:0,nodes:[]},{share:.25,delay:.02,drag:8,off:.35,nodes:[]},{share:.2,delay:.04,drag:11,off:-.3,nodes:[]}];
const fnodes=STRIPS[0].nodes;
const flowMat=new T.ShaderMaterial({transparent:true,depthWrite:false,side:T.DoubleSide,blending:T.CustomBlending,blendSrc:T.OneFactor,blendDst:T.OneMinusSrcAlphaFactor,uniforms:{t:{value:0},night:{value:NIGHT?1:0}},
 vertexShader:`attribute vec4 fv;varying vec4 vf;void main(){vf=fv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}`,
 fragmentShader:NOISE+`uniform float t,night;varying vec4 vf;void main(){float u=vf.x,e=vf.y,s=vf.z,thin=step(1.5,vf.w),tl=vf.w*(1.-thin); // u across 0..1 (1 = leading lip), e foot/end fade, s studs along, thin strand flag
  vec3 deep=mix(vec3(.10,.28,.42),vec3(.05,.13,.22),night),tide=mix(vec3(.24,.54,.68),vec3(.13,.30,.42),night),pale=mix(vec3(.62,.84,.9),vec3(.36,.5,.6),night),foam=mix(vec3(.94,.97,.96),vec3(.70,.76,.82),night);
  float ac=abs(u*2.-1.);vec3 c=mix(deep,tide,.12+.5*thin);c=mix(c,pale,smoothstep(.55,1.,ac)*(.55+.3*thin));
  float st=vn(vec2(u*7.,s*1.3+t*16.));c+=(pale-c)*smoothstep(.62,.85,st)*.55;c*=1.-.35*smoothstep(.6,.85,vn(vec2(u*5.+9.,s*.9+t*12.)));
  float lip=smoothstep(.78,.97,u)*smoothstep(.35,.7,fbm(vec2(u*9.,s*2.+t*6.)));float ft=(1.-smoothstep(.0,.9,e))*smoothstep(.3,.6,fbm(vec2(u*6.,s*3.+t*8.)));
  c=mix(c,foam,max(lip,ft)*.9);c=gl_FrontFacing?c:c*.88;
  float rag=fbm(vec2(u*4.,s*1.7+t*5.));float al=.9*smoothstep(0.,.1+.12*rag,u)*(1.-smoothstep(.9-.15*rag,1.,u))*smoothstep(0.,.35,e);float gw=tl*(.06+.22*clamp((t-.62)/.18,0.,1.));al*=smoothstep(gw,gw+.07,abs(u-.5)+.02*(1.-tl));gl_FragColor=vec4(c*al,al);}`});
const flowGeo=new T.BufferGeometry();const flowM=new T.Mesh(flowGeo,flowMat);flowM.frustumCulled=false;flowM.renderOrder=2.4;if(FLOW)sc.add(flowM);
function tipAt(t){let best=hist[0];for(const h of hist)if(Math.abs(h.t-t)<Math.abs(best.t-t))best=h;return best}
const fwd=new T.Vector3(1,0,.36).normalize();
const lands=[],cards=[],puffs=[];const foeAlong=()=>foe.position.dot(fwd);
function flowLand(S,o,t,i){o.landed=1;o.v.set(0,0,0);if(S.cardN==null)S.cardN=0;const nb=[S.nodes[i-1],S.nodes[i+1]].filter(n=>n&&!n.landed&&n.p.y>.6);
 if(o.p.dot(fwd)<foeAlong()-.3||!nb.length)return; // only where water is seen pouring in: a card or crown never sits apart from its strand // the low part of the cut lands where no water is seen falling: no card, no crown there
 const last=S.lastCard;const isBody=S===STRIPS[0];
 if(cards.length<4&&(S.cardN==0||(isBody&&S.cardN<2&&t-last>.1))){S.cardN++;S.lastCard=t;seed=(seed+cards.length*977)%2147483647||7;cards.push({p:o.p.clone().setY(.07),t0:t,sd:R()*40,dir:fwd.clone()})}
 // a low crown of torn water shapes where the strand lands: 9 for the body, 3 for each thin strand, thrown forward and outward
 if(!S.crown){S.crown=1;const n=isBody?9:3;const side=new T.Vector3(-fwd.z,0,fwd.x);
  for(let j=0;j<n;j++){const ang=(j/(n-1||1)-.5)*2.2+(R()-.5)*.3;const dir=fwd.clone().multiplyScalar(Math.cos(ang)).addScaledVector(side,Math.sin(ang));
   puffs.push({p:o.p.clone().setY(.12),v:dir.multiplyScalar(2.5+R()*2.5).setY(6.5+R()*3.5),t0:t,life:.32+R()*.06,s:(isBody?.17:.11)+R()*.06,L:(isBody?.8:.55)+R()*.3})}}}
const cardMat=new T.ShaderMaterial({transparent:true,depthWrite:false,side:T.DoubleSide,blending:T.CustomBlending,blendSrc:T.OneFactor,blendDst:T.OneMinusSrcAlphaFactor,uniforms:{night:{value:NIGHT?1:0}},
 vertexShader:`attribute vec4 cv;varying vec4 vc;void main(){vc=cv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}`,
 fragmentShader:NOISE+`uniform float night;varying vec4 vc;void main(){vec2 q=vc.xy;float th=vc.z,sd=vc.w; // q -1..1, x along travel (+1 = front); th rises with age
  float r=length(q)+(fbm(q*vec2(2.,3.)+sd)-.5)*.5;float m=1.-smoothstep(.6,.95,r);
  float film=m*.45*(1.-smoothstep(.55,1.,th));
  float rim=smoothstep(.5,.72,r)*(1.-smoothstep(.8,.95,r))*smoothstep(-.1,.7,q.x)*smoothstep(.45,.6,fbm(q*7.+sd));
  float fb=fbm(q*vec2(3.,7.)+sd*1.3);float thr=m*smoothstep(.66,.7,fb)*(1.-smoothstep(.72,.76,fb))*.6;
  float fo=min(.25,max(rim,thr)*(1.-smoothstep(.45,.95,th)));
  vec3 wet=mix(vec3(.10,.28,.42),vec3(.05,.13,.22),night),foam=mix(vec3(.94,.97,.96),vec3(.55,.62,.68),night);
  float al=max(film,fo);vec3 c=mix(wet,foam,fo/max(al,1e-3));gl_FragColor=vec4(c*al,al);}`});
const cardGeo=new T.BufferGeometry();const cardM=new T.Mesh(cardGeo,cardMat);cardM.frustumCulled=false;cardM.renderOrder=2.3;if(FLOW)sc.add(cardM);
const puffMat=new T.ShaderMaterial({transparent:true,depthWrite:false,side:T.DoubleSide,blending:T.CustomBlending,blendSrc:T.OneFactor,blendDst:T.OneMinusSrcAlphaFactor,uniforms:{night:{value:NIGHT?1:0}},
 vertexShader:`attribute vec3 pv;varying vec3 vp;void main(){vp=pv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}`,
 fragmentShader:NOISE+`uniform float night;varying vec3 vp;void main(){float x=vp.x,y=vp.y*.5+.5,a=fract(vp.z); // x across -1..1, y 0 base..1 tip
  float wdt=mix(.9,.25,y)*(.75+.5*vn(vec2(y*6.,vp.z)));float d=(1.-smoothstep(wdt-.25,wdt,abs(x)))*smoothstep(0.,.15,y)*(1.-smoothstep(.85,1.,y));
  vec3 body=mix(vec3(.13,.34,.5),vec3(.06,.15,.25),night),tip=mix(vec3(.94,.97,.96),vec3(.6,.66,.72),night);vec3 c=mix(body,tip,smoothstep(.55,.85,y));
  float al=d*.92*(1.-smoothstep(.6,1.,a));gl_FragColor=vec4(c*al,al);}`});
const puffGeo=new T.BufferGeometry();const puffM=new T.Mesh(puffGeo,puffMat);puffM.frustumCulled=false;puffM.renderOrder=2.6;if(FLOW)sc.add(puffM);
function groundBuild(t){const cp=[],cv=[],ci=[];const side=new T.Vector3(-fwd.z,0,fwd.x);
 for(const c of cards){const a=t-c.t0;if(a<0)continue;const d=3*a+11*(1-Math.exp(-6*a))/6;const sz=1.5+2.5*smooth(0,.5,a);const end=1-smooth(FC+.62,FC+.8,t);if(end<=0)continue;
  const ctr=c.p.clone().addScaledVector(c.dir,d+sz*.3);const th=.32+.4*smooth(.08,.6,a)+.4*(1-end);const k0=cp.length/3;
  for(const [x,y] of [[-1,-1],[1,-1],[1,1],[-1,1]]){const q=ctr.clone().addScaledVector(c.dir,x*sz*.5).addScaledVector(side,y*sz*.25);cp.push(q.x,q.y,q.z);cv.push(x,y,th,c.sd)}ci.push(k0,k0+1,k0+2,k0,k0+2,k0+3)}
 cardGeo.setAttribute('position',new T.Float32BufferAttribute(cp,3));cardGeo.setAttribute('cv',new T.Float32BufferAttribute(cv,4));cardGeo.setIndex(ci);
 const pp=[],pv=[],pi=[];const right=new T.Vector3().setFromMatrixColumn(cam.matrixWorld,0),up=new T.Vector3().setFromMatrixColumn(cam.matrixWorld,1);
 for(const f of puffs){const a=t-f.t0;if(a<0||a>f.life)continue;const q=f.p.clone().addScaledVector(f.v,a);q.y+=-.5*30*a*a;if(q.y<.05)continue;const vel=f.v.clone();vel.y-=30*a;
  const ax=vel.clone().normalize(),toC=cam.position.clone().sub(q).normalize();const wd=ax.clone().cross(toC).normalize();const L=f.L*(.6+.6*Math.min(1,a/.12));const k0=pp.length/3;
  for(const [x,y] of [[-1,-1],[1,-1],[1,1],[-1,1]]){const r=q.clone().addScaledVector(wd,x*f.s).addScaledVector(ax,(y-1)*.5*L);pp.push(r.x,r.y,r.z);pv.push(x,y,Math.floor(f.s*997)+Math.min(.999,a/f.life))}pi.push(k0,k0+1,k0+2,k0,k0+2,k0+3)}
 puffGeo.setAttribute('position',new T.Float32BufferAttribute(pp,3));puffGeo.setAttribute('pv',new T.Float32BufferAttribute(pv,3));puffGeo.setIndex(pi)} // forward past the target's feet, slightly outward
function flowEmit(t,hand,tip,pt){if(!FLOW||!pt||t<TW)return;fArc+=tip.distanceTo(pt);if(fArc<1.5)return;
 for(const S of STRIPS){const tb=t-.05-S.delay;if(tb<TW+.01||tb>TS)continue;const h0=tipAt(tb),h1=tipAt(tb-DT*4);const p=h0.hand.clone().lerp(h0.tip,.92);const p1=h1.hand.clone().lerp(h1.tip,.92);
  const v=p.clone().sub(p1).divideScalar(Math.max(1e-4,h0.t-h1.t)).multiplyScalar(.38+.07*R());const rad=h0.tip.clone().sub(h0.hand).normalize();const U=rad.multiplyScalar(.6).add(new T.Vector3(0,.15,.55)).normalize();
  const frac=(tb-TW)/(TS-TW);const high=p.y>5;if(high)v.addScaledVector(fwd,9);
  const last=S.nodes[S.nodes.length-1];S.nodes.push({p,v,U,bt:t,s:fArc,frac,high,low:frac>.62,rest:last?Math.max(.05,last.p.distanceTo(p)):.2})}}
function flowStep(t){if(!FLOW)return;for(const S of STRIPS){const nodes=S.nodes;const N=nodes.length;if(!N)continue;const k=60,c=4;const f=nodes.map(()=>new T.Vector3());
 for(let i=0;i<N-1;i++){const a=nodes[i],b=nodes[i+1];const d=b.p.clone().sub(a.p);const L=d.length()||1e-4;d.divideScalar(L);if(L>b.rest*1.15)b.rest=L/1.15;const rv=b.v.clone().sub(a.v).dot(d);const F=d.multiplyScalar(k*(L-b.rest)+c*rv);f[i].add(F);f[i+1].sub(F)}
 const M=STRIPS[0].nodes,rj=S===STRIPS[0]?0:smooth(FC+.15,FC+.3,t)*14;
 for(let i=0;i<N;i++){const o=nodes[i];if(o.landed)continue;if(rj&&M.length>1){const m=M[Math.round(i/(N-1||1)*(M.length-1))];o.v.addScaledVector(m.p.clone().sub(o.p).setY(0),rj*DT)} // thin strands drift back toward the body so all three land close together
  const age=t-o.bt;const L0=i>0?o.p.distanceTo(nodes[i-1].p)/o.rest:1;const thin=Math.min(3,Math.max(1,L0));
  // the lowest third of the cut turns forward over 0.1 s, keeping at most 20% of the backward follow-through
  if((o.low||o.p.y<2.5)&&age<.14){const sp=o.v.length();const want=fwd.clone().multiplyScalar(sp*.95).addScaledVector(o.v,.2);want.y=Math.min(want.y,o.v.y);o.v.lerp(want,Math.min(1,DT/.1*1.8))}
  const g=(o.high||t>FC+.12)?35*(.7+.3*thin):0;o.v.addScaledVector(f[i],DT);o.v.y-=g*DT;
  const dr=o.ground?S.drag*.6:S.drag;o.v.x*=1-dr*DT;o.v.z*=1-dr*DT;o.v.y*=1-(o.v.y>0?8:1.2)*DT;
  // falling water turns into a run-out in one curve (radius >= 1.5 studs) instead of folding where it lands
  if(o.p.y<1.6&&o.v.y<0){const sp=o.v.length();const hz=o.v.clone().setY(0);let hd=hz.length()>.3?hz.normalize():fwd.clone();hd.lerp(fwd,.8).normalize();const vy=-sp*Math.min(1,Math.max(.45,o.p.y/1.6));const hs=Math.sqrt(Math.max(0,sp*sp-vy*vy));const tv=hd.multiplyScalar(hs);tv.y=vy;o.v.lerp(tv,Math.min(1,DT*14))}
  o.p.addScaledVector(o.v,DT);if(o.p.y<.12){o.p.y=.12;flowLand(S,o,t,i)}}}}
function cr(a,b,c,d,t){const t2=t*t,t3=t2*t;return b.clone().multiplyScalar(2).add(c.clone().sub(a).multiplyScalar(t)).add(a.clone().multiplyScalar(2).sub(b.clone().multiplyScalar(5)).add(c.clone().multiplyScalar(4)).sub(d).multiplyScalar(t2)).add(d.clone().sub(a).add(b.clone().multiplyScalar(3)).sub(c.clone().multiplyScalar(3)).multiplyScalar(t3)).multiplyScalar(.5)}
function flowBuild(t){if(!FLOW)return;flowMat.uniforms.t.value=t;groundBuild(t);const pos=[],fv=[],id=[];let base=0;const rj=1-smooth(FC+.15,FC+.3,t);
 for(const S of STRIPS){const nodes=S.nodes;const N=nodes.length;if(N<4)continue;const runs=[];for(let i=0;i<N;){if(nodes[i].landed){i++;continue}let j=i;while(j+1<N&&!nodes[j+1].landed)j++;runs.push([Math.max(0,i-1),Math.min(N-1,j+1)]);i=j+1} // only the airborne runs are drawn; a landed neighbour is the soft foot
  const wpos=nodes[0].s+13*(t-TW),wpos2=wpos-3.4;const W0=2.3*S.share/.6;const thin=S===STRIPS[0]?0:1;
  const info=nodes.map((o,i)=>{const L=((i>0?o.p.distanceTo(nodes[i-1].p):0)+(i<N-1?nodes[i+1].p.distanceTo(o.p):0))/((i>0?o.rest:0)+(i<N-1?nodes[i+1].rest:0)||1);
   const bunch=Math.min(1.8,Math.max(.4,1/Math.max(.2,L)));const sw=Math.exp(-Math.pow((o.s-wpos)/1.1,2))+.7*Math.exp(-Math.pow((o.s-wpos2)/1.1,2));
   const D=FC+.14+.66*Math.pow(i/(N-1),.7);const tail=1-smooth(D-.12,D,t);const grow=Math.min(1,(t-o.bt)/.06);
   const taper=Math.pow(Math.min(1,(N-1-i)/(N*.35)),.8)*Math.pow(Math.min(1,(i+.5)/(N*.3)),.7); // long tail taper, the same on the body as on the thin strands
   return {w:W0*Math.min(1.3,bunch*(1+.6*sw))*tail*grow*taper*(i==0?.6:1),sw}});
  const SUB=3;for(const [st,en] of runs){if(en-st<1)continue;let row=0;const f0=nodes[st].landed,f1=nodes[en].landed;
  for(let i=st;i<en;i++)for(let j=0;j<SUB;j++){const u=j/SUB;const P=[nodes[Math.max(0,i-1)],nodes[i],nodes[i+1],nodes[Math.min(N-1,i+2)]];
   const p=cr(P[0].p,P[1].p,P[2].p,P[3].p,u);const w=info[i].w*(1-u)+info[i+1].w*u;const sw=info[i].sw*(1-u)+info[i+1].sw*u;
   const Uv=P[1].U.clone().lerp(P[2].U,u).normalize();
   const ctr=p.clone().addScaledVector(Uv,(S.off*1.2*rj+sw*.5)*Math.min(1,p.y/1.2));const foot=Math.min(f0?Math.min(1,(i-st+u)):1,f1?Math.min(1,(en-i-u)):1);const wf=w*(.55+.45*foot); // soft foot: narrows and fades into the landing point
   const a=ctr.clone().addScaledVector(Uv,-.2*wf),b=ctr.clone().addScaledVector(Uv,.8*wf);a.y=Math.max(.08,a.y);b.y=Math.max(.08,b.y);
   const e=(f0||f1)?foot*(st==0&&!f0?Math.min(1,(i+u)/2):1):Math.min(1,(i+u)/2);const sv=nodes[i].s*(1-u)+nodes[i+1].s*u;pos.push(a.x,a.y,a.z,b.x,b.y,b.z);const tl=thin?2:smooth(3.6,6.5,p.y);fv.push(0,e,sv,tl,1,e,sv,tl);if(row){const k0=base+(row-1)*2;id.push(k0,k0+1,k0+2,k0+1,k0+3,k0+2)}row++}
  base+=row*2}}
 flowGeo.setAttribute('position',new T.Float32BufferAttribute(pos,3));flowGeo.setAttribute('fv',new T.Float32BufferAttribute(fv,4));flowGeo.setIndex(id)}
// ---- blood v2: ONE heavy dark cord that belongs to the blade (never to a body). Its head clings along the outer third of the blade,
// the free part trails the tip; when the sword stops a bend runs from the tip to the end in 0.06 s (an S, then the end cracks round and
// overshoots), it stretches, stops dead for 0.03 s, thins to threads between its swellings, holds, then tears into long drops in clumps.
const BF=MODE=='bloodf';const BC=MODE=='bloodc'||BF;const BLOOD=MODE=='blood'||BC;const cord=[];const drops=[];let cordBroken=false,snapT=0,stopT=0,tearT=0;const lastTV=new T.Vector3();let bladeH=null,bladeT=null;
const cordMat=new T.ShaderMaterial({transparent:true,depthWrite:false,side:T.DoubleSide,blending:T.CustomBlending,blendSrc:T.OneFactor,blendDst:T.OneMinusSrcAlphaFactor,uniforms:{t:{value:0},night:{value:NIGHT?1:0},grey:{value:GREY?1:0},rb:{value:0}},
 vertexShader:`attribute vec3 bv;varying vec3 vb;void main(){vb=bv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}`,
 fragmentShader:`uniform float t,night,grey,rb;varying vec3 vb;void main(){float x=vb.x,s=vb.y,e=vb.z; // x across -1..1 (+1 = upper edge), s 0 head..1 tail, e alpha
  vec3 body=mix(mix(vec3(.13,.02,.05),vec3(.06,.015,.03),night),vec3(.38),grey);float al=(1.-smoothstep(.7,1.,abs(x)))*e;
  float ph=fract(s*1.3-t*4.);float hl=exp(-pow((x-.35)/.13,2.))*smoothstep(0.,.08,ph)*(1.-smoothstep(.1,.35,ph));vec3 c=body+mix(vec3(.55,.42,.46),vec3(.75),grey)*hl*mix(.8,.35,night);
  c=mix(c,mix(vec3(.42,.2,.27),vec3(.7),grey),smoothstep(.86,.93,x)*night*.7*(1.+.4*rb));gl_FragColor=vec4(c*al,al);}`});
const cordGeo=new T.BufferGeometry();const cordM=new T.Mesh(cordGeo,cordMat);cordM.frustumCulled=false;cordM.renderOrder=3;if(BLOOD)sc.add(cordM);
const dropMat=new T.ShaderMaterial({transparent:true,depthWrite:false,side:T.DoubleSide,blending:T.CustomBlending,blendSrc:T.OneFactor,blendDst:T.OneMinusSrcAlphaFactor,uniforms:{grey:{value:GREY?1:0},night:{value:NIGHT?1:0}},
 vertexShader:`attribute vec4 dv;varying vec4 vd;void main(){vd=dv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}`,
 fragmentShader:`uniform float grey,night;varying vec4 vd;void main(){float x=vd.x,y=vd.y,round=vd.w; // y -1 tail .. +1 head, round 0 long drop .. 1 ball
  float yy=y*.5+.5;float prof=mix(pow(yy,.9)*sqrt(max(0.,1.-pow(max(0.,(yy-.72)/.28),2.))),sqrt(max(0.,1.-y*y)),round); // tail point -> rounded head
  float d=1.-smoothstep(prof-.18,prof,abs(x));vec3 c=mix(vec3(.13,.02,.05),vec3(.38),grey);
  float hl=exp(-(pow((x+.3)/.18,2.)+pow((yy-mix(.78,.65,round))/.12,2.)));c+=mix(vec3(.55,.42,.46),vec3(.75),grey)*hl*.8;
  c=mix(c,mix(vec3(.55,.2,.3),vec3(.7),grey),smoothstep(.55,.95,x/max(prof,.05))*night*.8);float al=d*vd.z;gl_FragColor=vec4(c*al,al);}`});
const dropGeo=new T.BufferGeometry();const dropM=new T.Mesh(dropGeo,dropMat);dropM.frustumCulled=false;dropM.renderOrder=3.1;if(BLOOD)sc.add(dropM);
const dimMat=new T.ShaderMaterial({transparent:true,depthWrite:false,blending:T.CustomBlending,blendSrc:T.OneFactor,blendDst:T.OneMinusSrcAlphaFactor,uniforms:{k:{value:0}},
 vertexShader:`varying vec2 vu;void main(){vu=uv*2.-1.;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}`,
 fragmentShader:`uniform float k;varying vec2 vu;void main(){float al=exp(-dot(vu,vu)*2.6)*(1.-smoothstep(.8,1.,length(vu)))*.56*k;gl_FragColor=vec4(0.,0.,0.,al);}`});
const dimM=new T.Mesh(new T.PlaneGeometry(6,6),dimMat);dimM.renderOrder=2.9;if(BLOOD)sc.add(dimM);
const BULGE=[.15,.38,.6,.82]; // swollen places along the cord (head 0 .. tail 1), sliding toward the free end until the snap
const bulgeAt=(s,t)=>{let m=0;const sl=Math.min(Math.max(0,t-TW),TS-TW)*.9;for(const c of BULGE){m=Math.max(m,Math.exp(-Math.pow((s-c-sl)/.07,2)))}return m};
// the snap is keyed by hand: 5 curve poses (tail -> head), blended per node with Catmull-Rom in time. Fast into d, held dead still, no ease out.
const V=(x,y,z)=>new T.Vector3(x,y,z);
// v5 rule: the cord stays the sword's from start to end and cracks UP beside the target, above the heads. Poses are written for the
// blade point H0 at the snap and follow the blade (weight 1 at the head, 0 at the tail). Sword side = +z.
const POSE_B=[V(4.6,5.6,1.6),V(4.0,4.6,2.2),V(3.2,3.6,2.9),V(2.2,3.2,3.8),V(1.6,2.4,4.4),V(1.3,1.7,3.6),V(1.09,1.2,2.88)]; // lower part swings out to the sword side, upper half hangs back: the S
const POSE_C=[V(3.4,6.2,2.4),V(2.4,6.8,3.0),V(1.8,6.0,3.6),V(2.0,4.8,3.8),V(1.8,3.6,3.6),V(1.4,2.4,3.2),V(1.09,1.2,2.88)]; // rising from the blade on the sword side, the bend travelling up
const POSE_D=[V(3.3,8.6,3.2),V(3.0,7.4,3.25),V(2.65,6.2,3.25),V(2.3,5.0,3.2),V(1.95,3.75,3.1),V(1.55,2.5,3.0),V(1.09,1.2,2.88)]; // the crack: steep (~70 deg), end ~3 studs above the target's head, tilted a little forward
const KEYS=[0,.03,.05,.065,.105];const TEAR0=.105,TEARD=.06;
function resample(ctrl,n){const P=[];const M=(ctrl.length-1)*8;for(let k=0;k<=M;k++)P.push(cr4(ctrl,k/8));const L=[0];for(let i=1;i<P.length;i++)L.push(L[i-1]+P[i].distanceTo(P[i-1]));const out=[];
 for(let j=0;j<n;j++){const d=L[L.length-1]*j/(n-1);let i=1;while(i<L.length-1&&L[i]<d)i++;const f=(d-L[i-1])/Math.max(1e-5,L[i]-L[i-1]);out.push(P[i-1].clone().lerp(P[i],f))}return out}
let poses=null,H0=null;const BV=Q.get('bv')||'b'; // a: small fast drops that are gone in a blink; b: no drops, the lash is drawn back into the blade
POSE_D.forEach((p,i)=>p.x-=.7*(1-i/6));POSE_B.forEach((p,i)=>p.y+=1.4*Math.max(0,1-i/3.5));POSE_C.forEach((p,i)=>p.x-=1.0*(1-i/6)); // d clear of the target's head, b's upper half hangs back on the attacker's side
function bloodStep(t,hand,tip,pt){if(!BLOOD)return;if(BC){bcStep(t,hand,tip);return}bladeH=hand.clone();bladeT=tip.clone();const fy=tip.y>=1.2?1:Math.max(0,(hand.y-1.2)/Math.max(1e-3,hand.y-tip.y));const anchor=hand.clone().lerp(tip,fy);
 if(t>=TW+.02&&t<=TS&&pt){const tv=tip.clone().sub(pt).divideScalar(DT);lastTV.copy(tv);
  if(!cord.length||cord[cord.length-1].p.distanceTo(anchor)>.3){cord.push({p:anchor.clone(),v:tv.clone().multiplyScalar(.5),rest:.3});if(cord.length>13)cord.shift()}}
 const N=cord.length;if(!N)return;
 if(t<=TS){const f=cord.map(()=>new T.Vector3());
  for(let i=0;i<N-1;i++){const a=cord[i],b=cord[i+1];const d=b.p.clone().sub(a.p);const L=d.length()||1e-4;d.divideScalar(L);const rv=b.v.clone().sub(a.v).dot(d);const F=d.multiplyScalar(420*(L-a.rest)+7*rv);f[i].add(F);f[i+1].sub(F)}
  for(let i=0;i<N;i++){const o=cord[i];if(i==N-1){o.p.copy(anchor);o.v.set(0,0,0);continue}o.v.addScaledVector(f[i],DT);o.v.y-=4*DT;o.v.multiplyScalar(1-1.8*DT);o.p.addScaledVector(o.v,DT);if(o.p.y<1){o.p.y=1;if(o.v.y<0)o.v.y=0}}return}
 if(!snapT){snapT=t;const A=cord.map(o=>o.p.clone());A.forEach(p=>p.y=Math.max(p.y,1));H0=anchor.clone();poses=[A,resample(POSE_B,N),resample(POSE_C,N),resample(POSE_D,N)];poses.push(poses[3])}
 const r=t-snapT;if(r<=KEYS[4]){let k=0;while(k<3&&r>KEYS[k+1])k++;const u=Math.min(1,(r-KEYS[k])/(KEYS[k+1]-KEYS[k]));
  const sh=anchor.clone().sub(H0);for(let i=0;i<N;i++){const g=j=>poses[Math.max(0,Math.min(4,j))][i];cord[i].p.copy(k>=3?poses[3][i]:cr(g(k-1),g(k),g(k+1),g(k+2),u)).addScaledVector(sh,i/(N-1))}}
 else{const sh=anchor.clone().sub(H0);for(let i=0;i<N;i++)cord[i].p.copy(poses[3][i]).addScaledVector(sh,i/(N-1))}
 // tearing from the tail inward over 0.06 s: each swelling becomes a clump of long drops in the cord's shape; tail pieces fastest
 if(BV=='a')for(let b=BULGE.length-1;b>=0;b--){const sb=BULGE[b]+(TS-TW)*.9;const tt=TEAR0+TEARD*(1-Math.min(1,sb));if(r>=tt&&!cord['torn'+b]){cord['torn'+b]=1;const n=[2,3,1,2][b];seed=700+b*31;
   const fi=(1-Math.min(.97,sb))*(N-1);const i0=Math.floor(fi);const p=cord[i0].p.clone().lerp(cord[Math.min(N-1,i0+1)].p,fi-i0);const tg=cord[Math.max(0,i0-1)].p.clone().sub(cord[Math.min(N-1,i0+1)].p).normalize();
   const base=V(.35,1,.05).normalize();
   for(let j=0;j<n;j++){const ang=((b+j*.37)/BULGE.length-.5)*40*Math.PI/180+(R()-.5)*.12;const axis=new T.Vector3(0,1,0);const dir=base.clone().applyAxisAngle(axis,ang).add(new T.Vector3(0,(R()-.4)*.25,0)).normalize();
    const sp=(BV=='a'?12+6*Math.min(1,sb):4.5+4*Math.min(1,sb))*(.85+R()*.3);const side=tg.clone().cross(dir).normalize();drops.push({p:p.clone().addScaledVector(tg,(j-(n-1)/2)*.5).addScaledVector(side,(j%2?1:-1)*.2*j),v:dir.multiplyScalar(sp*(.8+.2*j)),ax0:tg.clone(),t0:t,r:[.17,.25,.19,.08][b]*(.85+R()*.3)*.42,life:.1+R()*.05})}}}
 for(const d of drops){d.v.y-=22*DT;d.v.multiplyScalar(1-1.2*DT);d.p.addScaledVector(d.v,DT)}
 if(BV=='a'&&r>TEAR0+TEARD+.01)cordBroken=true;if(BV=='b'&&r>TEAR0+.26)cordBroken=true}
function stripBuild(pts,wf,pos,bv,id,alpha){const cp=cam.position;const n=pts.length;const base=pos.length/3;let pn=null;
 for(let i=0;i<n;i++){const p=pts[i],tg=pts[Math.min(i+1,n-1)].clone().sub(pts[Math.max(i-1,0)]).normalize();let nv=tg.clone().cross(cp.clone().sub(p).normalize()).normalize();if(!pn&&nv.y<0)nv.negate();if(pn&&nv.dot(pn)<0)nv.negate();pn=nv.clone();
  const s=i/(n-1);const w=wf(s)*(1-.75*smooth(.55,.9,Math.abs(tg.dot(cp.clone().sub(p).normalize()))));for(const sg of[1,-1]){pos.push(p.x+nv.x*w*sg,p.y+nv.y*w*sg,p.z+nv.z*w*sg);bv.push(sg,s,alpha)}if(i<n-1){const b=base+i*2;id.push(b,b+1,b+2,b+1,b+3,b+2)}}}
function cr4(P,u){const i=Math.floor(u),f=u-i;const g=k=>P[Math.max(0,Math.min(P.length-1,k))];return cr(g(i-1),g(i),g(i+1),g(i+2),f)}
function bloodBuild(t){if(!BLOOD)return;if(BC){bcBuild(t);return}cordMat.uniforms.t.value=t;const pos=[],bv=[],id=[];const N=cord.length;const r=snapT?t-snapT:-1;
 if(!cordBroken&&N>1&&bladeH){
  // head first: while the cord rides the blade its head clings along the outer 40%; in pose b it slides off the tip
  const off=Math.max(r<0?0:1,1-smooth(1.1,1.8,bladeT.y));const raw=[];if(off<1){const tp=cord[N-1].p;for(const f of[.6,.75,.88])raw.push(bladeH.clone().lerp(bladeT,f+(1-f)*off).lerp(tp,off))}
  for(let i=N-1;i>=0;i--)raw.push(cord[i].p.clone());
  let pts=[];const M=(raw.length-1)*3;for(let k=0;k<=M;k++)pts.push(cr4(raw,k/3));
  const keep=BV=='b'&&r>TEAR0?1-Math.pow(Math.min(1,(r-TEAR0)/.14),2.2):1;if(keep<1){const L=[0];for(let i=1;i<pts.length;i++)L.push(L[i-1]+pts[i].distanceTo(pts[i-1]));const lim=L[L.length-1]*keep;const out=[];for(let i=0;i<pts.length;i++){if(L[i]<=lim)out.push(pts[i]);else{const f=(lim-L[i-1])/Math.max(1e-5,L[i]-L[i-1]);out.push(pts[i-1].clone().lerp(pts[i],f));break}}pts=out.length>1?out:[pts[0],pts[0].clone().add(new T.Vector3(0,.01,0))]}
  const thin=r<0?0:smooth(KEYS[3]+.02,TEAR0+.02,r);const hard=r<0?0:Math.exp(-Math.pow((r-KEYS[3])/.03,2));const a0=Math.min(1,(t-TW-.02)/.03);
  const torn=s=>{for(let b=0;b<BULGE.length;b++){const sb=BULGE[b]+(TS-TW)*.9;const lo=b==0?-1:(BULGE[b-1]+BULGE[b])/2+(TS-TW)*.9;const hi=b==BULGE.length-1?2:(BULGE[b]+BULGE[b+1])/2+(TS-TW)*.9;if(s>=lo&&s<hi)return cord['torn'+b]}return cord['torn'+(BULGE.length-1)]};
  const wf=s=>{if(BV=='a'&&snapT&&torn(s))return 0;if(BV=='b'&&keep<1){const b=bulgeAt(s*keep,t);const lk2=0;const sk=s*keep;let w=((.3*Math.pow(Math.sin(Math.PI*Math.pow(sk,.75)),1.2)+.012)*(1-lk2)+.2*(1-.35*s)*lk2)*.8*(1+.4*b)*Math.pow(keep,.35);const tt=Math.min(1,(1-s)/.2);return w*Math.pow(tt,.8)}const b=bulgeAt(s,t);const lk=r<0?0:smooth(0,.05,r);let w=(.36*Math.pow(1-s,1.15)+.012)*(1-lk)+(.3*Math.pow(Math.sin(Math.PI*Math.pow(s,.75)),1.2)+.012)*lk;w*=(1+.6*b)*(1-thin*.85*(1-b))*(1-.2*smooth(KEYS[2],KEYS[3],r<0?0:r));const hc=Math.min(1,s/.05);return w*(lk>.5?1:Math.sqrt(hc*(2-hc)))};
  cordMat.uniforms.rb.value=r<0?0:smooth(KEYS[3]-.01,KEYS[3],r);if(keep>.02)stripBuild(pts,wf,pos,bv,id,a0);
  if(BV=='b'&&r>TEAR0+.14&&r<TEAR0+.25){const g=(r-TEAR0-.14)/.1;const fy=bladeT.y>=1.2?1:Math.max(0,(bladeH.y-1.2)/Math.max(1e-3,bladeH.y-bladeT.y));const fc=fy*(1-g)+.05*g;const gp=[];
   for(let k=0;k<=6;k++){const f=Math.min(fy,Math.max(.05,fc+(k/6-.5)*.35));gp.push(bladeH.clone().lerp(bladeT,f))}const fade=Math.sin(Math.PI*Math.min(1,g*1.1));
   stripBuild(gp,s2=>.12*Math.sin(Math.PI*s2),pos,bv,id,.95*fade)}}
 cordGeo.setAttribute('position',new T.Float32BufferAttribute(pos,3));cordGeo.setAttribute('bv',new T.Float32BufferAttribute(bv,3));cordGeo.setIndex(id);
 const dp=[],dv=[],di=[];const cp=cam.position;
 for(const d of drops){const a=t-d.t0;if(a>d.life||d.p.y<1)continue;const al=1-smooth(d.life*.5,d.life,a);const rnd=smooth(0,d.life*.85,a);const toC=cp.clone().sub(d.p).normalize();
  const vdir=d.v.clone().normalize();const axw=d.ax0.clone().multiplyScalar(d.ax0.dot(vdir)<0?-1:1).lerp(vdir,Math.min(1,a/.08)).normalize(); // starts in the cord's shape, turns to its own flight
  const axp=axw.projectOnPlane(toC);const endOn=1-Math.min(1,axp.length()/.6);const ax=axp.normalize();const ox=ax.clone().cross(toC).normalize();const rr=Math.max(rnd,endOn); // seen end-on a long drop is drawn round, never as a spiky blot
  const L=d.r*mix3(3.4,2.2,rr)*(1-.5*a/d.life),W=d.r;const k0=dp.length/3;for(const [x,y] of [[-1,-1],[1,-1],[1,1],[-1,1]]){const q=d.p.clone().addScaledVector(ox,x*W).addScaledVector(ax,y*L);dp.push(q.x,q.y,q.z);dv.push(x,y,al,rr)}di.push(k0,k0+1,k0+2,k0,k0+2,k0+3)}
 dropGeo.setAttribute('position',new T.Float32BufferAttribute(dp,3));dropGeo.setAttribute('dv',new T.Float32BufferAttribute(dv,4));dropGeo.setIndex(di);
 // the dimming lies on the ground only, under the cord
 if(N){const c=new T.Vector3();cord.forEach(o=>c.add(o.p));c.divideScalar(N);dimM.position.set(c.x,.04,c.z);dimM.rotation.set(-Math.PI/2,0,0)}dimMat.uniforms.k.value=snapT?Math.max(0,1-(t-snapT)/.15)*Math.min(1,(t-snapT)/.02):0}
const mix3=(a,b,x)=>a+(b-a)*x;
// ---- blood COMBO (user, Dec 22): the lash does not return after each hit. Each hit cracks up as before, then flies over the target's head
// into a dark ring that hovers above and behind them (never near the body); every hit adds a loop. When the combo ends the ring is pulled
// back to the sword in one strong move, arching over the target's head, and drawn into the blade (gleam down the blade).
const BCN=13,lashes=[];let bcEnd=0;const RINGC=V(7.4,7.0,-1.0),RN=V(.35,.2,1).normalize();const RE1=V(1,0,0).projectOnPlane(RN).normalize(),RE2=RN.clone().cross(RE1).normalize();
const bladePt=(hand,tip)=>{const fy=tip.y>=1.2?1:Math.max(0,(hand.y-1.2)/Math.max(1e-3,hand.y-tip.y));return hand.clone().lerp(tip,fy)};
function ringPos(k,s,t){// a slow figure-eight coil, off to one side behind the target: no closed circle (a ring over a head reads as a halo)
 const ang=Math.PI*2*s*.85+k*1.3+t*1.6;const R=1.5+.22*k;return RINGC.clone().addScaledVector(RE1,Math.sin(ang)*R*1.3).addScaledVector(RE2,Math.sin(2*ang+.6*k)*R*(.45+.2*Math.sin(t*1.7+k))).add(V(.25*Math.sin(s*7+t*3),.3*Math.sin(s*Math.PI*3+t*4+k),0))}
function bcStep(t,hand,tip){if(BF){bladeH=hand.clone();bladeT=tip.clone();return}bladeH=hand.clone();bladeT=tip.clone();const k=Math.min(CN-1,Math.floor(t/CP));const tl=t-k*CP;
 if(!lashes[k]&&tl>=TW+.02&&!(BRK&&k>1))lashes[k]={k,trail:[],snap:k*CP+TS};const L=lashes[k];
 if(L&&t<=L.snap){const p=bladePt(hand,tip);if(!L.trail.length||L.trail[L.trail.length-1].distanceTo(p)>.25){const q=hand.clone().lerp(tip,.97);if(q.y>1.7||!L.trail.length)L.trail.push(q)}}
 if(L&&t>L.snap&&!L.A){const tr=L.trail.slice(-BCN);while(tr.length<BCN)tr.unshift(tr[0].clone());L.A=tr;L.H0=bladePt(hand,tip);L.poses=[L.A,resample(POSE_B,BCN),resample(POSE_C,BCN),resample(POSE_D,BCN)]}
 if(BRK){if(!bcEnd&&t>CP+TS+1.5)bcEnd=t}else if(k==CN-1&&!bcEnd&&tl>TS+.105+.4)bcEnd=t}
const FOE0=V(4.3,0,.4),BRK=Q.get('brk')=='1',LEANS=[-.42,.42,0],BENDS=[1,-1,1];
// rest pose of lash k (critic, Dec 22): a tall thin bow standing 2.5 studs behind the victim's back, both points clear of the body
// rest pose of lash k (critic, Dec 22): a tall thin bow standing 2.5 studs behind the victim's back. Both points stay clear of the body seen
// from any side: bottom points 2.4+ studs to the side, top points above the head. 1 leans left, 2 right, 3 crosses over the top like a crook.
const LASHCP=[[[3.2,1.3],[2.6,6.6],[-1.0,8.3]],[[-3.4,1.5],[-2.8,6.6],[1.6,8.3]],[[3.6,1.2],[2.7,7.4],[.4,10.4]]];const LASHDX=[0,1.9,.6]; // [z,y] bottom, control, top
function restPos(k,s,t,tight){const c=LASHCP[k];const u=1-s;const b=(j)=>(1-u)*(1-u)*c[0][j]+2*u*(1-u)*c[1][j]+u*u*c[2][j];
 const sq=1-.12*tight;const p=V(FOE0.x+2.5+LASHDX[k]-.3*tight,1+(b(1)-1)*(1-.04*tight),FOE0.z+b(0)*sq);
 if(!(BRK&&bcEnd))p.add(V(.3*Math.sin(t*1.9+k*2+s*2.2),.1*Math.sin(t*1.3+k+s*2),.3*Math.sin(t*1.4+k+s*3)));return p}
function bcLash(L,t,hand,tip){const r=t-L.snap;const N=BCN;const Hb=bladePt(hand,tip);const out=[];const FLY=.105,FLYD=.1;const tight=lashes.filter(o=>o&&o.k>L.k&&t>o.snap).length;
 for(let i=0;i<N;i++){const s=1-i/(N-1);
  let p;if(r<0){const tr=L.trail;const j=Math.max(0,tr.length-N+i);p=(tr[Math.min(tr.length-1,j)]||Hb).clone();if(i==N-1&&tip.y>1.7)p=Hb.clone()}
  else{const sh=Hb.clone().sub(L.H0);let pp;if(r<=KEYS[3]){let kk=0;while(kk<2&&r>KEYS[kk+1])kk++;const u=Math.min(1,(r-KEYS[kk])/(KEYS[kk+1]-KEYS[kk]));const g=j=>L.poses[Math.max(0,Math.min(3,j))][i];pp=cr(g(kk-1),g(kk),g(kk+1),g(kk+2),u)}else pp=L.poses[3][i].clone();
   pp.addScaledVector(sh,i/(N-1));
   if(r>FLY){const u=smooth(FLY,FLY+FLYD,r-s*.02);const rp=restPos(L.k,1-s,t,tight);p=pp.clone().lerp(rp,u).add(V(0,3.5*Math.sin(Math.PI*u),0))}else p=pp}
  out.push(p)}
 for(const p of out)p.y=Math.max(p.y,1.05);return out}
const HOLDT=.12,RIPT=.4,STAG=.06;
function bcBuild(t){if(BF){bfBuild(t);return}cordMat.uniforms.t.value=t;cordMat.uniforms.rb.value=0;const pos=[],bv=[],id=[];if(!bladeH){return}const hand=bladeH,tip=bladeT;const Hb=bladePt(hand,tip);
 const er=bcEnd?t-bcEnd:-1;foe.position.x=FOE0.x;
 
 for(const L of lashes){if(!L)continue;let nodes=bcLash(L,t,hand,tip);let wmul=1,amul=1;
  if(er>=0&&BRK){const u=smooth(0,.2,er);nodes=nodes.map((p,i)=>p.clone().add(V(0,-1.2*u*Math.sin(Math.PI*i/(BCN-1)),0)));wmul=1-.7*u;amul=1-u}
  else if(er>=0){nodes.reverse(); // taut 0.12 s, then each lash slides home like a snake along ONE smooth track: its own rest curve, then its lane
   // (left shoulder / right shoulder 3+ studs clear / over the head), meeting the others only at the sword. 0.4 s, slow-fast-slow, 0.06 s apart.
   const tt=smooth(0,HOLDT,er);const sv=.04*Math.sin(er*140+L.k)*tt*(er<HOLDT?1:0);
   const rest=[];for(let i=0;i<BCN;i++)rest.push(restPos(L.k,1-i/(BCN-1),bcEnd+HOLDT,2));
   const tau=(er-HOLDT-STAG*L.k)/RIPT;
   if(tau<=0){nodes=nodes.map((p,i)=>{const q=p.clone().lerp(rest[i],tt);q.y+=sv;return q})}
   else if(tau>=1){nodes=null}
   else{const h=rest[BCN-1],dir=h.clone().sub(rest[BCN-2]).normalize();const sg=Math.sign(h.z-FOE0.z)||1;
    // steered track: heading turns at most 1/1.6 per stud, so no bend is ever tighter than a 1.6 stud radius
    const Bp=hand.clone().lerp(tip,.72);const way=[[V(FOE0.x+.4,6.6,FOE0.z-2.9)],[V(FOE0.x+.3,7.3,FOE0.z+1.9)],[V(FOE0.x+.3,8.8,FOE0.z)]][L.k].concat([Bp]);
    const trk=rest.map(p=>p.clone());{const q=h.clone(),hd=dir.clone();let w=0;const st=.16;for(let n=0;n<220;n++){const to=way[w].clone().sub(q);const dl=to.length();if(w==0&&(dl<1.4||q.x<way[0].x)){w=1;continue}if(w==1&&dl<.35)break;
     to.normalize();const an=hd.angleTo(to),mx=st/(w==1&&dl<1.6?.6:1.6);if(an>1e-4){const ax=hd.clone().cross(to);if(ax.lengthSq()<1e-8)ax.set(0,1,0);hd.applyAxisAngle(ax.normalize(),Math.min(an,mx))}q.addScaledVector(hd,st);trk.push(q.clone())}trk.push(Bp)}
    const al=[0];for(let q=1;q<trk.length;q++)al.push(al[q-1]+trk[q].distanceTo(trk[q-1]));
    const at=d=>{if(d>=al[al.length-1])return trk[trk.length-1].clone();let lo=0,hi=al.length-1;while(hi-lo>1){const m=(lo+hi)>>1;if(al[m]<=d)lo=m;else hi=m}const f=(d-al[lo])/Math.max(1e-6,al[hi]-al[lo]);return trk[lo].clone().lerp(trk[hi],f)};
    let len=0;for(let i=1;i<BCN;i++)len+=rest[i].distanceTo(rest[i-1]);const tot=al[al.length-1];const e=tau*tau*(3-2*tau);const a=e*(tot-len)+e*len*.999;
    const end=tot;const nn=[];for(let i=0;i<BCN;i++){const d=a+len*i/(BCN-1);nn.push(at(Math.min(d,end)))}
    // what is left outside the blade; it thins as it runs out, so no clump sits by the hand
    const left=Math.min(len,end-a);if(left<.25)nodes=null;else{nodes=[];for(let i=0;i<BCN;i++)nodes.push(at(a+left*i/(BCN-1)));wmul*=Math.min(1,left/2.2)}}
   if(L.k==2&&tau>=.85&&tau<=1.4)foe.position.x=FOE0.x-.5*smooth(.85,1,tau)*(1-smooth(1.05,1.4,tau));
   wmul*=1-.2*tt;if(!nodes)continue}
  const raw=nodes.slice().reverse();let pts=[];const M=(raw.length-1)*3;for(let q=0;q<=M;q++)pts.push(cr4(raw,q/3));
  const r=t-L.snap;const a0=Math.min(1,(t-(L.k*CP+TW+.02))/.03)*amul;if(a0<=.01)continue;
  const wf=s=>{let w=r<0?(.36*Math.pow(1-s,1.15)+.012):(.3*Math.pow(Math.sin(Math.PI*Math.pow(s,.75+.25*smooth(.105,.205,r))),1.2)+.012)*(1-.2*smooth(KEYS[2],KEYS[3],r));const tt=Math.min(1,(1-s)/.2);const hh=Math.min(1,s/(r<0?.14:.04+.16*smooth(.105,.205,r)));return wmul*w*Math.pow(tt,.8)*Math.sqrt(hh*(2-hh))};
  stripBuild(pts,wf,pos,bv,id,a0)}
 const GL=HOLDT+2*STAG+RIPT;if(!BRK&&er>GL&&er<GL+.16){const g=(er-GL)/.16;const fy=tip.y>=1.2?1:Math.max(0,(hand.y-1.2)/Math.max(1e-3,hand.y-tip.y));const fc=fy*(1-g)+.05*g;const gp=[];for(let q=0;q<=6;q++){gp.push(hand.clone().lerp(tip,Math.min(fy,Math.max(.05,fc+(q/6-.5)*.35))))}stripBuild(gp,s2=>.2*Math.sin(Math.PI*s2),pos,bv,id,.95*Math.sin(Math.PI*Math.min(1,g*1.1)))}
 cordGeo.setAttribute('position',new T.Float32BufferAttribute(pos,3));cordGeo.setAttribute('bv',new T.Float32BufferAttribute(bv,3));cordGeo.setIndex(id);
 dropGeo.setIndex([]);dimMat.uniforms.k.value=0}
// ---- blood FLUID (user, Dec 22: "like you cut the blood out of them and it splashes behind them and lingers until its drawn back and its still
// fluid in the air"). Each cut throws a sheet of liquid out behind the victim along the cut line; drag stops it in the air, surface tension opens it into
// webs, strands and beads that keep flowing; at the combo's end it streams over the victim into the raised sword. Dark wine, no wound on the body, nothing falls.
const BFN=190,BFH=6.6,BFC=V(6.1,5.4,.4);let bfm=null;const BFB=[];
const bfMat=new T.ShaderMaterial({uniforms:{magic:{value:Q.get('bv')=='b'?0:1},tm:{value:0},night:{value:NIGHT?1:0},cam:{value:cam.position}},vertexShader:`varying vec3 n,p;void main(){n=normalize(mat3(modelMatrix)*normal);vec4 w=modelMatrix*vec4(position,1.);p=w.xyz;gl_Position=projectionMatrix*viewMatrix*w;}`,
fragmentShader:`varying vec3 n,p;uniform float night,magic,tm;uniform vec3 cam;void main(){vec3 N=normalize(n),E=normalize(cam-p);vec3 R=reflect(-E,N);float f=pow(1.-max(dot(N,E),0.),3.);
 vec3 L=normalize(vec3(-17,11,7));float d=max(dot(N,L),0.);vec3 deep=vec3(.014,.002,.005),body=vec3(.058,.005,.014);vec3 c=mix(deep,body,.25+.75*d);
 float sky=smoothstep(-.1,.7,R.y);c+=vec3(.32,.17,.22)*sky*(.02+.36*f);float s=pow(max(dot(R,L),0.),60.);float s2=pow(max(dot(R,normalize(vec3(.3,1.,.5))),0.),24.);c+=vec3(.95,.80,.78)*s*.85+vec3(.5,.34,.4)*s2*.22;
 c=mix(c,c*vec3(.34,.36,.5)+vec3(.030,.005,.013)*(f+.15),night);gl_FragColor=vec4(c,1.);
 if(magic>.5){float v=.5+.5*sin(p.x*2.1+p.y*2.7-tm*3.)*sin(p.z*2.3+p.y*1.3+tm*2.);float e=pow(1.-max(dot(N,E),0.),1.6);vec3 k=vec3(.010,.002,.005)+vec3(.030,.004,.011)*d;k+=vec3(.72,.55,.66)*(s*.8+s2*.16)+vec3(.24,.14,.22)*sky*(.02+.22*f);k+=vec3(.27,.018,.15)*(pow(e,1.9)*.75+.05*v*v*v)*mix(1.,.32,night);gl_FragColor=vec4(mix(k,k*vec3(.50,.70,.95),night),1.);}
 #include <colorspace_fragment>
}`});
const ns=(x,y=0,z=0)=>Math.sin(x*1.7+y*2.3+z)*.5+Math.sin(x*3.1-y*1.9+z*1.7+1.3)*.3+Math.sin(x*5.3+y*4.1-z*1.1+2.7)*.2;
function bfInit(){for(let k=0;k<3;k++){const th=TILT[k]*1.15;const c=V(0,-Math.cos(th),-Math.sin(th));const NU=92,NW=56;
  for(let i=0;i<NU;i++)for(let j=0;j<NW;j++){const u=Math.min(1,Math.max(0,(i+.5*(j%2)+(R()-.5)*.8)/(NU-1))),w=Math.min(1,Math.max(0,(j+(R()-.5)*.9)/(NW-1)));const fing=Math.pow(.5+.5*Math.sin(u*37+k*2.1+1.5*Math.sin(u*8+k*2)),1.4)*(.68+.32*Math.sin(u*19+k*3+1));const env=Math.pow(Math.sin(Math.PI*Math.min(1,.08+u*.88)),.6);
   const len=(1.7+3.6*Math.max(0,fing))*env*(k==2?.9:k==1?.9:1.1);BFB.push({k,u,w,p0:V(FOE0.x+1.15,3.35,FOE0.z).addScaledVector(c,(u-.5)*2.3),dir:V(1,.42+.25*k*.5,0).addScaledVector(c,(u-.5)*3.6).addScaledVector(V(0,-c.z,c.y),.5*Math.sin(u*11+k*2)).normalize(),c,len,fing,tip:w*fing,bead:0})}
  for(let b=0;b<7;b++){const u=.1+.8*R(),l=3.6+R()*1.5;BFB.push({k,u,w:1,p0:V(FOE0.x+.55,3.35,FOE0.z).addScaledVector(c,(u-.5)*2.3),dir:V(1,.5+.3*R(),0).addScaledVector(c,(u-.5)*2.1).normalize(),c,len:l,fing:1,tip:1,bead:.07+R()*.13})}}}
function bfPos(o,t){const r=t-(o.k*CP+TW+.062)-.035*o.u;if(r<=0)return null;const s=1-Math.exp(-7.5*r);const lin=1+.10*Math.min(1.6,r);
 const p=o.p0.clone().addScaledVector(o.dir,(.75*Math.min(1,s*1.25)+o.w*o.len*s)*lin);p.y+=.9*o.w*o.w*s+.8*s;p.x+=.25*s+1.0*ss(.05,.35,r);
 // surface flow: slow, shared by neighbours, so it stays one liquid
 const g=ss(.05,.5,r);const q=p.clone();p.x+=g*(.34*ns(q.y*.55,q.z*.5,t*2.0+o.k));p.y+=g*(.38*ns(q.z*.6,q.x*.5,t*1.7+o.k*2));p.z+=g*(.42*ns(q.x*.55,q.y*.5,t*1.9+4+o.k));
 // slow roll of the whole body of liquid
 const ct=V(FOE0.x+2.7,5.1,FOE0.z),a=.32*g*Math.sin(t*1.1+o.k*1.9);const dy=p.y-ct.y,dz=p.z-ct.z;p.y=ct.y+dy*Math.cos(a)-dz*Math.sin(a);p.z=ct.z+dy*Math.sin(a)+dz*Math.cos(a);
 // a new cut knocks the older liquid: a ripple outwards
 for(let k=o.k+1;k<3;k++){const h=t-(k*CP+TW+.07);if(h>0&&!(BRK&&k>1)){const e=Math.exp(-4.5*h)*Math.sin(h*13)*.5;p.addScaledVector(p.clone().sub(ct).normalize(),e)}}
 p.x=Math.max(p.x,FOE0.x+1.1+.5*ss(.05,.4,r));p.y=Math.max(p.y,1.1);
 // thickness: a full sheet at first, then surface tension gathers it into webs, strands and beads
 let R0;if(o.bead)R0=o.bead*ss(.03,.12,r)+.05;else{const fg=Math.max(0,o.fing);const sheet=.095+.03*fg*o.w;
  // strands run along the throw, a few cross-webs tie them together; both creep, so holes open and close
  const str=ns(o.u*17+o.k*3+.5*Math.sin(o.w*4+t*.8),o.w*.9,t*.55),crs=ns(o.w*7-t*.7+o.k,o.u*2.2,t*.4);
  const th=Math.max(ss(.16,.55,str+.28*fg),.8*ss(.30,.72,crs));const g2=ss(.08,.5,r+.12*o.w);const bulb=.04*Math.pow(o.w,4)*fg+.05*Math.max(0,ns(o.w*6-t*1.1,o.u*6));
  R0=sheet*(1-g2)+(th>.06?(.045+.075*th+bulb*.6*th)*g2:0);R0*=1-.45*Math.pow(o.w,1.5)*(1-.5*fg*Math.max(0,ns(o.w*8-t*.9,o.u*9)));if(o.w<.1)R0*=1-g2*.7*(1-o.w*10)}
 return{p,R:R0*ss(0,.035,r),r}}
function bfBuild(t){if(!bfm){bfInit();bfm=new MarchingCubes(BFN,bfMat,false,false,400000);bfm.isolation=.42;bfm.scale.setScalar(BFH);bfm.position.copy(BFC);bfm.castShadow=true;bfm.frustumCulled=false;sc.add(bfm);cordGeo.setIndex([]);dropGeo.setIndex([]);dimMat.uniforms.k.value=0}
 bfm.reset();bfMat.uniforms.tm.value=t;foe.position.x=FOE0.x;if(!bladeH)return;const F=bfm.field,N=BFN,h=2*BFH/N;const put=(p,R)=>{R*=1.32;const x=(p.x-BFC.x+BFH)/h,y=(p.y-BFC.y+BFH)/h,z=(p.z-BFC.z+BFH)/h,q=R/h;const a=v=>Math.max(1,Math.ceil(v-q)),b=v=>Math.min(N-2,Math.floor(v+q));for(let k=a(z);k<=b(z);k++)for(let j=a(y);j<=b(y);j++){const d2=(k-z)*(k-z)+(j-y)*(j-y);if(d2>q*q)continue;for(let i=a(x);i<=b(x);i++){const f=1-(d2+(i-x)*(i-x))/(q*q);if(f>0)F[i+N*(j+N*k)]+=f*f}}};
 const er=BRK?t-(CP+TS+1.5):t-FEND;const bp=bladeH.clone().lerp(bladeT,.74);let live=0,inn=0;
 for(const o of BFB){if(BRK&&o.k>1)continue;const b=bfPos(o,t);if(!b||b.R<.045)continue;let p=b.p,R=b.R;
  if(er>0&&BRK){R*=1-ss(0,.35,er);p.y-=.5*er*er*4;if(R<.06)continue}
  else if(er>0){const ct=V(FOE0.x+2.7,5.4,FOE0.z);const tt=ss(0,.18,er);p.lerp(ct,.14*tt);
   // what lies nearest the way over the victim's head goes first and pulls the rest after it
   const f0=bfPos(o,FEND).p;const ord=Math.min(1,Math.max(0,((f0.x-FOE0.x-1)/4.6)*.55+(8-f0.y)/7*.45));const u0=(er-.16-.42*ord)/.5;if(u0>=1){inn++;continue}live++;
   if(u0>0){const u=Math.pow(u0,1.7);const m=V(FOE0.x+.4,8.0+.5*ns(o.u*5,o.w*3),FOE0.z+(p.z-FOE0.z)*.28);const a=p.clone().lerp(m,u),c=m.clone().lerp(bp,u);p=a.lerp(c,u);const tw=.16*Math.sin(Math.PI*u);const an=er*16+o.u*6.28;p.y+=tw*Math.cos(an);p.z+=tw*Math.sin(an);R=R*(1-ss(0,.5,u)*.35)*(1-.55*ss(.75,1,u))}}
  put(p,Math.min(R,.4))}
 // the blade drinks it: a wet film that runs down the steel toward the guard and is gone
 if(er>.45&&!BRK){const fl=ss(.45,.75,er)*(1-ss(1.05,1.35,er));if(fl>.02)for(let i=0;i<=26;i++){const s=.2+.78*i/26;const on=1-ss(1.0,1.35,er+.35*(s-.2));const R=.17*fl*on*(1+.3*Math.sin(s*30-er*22));if(R>.05)put(bladeH.clone().lerp(bladeT,s),R)}
  const j=ss(.62,.8,er)*(1-ss(.85,1.2,er));foe.position.x=FOE0.x-.45*j}
 for(const S of[1,N,N*N]){let a=0;const M=F.length-S;if(S==1){for(let i=1;i<M;i++){const c=F[i];if(a||c||F[i+1])F[i]=(a+2*c+F[i+1])*.25;a=c}}else{for(let o=0;o<S;o++){a=0;for(let i=o+S;i<M;i+=S){const c=F[i];if(a||c||F[i+S])F[i]=(a+2*c+F[i+S])*.25;a=c}}}}
 bfm.update()}
// ---- simulation
const hist=[];let acc=0,accE=0,simT=0;const DT=1/240;const vtmp=new T.Vector3();
function emit(kind,p,v,life,size,stretch){const s=sets[kind];if(s.list.length>=PMAX)return;s.list.push({p:p.clone(),v:v.clone(),age:0,life,size,stretch,sd:R()})}
let arcD=0,caught=0,prevTip=null,prevHand=null,prevTipE=null,nFl=0,nSm=0;
function step(t){
 ARM.quaternion.copy(armQ(t));hero.updateMatrixWorld(true);
 const hand=W(HAND),tip=W(TIPL);hist.push({t,hand,tip});while(hist.length&&t-hist[0].t>.3)hist.shift();
 const vel=prevTip?tip.clone().sub(prevTip).divideScalar(DT):new T.Vector3();prevTip=tip.clone();
 if(MODE=='fire'&&t>=TW&&t<=TS+.015&&prevHand){
  const ign=cl((t-TW)/.04);const dist=tip.distanceTo(prevTipE);arcD+=dist;acc+=dist*3.6;accE+=dist*1.0;
  while(acc>=1){acc-=1;const f=R();const h=prevHand.clone().lerp(hand,f),tp=prevTipE.clone().lerp(tip,f);
   if(arcD<2)continue;const s=1-Math.pow(R(),1.6)*(.4+.12*R());if(s>.12+.88*ign+.05)continue;const p=h.clone().lerp(tp,Math.min(1.02,s));
   const bv=vel.clone().multiplyScalar((.12+.13*R())*s);bv.y+=2.0+R()*.8;bv.x+=(R()-.5)*.5;bv.z+=(R()-.5)*.5;
   const c=R();const fin=Math.min(1,.35+arcD/2.2);const sz=(c<.25?1.45+R()*.25:c<.6?1.05+R()*.2:.8+R()*.15)*fin;const gq=.5+.5*Math.sin(arcD*.9+1.3)*Math.sin(arcD*.47+2.1);nFl++;emit('flame',p,bv,.22+.3*gq+R()*.04,sz,1.35)}
  if(!caught){for(let k=0;k<=10;k++){const p=hand.clone().lerp(tip,.5+k*.05);if(p.x>foe.position.x-1.1&&p.y>.5&&p.y<5.2&&Math.abs(p.z-foe.position.z)<.9){caught=1;
     for(let j=0;j<7;j++){const q=new T.Vector3(foe.position.x-.55,p.y+(R()-.5)*1.4,p.z+(R()-.5)*1.2);emit('flame',q,new T.Vector3(-.3,1.6+R(),(R()-.5)*.4),.35+R()*.15,1.0+R()*.4,1.35)}break}}}
  while(accE>=1){accE-=1;const s=.55+R()*.45;const p=hand.clone().lerp(tip,s);const bv=vel.clone().multiplyScalar(.2);bv.y+=1.5+R()*2;emit('ember',p,bv,.55+R()*.2,.06+R()*.04,1)}}
 holyRec(t,hand,tip);flowEmit(t,hand,tip,prevTipE);bloodStep(t,hand,tip,prevTipE);
 if(SEA)seaEmit(t,hand,tip,prevHand,prevTipE,vel);
 if(STORM&&t>=TW&&t<=TS+.01&&Math.floor(t*240)%3==0)arcPts.push(hand.clone().lerp(tip,.92));
 prevHand=hand.clone();prevTipE=tip.clone();
 if(SEA)seaStep();flowStep(t);
 for(const k in sets){const L=sets[k].list;for(const o of L){o.age+=DT;const f=o.age/o.life;
  if(k=='flame'){o.v.y+=(6+10*f)*DT;o.v.x*=1-4*DT;o.v.z*=1-4*DT;o.v.y*=1-.6*DT;if(f>.72&&!o.sm&&nSm<3&&o.size>.45&&R()<.3){o.sm=1;nSm++;emit('smoke',o.p.clone().add(new T.Vector3(0,o.size*.9,0)),new T.Vector3(0,1.4,0),.6,o.size*.9,2.2)}}
  if(k=='ember'){o.v.y+=1.0*DT;o.v.x+=(R()-.5)*6*DT;o.v.z+=(R()-.5)*6*DT;o.v.multiplyScalar(1-1.8*DT)}
  if(k=='smoke'){o.v.multiplyScalar(1-1.2*DT);o.size*=1+.8*DT}
  o.p.addScaledVector(o.v,DT)}sets[k].list=L.filter(o=>o.age<o.life)}
}
function build(t){
 // cut ribbon
 const live=hist.filter(h=>t-h.t<CUTLIFE&&h.t>=TW-.01&&h.t<=TS+.03);const pos=[],q=[],id=[];
 live.forEach((h,i)=>{const age=(t-h.t)/CUTLIFE;let a=h.hand.clone().lerp(h.tip,MODE=='plain'?.3:(STORM||SEA||FLOW)?.86:.72);if(STORM||SEA||FLOW)a=h.tip.clone().lerp(a,Math.min(1,i/5)); /* storm: thin, tapered start; the bolt is the cut */pos.push(a.x,a.y,a.z,h.tip.x,h.tip.y,h.tip.z);q.push(age,0,age,1);if(i){const b=(i-1)*2;id.push(b,b+1,b+2,b+1,b+3,b+2)}});
 cutGeo.setAttribute('position',new T.Float32BufferAttribute(pos,3));cutGeo.setAttribute('q',new T.Float32BufferAttribute(q,2));cutGeo.setIndex(id);
{const BL=.12;const live=hist.filter(h=>t-h.t<BL&&h.t>=TW-.005&&h.t<=TS+.015);const pos=[],q=[],sx=[],id=[];let acc2=0,prv=null;
  live.forEach((h,i)=>{const age=(t-h.t)/BL;const rise=0;const a=h.hand.clone().lerp(h.tip,.58),b=h.hand.clone().lerp(h.tip,1.04);a.y+=rise*.6;b.y+=rise;
   if(prv)acc2+=h.tip.distanceTo(prv);prv=h.tip;pos.push(a.x,a.y,a.z,b.x,b.y,b.z);q.push(age,0,age,1);sx.push(acc2,acc2);if(i){const k=(i-1)*2;id.push(k,k+1,k+2,k+1,k+3,k+2)}});
  bodyGeo.setAttribute('position',new T.Float32BufferAttribute(pos,3));bodyGeo.setAttribute('q',new T.Float32BufferAttribute(q,2));bodyGeo.setAttribute('s',new T.Float32BufferAttribute(sx,1));bodyGeo.setIndex(id)}
 let energy=0;
 for(const k in sets){const s=sets[k],P=s.geo.attributes.position.array,C=s.geo.attributes.corner.array,D=s.geo.attributes.pd.array;let n=0;
  const L=s.list.slice().sort((a,b)=>b.p.distanceTo(cam.position)-a.p.distanceTo(cam.position));
  for(const o of L){if(n>=PMAX)break;const f=o.age/o.life;let sz=o.size;if(k=='flame'){sz=o.size*(.75+.35*Math.sin(Math.min(1,f*1.5)*Math.PI*.5))*(1-.25*f);energy+=(1-f)}
   const V3=s.geo.attributes.vel.array;for(let c=0;c<4;c++){const j=n*4+c;P.set([o.p.x,o.p.y,o.p.z],j*3);{const e=k=='flame'?Math.min(1,o.age/.06):1;const vl=Math.hypot(o.v.x,o.v.y,o.v.z)||1;V3.set(k=='smoke'?[0,1,0]:[o.v.x/vl*(1-e),o.v.y/vl*(1-e)+e,o.v.z/vl*(1-e)],j*3)}C.set([[-1,-1],[1,-1],[1,1],[-1,1]][c],j*2);D.set([f,o.sd,sz,k=='flame'?o.stretch*(1+.4*Math.max(0,1-o.age/.06)):o.stretch],j*4)}n++}
  s.geo.setDrawRange(0,n*6);for(const a of['position','corner','pd','vel'])s.geo.attributes[a].needsUpdate=true}
 // light at the flames' centre
 const fl=sets.flame.list;if(fl.length){const c=new T.Vector3();fl.forEach(o=>c.add(o.p));c.divideScalar(fl.length);glow.position.copy(c)}
 glow.intensity=Math.min(1,energy/40)*(14+4*Math.sin(t*61)+3*Math.sin(t*37))*(MODE=='fire'?1:0);
 for(const m of[cutMat,flameMat,flameHot,emberMat,smokeMat,bodyMat])m.uniforms.t.value=t;
}
if(Q.get('view')=='behind'){if(BC){cam.position.set(-11,7.2,4.6);cam.lookAt(4,4.2,0)}else{cam.position.set(-7.5,5.2,3.2);cam.lookAt(3.5,2.6,-.2)}}else if(Q.get('view')=='side'){cam.position.set(4.5,4.5,16);cam.lookAt(4.5,2.5,.5)}else if(Q.get('view')=='front'){cam.position.set(15,5,4);cam.lookAt(3,2.5,1)}else if(Q.get('view')=='top'){cam.position.set(4.5,22,1.5);cam.lookAt(4.5,0,1.4)}else{cam.position.set(-3.0,6.6,14.5);cam.lookAt(1.8,3.9,0);if(BC){cam.position.set(BF?-2.2:-3.2,7.4,18.5);cam.lookAt(BF?4:2.7,4.9,0)}}
if(Q.get('view')=='far'){cam.fov=70;cam.position.set(-6,8.5,23.5);cam.lookAt(3.4,3.6,0);cam.updateProjectionMatrix()}
window.path=(n,fps)=>{const o=[];for(let i=0;i<n;i++){ARM.quaternion.copy(armQ(i/fps));hero.updateMatrixWorld(true);o.push([...W(HAND).toArray(),...W(TIPL).toArray()].map(v=>+v.toFixed(4)))}return o};
window.END=BF?(BRK?3.6:4.6):BC?3.9:1.6;
const GAME=Q.get('g');if(GAME){window.gl=r;for(const m of[cut,bodyM])m.visible=false;const{gameView}=await import('./game.js');window.game=await gameView(T,sc,cam,GAME,{night:NIGHT,sun,hemi})}
window.draw=t=>{if(GAME){ARM.quaternion.copy(armQ(t));hero.updateMatrixWorld(true);window.game(t);r.render(sc,cam);return}while(simT<t){simT+=DT;step(simT)}build(t);storm(t);seaBuild();holyBuild(t);flowBuild(t);bloodBuild(t);r.render(sc,cam)};
window.ready=true;window.stats=()=>({nFl,nSm,nodes:STRIPS.map(S=>S.nodes.length)});
