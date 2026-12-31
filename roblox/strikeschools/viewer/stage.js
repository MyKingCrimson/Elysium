// Hearthholm's green with two of the game's fighters, seen by the player's own camera (70 degrees, 12.5 studs back). Brings
// the parts of Roblox the effects lean on: the hit body's Highlight, the screen's ColorCorrection, a little of the game's bloom.
import * as T from 'three';
import {RoundedBoxGeometry} from './node_modules/three/examples/jsm/geometries/RoundedBoxGeometry.js';
import {gameView} from './game.js';
const Q=new URLSearchParams(location.search),night=Q.get('night')=='1',view=Q.get('cam');const W=1280,H=720;
const gl=window.gl=new T.WebGLRenderer({antialias:true,preserveDrawingBuffer:true});gl.setSize(W,H);gl.toneMapping=T.NoToneMapping;gl.shadowMap.enabled=true;gl.shadowMap.type=T.PCFSoftShadowMap;gl.autoClear=false;document.body.append(gl.domElement);
const sc=new T.Scene(),cam=new T.PerspectiveCamera(70,W/H,.1,600);
const SKY=night?['#0d1022','#2a2d4a']:['#6f8fc0','#d9cfd6'];sc.background=null;sc.fog=new T.Fog(night?'#1d2038':'#c6c3cf',night?35:55,night?190:260);
const dome=new T.Mesh(new T.SphereGeometry(450,32,16),new T.ShaderMaterial({side:T.BackSide,depthWrite:false,fog:false,uniforms:{a:{value:new T.Color(SKY[0])},b:{value:new T.Color(SKY[1])}},vertexShader:'varying vec3 p;void main(){p=position;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',fragmentShader:'uniform vec3 a,b;varying vec3 p;void main(){float h=clamp(normalize(p).y*2.2,0.,1.);gl_FragColor=vec4(mix(b,a,sqrt(h)),1.);\n#include <colorspace_fragment>\n}'}));dome.renderOrder=-10;sc.add(dome);
const sun=new T.DirectionalLight(night?'#8fa0dc':'#ffe9c8',night?.8:2.6);sun.castShadow=true;sun.shadow.mapSize.set(2048,2048);sun.shadow.bias=-.0006;Object.assign(sun.shadow.camera,{left:-30,right:30,top:30,bottom:-30,far:120});sc.add(sun,sun.target);
const hemi=new T.HemisphereLight(night?'#4a5080':'#d3d8ee',night?'#1a1c18':'#6f7450',night?.9:1.5);sc.add(hemi);
const mat=(c,m)=>new T.MeshStandardMaterial({color:c,roughness:m?.35:.8,metalness:m?.3:0});
// the place
const P_=new Float32Array(await(await fetch('green_p.bin')).arrayBuffer()),C_=new Uint8Array(await(await fetch('green_c.bin')).arrayBuffer());
{const g=new T.BufferGeometry();g.setAttribute('position',new T.BufferAttribute(P_,3));g.setAttribute('color',new T.BufferAttribute(C_,3,true));g.computeVertexNormals();const m=new T.Mesh(g,new T.MeshStandardMaterial({vertexColors:true,roughness:1,flatShading:true,side:T.DoubleSide}));m.castShadow=m.receiveShadow=true;sc.add(m)}
if(night){const l=new T.PointLight('#ff9a4a',900,60,2);l.position.set(10,8,-50);sc.add(l)}
// grass: short tufts that stand up while the air is charged and are laid flat round the bolt (in the game: WorldTouch and the grass system)
let sd=7;const R=()=>{sd=(sd*16807)%2147483647;return sd/2147483647};const N=26000,blades=[],gi=new T.InstancedMesh(new T.BufferGeometry().setAttribute('position',new T.Float32BufferAttribute([-.05,0,0,.05,0,0,.035,.6,.03,-.05,0,0,.035,.6,.03,-.035,.6,.03,-.035,.6,.03,.035,.6,.03,0,1,.12],3)),Object.assign(new T.MeshLambertMaterial({side:T.DoubleSide}),{onBeforeCompile:s=>{s.fragmentShader=s.fragmentShader.replace('#include <normal_fragment_begin>','#include <normal_fragment_begin>\nnormal=normalize((viewMatrix*vec4(0.,1.,0.,0.)).xyz);')}}),N);gi.geometry.computeVertexNormals();{const n=gi.geometry.attributes.normal;for(let i=0;i<n.count;i++)n.setXYZ(i,0,1,0)}
gi.receiveShadow=true;gi.frustumCulled=false;for(let i=0;i<N;i++){const r=34*Math.sqrt(R()),a=R()*6.283,x=Math.cos(a)*r,z=-4+Math.sin(a)*r;const clump=.5+.5*Math.sin(x*.9+Math.sin(z*.7)*2)*Math.sin(z*.8+x*.3);blades.push({x,z,h:(.2+.34*R())*(.45+.8*clump),r:R()*6.283,w:.8+.7*R(),c:new T.Color('#6d7d42').lerp(new T.Color('#9a9450'),R()*.55).multiplyScalar(.75+.45*R())})}
sc.add(gi);const m4=new T.Matrix4(),q4=new T.Quaternion(),e4=new T.Euler(),col=new T.Color();
// the fighters, as the animation bench draws them
const S_={R:[2,.4,1],W:[2,1.6,1],N:[1.2,1.2,1.2],RS:[1,1.17,1],RE:[1,1.05,1],RW:[1,.3,1],RH:[1,1.22,1],RK:[1,1.19,1],RA:[1,.3,1]};for(const k of['S','E','W','H','K','A'])S_['L'+k]=S_['R'+k];
const ORDER=['R','W','N','RS','RE','RW','LS','LE','LW','RH','RK','RA','LH','LK','LA'];
const ME={R:'#3f4a4a',W:'#4f6a66',N:'#e2b48f',RS:'#4f6a66',RE:'#8a6a4a',RW:'#cf9f7b',RH:'#39434f',RK:'#5a4634',RA:'#2a211b',LS:'#465e5a',LE:'#7d6043',LW:'#b98c6b',LH:'#2c343e',LK:'#4f3d2d',LA:'#221a15'};
const FOE={...ME,R:'#5a4438',W:'#7a4a42',RS:'#7a4a42',LS:'#6c423b',RH:'#4a4038',LH:'#40372f',RE:'#5f5a55',LE:'#55504b'};
function body(C,hairC){const g=[];for(const k of ORDER){const s=S_[k],o=new T.Mesh(new RoundedBoxGeometry(s[0]*.97,s[1]+(/[SEHK]$/.test(k)&&k.length>1?.1:0),s[2]*.97,2,.09),mat(C[k]));o.castShadow=o.receiveShadow=true;g.push(o);sc.add(o)}
 const f=g[2],add=(geo,c,x,y,z,p=f)=>{const m=new T.Mesh(geo,mat(c));m.position.set(x,y,z);m.castShadow=true;p.add(m)};for(const x of[-.26,.26])add(new T.BoxGeometry(.13,.26,.03),'#1d1715',x,.05,-.6);
 add(new RoundedBoxGeometry(1.3,.55,1.3,2,.12),hairC,0,.45,.05);add(new RoundedBoxGeometry(1.3,.9,.4,2,.12),hairC,0,.1,.48);add(new T.BoxGeometry(2.06,.2,1.06),'#2a211b',0,.12,0,g[0]);add(new T.BoxGeometry(.35,1.5,1.03),'#3a2c22',.35,0,0,g[1]);return g}
