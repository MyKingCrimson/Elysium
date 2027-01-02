// School strikes from scratch (Dec 24): a three-hit combo per school, each with its own place, timing and way of moving.
//   fire  = a hunger: the white cut burns away like paper, the flames jump to the victim and eat outward through the grass, then starve to ash.
//   storm = a delay: a near-silent cut, everything light lifts off the ground, then the bolt. Nothing lingers.
// Built only from what Roblox has: flipbook particle cards (flamesim.py), beams, small parts, one light per effect, bloom.
import * as T from 'three';
import {EffectComposer} from 'three/addons/postprocessing/EffectComposer.js';
import {RenderPass} from 'three/addons/postprocessing/RenderPass.js';
import {UnrealBloomPass} from 'three/addons/postprocessing/UnrealBloomPass.js';
import {makeSea} from './sea.js';
import {makeHoly} from './holy.js';
import {OutputPass} from 'three/addons/postprocessing/OutputPass.js';
const Q=new URLSearchParams(location.search),MODE=Q.get('m')||'fire',NIGHT=Q.get('night')=='1',VIEW=Q.get('view')||'';
const FIRE=MODE=='fire',STORM=MODE=='storm',SEA=MODE=='sea',HOLY=MODE=='holy';
let seed=7;const R=()=>{seed=(seed*16807)%2147483647;return seed/2147483647},RR=(a,b)=>a+(b-a)*R();
const V=(x,y,z)=>new T.Vector3(x,y,z),cl=(x,a=0,b=1)=>Math.min(b,Math.max(a,x)),ss=(a,b,x)=>{x=cl((x-a)/(b-a));return x*x*(3-2*x)},mix=(a,b,x)=>a+(b-a)*x;
const WID=1280,HEI=720;
const r=new T.WebGLRenderer({antialias:true,preserveDrawingBuffer:true});r.setSize(WID,HEI);r.shadowMap.enabled=true;r.shadowMap.type=T.PCFSoftShadowMap;document.body.appendChild(r.domElement);
// ---- world (same fighters, field and light as the earlier previews)
const SKY=new T.Color(NIGHT?'#1b1a2a':'#8f7f8c');const sc=new T.Scene();sc.background=SKY.clone();sc.fog=new T.Fog(SKY.clone(),26,80);
const cam=new T.PerspectiveCamera(40,16/9,.1,200);
const sun=new T.DirectionalLight('#ffd9b0',2.4);sun.position.set(-17,11,7);sun.castShadow=true;sun.shadow.mapSize.set(2048,2048);Object.assign(sun.shadow.camera,{left:-15,right:15,top:15,bottom:-15});sc.add(sun);
const hemi=new T.HemisphereLight('#c9b6cf','#4c5134',1.3);sc.add(hemi);
if(NIGHT){sun.color.set('#8090c0');sun.intensity=.45;hemi.color.set('#3a3d60');hemi.groundColor.set('#15150f');hemi.intensity=.8}
const SUN0=sun.intensity,HEMI0=hemi.intensity;
const FOE=V(4.3,0,.4);
// burnt ground: one distance field, the fire front runs outward through it
const warp=(x,z)=>.55*Math.sin(x*1.7+z*.9+1.3)+.4*Math.sin(z*2.3-x*1.1+4.)+.22*Math.sin(x*4.1+z*3.7);
const field=(x,z)=>{const dx=x-FOE.x,dz=z-FOE.z;return Math.hypot(dx<0?dx*1.12:dx*.92,dz*1.12)*(1+.17*warp(x,z))};
const FIELDG=`float eh(vec2 p){p=fract(p*vec2(123.34,456.21));p+=dot(p,p+45.32);return fract(p.x*p.y);}float en(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(eh(i),eh(i+vec2(1,0)),f.x),mix(eh(i+vec2(0,1)),eh(i+vec2(1,1)),f.x),f.y);}\nfloat field(vec2 p){vec2 d=p-vec2(4.3,.4);d.x*=d.x<0.?1.12:.92;d.y*=1.12;float w=.55*sin(p.x*1.7+p.y*.9+1.3)+.4*sin(p.y*2.3-p.x*1.1+4.)+.22*sin(p.x*4.1+p.y*3.7);return length(d)*(1.+.17*w);}\n`;
const uBurn={front:{value:0},lag:{value:0},charK:{value:0},ltime:{value:0},wet:{value:0},gold:{value:0}};
{const gg=new T.PlaneGeometry(120,90,120,90).toNonIndexed();gg.rotateX(-Math.PI/2);const p=gg.attributes.position,m={};
 for(let i=0;i<p.count;i++){const k=p.getX(i).toFixed(2)+','+p.getZ(i).toFixed(2);if(!(k in m))m[k]=(R()-.5)*.22;p.setY(i,m[k]-.05)}gg.computeVertexNormals();
 const c=[],a=new T.Color('#6f7a48'),b=new T.Color('#7c8450');for(let i=0;i<p.count;i+=3){const q=a.clone().lerp(b,R());for(let k=0;k<3;k++)c.push(q.r,q.g,q.b)}gg.setAttribute('color',new T.Float32BufferAttribute(c,3));
 const mat=new T.MeshStandardMaterial({vertexColors:true,roughness:1,flatShading:true});
 mat.onBeforeCompile=s=>{Object.assign(s.uniforms,uBurn);s.vertexShader='varying vec3 vW;\n'+s.vertexShader.replace('#include <begin_vertex>','#include <begin_vertex>\nvW=position;');
  s.fragmentShader='varying vec3 vW;uniform float front,lag,charK,ltime,wet,gold;\n'+FIELDG+s.fragmentShader.replace('#include <color_fragment>',`#include <color_fragment>
   float fd=field(vW.xz);float burnt=(1.-smoothstep(front-.35,front,fd))*step(.05,front);float grain=.75+.25*sin(vW.x*23.+sin(vW.z*19.)*2.)*sin(vW.z*27.);
   diffuseColor.rgb=mix(diffuseColor.rgb,vec3(.018,.014,.013)*grain,burnt*charK);
   vec2 wp=(vW.xz-vec2(9.6,.3))/vec2(4.2,2.7);float wv=1.-smoothstep(.75,1.,length(wp)+.12*sin(vW.x*2.3+vW.z*1.7)+.08*sin(vW.z*4.1-vW.x*3.));diffuseColor.rgb*=1.-.55*wet*wv;`)
  .replace('#include <emissivemap_fragment>',`#include <emissivemap_fragment>
   float em=burnt*smoothstep(lag-.9,lag+.5,fd);float cr=pow(1.-abs(2.*en(vW.xz*3.1)-1.),5.)*.8+pow(1.-abs(2.*en(vW.xz*7.3+4.)-1.),6.)*.5;cr*=smoothstep(.25,.7,en(vW.xz*1.3+9.));
   totalEmissiveRadiance+=vec3(1.,.2,.03)*em*(.35+5.*cr)*(.75+.25*sin(ltime*7.+vW.x*5.+vW.z*3.));`)};
 const g=new T.Mesh(gg,mat);g.receiveShadow=true;sc.add(g)}
