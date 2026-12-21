// Strike preview in a real 3D scene: blocky fighters, swinging sword, fire built the way Roblox builds it
// (Beam ribbon for the cut, ParticleEmitter-style flipbook flames, embers, smoke, one PointLight).
import * as T from './node_modules/three/build/three.module.js';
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
function armQ(t){const q=new T.Quaternion();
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
const CUTLIFE=MODE=='plain'?.24:.10;const STORM=MODE=='storm';const SEA=MODE=='sea';
const cutMat=new T.ShaderMaterial({transparent:true,depthWrite:false,blending:T.AdditiveBlending,side:T.DoubleSide,uniforms:{t:{value:0},plain:{value:MODE=='plain'?1:0},storm:{value:MODE=='storm'?1:0},sea:{value:MODE=='sea'?1:0}},
 vertexShader:`attribute vec2 q;varying vec2 v;void main(){v=q;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}`,
 fragmentShader:NOISE+`uniform float t,plain,storm,sea;varying vec2 v;void main(){float age=v.x,a=v.y;float life=1.-age;
  if(life<=0.)discard;float edge=pow(a,mix(2.2,1.4,plain));float streak=mix(.75,1.,fbm(vec2(a*mix(9.,14.,plain),age*2.)));
  float al=edge*pow(life,mix(1.6,1.1,plain))*streak*mix(1.,1.15,plain);vec3 c=mix(mix(vec3(1.,.55,.2),vec3(1.,.95,.85),smoothstep(.4,.95,a)),vec3(1.),plain);c=mix(c,mix(vec3(.72,.66,1.),vec3(.97,.96,1.),smoothstep(.4,.95,a)),storm);c=mix(c,mix(vec3(.55,.85,.9),vec3(.95,1.,1.),smoothstep(.4,.95,a)),sea);gl_FragColor=vec4(c*al*mix(1.,.45,storm)*mix(1.,.22,sea),1.);}`});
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
// ---- sea: a see-through sheet thrown off the cut keeps the swing's speed, tears into strings, then drops that fall and splash
// over-blended (premultiplied), no glow, no light: water is see-through with a bright thin rim and small sharp highlights
const seaMat=new T.ShaderMaterial({transparent:true,depthWrite:false,side:T.DoubleSide,blending:T.CustomBlending,blendSrc:T.OneFactor,blendDst:T.OneMinusSrcAlphaFactor,uniforms:{night:{value:NIGHT?1:0}},
 vertexShader:`attribute vec2 uv0;attribute vec4 pr;varying vec2 vu;varying vec4 vp;void main(){vu=uv0;vp=pr;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}`,
 fragmentShader:`uniform float night;varying vec2 vu;varying vec4 vp;
  float h(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
  float n(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);}
  void main(){float kind=vp.x,sd=vp.y,tear=vp.z,fade=vp.w;vec3 deep=mix(vec3(.30,.55,.62),vec3(.20,.36,.48),night),rimc=mix(vec3(.93,1.,1.),vec3(.80,.90,1.),night);
   if(kind>1.5){ // splash ring on the ground
    float d=length(vu-.5)*2.;float e=d+(n(vu*5.+sd)-.5)*.05;float ring=smoothstep(.8,.9,e)*(1.-smoothstep(.93,1.,e));float al=ring*.55*fade;gl_FragColor=vec4(rimc*al,al);return;}
   vec2 q=(vu-.5)*2.;float d=length(q);float ns=n(vec2(vu.x*3.+sd*7.,vu.y*5.+sd*3.));float e=d+(ns-.5)*.12;
   float inside=1.-smoothstep(.78,.98,e);
   float br=smoothstep(tear-.12,tear+.12,n(vec2(vu.x*2.2+sd*5.,vu.y*7.+sd)));inside*=mix(1.,br,step(.01,tear)); // tearing: holes open along the sheet
   float rim=smoothstep(.72,.9,e)*inside;
   float spec=smoothstep(.22,.08,length(vu-vec2(.36+.2*h(vec2(sd)),.66)))*inside;
   float al=clamp(.6*inside+rim*.3+spec,0.,1.)*fade;vec3 c=deep*(.6*inside)+rimc*(rim*.3)+vec3(1.)*spec;gl_FragColor=vec4(c*fade,al);}`});
const seaGeo=new T.BufferGeometry();const seaM=new T.Mesh(seaGeo,seaMat);seaM.frustumCulled=false;seaM.renderOrder=3;if(SEA)sc.add(seaM);
const water=[];const cols=[];let seaAcc=0,seaArc=0,seaCaught=0;const G=24,SHEETLIFE=.34;
// the sheet is a strip of columns thrown off the blade; each column = inner + outer point with their own speed
const sheetMat=new T.ShaderMaterial({transparent:true,depthWrite:false,side:T.DoubleSide,blending:T.CustomBlending,blendSrc:T.OneFactor,blendDst:T.OneMinusSrcAlphaFactor,uniforms:{night:{value:NIGHT?1:0}},
 vertexShader:`attribute vec3 sh;varying vec3 vs;void main(){vs=sh;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}`,
 fragmentShader:`uniform float night;varying vec3 vs;
  float h(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
  float n(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);}
  void main(){float u=vs.x,v=vs.y,g=vs.z; // u along the arc (studs), v across 0 inner..1 outer, g = age/life
   vec3 deep=mix(vec3(.32,.56,.62),vec3(.20,.34,.46),night),rimc=mix(vec3(.94,1.,1.),vec3(.78,.88,1.),night);
   float edgeN=(n(vec2(u*2.3,3.))-.5)*.25;float vv=v+edgeN*(1.-v)*0.+edgeN*v; // ragged outer edge
   float body=smoothstep(0.,.3,v)*(1.-smoothstep(.86,1.,vv));float sep=smoothstep(.05,.3,g);
   float tear=smoothstep(.15,.9,g);float str=n(vec2(u*1.1,v*9.));float keep=smoothstep(tear-.08,tear+.08,str+.15*(1.-tear));body*=mix(1.,keep,step(.001,tear));
   float rim=smoothstep(.62,.88,vv)*(1.-smoothstep(.95,1.,vv))*body+ (1.-smoothstep(.0,.12,abs(str-tear)))*tear*body*.0;
   float edgeT=(1.-smoothstep(.0,.06,abs(keep-.5)))*tear*.9*smoothstep(0.,.2,v); // bright where it tears
   float spec=step(.93,n(vec2(u*4.,v*3.)+7.))*body*.9;
   float fade=1.-smoothstep(.75,1.,g);
   float al=clamp(body*.24*sep+rim*.75+edgeT*.6+spec,0.,1.)*fade;vec3 c=deep*body*.24*sep+rimc*(rim*.75+edgeT*.6)+vec3(1.)*spec;gl_FragColor=vec4(c*fade,al);}`});
const sheetGeo=new T.BufferGeometry();const sheetM=new T.Mesh(sheetGeo,sheetMat);sheetM.frustumCulled=false;sheetM.renderOrder=2.5;if(SEA)sc.add(sheetM);
function seaEmit(t,hand,tip,ph,pt,vel){if(!SEA||!ph||t<TW||t>TS+.01)return;const dist=tip.distanceTo(pt);seaArc+=dist;
 if(seaArc>1.5){const i0=hand.clone().lerp(tip,.8),o0=tip.clone().add(tip.clone().sub(hand).normalize().multiplyScalar(.15));
  const out=tip.clone().sub(hero.position).setY(0).normalize();const vi=vel.clone().multiplyScalar(.07).addScaledVector(out,2.5);vi.y+=3.5;const vo=vel.clone().multiplyScalar(.12).addScaledVector(out,5.5);vo.y+=5.5; /* keeps some swing speed, thrown outward and up, falls in an arc */cols.push({t0:t,u:seaArc,pi:i0,po:o0,vi,vo,dropped:0,sd:R()})}
 if(!seaCaught){for(let k=0;k<=10;k++){const p=hand.clone().lerp(tip,.5+k*.05);if(p.x>foe.position.x-1.1&&p.y>.5&&p.y<5.2&&Math.abs(p.z-foe.position.z)<.9){seaCaught=1;
   for(let j=0;j<7;j++){const q=new T.Vector3(foe.position.x-.6,p.y+(R()-.5)*.8,p.z+(R()-.5)*.8);water.push({k:'drop',p:q,v:new T.Vector3(-3-R()*4,1+R()*3.5,(R()-.5)*6),age:0,w:.14+R()*.1,sd:R()})}break}}}}
function seaStep(){const add=[];const t=simT;
 for(const c of cols){const age=t-c.t0;if(age>SHEETLIFE+.05)continue;for(const [p,v,dr] of [[c.pi,c.vi,2.8],[c.po,c.vo,1.6]]){v.y-=G*.6*DT;v.x*=1-dr*DT;v.z*=1-dr*DT;p.addScaledVector(v,DT)}
  if(!c.dropped&&age>SHEETLIFE*(.55+.35*c.sd)){c.dropped=1;const nd=R()<.35?2:1;for(let j=0;j<nd;j++){const f=.4+R()*.6;const p=c.pi.clone().lerp(c.po,f);const v=c.vi.clone().lerp(c.vo,f);v.x+=(R()-.5)*1.5;v.y+=(R()-.5)*1.5;v.z+=(R()-.5)*1.5;add.push({k:'drop',p,v,age:0,w:.13+R()*.13,sd:R()})}}}
 for(const o of water){o.age+=DT;if(o.k=='ring')continue;o.v.y-=G*DT;o.v.x*=1-.4*DT;o.v.z*=1-.4*DT;o.p.addScaledVector(o.v,DT);
  if(o.p.y<.04&&o.v.y<0){o.dead=1;if(o.k=='drop'){add.push({k:'ring',p:new T.Vector3(o.p.x,.03,o.p.z),v:new T.Vector3(),age:0,life:.3,w:.3+o.w*2.5,sd:R()});
    if(o.w>.17)for(let j=0;j<2;j++)add.push({k:'spl',p:new T.Vector3(o.p.x,.05,o.p.z),v:new T.Vector3((R()-.5)*2.4,2+R()*1.5,(R()-.5)*2.4),age:0,w:.07+R()*.04,sd:R()})}}}
 for(let i=water.length-1;i>=0;i--){const o=water[i];if(o.dead||o.age>(o.k=='ring'?o.life:2.5))water.splice(i,1)}water.push(...add);
 // budget (Roblox: ~40 particles at High): rings and splash bits go first, drops in flight are kept
 for(const [k,cap] of [['ring',8],['spl',8]]){let n=0;for(let i=water.length-1;i>=0;i--)if(water[i].k==k&&++n>cap)water.splice(i,1)}
 while(water.length>44){const i=water.findIndex(o=>o.k!='drop');water.splice(i<0?0:i,1)}}
function seaBuild(){if(!SEA)return;const t=simT;
 // sheet strip
 {const live=cols.filter(c=>t-c.t0<SHEETLIFE);const pos=[],sh=[],id=[];live.forEach((c,i)=>{const g=(t-c.t0)/SHEETLIFE;pos.push(c.pi.x,c.pi.y,c.pi.z,c.po.x,c.po.y,c.po.z);sh.push(c.u,0,g,c.u,1,g);if(i){const b=(i-1)*2;id.push(b,b+1,b+2,b+1,b+3,b+2)}});
  sheetGeo.setAttribute('position',new T.Float32BufferAttribute(pos,3));sheetGeo.setAttribute('sh',new T.Float32BufferAttribute(sh,3));sheetGeo.setIndex(id)}
 const pos=[],uv=[],pr=[],id=[];const cp=cam.position;
 for(const o of water){const k0=pos.length/3;let A,B;
  if(o.k=='ring'){const r=o.w*(.25+.75*Math.sqrt(o.age/o.life));A=new T.Vector3(r,0,0);B=new T.Vector3(0,0,r*.95);}
  else{const sp=o.v.length();const ax=sp>.01?o.v.clone().divideScalar(sp):new T.Vector3(0,1,0);const side=ax.clone().cross(cp.clone().sub(o.p).normalize()).normalize();
   const L=o.w*(1+Math.min(2.2,sp*.07)),Wd=o.w;A=ax.multiplyScalar(L*.5);B=side.multiplyScalar(Wd*.5)}
  for(const [sx,sy] of [[-1,-1],[1,-1],[1,1],[-1,1]]){const p=o.p.clone().addScaledVector(A,sy).addScaledVector(B,sx);pos.push(p.x,p.y,p.z);uv.push((sx+1)/2,(sy+1)/2)}
  const kind=o.k=='ring'?2:0;const fade=o.k=='ring'?1-o.age/o.life:1;for(let j=0;j<4;j++)pr.push(kind,o.sd,0,fade);id.push(k0,k0+1,k0+2,k0,k0+2,k0+3)}
 seaGeo.setAttribute('position',new T.Float32BufferAttribute(pos,3));seaGeo.setAttribute('uv0',new T.Float32BufferAttribute(uv,2));seaGeo.setAttribute('pr',new T.Float32BufferAttribute(pr,4));seaGeo.setIndex(id)}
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
 if(SEA)seaEmit(t,hand,tip,prevHand,prevTipE,vel);
 if(STORM&&t>=TW&&t<=TS+.01&&Math.floor(t*240)%3==0)arcPts.push(hand.clone().lerp(tip,.92));
 prevHand=hand.clone();prevTipE=tip.clone();
 if(SEA)seaStep();
 for(const k in sets){const L=sets[k].list;for(const o of L){o.age+=DT;const f=o.age/o.life;
  if(k=='flame'){o.v.y+=(6+10*f)*DT;o.v.x*=1-4*DT;o.v.z*=1-4*DT;o.v.y*=1-.6*DT;if(f>.72&&!o.sm&&nSm<3&&o.size>.45&&R()<.3){o.sm=1;nSm++;emit('smoke',o.p.clone().add(new T.Vector3(0,o.size*.9,0)),new T.Vector3(0,1.4,0),.6,o.size*.9,2.2)}}
  if(k=='ember'){o.v.y+=1.0*DT;o.v.x+=(R()-.5)*6*DT;o.v.z+=(R()-.5)*6*DT;o.v.multiplyScalar(1-1.8*DT)}
  if(k=='smoke'){o.v.multiplyScalar(1-1.2*DT);o.size*=1+.8*DT}
  o.p.addScaledVector(o.v,DT)}sets[k].list=L.filter(o=>o.age<o.life)}
}
function build(t){
 // cut ribbon
 const live=hist.filter(h=>t-h.t<CUTLIFE&&h.t>=TW-.01&&h.t<=TS+.03);const pos=[],q=[],id=[];
 live.forEach((h,i)=>{const age=(t-h.t)/CUTLIFE;let a=h.hand.clone().lerp(h.tip,MODE=='plain'?.3:(STORM||SEA)?.86:.72);if(STORM||SEA)a=h.tip.clone().lerp(a,Math.min(1,i/5)); /* storm: thin, tapered start; the bolt is the cut */pos.push(a.x,a.y,a.z,h.tip.x,h.tip.y,h.tip.z);q.push(age,0,age,1);if(i){const b=(i-1)*2;id.push(b,b+1,b+2,b+1,b+3,b+2)}});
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
cam.position.set(-3.0,6.6,14.5);cam.lookAt(1.8,3.9,0);
window.END=1.6;
window.draw=t=>{while(simT<t){simT+=DT;step(simT)}build(t);storm(t);seaBuild();r.render(sc,cam)};
window.ready=true;window.stats=()=>({nFl,nSm,nW:water.length});