const D=await(await fetch('duel.json')).json();
const weapon=n=>{const g=new T.Group();for(const e of D.models[n]||[]){const m=new T.Mesh(e.shape=='Ball'?new T.SphereGeometry(.5,14,10):e.shape=='Cylinder'?new T.CylinderGeometry(.5,.5,1,24).rotateZ(Math.PI/2):new T.BoxGeometry(1,1,1),mat(e.c,1));m.scale.set(...e.s);m.position.set(...e.p);m.rotation.set(...e.r.map(v=>v*Math.PI/180),'XYZ');m.castShadow=true;g.add(m)}sc.add(g);return g};
const me=[...body(ME,'#3a2a22'),weapon(D.weapon)],foe=[...body(FOE,'#1f1a1c'),weapon(D.foe.weapon)];
const step=await gameView(T,sc,cam,'g_duel.json',{night,sun,hemi,keep:true}),G=await(await fetch('g_duel.json')).json();
const take=G.take?(await import('./sea_takes.js')).seaTake(T,sc,D,G.take,G.hit,night):null; // duel.py --take: a rough idea instead of the game's own effect
const put=(m,F,k)=>{const j=k*7;m.position.set(F[j],F[j+1],F[j+2]);m.quaternion.set(F[j+4],F[j+5],F[j+6],F[j+3])};
// the picture as the game's camera shows it: bloom on what is brighter than white paper, then the screen's own correction
const shotTex=new T.FramebufferTexture(W,H);shotTex.minFilter=T.LinearFilter;
const small=[0,1,2].map(i=>new T.WebGLRenderTarget(W>>(i+1),H>>(i+1)));const qs=new T.Scene(),qc=new T.OrthographicCamera(-1,1,1,-1,0,1),quad=new T.Mesh(new T.PlaneGeometry(2,2));quad.frustumCulled=false;qs.add(quad);
const VS='varying vec2 u;void main(){u=uv;gl_Position=vec4(position.xy,0.,1.);}',pass=(fs,un)=>new T.ShaderMaterial({vertexShader:VS,fragmentShader:'varying vec2 u;'+fs,uniforms:un,depthTest:false,depthWrite:false});
const cutM=pass('uniform sampler2D a;void main(){vec3 c=texture2D(a,u).rgb;float l=max(c.r,max(c.g,c.b));gl_FragColor=vec4(c*smoothstep(.86,1.,l),1.);}',{a:{value:shotTex}});
const blurM=pass('uniform sampler2D a;uniform vec2 d;void main(){vec3 s=vec3(0.);float n=0.;for(int x=-3;x<=3;x++)for(int y=-3;y<=3;y++){float w=exp(-float(x*x+y*y)/6.);s+=w*texture2D(a,u+vec2(x,y)*d).rgb;n+=w;}gl_FragColor=vec4(s/n,1.);}',{a:{value:null},d:{value:new T.Vector2()}});
const endM=pass('uniform sampler2D a,b0,b1;uniform vec3 tint;uniform float br,co,sa,bl;void main(){vec3 c=texture2D(a,u).rgb+bl*(texture2D(b0,u).rgb*.5+texture2D(b1,u).rgb*.7);c=mix(vec3(dot(c,vec3(.3,.59,.11))),c,1.+sa);c=(c-.5)*(1.+co)+.5+br;gl_FragColor=vec4(clamp(c*tint,0.,1.),1.);}',{a:{value:shotTex},b0:{value:small[1].texture},b1:{value:small[2].texture},tint:{value:new T.Vector3(1,1,1)},br:{value:0},co:{value:0},sa:{value:0},bl:{value:night?.55:.3}});
// air that wavers (glass in the game): bends what lies behind it, never what stands before it
const AIR=24,deep=new T.WebGLRenderTarget(W,H,{depthTexture:new T.DepthTexture(W,H)}),bentTex=new T.FramebufferTexture(W,H);bentTex.minFilter=T.LinearFilter;
const airM=pass('uniform sampler2D a,z;uniform vec4 h[24];uniform int n;uniform float t,nr,fr;float far(vec2 p){float d=texture2D(z,p).r*2.-1.;return 2.*nr*fr/(fr+nr-d*(fr-nr));}void main(){vec2 s=vec2(0.);float own=far(u);for(int i=0;i<24;i++){if(i>=n)break;vec2 e=(u-h[i].xy)*vec2(1.7778,1.);float k=1.-smoothstep(.25,1.,length(e)/h[i].z);if(own<h[i].w)k=0.;vec2 q=u*vec2(1.7778,1.)/h[i].z;s+=k*h[i].z*vec2(sin(q.y*4.5-t*12.+float(i)*2.+1.2*sin(q.x*3.+t*4.)),.5*sin(q.x*5.+t*8.+float(i)+q.y*4.));vec2 v=q*2.7;s+=.42*k*h[i].z*vec2(sin(v.y*4.-t*21.+1.7*sin(v.x*2.+t*6.+float(i))),.4*sin(v.x*4.+v.y*3.-t*17.));}s*=.1;float l=length(s);s*=.45;l*=.45;if(l>.0065)s*=.0065/l;if(far(u+s)<own*.8)s=vec2(0.);gl_FragColor=vec4(texture2D(a,u+s).rgb,1.);}',{a:{value:bentTex},z:{value:deep.depthTexture},h:{value:Array.from({length:AIR},()=>new T.Vector4())},n:{value:0},t:{value:0},nr:{value:cam.near},fr:{value:cam.far}});
const go=(m,t)=>{quad.material=m;gl.setRenderTarget(t);gl.render(qs,qc)};
const touches=[];G.frames.forEach(f=>(f.touch||[]).forEach(x=>touches.push({...x,t:f.t})));
let grown=null;
function grass(t){const live=touches.filter(x=>t>=x.t&&t<x.t+9);if(!live.length&&grown===false)return;grown=live.length>0;
 blades.forEach((b,i)=>{let h=b.h,lean=.12*Math.sin(t*1.7+b.x*.5+b.z*.3),dx=0,dz=0,char=0;for(const x of live){const ex=b.x-x.p[0],ez=b.z-x.p[2],d=Math.hypot(ex,ez),a=t-x.t;if(d>x.size*1.6||d<1e-3)continue;const k=Math.max(0,1-d/(x.size*1.6));if(x.kind=='Charge'){h*=1+.55*k*Math.max(0,1-a/.35)}else if(x.kind=='Press'){const p=Math.min(1,k*2)*Math.min(1,a/.06)*Math.max(0,1-Math.max(0,a-1.4)/.8);h*=1-.85*p}else{const back=Math.max(0,1-Math.max(0,a-1)/6)*Math.min(1,a/.06),p=Math.min(1,k*2)*back;dx+=ex/d*p*1.35;dz+=ez/d*p*1.35;char=Math.max(char,Math.min(1,k*1.5)*Math.max(0,1-Math.max(0,a-3)/6));h*=1-.45*char}}
  e4.set(lean+dz,b.r*(1-Math.min(1,Math.hypot(dx,dz))),-dx,'XZY');q4.setFromEuler(e4);m4.compose(new T.Vector3(b.x,0,b.z),q4,new T.Vector3(b.w,h,b.w));gi.setMatrixAt(i,m4);gi.setColorAt(i,col.copy(b.c).multiplyScalar(1-.8*char))});gi.instanceMatrix.needsUpdate=true;gi.instanceColor.needsUpdate=true}