for(let i=0;i<14;i++){const h=new T.Mesh(new T.ConeGeometry(9+R()*9,6+R()*8,5),new T.MeshStandardMaterial({color:'#75697a',flatShading:true}));h.position.set(-70+i*11,0,-48-R()*12);sc.add(h)}
const NB=3600,blades=[];let grass;
{const bg=new T.ConeGeometry(.075,.95,3);bg.translate(0,.47,0);grass=new T.InstancedMesh(bg,new T.MeshStandardMaterial({color:'#fff',flatShading:true}),NB);grass.receiveShadow=true;grass.frustumCulled=false;
 for(let i=0;i<NB;i++){const x=(R()-.5)*40+1,z=(R()-.6)*30;const b={p:V(x,-.05,z),rx:(R()-.5)*.3,ry:R()*6.3,rz:(R()-.5)*.3,h:.45+R()*.9,c:new T.Color('#7d8a4c').lerp(new T.Color('#b08d4e'),R()),f:field(x,z),d:Math.hypot(x-FOE.x,z-FOE.z),s:R()};blades.push(b)}
 const E=new T.Euler(),q=new T.Quaternion(),M=new T.Matrix4();blades.forEach((b,i)=>{E.set(b.rx,b.ry,b.rz);q.setFromEuler(E);M.compose(b.p,q,V(1,b.h,1));grass.setMatrixAt(i,M);grass.setColorAt(i,b.c)});sc.add(grass)}
const mat=c=>new T.MeshStandardMaterial({color:c,roughness:.95});
function fig(face,shirt,trous,skin='#b07a55'){const root=new T.Group(),g=new T.Group();root.add(g);const b=(w,h,d,c,px,py,pz=0,to=g)=>{const o=new T.Mesh(new T.BoxGeometry(w,h,d),mat(c));o.position.set(px,py,pz);o.castShadow=o.receiveShadow=true;to.add(o);return o};
 b(.96,2,.96,trous,-.5,1,0,root);b(.96,2,.96,trous,.5,1,0,root);const up=new T.Group();up.position.y=2;g.add(up);b(2,2,1,shirt,0,1,0,up);b(1.15,1.15,1.1,skin,0,2.62,0,up);b(1.25,.42,1.2,'#1d1817',0,3.2,0,up);
 const arm=s=>{const a=new T.Group();a.position.set(s*1.48,1.85,0);b(.9,1.2,.95,shirt,0,-.45,0,a);b(.88,.85,.93,skin,0,-1.45,0,a);up.add(a);return a};
 root.up=up;root.l=arm(-1);root.r=arm(1);root.rotation.y=face;sc.add(root);return root}
const hero=fig(Math.PI/2,'#5b4b52','#2f2a2e'),foe=fig(-Math.PI/2,'#8c7a62','#4a3b30');foe.position.copy(FOE);
const ARM=hero.l;
{const st=new T.MeshStandardMaterial({color:'#9a9aa2',metalness:.8,roughness:.32}),add=(w,h,d,y,m)=>{const o=new T.Mesh(new T.BoxGeometry(w,h,d),m);o.position.y=y;o.castShadow=true;ARM.add(o)};
 add(.2,3.3,.07,-3.8,st);add(.75,.13,.18,-2.05,st);add(.14,.6,.14,-1.72,mat('#5a3a2a'))}
// ---- swings: [strike start, tilt]; strike lasts .12 s. The third has a longer wind-up.
const HITS=[[.5,.55],[1.2,-.6],[2.2,.08]],SD=.12,CON=.07; // CON = blade reaches the body this long after the strike starts
const AX=V(-1,.25,.35).normalize(),BASE=new T.Quaternion().setFromEuler(new T.Euler(-Math.PI/2,0,0)),IDLE=new T.Quaternion().setFromEuler(new T.Euler(-.35,0,.1));
const swq=(a,k)=>new T.Quaternion().setFromAxisAngle(V(1,0,0),HITS[k][1]).multiply(new T.Quaternion().setFromAxisAngle(AX,a)).multiply(BASE);
const A0=1.55,A1=-1.3,A2=-1.6,ease=x=>x<.5?2*x*x:1-2*(1-x)*(1-x);
function armQ(t){let q=IDLE.clone(),last=-9;for(let k=0;k<3;k++){const s=HITS[k][0];const w=Math.max(last,s-(k==2?.42:.24));if(t<w)break;
  if(t<s)return q.slerp(swq(A0,k),ss(w,s-.04,t));if(t<s+SD)return swq(A0+(A1-A0)*ease((t-s)/SD),k);if(t<s+.3)return swq(A1+(A2-A1)*ss(s+SD,s+.3,t),k);
  q=swq(A2,k);last=s+.3;if(k==2)return q.slerp(IDLE,ss(s+.75,s+1.2,t))}return q}
function twist(t){let y=0;for(const [s] of HITS)y+=.28*ss(s-.24,s-.03,t)*(1-ss(s,s+SD,t))-.3*ss(s,s+SD,t)*(1-ss(s+.25,s+.55,t));return y}
// when the victim feels it: fire at contact, storm when the bolt lands
const DELAY=[.13,.13,.27],feel=HITS.map(([s],k)=>s+CON+(STORM?DELAY[k]:0));
function pose(t){hero.up.rotation.y=twist(t);hero.up.rotation.x=.10*twist(t);ARM.quaternion.copy(armQ(t));hero.updateMatrixWorld(true);
 let k0=0;feel.forEach((f,k)=>{const a=t-f;if(a>0)k0+=[.7,.75,1.35][k]*Math.exp(-a*5.5)*Math.min(1,a/.035)});if(SEA&&t>2.52){const a=t-2.52;k0+=1.25*Math.exp(-a*3.6)*Math.min(1,a/.08)}foe.up.rotation.x=-.24*k0;foe.up.rotation.y=.12*Math.sin(k0*2.);foe.position.x=FOE.x+.22*k0;
 foe.l.rotation.set(-.45*k0,0,-.35*k0);foe.r.rotation.set(-.35*k0,0,.3*k0);foe.updateMatrixWorld(true)}
const HANDL=V(0,-2.1,0),TIPL=V(0,-5.5,0),W=v=>v.clone().applyMatrix4(ARM.matrixWorld);
const blade=t=>{pose(t);return{hand:W(HANDL),tip:W(TIPL)}};
const PATH=HITS.map(([s],k)=>{const o=[];for(let i=0;i<=48;i++){const t=s+SD*(.04+.96*i/48);o.push({t,...blade(t)})}return o});
const NOISE=`float h(vec2 p){p=fract(p*vec2(123.34,456.21));p+=dot(p,p+45.32);return fract(p.x*p.y);}
float vn(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);}
float fbm(vec2 p){float a=.5,s=0.;for(int i=0;i<4;i++){s+=a*vn(p);p=p*2.03+7.;a*=.5;}return s;}`;
const PRE={transparent:true,depthWrite:false,side:T.DoubleSide,blending:T.CustomBlending,blendSrc:T.OneFactor,blendDst:T.OneMinusSrcAlphaFactor};
// ---- the cut: a white crescent left standing in the air where the blade passed. s 0..1 along, a 0..1 across (1 = the tip side)
const cuts=PATH.map((P,k)=>{const n=P.length,pos=[],q=[],id=[];let L=0;P.forEach((h,i)=>{if(i)L+=h.tip.distanceTo(P[i-1].tip);const s=i/(n-1);const wd=STORM?.10:SEA?.22:HOLY?.16:.34;const wm=wd*Math.pow(Math.sin(Math.PI*Math.pow(s,.8)),.8);
   for(let j=0;j<=6;j++){const a=j/6;const f=1.0-wm*(1-a);const p=h.hand.clone().lerp(h.tip,f);pos.push(p.x,Math.max(.06,p.y),p.z);q.push(s,a,L,h.t)}
   if(i)for(let j=0;j<6;j++){const b=(i-1)*7+j;id.push(b,b+1,b+7,b+1,b+8,b+7)}});
 const g=new T.BufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute(pos,3));g.setAttribute('q',new T.Float32BufferAttribute(q,4));g.setIndex(id);
 const m=new T.ShaderMaterial({...PRE,uniforms:{t:{value:0},end:{value:HITS[k][0]+SD},fire:{value:FIRE?1:0},sd:{value:k*3.7},slow:{value:STORM?.16:.26}},vertexShader:`attribute vec4 q;varying vec4 v;void main(){v=q;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}`,
  fragmentShader:NOISE+`uniform float t,end,fire,sd,slow;varying vec4 v;void main(){float age=t-v.w;if(age<0.)discard;float a=v.y,s=v.x,L=v.z;
   float ends=smoothstep(0.,.12,s)*smoothstep(1.,.93,s);float body=smoothstep(0.,.5,a)*smoothstep(1.,.93,a);
   if(fire<.5){float k=1.-smoothstep(.05,slow,age);float al=body*ends*k*.85;gl_FragColor=vec4(vec3(.95,.95,1.)*al,al*.6);return;}
   // burning paper: the hole eats in from both rims and from spots in the middle; its lip glows, just behind the lip it chars
   float n=fbm(vec2(L*.9+sd,a*2.2+sd))*.7+fbm(vec2(L*3.1,a*5.+sd))*.3;float mid=1.-abs(a-.62)*1.5;float life=mid*.55+n*.75+.12*s;float b=(t-end+.05)*2.7;float d=life-b;
   if(d<0.)discard;float lip=1.-smoothstep(.02,.10,d),chr=smoothstep(.07,.13,d)*(1.-smoothstep(.15,.34,d));
   float al=body*ends*(.96);vec3 c=mix(vec3(1.02),vec3(.09,.05,.04),chr*.85);c=mix(c,vec3(3.2,.95,.14),lip);al=max(al,lip*ends*.9);
   gl_FragColor=vec4(c*al,al);}`});
 const o=new T.Mesh(g,m);o.frustumCulled=false;o.renderOrder=5;sc.add(o);return o});
// ---- cards: camera-facing quads that stand up (or lie along an axis). kind picks the material
const CMAX=700;
function cardSet(material,order){const g=new T.BufferGeometry(),n=CMAX*4;for(const[k,s]of[['position',3],['c',2],['d',4],['e',4]])g.setAttribute(k,new T.BufferAttribute(new Float32Array(n*s),s));
 const id=[];for(let i=0;i<CMAX;i++){const b=i*4;id.push(b,b+1,b+2,b,b+2,b+3)}g.setIndex(id);const m=new T.Mesh(g,material);m.frustumCulled=false;m.renderOrder=order;sc.add(m);
 return{fill(L){L.sort((a,b)=>b.p.distanceToSquared(cam.position)-a.p.distanceToSquared(cam.position));const A=g.attributes;let n=0;const vd=V(0,0,0),sd=V(0,0,0),up=V(0,0,0);
  for(const o of L){if(n>=CMAX)break;vd.copy(cam.position).sub(o.p).normalize();up.copy(o.ax||UP);if(!o.world)up.addScaledVector(vd,-up.dot(vd)).normalize();sd.copy(up).cross(vd).normalize();if(o.rot){const c=Math.cos(o.rot),s=Math.sin(o.rot);const u2=up.clone().multiplyScalar(c).addScaledVector(sd,s);sd.multiplyScalar(c).addScaledVector(up,-s);up.copy(u2)}
   if(o.flat){up.set(0,0,1);sd.set(1,0,0)}
   for(let j=0;j<4;j++){const x=[-1,1,1,-1][j],y=[-1,-1,1,1][j],i=n*4+j,yy=y+(o.lift==null?0:o.lift);A.position.setXYZ(i,o.p.x+sd.x*x*o.w+up.x*yy*o.h,o.p.y+sd.y*x*o.w+up.y*yy*o.h,o.p.z+sd.z*x*o.w+up.z*yy*o.h);A.c.setXY(i,x*(o.flip?-1:1),y);A.d.setXYZW(i,o.f,o.s,o.a,o.v||0);A.e.setXYZW(i,...(o.col||[1,1,1]),0)}n++}
  g.setDrawRange(0,n*6);for(const k in A)A[k].needsUpdate=true}}}
const UP=V(0,1,0);const CV=`attribute vec2 c;attribute vec4 d,e;varying vec2 u;varying vec4 vd,ve;void main(){u=c*.5+.5;vd=d;ve=e;gl_Position=projectionMatrix*viewMatrix*vec4(position,1.);}`;
const tex=await Promise.all(['lick1','lick2','lick3','loop1'].map(n=>new T.TextureLoader().loadAsync('flipbooks/'+n+'.png')));tex.forEach(x=>{x.generateMipmaps=false;x.minFilter=T.LinearFilter});
// flame: heat from the flipbook -> four flat-ish tones with crisp rims, darker and redder as the card dies
const flames=cardSet(new T.ShaderMaterial({...PRE,uniforms:{a0:{value:tex[0]},a1:{value:tex[1]},a2:{value:tex[2]},a3:{value:tex[3]}},vertexShader:CV,fragmentShader:`uniform sampler2D a0,a1,a2,a3;varying vec2 u;varying vec4 vd;
 vec2 at(float f,vec2 p){f=clamp(f,0.,63.);float x=mod(f,8.),y=floor(f/8.+.001);vec2 q=(vec2(x,7.-y)+clamp(p,.01,.99))/8.;return vd.w<.5?texture2D(a0,q).rg:vd.w<1.5?texture2D(a1,q).rg:vd.w<2.5?texture2D(a2,q).rg:texture2D(a3,q).rg;}
 void main(){float f=vd.x;vec2 g=mix(at(floor(f),u),at(floor(f)+1.,u),fract(f));float T=g.x*smoothstep(.10,.24,u.y);T*=vd.z;
  float m=smoothstep(.07,.15,T);if(m<.01)discard;vec3 c=mix(vec3(.30,.018,.004),vec3(.95,.13,.012),smoothstep(.12,.24,T));c=mix(c,vec3(1.7,.55,.06),smoothstep(.30,.46,T));c=mix(c,vec3(2.3,1.45,.55),smoothstep(.62,.86,T));
  float al=m*mix(.75,.96,smoothstep(.1,.3,T));gl_FragColor=vec4(c*al,al*.92);}`}),7);