window.draw=t=>{const f=Math.max(0,Math.min(D.frames.length-1,Math.round(t*60))),F=D.frames[f],E=D.foe.frames[f],X=G.frames[f];me.forEach((m,k)=>put(m,F,k));foe.forEach((m,k)=>put(m,E,k));
 const c=D.cams[f],e=15*Math.PI/180;const aim=new T.Vector3(c[0],c[1],c[2]);cam.position.set(aim.x+Math.sin(c[3])*Math.cos(e)*12.5,aim.y+Math.sin(e)*12.5,aim.z+Math.cos(c[3])*Math.cos(e)*12.5);
 if(view=='side'){aim.set(c[0],3.6,c[2]-3);cam.position.set(c[0]+13,5.5,c[2]+1)}if(view=='foe'){aim.set(c[0],3.6,c[2]);cam.position.set(c[0]+2.2,6.4,c[2]-15)}
 cam.lookAt(aim);if(X.cam){cam.translateX(X.cam[0]);cam.translateY(X.cam[1])}cam.updateMatrixWorld();dome.position.copy(cam.position);sun.position.set(c[0]+16,26,c[2]+12);sun.target.position.set(c[0],0,c[2]-4);
 const glow=(set,who)=>{const h=(X.high||[]).filter(h=>h.who==who).sort((a,b)=>b.a-a.a)[0];for(const m of set)m.traverse(o=>{if(o.material){o.material.emissive.setRGB(...(h?h.col:[0,0,0]),T.SRGBColorSpace);o.material.emissiveIntensity=h?h.a:0;o.userData.c??=o.material.color.clone();o.material.color.copy(o.userData.c).multiplyScalar(h?1-h.a:1)}})};glow(me,'Hero');glow(foe,'Foe');
 grass(t);step(t);if(take)take(t);gl.setRenderTarget(null);gl.clear();const air=X.air||[];if(!air.length)gl.render(sc,cam);
 if(air.length){sc.traverse(o=>{if(o.isLight)o.layers.enable(1);if(o.material&&o.material.transparent)o.layers.set(1)});cam.layers.set(0);gl.render(sc,cam);gl.copyFramebufferToTexture(bentTex);gl.setRenderTarget(deep);gl.clear();gl.render(sc,cam);let i=0;const p=new T.Vector3();for(const q of air.slice(0,AIR)){p.set(q[0],q[1],q[2]);const d=-p.clone().applyMatrix4(cam.matrixWorldInverse).z;p.project(cam);if(d>.5)airM.uniforms.h.value[i++].set(p.x*.5+.5,p.y*.5+.5,q[3]*.75/(d*2*Math.tan(cam.fov*Math.PI/360)),d-q[3]*.5)}airM.uniforms.n.value=i;airM.uniforms.t.value=t;go(airM,null);cam.layers.set(1);gl.render(sc,cam);cam.layers.enable(0)}
 gl.copyFramebufferToTexture(shotTex);
 go(cutM,small[0]);blurM.uniforms.a.value=small[0].texture;blurM.uniforms.d.value.set(2.2/(W/4),2.2/(H/4));go(blurM,small[1]);blurM.uniforms.a.value=small[1].texture;blurM.uniforms.d.value.set(3/(W/8),3/(H/8));go(blurM,small[2]);
 const K=X.cc||[0,0,0,1,1,1],U=endM.uniforms;U.br.value=K[0];U.co.value=K[1];U.sa.value=K[2];U.tint.value.set(K[3],K[4],K[5]);go(endM,null)};
draw(0);window.ready=true;