const softs=cardSet(new T.ShaderMaterial({...PRE,vertexShader:CV,fragmentShader:NOISE+`varying vec2 u;varying vec4 vd,ve;void main(){vec2 q=u*2.-1.;float n=fbm(u*2.6+vec2(vd.y*31.,vd.y*17.-vd.x*.6));float a=(1.-smoothstep(.15,1.,length(q)+(n-.5)*.9))*vd.z;if(a<.004)discard;gl_FragColor=vec4(ve.rgb*(.75+.5*n)*a,a);}`}),6);
const dots=cardSet(new T.ShaderMaterial({...PRE,vertexShader:CV,fragmentShader:`varying vec2 u;varying vec4 vd,ve;void main(){vec2 q=u*2.-1.;float a=vd.w>.5?step(abs(q.x)+abs(q.y)*.8,1.):1.-smoothstep(.35,1.,length(q));a*=vd.z;if(a<.01)discard;gl_FragColor=vec4(ve.rgb*a,a*(vd.w>.5?1.:.0));}`}),8);
const lampA=new T.PointLight('#ff7a30',0,15,1.3),lampB=new T.PointLight('#ff6a20',0,13,1.4);sc.add(lampA,lampB);
let parts=[];const DT=1/120;let simT=0;
// ============================================================ FIRE
const LIFE=[.62,.95],REACH=[1.7,2.7,4.1];
function frontAt(t){let f=0;feel.forEach((h,k)=>{const from=k?REACH[k-1]:0;f+=(REACH[k]-from)*(1-Math.pow(1-cl((t-h-.05)/[.6,.7,1.15][k]),2))});return f}
const seeds=[];if(FIRE){for(let i=0;i<2600&&seeds.length<150;i++){const a=R()*6.283,d=Math.sqrt(R())*5.2,p=V(FOE.x+Math.cos(a)*d,0,FOE.z+Math.sin(a)*d),f=field(p.x,p.z);if(f>REACH[2]-.05||f<.35)continue;if(p.distanceTo(V(0,0,0))<1.5)continue;if(seeds.some(s=>s.p.distanceTo(p)<.42))continue;seeds.push({p,f,n:0,next:0,big:R()})}}
const flame=(p,h,life,v,o={})=>parts.push({k:'flame',p,h,life,v,age:0,flip:R()<.5,s:R(),...o,var:o.var==null?Math.floor(R()*3):o.var});
const ember=(p,v,life,sz)=>parts.push({k:'ember',p,v,life,sz,age:0,s:R()});
// places on the victim that can burn: back, far side, shoulders. The chest and face stay clear so you can read the fighter.
const SPOT=[[-.9,3.0,.55],[.0,3.4,.6],[.8,2.7,.6],[-.5,2.2,.6],[.6,3.8,.45],[-1.5,3.7,.2],[1.5,3.7,.2],[-1.6,2.7,.3],[1.6,2.7,.3],[-.3,1.1,.55],[.6,1.3,.5],[0,4.6,.6]].map(([x,y,z])=>V(x,y-2,-z)); // local to the upper body, z- = back
let heat=0,burnAcc=0;const cutLit=[0,0,0];
function fireStep(t){
 HITS.forEach(([s],k)=>{
  // flames lick off the burning cut, first at its rims
  const a=t-(s+SD-.03);if(a>0&&a<.30){cutLit[k]+=DT*150;while(cutLit[k]>1){cutLit[k]--;const u=.12+.8*R(),h=PATH[k][Math.floor(u*48)];const f=R()<.5?1:.76;const p=h.hand.clone().lerp(h.tip,f);if(p.y<.4)continue;
    const sz=(.55+1.1*Math.pow(R(),1.8))*(1-.4*a/.3)*Math.sin(Math.PI*u)**.5;flame(p,sz,.22+.2*R(),V(.4*(R()-.5),.5+.8*R(),.4*(R()-.5)),{lift:.62});if(R()<.6)ember(p.clone(),V(RR(-1,2.5),RR(1,4),RR(-1.5,1.5)),RR(.5,1.1),RR(.025,.05))}}
  if(Math.abs(t-feel[k])<DT*.51){heat+=[.8,.7,1.1][k];
   for(let j=0;j<[5,4,8][k];j++){const u=.35+.45*R(),h=PATH[k][Math.floor(u*48)];const p=h.hand.clone().lerp(h.tip,.8);p.x=Math.min(p.x,FOE.x+.6);flame(p.lerp(V(FOE.x+.4,3,FOE.z-.3),.45*R()),RR(1.1,1.9),RR(.4,.6),V(RR(1.5,4.5),RR(.8,2.5),RR(-1.5,1)))}
   for(let j=0;j<[16,18,34][k];j++)ember(V(FOE.x-.3,RR(1.8,4.2),FOE.z+RR(-.7,.7)),V(RR(-1,6),RR(1,7),RR(-3.5,3.5)),RR(.6,1.5),RR(.025,.06))}});
 // hunger on the victim: climbs from the hips to the shoulders, starves once nobody feeds it
 const starve=ss(feel[2]+.55,feel[2]+1.5,t);heat=Math.max(0,heat-DT*(t>feel[2]+.5?1.5:.28));
 burnAcc+=DT*Math.min(2.,heat)*20;while(burnAcc>1){burnAcc--;const q=SPOT[Math.floor(R()*SPOT.length)].clone();q.x+=RR(-.2,.2);const p=q.applyMatrix4(foe.up.matrixWorld);const pow=cl(heat/1.3,.35,1);flame(p,RR(1.1,2.0)*pow*(1-.4*starve),RR(.42,.62),V(RR(-.2,.5),RR(.8,1.5),RR(-.2,.2)))}
 // hunger on the ground: every seed catches when the front reaches it, burns for a while, then is eaten out from the middle
 const F=frontAt(t);for(const s of seeds){if(s.f>F)continue;if(!s.t0){s.t0=t;s.next=t}const age=t-s.t0,dur=.55+.35*s.big+(s.f>2.6?.25:0);
  if(age<dur&&t>=s.next){s.next=t+RR(.30,.42);const pw=(1-.45*age/dur)*(s.f>F-.7?1:.62);const p=s.p.clone().add(V(RR(-.12,.12),-.05,RR(-.12,.12)));flame(p,(.75+1.5*s.big*s.big)*pw*RR(.85,1.15),RR(.5,.75),V(p.x-FOE.x,0,p.z-FOE.z).setLength(.35).setY(.25),{lift:.74,g:1,var:R()<.75?3:undefined,wd:1.25});if(R()<.3)ember(p.clone().setY(.4),V(RR(-.6,.6),RR(1.5,3.5),RR(-.6,.6)),RR(.7,1.4),RR(.02,.045))}
  if(age>dur&&!s.ash){s.ash=1;if(R()<.85)parts.push({k:'ash',p:s.p.clone().setY(.2),v:V(RR(-.3,.5),RR(.7,1.9),RR(-.3,.3)),life:RR(1.2,2.2),age:0,s:R(),sz:RR(.05,.11)});if(R()<.4)parts.push({k:'smoke',p:s.p.clone().setY(.5),v:V(.25,1.1,-.1),life:RR(1,1.6),age:0,s:R(),sz:RR(.5,.9)})}}
}
// ============================================================ STORM
const pebbles=[];let pebM;const bolts=[];
const boltU={night:{value:NIGHT?1:0}};
const stripMat=new T.ShaderMaterial({...PRE,uniforms:boltU,vertexShader:`attribute vec4 a;varying vec4 v;void main(){v=a;gl_Position=projectionMatrix*viewMatrix*vec4(position,1.);}`,
 fragmentShader:`varying vec4 v;uniform float night;void main(){float x=abs(v.x),k=v.y,w=v.z;float core=1.-smoothstep(w*.75,w,x);float gl=pow(max(0.,1.-x),2.6);
 vec3 c=vec3(3.2,3.,3.6)*core*k+vec3(.42,.26,1.25)*gl*k*mix(1.,.8,night);float al=max(core*min(1.,k*1.4),gl*.38*k);gl_FragColor=vec4(c,al);}`});
const stripG=new T.BufferGeometry(),stripM=new T.Mesh(stripG,stripMat);stripM.frustumCulled=false;stripM.renderOrder=9;sc.add(stripM);
let SP,SA,SI;function sBegin(){SP=[];SA=[];SI=[]}
// w = half width of the white core in studs; the glow around it is 5x wider. ground=true lies flat
function sLine(pts,w0,w1,k0,k1=k0,ground=false){const n=pts.length;if(n<2)return;const b=SP.length/3;let pn=null;for(let i=0;i<n;i++){const p=pts[i],s=i/(n-1),tg=pts[Math.min(n-1,i+1)].clone().sub(pts[Math.max(0,i-1)]).normalize();const nv=(ground?tg.cross(UP):tg.cross(cam.position.clone().sub(p).normalize())).normalize();if(pn&&nv.dot(pn)<0)nv.negate();pn=nv;
  const w=mix(w0,w1,s),g=w*5+.10,k=mix(k0,k1,s);for(const x of[-1,1]){SP.push(p.x+nv.x*g*x,p.y+nv.y*g*x,p.z+nv.z*g*x);SA.push(x,k,w/g,0)}if(i){const j=b+(i-1)*2;SI.push(j,j+1,j+2,j+1,j+3,j+2)}}}
function sEnd(){stripG.setAttribute('position',new T.Float32BufferAttribute(SP,3));stripG.setAttribute('a',new T.Float32BufferAttribute(SA,4));stripG.setIndex(SI)}
const jag=(a,b,n,amp)=>{let P=[a.clone(),b.clone()];for(let i=0;i<n;i++){const o=[P[0]];for(let j=1;j<P.length;j++){const A=P[j-1],B=P[j],L=A.distanceTo(B);o.push(A.clone().lerp(B,RR(.38,.62)).add(V(R()-.5,(R()-.5)*.55,R()-.5).multiplyScalar(L*amp)),B)}P=o;amp*=.92}return P};
// a real strike: one channel, forks that leave it downward at 20-45 degrees and fork again, thinner each time, ending in points
let SKYB=null;function skyBolt(){seed=4242;const top=V(FOE.x+2.2,25,FOE.z-5),hit=V(FOE.x+.15,5.2,FOE.z-.1);const main=jag(top,hit,6,.52);const L=[];
 const fork=(p,dir,len,lv)=>{const e=p.clone().addScaledVector(dir,len);const P=jag(p,e,lv?3:4,.38);L.push({P,lv});const n=lv==0?3:lv==1?1:0;for(let i=0;i<n;i++){const q=P[Math.floor(P.length*RR(.25,.8))];fork(q,dir.clone().add(V(RR(-.8,.8),RR(-.35,.1),RR(-.5,.5))).normalize(),len*RR(.35,.55),lv+1)}};
 for(const f of[.30,.42,.52,.58,.64,.70,.76,.82,.88,.93]){const p=main[Math.floor(main.length*f)];const sg=(Math.round(f*100)%2?1:-1);fork(p,V(sg*RR(.55,1.),-RR(.6,1.),RR(-.4,.5)).normalize(),RR(2.2,5.2)*(1.15-f*.6),0)}
 return{main,L}}
function rootsOn(c,n,len,sd){seed=sd;const L=[];for(let i=0;i<n;i++){const a=6.283*(i+RR(-.3,.3))/n;const go=(p,a,len,lv)=>{const P=[p];let d=a;const st=Math.max(3,Math.round(len/.28));for(let j=0;j<st;j++){d+=RR(-.55,.55);const q=P[P.length-1].clone().add(V(Math.cos(d)*len/st,0,Math.sin(d)*len/st));P.push(q);if(lv<2&&R()<.30)go(q,d+(R()<.5?-1:1)*RR(.5,.95),len*(1-j/st)*.6,lv+1)}L.push({P,lv})};go(c.clone(),a,len*RR(.65,1.1),0)}return L}
let ROOT=null,LEAD=null;
if(STORM){SKYB=skyBolt();ROOT=rootsOn(V(FOE.x,.12,FOE.z),7,3.6,99);seed=31;LEAD=[];for(let i=0;i<9;i++){const a=i*.75+RR(-.2,.2),d=RR(1.0,2.7);const p=V(FOE.x+Math.cos(a)*d,.05,FOE.z+Math.sin(a)*d);LEAD.push(jag(p,V(mix(p.x,FOE.x,.35)+RR(-.3,.3),RR(1.6,3.4),mix(p.z,FOE.z,.35)),4,.42))}
 seed=77;const n=46;pebM=new T.InstancedMesh(new T.DodecahedronGeometry(1,0),new T.MeshStandardMaterial({color:'#fff',roughness:1,flatShading:true}),n);pebM.castShadow=true;pebM.frustumCulled=false;for(let i=0;i<n;i++){const a=R()*6.283,d=.95+Math.sqrt(R())*3.1;const sz=.07+.2*Math.pow(R(),1.8);pebbles.push({p0:V(FOE.x+Math.cos(a)*d,sz*.6,FOE.z+Math.sin(a)*d),sz,d,a,up:RR(.35,1),r:V(RR(-3,3),RR(-3,3),RR(-3,3)),v:V(0,0,0),p:null,s:R()});pebM.setColorAt(i,new T.Color('#5d5560').lerp(new T.Color('#8b7f78'),R()))}pebbles.forEach(b=>{b.p=b.p0.clone();b.rot=V(R()*6,R()*6,R()*6)});sc.add(pebM)}
const liftNow=t=>{let L=0,q=0;HITS.forEach(([s],k)=>{const c=s+CON,b=feel[k];if(t>c&&t<b){const u=(t-c)/(b-c);L=[2.,2.5,6.][k]*(1-Math.pow(1-u,2.4));q=[.3,.4,1][k]*Math.min(1,u*2.2)}});return[L,q]};
function stormStep(t){const[L,q]=liftNow(t);
 for(const b of pebbles){if(L>0){const near=1.15-.18*b.d;const y=b.p0.y+L*b.up*near*(1-1.6*b.sz);b.p.y+=(y-b.p.y)*Math.min(1,DT*30);b.v.set(0,0,0);b.rot.addScaledVector(b.r,DT*.5)}
  else{b.v.y-=34*DT;b.p.addScaledVector(b.v,DT);b.rot.addScaledVector(b.r,DT*Math.min(3,b.v.length()*.6));if(b.p.y<b.p0.y){b.p.y=b.p0.y;if(b.v.y<-3){b.v.y*=-.28;b.v.x*=.5;b.v.z*=.5}else b.v.set(0,0,0)}}}
 feel.forEach((f,k)=>{if(Math.abs(t-f)<DT*.51){for(const b of pebbles){const w=k==2?1:.16;b.v.set(Math.cos(b.a)*RR(7,15)*w,RR(2,8)*w,Math.sin(b.a)*RR(7,15)*w)}
   const n=k==2?34:7;for(let i=0;i<n;i++){const a=6.283*i/n+RR(-.1,.1),sp=k==2?RR(9,15):RR(3,5);parts.push({k:'dust',p:V(FOE.x+Math.cos(a)*.5,.25,FOE.z+Math.sin(a)*.5),v:V(Math.cos(a)*sp,RR(.1,.9),Math.sin(a)*sp),life:k==2?RR(.45,.8):RR(.3,.45),age:0,s:R(),sz:k==2?RR(.55,1):.4})}
   const m=k==2?46:12;for(let i=0;i<m;i++){const a=R()*6.283;parts.push({k:'spark',p:V(FOE.x+RR(-.4,.4),k==2?RR(.1,.6):RR(2,3.8),FOE.z+RR(-.4,.4)),v:V(Math.cos(a)*RR(2,9),RR(2,k==2?11:5),Math.sin(a)*RR(2,9)),life:RR(.2,.5),age:0,s:R(),sz:RR(.018,.035)})}}
   });
 if(q>0&&R()<DT*150*q)parts.push({k:'mote',p:V(FOE.x+RR(-3,3),.1,FOE.z+RR(-2.6,2.6)),v:V(0,RR(2,6),0),life:RR(.25,.5),age:0,s:R(),sz:RR(.02,.05)})}
function stormDraw(t){sBegin();let fl=0,lp=V(FOE.x,3,FOE.z);
 for(let k=0;k<3;k++){const a=t-feel[k],c=t-(HITS[k][0]+CON);
  if(k==2&&c>0&&a<0){const u=c/DELAY[2];LEAD.forEach((P,i)=>{const v=cl(u*1.5-i*.05);const n=Math.floor(P.length*v);sLine(P.slice(0,n),.008,.004,.30*v,.55*v)})}
  if(a<0)continue;
  if(k<2&&a<.17){ // crackle: blade to victim, one arc over the body, one into the ground. Two shapes, never dark in between
   const e=Math.pow(1-a/.17,1.5);seed=300+k*40+(a>.06?7:0);const b=blade(t);const from=b.tip.clone();if(from.y<.15)from.y=.15;const to=V(foe.position.x-.55,3.2+.5*k,FOE.z+.25);sLine(jag(from,to,4,.42),.055,.03,1.1*e,.8*e);
   sLine(jag(to,V(foe.position.x+.6,4.7,FOE.z+.6),4,.6),.03,.004,.8*e,.4*e);sLine(jag(to,V(FOE.x+RR(-1.2,1.),.08,FOE.z+RR(.7,1.5)),4,.4),.032,.008,.8*e,.5*e);fl=Math.max(fl,.16*e)}
  if(k==2&&a<.42){const e=Math.pow(1-cl(a/.36),1.4);fl=Math.max(fl,a<.034?1:.5*Math.pow(1-cl((a-.034)/.24),1.5));
   // the channel cools from a solid line to a string of beads
   const M=SKYB.main,bead=ss(.13,.32,a);if(bead<.02)sLine(M,.15*(.45+.55*e),.12*(.45+.55*e),1.6*e+.2);else for(let i=0;i<M.length-3;i+=5)sLine(M.slice(i,i+Math.max(2,Math.round(6-4*bead))),.09*e+.012,.05*e+.008,1.2*e+.05);
   const fe=1-cl(a/.13);if(fe>0)for(const{P,lv}of SKYB.L)sLine(P,[.055,.026,.013][lv],.003,[1.1,.8,.55][lv]*fe,.35*fe);
   seed=900+Math.floor(a/.05);const be=1-cl(a/.22);if(be>0)for(let i=0;i<4;i++){const s=i%2?1:-1;const y=5.1;const mid=V(foe.position.x+s*RR(.6,1.),RR(2.4,3.6),FOE.z+RR(.4,1.2));const g=V(FOE.x+s*RR(.5,1.4),.1,FOE.z+RR(.2,1.4));sLine(jag(V(foe.position.x+.1,y,FOE.z),mid,3,.4),.05,.035,1.1*be);sLine(jag(mid,g,3,.45),.035,.02,1.1*be,.8*be)}}
  if(k==2&&a<.75){const grow=cl(a/.05),e=Math.pow(1-cl(a/.75),1.8);for(const{P,lv}of ROOT){const n=Math.max(2,Math.ceil(P.length*grow));sLine(P.slice(0,n),[.045,.026,.014][lv],.004,1.25*e,.5*e,true)}}}
 sEnd();const[,q]=liftNow(t);const dim=1-(NIGHT?.2:.38)*q*(q>.5?1:.3);hemi.intensity=HEMI0*dim*(1+.55*fl);sun.intensity=SUN0*dim;sc.background.copy(SKY).multiplyScalar(dim).lerp(new T.Color('#cfc6ff'),(NIGHT?.11:.30)*fl);sc.fog.color.copy(sc.background);
 lampA.color.set('#c9beff');lampA.distance=22;lampA.position.copy(lp).add(V(-1.2,3.6,2.6));lampA.intensity=42*fl;lampB.color.set('#b7a8ff');const g=t-feel[2];lampB.position.set(FOE.x,.8,FOE.z+.6);lampB.intensity=g>0?14*Math.pow(1-cl(g/.6),2):0;
 const E=new T.Euler(),qq=new T.Quaternion(),Mx=new T.Matrix4();pebbles.forEach((b,i)=>{E.set(b.rot.x,b.rot.y,b.rot.z);qq.setFromEuler(E);Mx.compose(b.p,qq,V(b.sz,b.sz*.8,b.sz));pebM.setMatrixAt(i,Mx)});pebM.instanceMatrix.needsUpdate=true}
// ============================================================ SEA, HOLY
const sea=SEA?makeSea({sc,cam,V,R,RR,HITS,SD,CON,blade,FOE,NIGHT,NOISE,DT,parts:()=>parts}):null;
const holy=HOLY?makeHoly({sc,V,HITS,SD,CON,FOE,NIGHT,NOISE,PRE}):null;
const lace=cardSet(new T.ShaderMaterial({...PRE,vertexShader:CV,fragmentShader:NOISE+`varying vec2 u;varying vec4 vd,ve;void main(){vec2 q=u*2.-1.;float n=fbm(u*3.2+vd.y*40.),th=mix(.35,.8,vd.x);float w=1.-abs(fbm(u*5.+vd.y*23.)-.5)*3.4;float a=smoothstep(th,th+.18,w)*(1.-smoothstep(.45,1.,length(q)+(n-.5)*.8))*vd.z;if(a<.01)discard;gl_FragColor=vec4(ve.rgb*a,a);}`}),3.2);
function holyStep(t){holy.hit.forEach((h,k)=>{if(Math.abs(t-h)<DT*.51)for(let i=0;i<[10,10,16][k];i++){const a=RR(-.95,.95),b=RR(-.95,.95);parts.push({k:'gmote',p:holy.C.clone().addScaledVector(holy.U,a*holy.SC).add(V(RR(-1,1),b*holy.SC,RR(-1,1))),v:V(0,0,0),life:9,age:0,s:R(),sz:RR(.022,.05)})}})
 if(t>holy.LIGHT)for(const o of parts)if(o.k=='gmote'){o.v.y+=(1.1+1.6*o.s-o.v.y)*DT*2.5;if(t>holy.OUT+.2+.7*o.s)o.life=Math.min(o.life,o.age+.4)}}
// ---- grass reacts: burns down black behind the front / stands on end, then is flattened by the shock ring and springs back
const _E=new T.Euler(),_q=new T.Quaternion(),_M=new T.Matrix4(),_c=new T.Color(),_t=new T.Quaternion(),_ax=V(0,0,0),BLACK=new T.Color('#120e0d'),HOT=new T.Color(5,1.1,.12),WET=new T.Color('#2f3a2a'),GOLD=new T.Color(1.6,1.05,.42),ZM=V(0,0,-1);let goldK=0;
function grassDraw(t){if(HOLY)goldK=.75*ss(holy.LIGHT+.05,holy.LIGHT+.14,t)*(1-ss(holy.OUT+.1,holy.OUT+.9,t));let F=0,F2=0;if(FIRE){F=frontAt(t);F2=frontAt(t-.45)}const[,q]=STORM?liftNow(t):[0,0],a=STORM?t-feel[2]:-1;
 blades.forEach((b,i)=>{if(b.d>9)return;let h=b.h,w=1,rx=b.rx,rz=b.rz,bend=0,bendX=0;_c.copy(b.c);
  if(FIRE&&b.f<F){const u=cl((F-b.f)/.5);h*=mix(1,.22+.25*b.s,u);w=mix(1,.7,u);_c.lerp(BLACK,u);const hot=u*(b.f>F2-.15?1:0)*(.4+.6*b.s);_c.lerp(HOT,hot*.35*(1-ss(feel[2]+1.4,feel[2]+2.6,t)))}
  if(STORM){const e=q*cl(1.25-b.d*.24);rx*=1-e;rz*=1-e;h*=1+.35*e;if(a>0){const ring=b.d/17;const z=a-ring;if(z>0)bend=1.35*Math.exp(-z*4.2)*Math.cos(z*9)*cl(1.35-b.d*.15)}}
  if(SEA){const c=sea.crashAt();if(c>0){const u=(b.p.x-9.6)/4.4,w=(b.p.z-.3)/2.9,k=cl(1.25-(u*u+w*w));const a=t-c-Math.max(0,b.p.x-8.6)/13;if(k>0&&a>0){bendX=1.25*k*cl(a/.08)*(1-.8*ss(.9,2.,a));_c.lerp(WET,.5*k*cl(a/.1))}}}
  if(HOLY){const k=cl(1.2-b.d*.22);_c.lerp(GOLD,k*goldK)}
  _E.set(rx,b.ry,rz);_q.setFromEuler(_E);if(bend){_ax.set(b.p.z-FOE.z,0,-(b.p.x-FOE.x)).normalize();_t.setFromAxisAngle(_ax,bend);_q.premultiply(_t)}
  if(bendX){_t.setFromAxisAngle(ZM,bendX);_q.premultiply(_t)}
  _M.compose(b.p,_q,V(w,h,w));grass.setMatrixAt(i,_M);grass.setColorAt(i,_c)});grass.instanceMatrix.needsUpdate=true;grass.instanceColor.needsUpdate=true}
// ---- shared particle step + draw
function step(t){pose(t);if(FIRE)fireStep(t);if(STORM)stormStep(t);if(SEA)sea.step(t);if(HOLY)holyStep(t);
 for(const o of parts){o.age+=DT;if(o.k=='flame'){o.v.y+=(o.g?.3:3)*DT;o.v.x*=1-3*DT;o.v.z*=1-3*DT}
  if(o.k=='ember'){const w=t*3+o.s*40;o.v.x+=(Math.sin(w+o.p.y*2)*7-o.v.x*1.6)*DT;o.v.z+=(Math.cos(w*1.3+o.p.x*2)*6-o.v.z*1.6)*DT;o.v.y+=(1.6-o.v.y*1.1)*DT}
  if(o.k=='ash'){o.v.x+=(Math.sin(t*2.2+o.s*30)*1.4-o.v.x)*DT;o.v.z+=(Math.cos(t*1.8+o.s*20)*1.-o.v.z)*DT;o.v.y+=(-.25-o.v.y*.9)*DT}
  if(o.k=='smoke')o.v.multiplyScalar(1-.6*DT);if(o.k=='dust'){o.v.x*=1-4.5*DT;o.v.z*=1-4.5*DT}if(o.k=='spark'||o.k=='drop')o.v.y-=26*DT;if(o.k=='mist')o.v.multiplyScalar(1-3*DT);if(o.k=='lace')o.v.multiplyScalar(1-3.2*DT);
  o.p.addScaledVector(o.v,DT);if(o.k=='spark'&&o.p.y<.05){o.p.y=.05;o.v.y*=-.35}}
 parts=parts.filter(o=>o.age<o.life)}
let peak=0;
function draw(t){while(simT<t-1e-6){simT+=DT;step(simT)}pose(t);
 const F=[],S=[],D=[],LC=[];let en=0;const c1=V(0,0,0),c2=V(0,0,0);let n1=0,n2=0;const day=NIGHT?.25:1;
 for(const o of parts){const f=o.age/o.life;
  if(o.k=='flame'){const h=o.h*(.45+.55*ss(0,.18,f))*(o.var==3?1-.75*ss(.55,1,f):1+.15*f);F.push({p:o.p,w:h*(o.wd||1.05),h,f:o.var==3?(o.s*62+o.age*44)%63:mix(10*o.s,44,Math.pow(f,1.2)),s:o.s,a:1.08-.35*f,v:o.var,flip:o.flip,lift:o.lift==null?.55:o.lift});const e=o.h*(1-f);en+=e;if(o.g){c2.addScaledVector(o.p,e);n2+=e}else{c1.addScaledVector(o.p,e);n1+=e}}
  else if(o.k=='ember'){const b=(1-f)*(.7+.3*Math.sin(o.s*50+t*30));D.push({p:o.p,ax:o.v.clone().normalize(),w:o.sz*1.5,h:o.sz*1.5+o.v.length()*.012,f,s:o.s,a:1,col:[5*b,1.5*b*(1-.5*f),.22*b]})}
  else if(o.k=='spark'){const b=1-f;D.push({p:o.p,ax:o.v.clone().normalize(),w:o.sz*1.4,h:o.sz+o.v.length()*.018,f,s:o.s,a:1,col:[2.6*b,2.3*b,4.2*b]})}
  else if(o.k=='ash'){const hot=cl(1-f*3.2);D.push({p:o.p,w:o.sz*(.5+.5*Math.abs(Math.cos(t*4+o.s*20))),h:o.sz*1.2,rot:t*2.5+o.s*9,f,s:o.s,v:1,a:cl((1-f)*4),col:[.05*day+2.2*hot,.045*day+.35*hot,.045*day+.03*hot]})}
  else if(o.k=='mote'){const b=Math.sin(Math.PI*f);D.push({p:o.p,w:o.sz,h:o.sz*1.6,f,s:o.s,a:1,col:[.9*b,.8*b,1.5*b]})}
  else if(o.k=='drop'){const b=NIGHT?.35:1;D.push({p:o.p,ax:o.v.clone().normalize(),w:o.sz,h:o.sz+o.v.length()*.012,f,s:o.s,v:.4,a:cl((1-f)*3)*.9,col:[.45*b,.66*b,.72*b]})}
  else if(o.k=='gmote'){const b=cl(o.age/.05)*cl((o.life-o.age)/.4);D.push({p:o.p,w:o.sz*1.5,h:o.sz*1.5,f,s:o.s,a:1,col:[2.*b,1.35*b,.5*b]})}
  else if(o.k=='mist'){const g=NIGHT?.16:.72;S.push({p:o.p,w:o.sz*(1+1.4*f),h:o.sz*(1+1.1*f),f,s:o.s,a:.2*Math.pow(1-f,1.4),col:[g*.9,g,g*1.02]})}
  else if(o.k=='lace'){const g=NIGHT?.22:.78;LC.push({p:o.p,flat:1,w:o.sz*(1+.8*f),h:o.sz*(1+.6*f),f,s:o.s,a:.5*cl((1-f)*2.),col:[g*.94,g,g]})}
  else if(o.k=='smoke')S.push({p:o.p,w:o.sz*(1+1.2*f),h:o.sz*(1+1.4*f),f,s:o.s,a:.30*Math.sin(Math.PI*Math.pow(f,.6)),col:[.075*day+.01,.068*day+.01,.075*day+.01]});
  else if(o.k=='dust'){const g=NIGHT?.09:.33;S.push({p:o.p,w:o.sz*(1+2.2*f),h:o.sz*(.8+1.2*f),lift:.5,f,s:o.s,a:.38*Math.pow(1-f,1.5),col:[g,g*.88,g*.86]})}}
 peak=Math.max(peak,parts.length);flames.fill(F);softs.fill(S);lace.fill(LC);dots.fill(D);for(const c of cuts){c.material.uniforms.t.value=t}
 if(FIRE){uBurn.front.value=frontAt(t);uBurn.lag.value=t>feel[2]+1.2?mix(2.2,REACH[2]+1.2,ss(feel[2]+1.9,feel[2]+3.1,t)):t>feel[2]+.6?mix(frontAt(t-.6),2.2,ss(feel[2]+.6,feel[2]+1.2,t)):frontAt(t-.6);uBurn.charK.value=.94;uBurn.ltime.value=t;const fk=1+.13*Math.sin(t*37)+.1*Math.sin(t*61+1);
  if(n1){lampA.position.copy(c1.divideScalar(n1)).add(V(-.3,.2,1.2))}lampA.intensity=Math.min(1,n1/14)*(NIGHT?26:20)*fk;if(n2){lampB.position.copy(c2.divideScalar(n2)).setY(.9)}lampB.intensity=Math.min(1,n2/16)*(NIGHT?20:14)*fk}
 if(STORM)stormDraw(t);
 if(SEA){sea.build(t);const c=sea.crashAt();uBurn.wet.value=c>0?ss(c,c+.5,t)*(1-.35*ss(c+1.2,c+2.4,t)):0}
 if(HOLY){const L=holy.draw(t,cam);const q=ss(holy.T2+.05,holy.T2+.3,t)*(1-ss(holy.LIGHT,holy.LIGHT+.05,t));const dim=1-(NIGHT?.2:.34)*q;hemi.intensity=HEMI0*dim*(1+.18*L);sun.intensity=SUN0*dim*(1-.25*L);sc.background.copy(SKY).multiplyScalar(dim*(1-.10*L));sc.fog.color.copy(sc.background)}grassDraw(t);comp.render()}
const CAMS={'':[[-2.2,7.0,18.5],[3.6,4.6,0]],behind:[[-9.5,6.6,5.4],[4,3.4,0]],side:[[16,6,10],[3.4,3,0]],far:[[-6,8.5,25],[3.4,3.8,0]]};{const[a,b]=CAMS[VIEW];if(SEA&&!VIEW){a[0]+=1.1;b[0]+=1.3}cam.position.set(...a);cam.lookAt(...b)}
const rt=new T.WebGLRenderTarget(WID,HEI,{type:T.HalfFloatType,samples:4});const comp=new EffectComposer(r,rt);comp.addPass(new RenderPass(sc,cam));comp.addPass(new UnrealBloomPass(new T.Vector2(WID/2,HEI/2),NIGHT?.38:.30,.45,1.0));comp.addPass(new OutputPass());
window.END=FIRE?5.2:STORM?3.6:SEA?4.4:4.6;window.draw=draw;window.stats=()=>({peak,seeds:seeds.length,sea:sea&&sea.info(),crash:sea&&sea.crashAt()});window.feel=feel;window.ready=true;
