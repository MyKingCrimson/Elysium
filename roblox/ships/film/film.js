import * as THREE from 'three'; import {GLTFLoader} from 'three/addons/loaders/GLTFLoader.js';
const Q=new URLSearchParams(location.search), KIND=Q.get('scene')||'sail', W=+(Q.get('w')||1280), H=+(Q.get('h')||720);
const V3=THREE.Vector3, clamp=(x,a,b)=>Math.min(b,Math.max(a,x)), mix=(a,b,k)=>a+(b-a)*k, ss=(a,b,x)=>{x=clamp((x-a)/(b-a),0,1);return x*x*(3-2*x)};
let seed=5; const rnd=()=>{seed=(seed*16807)%2147483647;return seed/2147483647}, rr=(a,b)=>a+(b-a)*rnd();
const R=new THREE.WebGLRenderer({preserveDrawingBuffer:true,antialias:false}); R.setSize(W,H); document.body.append(R.domElement); R.autoClear=false;
R.shadowMap.enabled=true; R.shadowMap.type=THREE.PCFSoftShadowMap; R.toneMapping=THREE.NoToneMapping; R.outputColorSpace=THREE.LinearSRGBColorSpace;
// ---------- data from the game's own simulation
const D={W:[],R:[],F:[],G:[],S:[],H:[],P:[],A:[],M:[],K:[]}; for(const l of (await (await fetch(KIND+'.txt')).text()).split('\n')){const p=l.split(' ');if(D[p[0]])D[p[0]].push(p.slice(1).map(x=>isNaN(+x)?x:+x))}
const WAV=D.W, T0=D.F[0][0]; window.count=D.F.length;
const swl=(x,z,t,o)=>{let h=0,a=0,b=0;for(const w of WAV){const th=w[0]*(w[2]*x+w[3]*z)-w[4]*t+w[6],s=w[5]*w[1]*Math.sin(th);h+=w[1]*Math.cos(th);a-=s*w[2];b-=s*w[3]}o[0]=a;o[1]=b;return h}, oo=[0,0];
// the great wave (the sea's own "rogue" shape), rolling towards the bow: height share and where in the wave we are (0 = crest, above 0 = its back)
const RG=D.R[0]||[0,0,0,1,0,0,0,-1], rogue=(x,z,t)=>{const X=x-RG[0],Z=z-RG[1],s0=X*RG[6]+Z*RG[7]-RG[5]*(t-RG[2]),s=-s0/(RG[3]*(s0<0?1.6:.6));return [Math.exp(-s*s)*(1-ss(0,1,Math.abs(X*RG[7]-Z*RG[6])/2600*1.6-.6))*(RG[4]?1:0),s]};
const swell=(x,z,t)=>{swl(x,z,t,oo);swl(x-oo[0],z-oo[1],t,oo);return swl(x-oo[0],z-oo[1],t,oo)}, hgt=(x,z,t)=>swell(x,z,t)+RG[4]*rogue(x,z,t)[0];
const AMP=WAV.reduce((a,w)=>a+w[1],0);
const SUN=(KIND=='sail'?new V3(-.20,.135,1):new V3(-.62,.26,.9)).normalize(), DWARF=(KIND=='sail'?new V3(.20,.31,1):new V3(-.30,.44,.9)).normalize();
// ---------- sky, painted once
const FS=`varying vec2 vUv;void main(){vUv=uv;gl_Position=vec4(position.xy,0.,1.);}`;
const quad=new THREE.Mesh(new THREE.PlaneGeometry(2,2)), qs=new THREE.Scene(); qs.add(quad); quad.frustumCulled=false; const qc=new THREE.Camera();
const pass=(mat,rt)=>{quad.material=mat;R.setRenderTarget(rt);R.clear();R.render(qs,qc)};
const HF={type:THREE.HalfFloatType,colorSpace:THREE.NoColorSpace};
const NOISE=`float h21(vec2 p){p=fract(p*vec2(123.34,456.21));p+=dot(p,p+45.32);return fract(p.x*p.y);}
float vn(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h21(i),h21(i+vec2(1,0)),f.x),mix(h21(i+vec2(0,1)),h21(i+vec2(1,1)),f.x),f.y);}
float fbm(vec2 p){float a=.5,s=0.;for(int i=0;i<6;i++){s+=a*vn(p);p=mat2(1.6,1.2,-1.2,1.6)*p;a*=.5;}return s;}`;
const HAZE=`uniform vec3 uSun;
vec3 hazeCol(vec3 d){float s=max(dot(normalize(vec3(d.x,max(d.y,0.)*.6,d.z)),normalize(vec3(uSun.x,uSun.y*.6,uSun.z))),0.);
 vec3 away=vec3(.30,.32,.45);vec3 mid=vec3(.56,.47,.49);vec3 to=vec3(1.00,.68,.42);
 vec3 c=mix(away,mid,smoothstep(.0,.82,s));return mix(c,to,pow(smoothstep(.55,1.,s),1.6));}
vec3 addHaze(vec3 c,vec3 p,vec3 cam,float k){vec3 v=p-cam;float d=length(v);float low=exp(-max(p.y,0.)*.0035);float a=1.-exp(-pow(d*k,1.35)*mix(.55,1.,low));return mix(c,hazeCol(v/d),a);}`;
const skyRT=new THREE.WebGLRenderTarget(4096,2048,{...HF}); skyRT.texture.wrapS=THREE.RepeatWrapping;
pass(new THREE.ShaderMaterial({uniforms:{uSun:{value:SUN},uD:{value:DWARF}},vertexShader:FS,fragmentShader:`varying vec2 vUv;uniform vec3 uD;${NOISE}${HAZE}
void main(){float az=(vUv.x-.5)*6.2831853,el=(vUv.y-.5)*3.14159265;vec3 d=vec3(sin(az)*cos(el),sin(el),cos(az)*cos(el));float e=max(d.y,0.);
 float s=max(dot(d,uSun),0.);vec3 zen=mix(vec3(.075,.115,.25),vec3(.17,.19,.31),pow(s,2.));vec3 c=mix(hazeCol(d),zen,1.-exp(-e*3.6));
 vec2 q=d.xz/(e+.11);float n=fbm(q*.75+vec2(3.1,8.7)+fbm(q*1.7)*.55),n2=fbm(q*vec2(1.9,1.4)+11.);
 float cl=smoothstep(.43,.74,n+.13*(n2-.5))*smoothstep(.015,.16,e);float thick=smoothstep(.52,.86,n);
 vec3 lit=mix(vec3(.62,.56,.66),vec3(1.45,.98,.62),pow(s,3.));vec3 dark=mix(vec3(.14,.16,.27),vec3(.40,.25,.29),pow(s,4.));
 float toward=fbm((d+uSun*.05).xz/(max(d.y+uSun.y*.05,0.)+.11)*.75+vec2(3.1,8.7)+fbm(q*1.7)*.55);
 vec3 cc=mix(dark,lit,clamp(.60+(n-toward)*9.-thick*.62,0.,1.));c=mix(c,cc,cl*.95);
 float ang=acos(clamp(dot(d,uSun),-1.,1.));float disc=smoothstep(.0745,.068,ang)*(1.-.42*smoothstep(.02,-.07,d.y-uSun.y));vec3 sc=mix(vec3(1.65,.72,.32),vec3(1.20,.20,.085),smoothstep(.0,.060,ang))*(.86+.3*fbm(q*3.+4.));
 float veil=1.-cl*.55;c+=vec3(1.1,.52,.26)*exp(-ang*9.)*.55*veil+vec3(1.,.7,.45)*exp(-ang*3.)*.16;c=mix(c,sc*1.25,disc*mix(.92,.6,cl));
 float a2=acos(clamp(dot(d,uD),-1.,1.));c+=(vec3(.75,.9,1.2)*2.6*smoothstep(.0105,.0075,a2)+vec3(.35,.5,.9)*exp(-a2*34.)*.6)*(1.-cl*.7);
 if(d.y<0.)c=hazeCol(d);gl_FragColor=vec4(c,1.);}`}),skyRT);
const SKYF=`uniform sampler2D uSky;vec3 sky(vec3 d){vec2 u=vec2(atan(d.x,d.z)/6.2831853+.5,asin(clamp(d.y,-1.,1.))/3.14159265+.5);return texture2DLodEXT(uSky,u,0.).rgb;}`.replace('texture2DLodEXT(uSky,u,0.)','textureLod(uSky,u,0.)');
// ---------- tiling water detail: height in r, foam lace in g
const nRT=new THREE.WebGLRenderTarget(1024,1024,{...HF,generateMipmaps:true,minFilter:THREE.LinearMipmapLinearFilter}); nRT.texture.wrapS=nRT.texture.wrapT=THREE.RepeatWrapping; nRT.texture.anisotropy=8;
pass(new THREE.ShaderMaterial({vertexShader:FS,fragmentShader:`varying vec2 vUv;
float h(vec2 p,float n){p=mod(p,n);p=fract(p*vec2(.1234,.4562)+p.yx*.071);p+=dot(p,p+45.32);return fract(p.x*p.y*31.7);}
float pv(vec2 p,float n){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h(i,n),h(i+vec2(1,0),n),f.x),mix(h(i+vec2(0,1),n),h(i+vec2(1,1),n),f.x),f.y);}
float cell(vec2 p,float n){vec2 i=floor(p),f=fract(p);float a=9.,b=9.;for(int y=-1;y<2;y++)for(int x=-1;x<2;x++){vec2 g=vec2(x,y),o=vec2(h(i+g,n),h(i+g+37.,n));float d=length(g+o-f);if(d<a){b=a;a=d;}else if(d<b)b=d;}return b-a;}
void main(){float s=0.,a=.5,n=6.;for(int i=0;i<6;i++){float v=pv(vUv*n+float(i)*3.,n);s+=a*(1.-abs(v*2.-1.));a*=.5;n*=2.;}
 vec2 w=vUv+.02*vec2(pv(vUv*8.,8.)-.5,pv(vUv*8.+5.,8.)-.5)+.008*vec2(pv(vUv*32.,32.),pv(vUv*32.+9.,32.));
 float lace=1.-smoothstep(.0,.16,cell(w*9.,9.));lace=max(lace*.9,(1.-smoothstep(0.,.22,cell(w*22.,22.)))*.72);lace*=.55+.6*pv(vUv*10.,10.);float bub=pv(vUv*128.,128.)*.5+pv(vUv*64.,64.)*.5;
 gl_FragColor=vec4(s,lace,bub,pv(vUv*5.,5.)*.6+pv(vUv*13.,13.)*.4);}`}),nRT);
// ---------- foam map: the ships' tracks seen from above
const FM=760, foamRT=new THREE.WebGLRenderTarget(1024,1024,{...HF}), foamS=new THREE.Scene(), foamC=new THREE.OrthographicCamera(-FM/2,FM/2,FM/2,-FM/2,.1,10);
const strip=new THREE.Mesh(new THREE.BufferGeometry(),new THREE.ShaderMaterial({transparent:true,depthTest:false,side:2,blending:THREE.CustomBlending,blendEquation:THREE.MaxEquation,blendSrc:THREE.OneFactor,blendDst:THREE.OneFactor,vertexShader:`attribute vec2 a;varying vec2 v;void main(){v=a;gl_Position=projectionMatrix*viewMatrix*vec4(position,1.);}`,fragmentShader:`varying vec2 v;void main(){float e=1.-v.y*v.y;gl_FragColor=vec4(v.x*smoothstep(0.,.8,e),0.,0.,1.);}`})); strip.frustumCulled=false; foamS.add(strip);
// ---------- ocean
const WG=`#define NW ${WAV.length}
uniform vec4 uW[NW];uniform vec4 uX[NW];uniform float uT;
#define RO vec2(${RG[0].toFixed(2)},${RG[1].toFixed(2)})
#define RD vec2(${RG[6].toFixed(4)},${RG[7].toFixed(4)})
#define RT ${RG[2].toFixed(3)}
#define RR ${RG[3].toFixed(2)}
#define RH ${RG[4].toFixed(2)}
#define RS ${RG[5].toFixed(3)}
// x height share, y slope along z, z place in the wave
vec4 rogue(vec2 p){p-=RO;float s0=dot(p,RD)-RS*(uT-RT),k=RR*(s0<0.?1.6:.6),s=-s0/k,e=exp(-s*s)*(1.-smoothstep(0.,1.,abs(p.x*RD.y-p.y*RD.x)/2600.*1.6-.6));float sl=2.*s*e*RH/k;return vec4(e,sl*RD,s);}
vec3 wave(vec2 p){vec3 r=vec3(0.);for(int i=0;i<NW;i++){float th=uW[i].x*dot(uW[i].zw,p)-uX[i].x*uT+uX[i].z;float s=uX[i].y*uW[i].y*sin(th);r+=vec3(-s*uW[i].z,uW[i].y*cos(th),-s*uW[i].w);}return r;}
// slope of the moved surface, and how far the crest is squeezed together (0 flat .. 1 about to break)
vec3 grad(vec2 p,float d){vec2 g=vec2(0.);float c=0.;for(int i=0;i<NW;i++){float th=uW[i].x*dot(uW[i].zw,p)-uX[i].x*uT+uX[i].z;float f=exp(-d*uW[i].x*.010),ka=uW[i].x*uW[i].y;g-=uW[i].zw*ka*sin(th)*f;c+=uX[i].y*ka*cos(th);}return vec3(g/max(.35,1.-c),c);}`;
const U={uW:{value:WAV.map(w=>new THREE.Vector4(w[0],w[1],w[2],w[3]))},uX:{value:WAV.map(w=>new THREE.Vector4(w[4],w[5],w[6],0))},uT:{value:0},uSun:{value:SUN},uSky:{value:skyRT.texture},uN:{value:nRT.texture},uFoam:{value:foamRT.texture},uFC:{value:new THREE.Vector2()},uCam:{value:new V3()},uDir:{value:0},uAmp:{value:AMP},uS1:{value:new THREE.Matrix4()},uS2:{value:new THREE.Matrix4()},uHaze:{value:KIND=='sail'?.00040:.00046},uFire:{value:new THREE.Vector4()}};
const NR=520,NS=360,op=[],oi=[]; for(let i=0;i<NR;i++)for(let j=0;j<NS;j++)op.push(i/(NR-1),j/(NS-1)*2-1,0); for(let i=0;i<NR-1;i++)for(let j=0;j<NS-1;j++){const a=i*NS+j;oi.push(a,a+1,a+NS,a+1,a+NS+1,a+NS)}
const og=new THREE.BufferGeometry(); og.setAttribute('position',new THREE.Float32BufferAttribute(op,3)); og.setIndex(oi);
const ocean=new THREE.Mesh(og,new THREE.ShaderMaterial({side:2,uniforms:U,vertexShader:`${WG}uniform vec3 uCam;uniform float uDir;uniform mat4 uS1,uS2;float heap(mat4 m,vec3 p){vec3 q=(m*vec4(p,1.)).xyz;float a=abs(q.x),z=q.z-50.;return 2.6*exp(-z*z/70.)*smoothstep(19.,8.,a)+1.1*exp(-pow(max(0.,a-12.)/5.,2.))*smoothstep(52.,38.,abs(q.z));}
varying vec3 vP;varying float vH;varying vec2 vR;varying vec4 vG;
void main(){float r=3.*pow(3600.,position.x)*(1.)-2.5;float a=uDir+position.y*1.25;vec2 p=uCam.xz+vec2(sin(a),cos(a))*r-vec2(sin(uDir),cos(uDir))*14.;vec3 o=wave(p)*(1.-smoothstep(3500.,9000.,r));vR=p;vP=vec3(p.x+o.x,o.y,p.y+o.z);vG=rogue(vP.xz);vH=o.y;vP.y+=RH*vG.x;if(r<420.)vP.y+=heap(uS1,vP)+heap(uS2,vP);gl_Position=projectionMatrix*viewMatrix*vec4(vP,1.);}`,
fragmentShader:`${WG}${HAZE}${SKYF}uniform sampler2D uN,uFoam;uniform vec2 uFC;uniform vec3 uCam;uniform float uAmp,uHaze;uniform mat4 uS1,uS2;uniform vec4 uFire;varying vec3 vP;varying float vH;varying vec2 vR;varying vec4 vG;
float inHull(mat4 m,vec3 p,out float near){vec3 q=(m*vec4(p,1.)).xyz;float s=q.z/43.5;float b=12.*pow(max(0.,1.-pow(abs(s),s<0.?2.5:9.)),.8);float bb=12.*pow(max(0.,1.-pow(min(abs(s),.97),s<0.?2.5:9.)),.8);near=1.-smoothstep(0.,s>.9?13.:9.,length(vec2(max(0.,abs(q.x)-bb),max(0.,abs(q.z)-47.))));return (abs(q.x)<b-.35&&q.y>6.4&&abs(s)<1.05)?1.:0.;}
void main(){float n1,n2;if(inHull(uS1,vP,n1)>.5||inHull(uS2,vP,n2)>.5)discard;
 vec3 v=vP-uCam;float d=length(v);v/=d;vec3 g=grad(vR,d);vec4 G=rogue(vP.xz);g.xy+=G.yz;float big=G.x*step(1.,RH);vec2 wd=uW[0].zw;
 vec2 u=vP.xz/92.,u2=vP.xz/29.;float e=.02;vec2 o1=wd*uT*-.10*-1.,o2=vec2(-wd.y,wd.x)*uT*.05-wd*uT*-.11;
 #define HN(q) (texture2D(uN,q,4.3).r)
 float a0=HN(u-o1),b0=HN(u2-o2);vec2 dn=vec2(HN(u-o1+vec2(e,0))-a0,HN(u-o1+vec2(0,e))-a0)/e/92.*2.6+vec2(HN(u2-o2+vec2(e,0))-b0,HN(u2-o2+vec2(0,e))-b0)/e/29.*.42*exp(-d*.004);
 dn*=mix(1.,.35,smoothstep(100.,1600.,d));vec3 N=normalize(vec3(-(g.xy+dn),1.).xzy);
 float nv=max(dot(N,-v),0.);float fr=.02+.98*pow(1.-nv,5.);fr=min(fr,.40);vec3 rf=reflect(v,N);rf.y=abs(rf.y)+.02;vec3 rc=min(sky(normalize(rf)),vec3(.95,.80,.66));
 float hh=clamp(max(vH/uAmp*.5+.5,0.)*(1.-big*.4)+big*big*.62,0.,1.);float toSun=pow(max(dot(v,normalize(vec3(uSun.x,0.,uSun.z))),0.),2.);
 float thin=smoothstep(.78,1.,hh)*smoothstep(.10,.42,dot(g.xy,-normalize(v.xz)*-1.))*step(0.,1.);
 vec3 body=mix(vec3(.011,.034,.054),vec3(.020,.070,.074),hh)+vec3(.032,.092,.083)*thin*toSun*(.7+.4*b0);
 vec3 c=mix(body,rc,fr);
 float sp=pow(max(dot(rf,uSun),0.),60.)*.42;c+=vec3(1.25,.80,.48)*sp*(.4+.8*b0);
 // foam: breaking crests, streaks down the backs, the ships' tracks
 vec2 fu=vP.xz/58.-wd*uT*.012;vec4 fx=texture2D(uN,fu),fy=texture2D(uN,fu*2.7+.3);vec4 fz=texture2D(uN,fu*.63+vec2(.31,.77)+.03*fx.ba);float lace=clamp(.46*max(fx.g,fz.g)+.34*(1.-abs(fx.r+fy.r-1.2)*1.6)+.42*fy.b-.05,0.,1.);float patchy=texture2D(uN,vP.xz/430.-wd*uT*.004).a;
 float crest=smoothstep(.25,.50,g.z)*smoothstep(.36,.62,patchy+.08);crest=max(crest,big*smoothstep(.27,.0,abs(G.w+.02))*smoothstep(.34,.62,patchy+.12)*.85);
 vec2 along=vec2(dot(vP.xz,wd)*.28,dot(vP.xz,vec2(-wd.y,wd.x)));float streak=texture2D(uN,along/70.-vec2(uT*.01,0.)).g*smoothstep(.40,.62,patchy)*.24*smoothstep(.25,.7,hh);
 vec2 fw=(vP.xz-uFC)/${FM}.+.5;float wk=0.;if(fw.x>0.&&fw.x<1.&&fw.y>0.&&fw.y<1.)wk=texture2D(uFoam,vec2(fw.x,1.-fw.y)).r;
 float rim=max(n1,n2);wk=min(wk,.86)*(.62+.62*texture2D(uN,vP.xz/120.).a);float want=max(max(crest*1.05,wk),rim*.62*step(.001,rim));
 float f=smoothstep(.98-want*.92,1.30-want*.80,lace+.30*fx.b)*min(1.,want*2.2);f=max(f,smoothstep(.75,1.15,want*(.55+.8*fy.b)));f=max(f,streak*smoothstep(.35,.8,lace));f*=1.-smoothstep(900.,2600.,d)*.75;
 float li=max(dot(N,uSun),0.);vec3 fc=vec3(.40,.44,.52)*.9+vec3(1.0,.74,.50)*(li*1.1+.14*toSun);c=mix(c,fc*(.52+.50*fx.b+.22*fy.r),clamp(f,0.,1.)*.93);
 float fd=length(vP-uFire.xyz);c*=1.-vec3(0.,.62,.75)*min(1.,uFire.w*exp(-fd*.09)*1.2);c+=vec3(.80,.10,.025)*uFire.w*exp(-fd*.085)*(.06+fr*1.1)*(.4+a0);
 c=addHaze(c,vP,uCam,uHaze);gl_FragColor=vec4(c,1.);}`})); ocean.frustumCulled=false;
// ---------- scene, light, materials that share the haze
const S=new THREE.Scene(), cam=new THREE.PerspectiveCamera(62,W/H,.5,14000); S.add(ocean); S.add(cam);
const dome=new THREE.Mesh(new THREE.SphereGeometry(12000,48,24),new THREE.ShaderMaterial({side:1,depthWrite:false,uniforms:{uSky:U.uSky},vertexShader:`varying vec3 d;void main(){d=position;gl_Position=projectionMatrix*viewMatrix*vec4(position+cameraPosition,1.);}`,fragmentShader:`${SKYF}varying vec3 d;void main(){gl_FragColor=vec4(sky(normalize(d)),1.);}`})); dome.frustumCulled=false; dome.renderOrder=-10; S.add(dome);
const hemi=new THREE.HemisphereLight(0xc2c0d2,0x4a5a62,1.9); S.add(hemi); const sun=new THREE.DirectionalLight(0xffd2a0,5.2); sun.castShadow=true; Object.assign(sun.shadow.camera,{left:-85,right:85,top:85,bottom:-85,near:1,far:460}); sun.shadow.mapSize.set(2048,2048); sun.shadow.bias=-.0015; sun.shadow.normalBias=.15; S.add(sun,sun.target);
const patch=(m,o={})=>{m.onBeforeCompile=s=>{s.uniforms.uSun=U.uSun;s.uniforms.uHz=U.uHaze;s.uniforms.uTint={value:o.tint||new V3(0,0,0)};s.vertexShader=s.vertexShader.replace('#include <common>','#include <common>\nvarying vec3 vWP;').replace('#include <project_vertex>',`#include <project_vertex>
 vec4 wpp=vec4(transformed,1.);\n#ifdef USE_INSTANCING\nwpp=instanceMatrix*wpp;\n#endif\nvWP=(modelMatrix*wpp).xyz;`);
 s.fragmentShader=s.fragmentShader.replace('#include <common>',`#include <common>\nvarying vec3 vWP;uniform float uHz;uniform vec3 uTint;${HAZE}`).replace('#include <map_fragment>',`#include <map_fragment>
 if(uTint.x>0.){float l=dot(diffuseColor.rgb,vec3(.5,.35,.15));diffuseColor.rgb=uTint*(.25+l*2.6);}`).replace('#include <opaque_fragment>',`${o.sail?`{vec3 L=normalize((viewMatrix*vec4(uSun,0.)).xyz);float b=max(dot(-normal,L),0.);outgoingLight+=diffuseColor.rgb*vec3(1.15,.70,.55)*(.06+b*.52);}`:''}
 ${o.mist?'outgoingLight=mix(outgoingLight,hazeCol(normalize(vWP-cameraPosition)),.92*smoothstep(210.,10.,vWP.y));':''}
 outgoingLight=addHaze(outgoingLight,vWP,cameraPosition,uHz);\n#include <opaque_fragment>`)};m.customProgramCacheKey=()=>JSON.stringify([o.sail||0,!!o.tint,o.mist||0]);return m};
const lam=(c,o)=>patch(new THREE.MeshStandardMaterial({color:c,roughness:.9,metalness:0,flatShading:true}),o);
// ---------- ships
const OAK=.84; // the white-oak is drawn on the Jaeger's lines and is a smaller ship
const info=await (await fetch('ship/jaeger.json')).json(); const loader=new GLTFLoader();
async function ship(foe){const g=(await loader.loadAsync(foe?'oak/whiteoak.glb':'ship/jaeger.glb')).scene, by={}, n=new THREE.Group(); n.add(g); n.rotation.order='YXZ';
 g.traverse(o=>{by[o.name]=o;if(o.isMesh){o.castShadow=o.receiveShadow=true;const m=o.material=o.material.clone(), sail=/^(Sail|Pennant|Furled)/.test(o.name);m.side=/^(Sail|Pennant)/.test(o.name)?2:0;m.roughness=.86;if(sail)m.color.setScalar(.62);m.metalness=0;m.map.anisotropy=8;
  if(o.name=='Glow'){m.emissive=new THREE.Color(1,.5,.16);m.emissiveMap=m.map;m.emissiveIntensity=1.1}if(o.name=='Lamp'){m.emissive=new THREE.Color(foe?.25:1,foe?.9:.09,foe?.45:.04);m.emissiveIntensity=3.4}
  patch(m,{sail:sail&&!/^Furled/.test(o.name),tint:foe&&sail?new V3(.34,.37,.32):null})}});
 const bows=[]; for(const k of ['RibBow','RibBowStock','Bolt']){by[k].visible=false} (foe?[-14,-4,6,16].map(z=>z/OAK):info.ports).forEach((z,i)=>{for(const sd of [-1,1]){const b=new THREE.Group();for(const k of ['RibBow','RibBowStock','Bolt']){const c=by[k].clone();c.visible=true;c.position.set(0,0,0);b.add(c);if(k=='Bolt')b.bolt=c}b.position.set(sd*((foe?12.1:info.portx[i])+.5),5.6,z);b.home=b.position.x;b.sd=sd;b.i=i;b.rotation.y=sd>0?Math.PI:0;g.add(b);bows.push(b)}});
 const crew=[]; const add=(x,y,z,yaw,pose,c)=>{const m=man(c,pose);m.position.set(x,y,z);m.rotation.y=yaw;m.base=y;m.ph=rnd()*9;m.pose=pose;g.add(m);crew.push(m);return m};
 const co=foe?[0x6b7570,0x7d8580,0x5c6664]:[0xa39a8c,0x8d8a84,0x9a6a5e,0x978e7e];
 add(0,15.4,30.9,0,'helm',foe?0x20282a:0x3a3f47); add(-6.5,15.4,20,.4,'stand',co[0]); add(6.2,15.4,38,-.5,'stand',co[1]); [-20,-12,-4,4,12].forEach((z,i)=>{add(-7.7,8.1,z+1,Math.PI/2,'rail',co[i%co.length]);add(7.7,8.1,z-1,-Math.PI/2,'rail',co[(i+1)%co.length])}); add(1.5,8.1,-2,.2,'stand',co[2]); add(2,11.7,-34,.1,'stand',co[1]); add(0.9,53.4+8,5.8,0,'stand',co[0]);
 if(foe){g.scale.setScalar(OAK);for(const c of crew){c.scale.setScalar(1/OAK);c.big=1/OAK}}
 let mast=null; if(foe){mast=new THREE.Group();const P0=new V3(0,16.5,4.7);mast.position.copy(P0);g.add(mast);
  for(const k in by)if(/^(Sail|Furled)?Main|^Pennant/.test(k)){by[k].position.sub(P0);mast.add(by[k])}const lk=crew[crew.length-1];lk.position.sub(P0);lk.base-=P0.y;mast.add(lk)}
 S.add(n); return {mast,n,g,by,bows,crew,foe,wounds:[],fires:[],kick:0,fall:-1}}
function man(c,pose){const g=new THREE.Group(), coat=lam(c), dark=lam(0x1d1a1c), skin=lam(0x9a7258), b=(w,h,d,x,y,z,m,p=g)=>{const k=new THREE.Mesh(new THREE.BoxGeometry(w,h,d),m);k.position.set(x,y,z);k.castShadow=true;p.add(k);return k};
 for(const s of [-1,1])b(.92,2,.95,s*.5,1,0,dark); b(2,1.95,1.05,0,2.95,0,coat); b(2.12,1.3,1.2,0,1.75,.05,coat); b(1.15,1.15,1.15,0,4.55,-.05,skin); b(1.35,.95,1.35,0,4.95,.12,coat); b(1.36,1.2,.4,0,4.5,.55,coat); b(2.05,.2,1.1,0,2.2,0,dark);
 for(const s of [-1,1]){const a=new THREE.Group();a.position.set(s*1.46,3.75,0);b(.86,1.9,.9,0,-.85,0,coat,a);b(.8,.35,.84,0,-1.9,0,skin,a);a.rotation.x=pose=='helm'?1.35:pose=='rail'?.9:.12;a.rotation.z=pose=='helm'?-s*.12:s*.08;a.s=s;g.add(a);(g.arms??=[]).push(a)} return g}
const own=await ship(false), foe=KIND=='fight'?await ship(true):null; const ships=foe?[own,foe]:[own];
// ---------- a dead leviathan far off, against the light
function tubeT(pts,rad,m,seg=26,sides=9){const c=new THREE.CatmullRomCurve3(pts.map(p=>new V3(...p))),g=new THREE.TubeGeometry(c,seg,1,sides,false),p=g.attributes.position;for(let i=0;i<=seg;i++){const q=c.getPointAt(i/seg),k=i/seg*(rad.length-1),a=Math.min(rad.length-2,Math.floor(k)),r=mix(rad[a],rad[a+1],k-a)*(1+.06*Math.sin(i*2.7));for(let j=0;j<=sides;j++){const n=i*(sides+1)+j;p.setXYZ(n,q.x+(p.getX(n)-q.x)*r,q.y+(p.getY(n)-q.y)*r,q.z+(p.getZ(n)-q.z)*r)}}g.computeVertexNormals();const o=new THREE.Mesh(g,m);S.add(o);return o}
const old=patch(new THREE.MeshStandardMaterial({color:0x74716c,roughness:1,flatShading:true}),{mist:1}); const BX=KIND=='sail'?330:-1050,BZ=KIND=='sail'?1750:2300,BS=KIND=='sail'?1.05:1.1;
for(let i=0;i<8;i++){const k=(i-3)/4.4,h=(470-250*k*k)*BS,w=(240-120*k*k)*BS,x=BX+i*70*BS+Math.pow(i,1.7)*8,z=BZ+i*185;for(const s of [-1,1]){if((i==1&&s<0)||(i==6&&s>0))continue;const br=(i==4&&s<0)?.52:(i==0&&s>0)?.66:1;const P=[[.45,-90],[.98,.10*h],[1.04,.40*h],[.86,.70*h],[.52,.90*h],[.17,1.0*h]].map(([a,y])=>[x+s*a*w*.8,y*br,z+a*s*w*.35+y*.10]);tubeT(P,(br<1?[34,33,30,27,24,19]:[34,33,30,25,16,3]).map(r=>r*BS*(1-.3*k*k)),old,26,7)}}
// ---------- particles: spray, drops, splinters, smoke, fire
const PN=5200, pp=[], pg=new THREE.InstancedBufferGeometry(); pg.index=new THREE.PlaneGeometry(1,1).index; pg.attributes.position=new THREE.PlaneGeometry(1,1).attributes.position; pg.attributes.uv=new THREE.PlaneGeometry(1,1).attributes.uv;
const A={p:new Float32Array(PN*3),s:new Float32Array(PN*4),c:new Float32Array(PN*4)}; pg.setAttribute('ip',new THREE.InstancedBufferAttribute(A.p,3)); pg.setAttribute('is',new THREE.InstancedBufferAttribute(A.s,4)); pg.setAttribute('ic',new THREE.InstancedBufferAttribute(A.c,4));
const cv=document.createElement('canvas'); cv.width=cv.height=512; const cx=cv.getContext('2d'); const im=cx.createImageData(512,512); const vn=(x,y,s)=>{const f=(a,b)=>{let h=Math.sin(a*127.1+b*311.7+s*74.7)*43758.5;return h-Math.floor(h)};const i=Math.floor(x),j=Math.floor(y);let u=x-i,v=y-j;u=u*u*(3-2*u);v=v*v*(3-2*v);return mix(mix(f(i,j),f(i+1,j),u),mix(f(i,j+1),f(i+1,j+1),u),v)};
for(let y=0;y<512;y++)for(let x=0;x<512;x++){const qx=x>>8,qy=y>>8,u=(x&255)/128-1,v=(y&255)/128-1,r=Math.hypot(u,v),k=qx+qy*2;const n=vn(u*2.6+9,v*2.6+9,k)*.55+vn(u*6+20,v*6+20,k)*.3+vn(u*14+30,v*14+30,k)*.15;let a=0;if(k==0)a=clamp((1-r)*1.5,0,1)**1.2*clamp((n-.30)*2.9,0,1);else if(k==1){const sp=vn(u*13+40,v*13+40,3);a=clamp((1-r)*2.2,0,1)*clamp((sp-.66)*7,0,1)+clamp((.55-r)*1.4,0,1)*clamp((n-.42)*3,0,1)*.6}else if(k==2)a=(Math.abs(v)<.16*(1-Math.abs(u)**3)+.03*Math.sin(u*11)&&Math.abs(u)<.95)?1:0;else a=clamp((1-r)*1.7,0,1)*clamp((n-.36+(.45-r)*.6)*3.2,0,1);const o=(y*512+x)*4;im.data[o]=im.data[o+1]=im.data[o+2]=255;im.data[o+3]=a*255} cx.putImageData(im,0,0); const ptex=new THREE.CanvasTexture(cv); ptex.flipY=false; ptex.premultiplyAlpha=false;
const pmat=new THREE.ShaderMaterial({transparent:true,depthWrite:false,blending:THREE.CustomBlending,blendSrc:THREE.OneFactor,blendDst:THREE.OneMinusSrcAlphaFactor,uniforms:{uP:{value:ptex},uSun:U.uSun,uHz:U.uHaze},vertexShader:`attribute vec3 ip;attribute vec4 is,ic;varying vec2 vU;varying vec4 vC;varying vec3 vW;varying float vK;void main(){vC=ic;vK=is.w;vec4 q=viewMatrix*vec4(ip,1.);float c=cos(is.z),s=sin(is.z);vec2 o=mat2(c,s,-s,c)*(position.xy*is.xy);q.xy+=o;vW=ip;vec2 t=vec2(mod(floor(is.w),2.),floor(floor(is.w)/2.));vU=(t+uv*.96+.02)*.5;gl_Position=projectionMatrix*q;}`,
 fragmentShader:`uniform sampler2D uP;uniform float uHz;varying vec2 vU;varying vec4 vC;varying vec3 vW;varying float vK;${HAZE}void main(){float a=texture2D(uP,vU).a*vC.a;if(a<.004)discard;float add=fract(vK)*2.;vec3 c=add>.5?vC.rgb:addHaze(vC.rgb,vW,cameraPosition,uHz);gl_FragColor=vec4(c*a,add>.5?a*.25:a);}`});
const pm=new THREE.Mesh(pg,pmat); pm.frustumCulled=false; pm.renderOrder=20; S.add(pm);
const emit=(o)=>{if(pp.length<PN)pp.push(Object.assign({x:0,y:0,z:0,vx:0,vy:0,vz:0,g:40,drag:.6,life:1.4,age:0,s0:2,s1:9,k:0,a:.5,rot:rnd()*6.3,spin:rr(-1,1),r:1,gr:.96,b:.92,st:1,add:0,wind:.5},o))};
const WIND=[.35,.937], ALPHA=[[0,.45],[.08,.78],[.35,.5],[.7,.16],[1,0]], TONE=[[0,.012,.010,.010],[.25,.024,.021,.019],[.6,.085,.074,.064],[1,.28,.25,.22]];
const curve=(T,k,c)=>{let i=0;while(i<T.length-2&&k>T[i+1][0])i++;return mix(T[i][c],T[i+1][c],(k-T[i][0])/(T[i+1][0]-T[i][0]))};
const smoke=(sh,x,y,z,a)=>{const p=wp(sh,x+rr(-3.5,3.5),y,z+rr(-4.5,4.5)),w=sh.foe?34:40;emit({x:p.x,y:p.y,z:p.z,vx:rr(-2,2),vy:rr(13,18),vz:rr(-2,2),g:-1.5,drag:.9,wax:WIND[0]*15,wind:WIND[1]*15/4,life:rr(4.5,6.5),s0:w*.2,s1:w,a,curve:1,k:0,spin:rr(-.25,.25)})};
const SC=KIND=='sail'?[.86,.80,.78]:[.80,.77,.75];
function spray(p,v,n,spread,size,life=1.6,drops=.45){for(let i=0;i<n;i++){const d=rnd()<drops;emit({x:p.x+rr(-2,2),y:p.y+rr(-1,1.5),z:p.z+rr(-2,2),vx:v.x+rr(-1,1)*spread,vy:v.y*rr(.35,1.15),vz:v.z+rr(-1,1)*spread,g:d?58:34,drag:d?.35:1.5,life:life*rr(.55,1.2),s0:size*(d?.5:.55),s1:size*(d?1.3:2.5),k:d?1:0,a:d?.5:.10,r:SC[0],gr:SC[1],b:SC[2]})}}
for(let q=0;q<34;q++){const i=rr(-1,8.5);emit({x:BX+i*70*BS+rr(-420,420),y:rr(0,46),z:BZ+i*185+rr(-120,60),vx:0,g:0,drag:0,life:1e6,s0:rr(280,460),s1:1,st:.34,a:.30,spin:0,rot:rr(-.1,.1),wind:0,r:.92,gr:.74,b:.62})}
// ---------- bolts, aiming line, wounds
const boltG=new THREE.Group();{const sh=new THREE.Mesh(new THREE.CylinderGeometry(.17,.21,8.4,6),lam(0xb9ae98));sh.rotation.z=Math.PI/2;boltG.add(sh);for(let i=0;i<3;i++){const f=new THREE.Mesh(new THREE.BoxGeometry(1.7,.52,.06),lam(0x6b2a2c)),q=new THREE.Group();f.position.set(-3.3,.38,0);q.rotation.x=i*2.094;q.add(f);boltG.add(q)}const tip=new THREE.Mesh(new THREE.ConeGeometry(.42,1.7,6),new THREE.MeshBasicMaterial({color:new THREE.Color(2.4,.75,.22)}));tip.rotation.z=-Math.PI/2;tip.position.x=4.7;boltG.add(tip)}
const bolts=D.S.map(s=>{const m=boltG.clone();m.visible=false;S.add(m);const end=[...D.H,...D.P].find(h=>Math.abs(h[h.length-1]-s[0])<2e-4);return {m,s,end:end?end[0]:s[0]+3,oil:s[8]=='OilBolt'}});
const trailG=new THREE.BufferGeometry(), TM=bolts.length*2+14; trailG.setAttribute('position',new THREE.BufferAttribute(new Float32Array(TM*24*2*3),3)); trailG.setAttribute('col',new THREE.BufferAttribute(new Float32Array(TM*24*2*4),4)); {const ix=[];for(let t=0;t<TM;t++)for(let i=0;i<23;i++){const a=(t*24+i)*2;ix.push(a,a+1,a+2,a+1,a+3,a+2)}trailG.setIndex(ix)}
const trail=new THREE.Mesh(trailG,new THREE.ShaderMaterial({transparent:true,depthWrite:false,side:2,vertexShader:`attribute vec4 col;varying vec4 c;void main(){c=col;gl_Position=projectionMatrix*viewMatrix*vec4(position,1.);}`,fragmentShader:`varying vec4 c;void main(){if(c.a<.003)discard;gl_FragColor=c;}`})); trail.frustumCulled=false; trail.renderOrder=15; S.add(trail);
const at=(s,t)=>{const k=Math.max(0,t-s[0]);return new V3(s[1]+s[4]*k,s[2]+s[5]*k-.5*s[7]*k*k,s[3]+s[6]*k)};
let tn=0; function ribbon(fn,w,col){if(tn>=TM)return;const P=trailG.attributes.position.array,C=trailG.attributes.col.array;let prev=null;const pts=[];for(let i=0;i<24;i++)pts.push(fn(i/23));for(let i=0;i<24;i++){const a=pts[Math.max(0,i-1)],b=pts[Math.min(23,i+1)],dir=b.clone().sub(a).normalize(),sd=dir.cross(cam.position.clone().sub(pts[i])).normalize(),ww=w(i/23)*.5,c=col(i/23);for(const s of [0,1]){const o=((tn*24+i)*2+s);P[o*3]=pts[i].x+sd.x*ww*(s?1:-1);P[o*3+1]=pts[i].y+sd.y*ww*(s?1:-1);P[o*3+2]=pts[i].z+sd.z*ww*(s?1:-1);C.set(c,o*4)}}tn++}
const wood=lam(0x5a4636), hole=new THREE.MeshBasicMaterial({color:0x050404});
function wound(sh,h){const g=new THREE.Group();g.position.set(h[2],h[3],h[4]);const sd=Math.sign(h[2])||1,k=clamp(h[3],2,sh.foe?9:12);g.position.y=k;{const q=sh.foe?OAK:1,s=h[4]/(43.5*q);g.position.x=sd*(12.1*q*Math.pow(Math.max(.02,1-Math.pow(Math.abs(s),s<0?2.5:9)),.8)+.25)*(k>10*q?.95:1)};const b=new THREE.Mesh(new THREE.CylinderGeometry(2.3,1.9,.8,7),hole);b.rotation.z=Math.PI/2;g.add(b);for(let i=0;i<15;i++){const m=new THREE.Mesh(new THREE.BoxGeometry(rr(1.4,3.4),rr(.3,.65),rr(.2,.4)),wood),a=rnd()*6.3;m.position.set(sd*rr(.1,.8),Math.sin(a)*2.2,Math.cos(a)*2.2);m.rotation.set(a,rr(-.7,.7),rr(-.9,.9));g.add(m)}sh.n.add(g)}
// ---------- one step of the film's clock (1/30 s)
const track=[[],[]]; const slams=[]; let last=-1, camYaw=null, camY=0, camP=new V3(), shake=0, look=new V3();
const DT=1/30, M=new THREE.Matrix4();
const place=(sh,f)=>{sh.n.position.set(f[1],f[2],f[3]);sh.n.rotation.set(f[5],f[4],f[6]+sh.kick);sh.n.updateMatrixWorld(true)};
const wp=(sh,x,y,z)=>new V3(x,y,z).applyMatrix4(sh.n.matrixWorld);
function step(i){const t=D.F[i][0], ft=i*DT; U.uT.value=t; const fr=[D.F[i],D.G[i]];
 ships.forEach((sh,k)=>{const f=fr[k]; sh.kickv=(sh.kickv||0)+(-sh.kick*46-(sh.kickv||0)*5)*DT; sh.kick+=sh.kickv*DT; place(sh,f); const fw=new V3(-Math.sin(f[4]),0,-Math.cos(f[4])), rt=new V3(-fw.z,0,fw.x), sp=f[7];
  const st=wp(sh,0,0,42), bw=wp(sh,0,0,-40); track[k].unshift({t,x:st.x,z:st.z,bx:bw.x,bz:bw.z,rx:rt.x,rz:rt.z,sp}); if(track[k].length>560)track[k].pop();
  // bow wave and slams
  const wb=hgt(bw.x,bw.z,t); const press=clamp((wb-bw.y+3)/7,0,1.6)*(sh.foe&&foe.fall>0?.12:1); for(const s of [-1,1]){const n=Math.floor(sp*.075*press+rnd());const p=wp(sh,s*4.6,0,-37);p.y=hgt(p.x,p.z,t)+.4;if(n)spray(p,rt.clone().multiplyScalar(s*sp*.30).addScaledVector(fw,sp*.5).setY(6+sp*.22*press),Math.min(n,5),3.4,2.3,1.0,.35);
   if(rnd()<.55*press){const q=wp(sh,s*11.6,0,rr(-20,20));q.y=hgt(q.x,q.z,t)+.3;spray(q,rt.clone().multiplyScalar(s*6).setY(5),1,2,2.2,.8,.3)}}
  if(f[10]>(sh.ls||0)+.12&&!(sh.foe&&foe.fall>0)){const e=f[10];slams.push({t,x:bw.x,z:bw.z,e});if(k==0)shake=Math.max(shake,e);for(const s of [-1,1]){for(let q=0;q<7;q++){const p=wp(sh,s*(3+q*1.1),0,-42+q*5);p.y=hgt(p.x,p.z,t)+.5;spray(p,rt.clone().multiplyScalar(s*(13+13*e)).addScaledVector(fw,sp*.72).setY(24+26*e),Math.round(20*e+7),7.5,4.2,2.1,.42)}}} sh.ls=f[10];
  // sails
  const set=[0,.34,.67,1], sl=clamp(f[8],0,3), a=Math.min(2,Math.floor(sl)), sv=mix(set[a],set[a+1],sl-a);
  for(const sa of info.sails){const o=sh.by[sa.name],fu=sh.by['Furled'+sa.name.slice(4)];const q=clamp((sv-sa.opens[0])/(sa.opens[1]-sa.opens[0]),0,1),k2=q*q*(3-2*q);o.visible=k2>.03;const lul=1+.07*Math.sin(t*2.3+o.position.z)+.03*Math.sin(t*7.1+o.position.y);if(sa.name=='SailJib')o.scale.set(k2*lul,Math.max(.03,k2),Math.max(.03,k2));else o.scale.set(mix(.97,1,k2),Math.max(.03,k2),k2*lul*(q<1?1.35-.35*q:1));if(fu)fu.visible=k2<.35}
  sh.by.Pennant.rotation.y=.25*Math.sin(t*1.9);
  sh.crew.forEach(c=>{const br=f[12]||0;const b=c.pose=='helm'?br*.3:br;c.position.y=c.base;c.rotation.x=-b*.85+(c.pose=='stand'?.03*Math.sin(t*1.3+c.ph):0);c.rotation.z=-f[6]*.7;c.scale.y=(1-b*.44)*(c.big||1);if(c.pose=='helm')c.arms.forEach(a=>a.rotation.x=1.35+a.s*f[9]*.5)}); sh.by&&0;
 });
 // crests torn by the wind
 const cp=camP; for(let q=0;q<46;q++){const a=(camYaw||0)+Math.PI+rr(-.95,.95),r=rr(30,640),x=cp.x-Math.sin(a)*-r*1,z=cp.z-Math.cos(a)*-r;const h=hgt(x,z,t),w=swell(x,z,t),G=rogue(x,z,t);if((w>AMP*.6&&swell(x,z,t-.1)<w+.4&&G[0]<.2)||(G[0]>.5&&Math.abs(G[1])<.2)){emit({x,y:h+.6,z,vx:rr(6,13),vy:rr(1.5,6),vz:rr(16,30),g:9,drag:.7,life:rr(.9,1.9),s0:rr(3,6),s1:rr(12,24),a:.12,r:SC[0],gr:SC[1],b:SC[2]})}}
 // the fight
 for(const b of bolts){const s=b.s, sh=s[9]=='a'?own:foe, sd=(s[9]=='a')?-1:1; if(!sh)continue;
  if(!b.shot&&t>=s[0]){b.shot=1;sh.kickv+=(sd)*-.075;const p=at(s,s[0]),d=new V3(s[4],s[5],s[6]).normalize();spray(p,d.clone().multiplyScalar(34).setY(5),5,5,1.1,.7,1);const bw=sh.bows.find(q=>q.sd==sd&&q.i==s[10]-1);if(bw){bw.fired=t}}
  b.m.visible=t>=s[0]&&t<b.end; if(b.m.visible){const p=at(s,t),q=at(s,t+.02);b.m.position.copy(p);b.m.lookAt(q);b.m.rotateY(-Math.PI/2);if(b.oil){for(let q=0;q<3;q++){const z=at(s,t-q*.011);emit({x:z.x,y:z.y,z:z.z,vx:s[4]*.12+rr(-2,2),vy:rr(-1,3),vz:rr(-2,2),g:-4,drag:2,life:rr(.25,.6),s0:3.4,s1:1,k:3,a:.95,r:1.9,gr:.20,b:.07,add:1})}if(rnd()<.8)emit({x:p.x,y:p.y,z:p.z,vy:2,g:-3,drag:1,life:1.6,s0:2,s1:8,a:.32,r:.10,gr:.07,b:.08})}}}
 for(const h of D.H)if(!h.done&&t>=h[0]-1e-6){h.done=1;const sh=h[1]=='a'?own:foe,p=wp(sh,h[2],h[3],h[4]),sd=Math.sign(h[2])||1,n=wp(sh,h[2]+sd*10,h[3],h[4]).sub(p).multiplyScalar(.1);if(h[1]=='a')shake=Math.max(shake,.55);sh.kickv+=sd*(sh.foe?.085:.15);if(h[1]=='a')for(let q=0;q<8;q++){const c=cam.position.clone().add(new V3(rr(-16,16),rr(-9,12),rr(-9,9))).sub(p).multiplyScalar(rr(1.0,1.5));emit({x:p.x,y:p.y,z:p.z,vx:c.x,vy:c.y+9,vz:c.z,g:16,drag:.15,life:rr(1.1,1.5),s0:rr(3,6.5),s1:rr(3,6),st:rr(.16,.3),k:2,a:1,spin:rr(-9,9),r:.17,gr:.12,b:.09})}wound(sh,h);
   for(let q=0;q<30;q++)emit({x:p.x,y:p.y,z:p.z,vx:n.x*rr(4,34)+rr(-13,13),vy:rr(2,34),vz:n.z*20+rr(-20,20),g:62,drag:.4,life:rr(.9,1.9),s0:rr(1.6,4.2),s1:rr(1.4,3.2),st:.42,k:2,a:1,spin:rr(-13,13),...(rnd()<.3?{r:.72,gr:.68,b:.58}:{r:.20,gr:.14,b:.11})});
   for(let q=0;q<13;q++)emit({x:p.x,y:p.y,z:p.z,vx:n.x*rr(3,20)+rr(-6,6),vy:rr(1,13),vz:rr(-9,9),g:2,drag:1.8,life:rr(.6,1.2),s0:3,s1:rr(6,10),a:.34,r:.23,gr:.17,b:.12});
   if(h[5]=='OilBolt'){sh.fires.push({x:h[2]-sd*.2,y:Math.min(h[3],13),z:h[4],t});for(let q=0;q<34;q++)emit({x:p.x,y:p.y,z:p.z,vx:n.x*rr(4,26)+rr(-10,10),vy:rr(2,24),vz:rr(-15,15),g:22,drag:1.5,life:rr(.4,1),s0:rr(4,9),s1:1.5,k:3,a:.9,r:1.4,gr:.13,b:.04,add:1})}}
 for(const h of D.P)if(!h.done&&t>=h[0]-1e-6){h.done=1;const y=hgt(h[1],h[3],t);slams.push({t,x:h[1],z:h[3],e:.55,sm:1});spray(new V3(h[1],y,h[3]),new V3(0,46,0),44,4.2,3.6,1.9,.5);if(h[4]=='OilBolt')for(let q=0;q<60;q++)emit({x:h[1]+rr(-7,7),y:y+.5,z:h[3]+rr(-7,7),vy:rr(2,9),g:-2,drag:1,life:rr(.5,3.2),s0:rr(4,7),s1:1,k:3,a:.8,r:1.5,gr:.12,b:.05,add:1})}
 let fx=0; for(const sh of ships){const mv=D[sh.foe?'G':'F'][i];const fw=new V3(-Math.sin(mv[4]),0,-Math.cos(mv[4])).multiplyScalar(mv[7]*.85);for(const f of sh.fires){const age=t-f.t;fx=1;const big=clamp(age*.5,.35,1);for(let q=0;q<3;q++){const p=wp(sh,f.x+rr(-1.5,1.5)*big,f.y+rr(-1,2),f.z+rr(-4,4)*big);emit({x:p.x,y:p.y,z:p.z,vx:fw.x+rr(-2,2),vy:rr(14,34)*big,vz:fw.z+rr(-2,2)+4,g:-9,drag:.7,life:rr(.45,1.1),s0:rr(5,8)*big,s1:1.6,st:1.7,rot:rr(-.35,.35),k:3,a:.85,r:1.25,gr:.085,b:.03,add:1,spin:rr(-.5,.5)})}
   if(f===sh.fires[0]&&rnd()<.62)smoke(sh,f.x*.6,9,f.z,1)}
  if(sh.foe&&!sh.fires.length&&D.K[0]&&t>D.K[0][0]&&rnd()<.3)smoke(sh,0,9,6,1);
  if(sh.fires.length){const c=wp(sh,sh.fires[0].x,2,0);U.uFire.value.set(c.x,c.y,c.z,.42*clamp(t-sh.fires[0].t,0,1)*(1+.15*Math.sin(t*19)))}}
 if(D.M[0]&&t>=D.M[0][0]){const a=t-D.M[0][0],m=foe.mast,th=Math.min(1.86,.05*(Math.exp(1.62*a)-1)),down=th>=1.86;if(foe.fall<0){foe.fall=t;shake=Math.max(shake,.5);const p=wp(foe,0,14,4);for(let q=0;q<46;q++)emit({x:p.x+rr(-2,2),y:p.y+rr(-2,2),z:p.z+rr(-2,2),vx:rr(-26,18),vy:rr(4,34),vz:rr(-22,22),g:62,drag:.4,life:rr(1,2.2),s0:rr(2,6),s1:rr(2,5),st:.34,k:2,a:1,spin:rr(-12,12),r:.52,gr:.44,b:.34})}
  m.rotation.set(0,-.10*th,-th+(down?.035*Math.sin(t*1.3):0)); if(down&&!foe.splash){foe.splash=1;foe.kickv-=.16;shake=Math.max(shake,.7);for(let q=0;q<9;q++){const p=wp(foe,16+q*5,0,5);p.y=hgt(p.x,p.z,t)+.5;slams.push({t,x:p.x,z:p.z,e:.5,sm:1});spray(p,new V3(rr(-5,5),34,0),26,6,3,1.7,.75)}}}
 for(let q=pp.length-1;q>=0;q--){const p=pp[q];p.age+=DT;if(p.age>=p.life){pp[q]=pp[pp.length-1];pp.pop();continue}const dr=Math.exp(-p.drag*DT);p.vx=p.vx*dr+(p.wax||0)*DT;p.vz=p.vz*dr+4*DT*p.wind;p.vy=p.vy*dr-p.g*DT;p.x+=p.vx*DT;p.y+=p.vy*DT;p.z+=p.vz*DT;p.rot+=p.spin*DT;if(p.g>20&&p.vy<0&&p.y<hgt(p.x,p.z,t)-1){p.age=p.life}}
 shake=Math.max(0,shake-DT*(KIND=='fight'?2.4:1.7)); camera(i,t,ft)}
const WHEEL=Q.get('wheel')===null?null:+Q.get('wheel');
const HC=(Q.get('hc')||'6.5,27,36,6,17,-60').split(',').map(Number);
function camera(i,t,ft){const f=D.F[i]; const dy=(a,b)=>((b-a+Math.PI)%(2*Math.PI)+2*Math.PI)%(2*Math.PI)-Math.PI; if(camYaw===null){camYaw=f[4];camY=f[2]} camYaw+=dy(camYaw,f[4])*(1-Math.exp(-DT*1.7)); camY+=(f[2]-camY)*(1-Math.exp(-DT*3.2));
 const B=(x,y,z,yw=camYaw)=>new V3(f[1]+x*Math.cos(yw)+z*Math.sin(yw),camY+y,f[3]-x*Math.sin(yw)+z*Math.cos(yw)); let p,l,fov=62;
 if(KIND=='sail'){const n=own.n; const hp=n.localToWorld(new V3(...HC.slice(0,3))), hl=n.localToWorld(new V3(...HC.slice(3))); const k=ft<17.3?0:1, back=mix(84,108,ss(18.5,27,ft)), dn=1-ss(20,26,ft); const cp=B(mix(13,30,dn),mix(31,46,dn),back),cl=B(-9,mix(25,-14,dn),-60); p=hp.lerp(cp,k); l=hl.lerp(cl,k); fov=mix(74,62,k); cam.up.set(0,1,0).applyAxisAngle(new V3(-Math.sin(camYaw),0,-Math.cos(camYaw)),f[6]*mix(.6,.22,k))}
 else {const fp=D.G[i], mid=new V3(mix(f[1],fp[1],.42),mix(camY,fp[2],.4)+15,mix(f[3],fp[3],.42)); const gap=(y,z)=>B(-62,y,z), F=(y,k=.72)=>new V3(mix(f[1],fp[1],k),mix(camY,fp[2],k)+y,mix(f[3],fp[3],k)); const shots=[[0,B(16,34,116),F(8,.34)],[3.4,B(10,31,108),F(8,.42)],[6.3,B(10,16,112),F(10,.42)],[8.0,B(10,18,112),F(10,.42)],[10.4,B(10,33,106),F(8,.42)],[12.2,B(12,35,112),F(8,.42)],[13.9,B(12,35,114),F(8,.42)],[15.8,B(10,36,106),F(9,.44)],[20.4,B(10,38,106),F(10,.46)],[23.5,B(6,46,150),F(9,.66)],[27,B(6,48,180),F(9,.66)],[31.1,B(6,50,196),F(9,.66)]];
  let a=0;while(a<shots.length-2&&ft>shots[a+1][0])a++;const k=ss(shots[a][0]+(a==0?1.4:0),shots[a+1][0],ft);p=shots[a][1].clone().lerp(shots[a+1][1],k);l=shots[a][2].clone().lerp(shots[a+1][2],k);fov=64;cam.up.set(0,1,0).applyAxisAngle(new V3(-Math.sin(camYaw),0,-Math.cos(camYaw)),f[6]*.2)}
 if(WHEEL!==null){ // the game's own camera at the wheel (ShipCamera), looking WHEEL degrees to port
  const y=camYaw+WHEEL*Math.PI/180,br=Math.abs(Math.sin(WHEEL*Math.PI/180)),bk=(62+30+3)*(1-.35*br);p=new V3(f[1]+Math.sin(y)*bk,camY+26+4*br,f[3]+Math.cos(y)*bk);l=p.clone().add(new V3(-Math.sin(y)*100,-12,-Math.cos(y)*100));fov=70;cam.up.set(0,1,0)}
 let fl=-1e9;for(let q=0;q<5;q++){const h=hgt(p.x+(q-2)*3,p.z,t);fl=Math.max(fl,h)} const need=fl+7; if(p.y<need+6)p.y=need+6*Math.exp((p.y-need-6)/8);
 const sk=shake*shake; p.x+=Math.sin(t*41)*sk*.7;p.y+=Math.sin(t*53+1)*sk*.9;l.y+=Math.sin(t*47)*sk*1.6; cam.position.copy(p);camP.copy(p);cam.fov=fov;cam.updateProjectionMatrix();cam.lookAt(l)}
// ---------- draw
const mrt=new THREE.WebGLRenderTarget(W,H,{...HF,samples:4}), b1=new THREE.WebGLRenderTarget(W>>2,H>>2,HF), b2=new THREE.WebGLRenderTarget(W>>2,H>>2,HF);
const br=new THREE.ShaderMaterial({uniforms:{t:{value:mrt.texture}},vertexShader:FS,fragmentShader:`uniform sampler2D t;varying vec2 vUv;void main(){vec3 c=texture2D(t,vUv).rgb;gl_FragColor=vec4(min(max(c-.92,0.),vec3(2.)),1.);}`});
const bl=new THREE.ShaderMaterial({uniforms:{t:{value:null},d:{value:new THREE.Vector2()}},vertexShader:FS,fragmentShader:`uniform sampler2D t;uniform vec2 d;varying vec2 vUv;void main(){vec3 c=vec3(0.);float w=0.;for(int i=-9;i<=9;i++){float g=exp(-float(i*i)/32.);c+=texture2D(t,vUv+d*float(i)*1.6).rgb*g;w+=g;}gl_FragColor=vec4(c/w,1.);}`});
const fin=new THREE.ShaderMaterial({uniforms:{t:{value:mrt.texture},b:{value:b1.texture}},vertexShader:FS,fragmentShader:`uniform sampler2D t,b;varying vec2 vUv;vec3 ac(vec3 x){return clamp((x*(2.51*x+.03))/(x*(2.43*x+.59)+.14),0.,1.);}void main(){vec3 c=texture2D(t,vUv).rgb+texture2D(b,vUv).rgb*.42;c*=.80;c=ac(c);float l=dot(c,vec3(.3,.59,.11));c=mix(vec3(l),c,1.16);c=mix(c,c*vec3(.95,.985,1.06),1.-smoothstep(0.,.5,l));vec2 q=vUv-.5;c*=1.-dot(q,q)*.42;c=pow(max(c,0.),vec3(1./2.2));gl_FragColor=vec4(c,1.);}`});
function draw(i){const t=D.F[i][0], f=D.F[i]; U.uFC.value.set(f[1],f[3]); U.uCam.value.copy(cam.position); const dv=cam.getWorldDirection(new V3()); U.uDir.value=Math.atan2(dv.x,dv.z); U.uS1.value.copy(own.n.matrixWorld).invert(); if(foe)U.uS2.value.copy(foe.g.matrixWorld).invert(); else U.uS2.value.makeTranslation(1e6,0,0);
 const P=[],C=[],I=[]; const seg=(x,z,rx,rz,w,v)=>{P.push(x-rx*w,0,z-rz*w,x+rx*w,0,z+rz*w);C.push(v,-1,v,1)}; const chain=(n,fn)=>{const b=P.length/3;for(let q=0;q<n;q++)fn(q);for(let q=0;q<n-1;q++){const a=b+q*2;I.push(a,a+1,a+2,a+1,a+3,a+2)}};
 for(const tr of track){const n=Math.min(110,Math.floor(tr.length/4));if(n<2)continue;const g=q=>tr[q*4];chain(n,q=>{const h=g(q),a=t-h.t;seg(h.x,h.z,h.rx,h.rz,9+a*2.1,1.05*Math.exp(-a/2.7)*clamp(h.sp/22,.3,1.1))});for(const s of [-1,1])chain(n,q=>{const h=g(q),a=t-h.t,o=7+a*(4+h.sp*.13);seg(h.bx+h.rx*s*o,h.bz+h.rz*s*o,h.rx,h.rz,4+a*1.5,.95*Math.exp(-a/2.4)*clamp(h.sp/26,.25,1.15))})}
 for(const s of slams){const a=t-s.t;if(a<0||a>4.5)continue;const r0=(s.sm?2:10)+a*(s.sm?6:15);chain(25,q=>{const c=Math.cos(q/24*6.2832),d=Math.sin(q/24*6.2832);seg(s.x+c*r0,s.z+d*r0,c,d,(s.sm?4:9)+a*3,1.15*s.e**.5*Math.exp(-a/1.4))});if(a<2.5)chain(2,q=>seg(s.x+(q-.5)*(s.sm?9:26),s.z,0,1,s.sm?5:12,(1.1-a*.4)*s.e**.5))}
 const g=strip.geometry; g.setAttribute('position',new THREE.Float32BufferAttribute(P,3)); g.setAttribute('a',new THREE.Float32BufferAttribute(C,2)); g.setIndex(I); foamC.position.set(f[1],5,f[3]); foamC.up.set(0,0,-1); foamC.lookAt(f[1],0,f[3]); foamC.updateMatrixWorld(); R.setRenderTarget(foamRT); R.setClearColor(0,0); R.clear(); R.render(foamS,foamC);
 // bows spring back; bolts sit on them again when loaded
 for(const sh of ships)for(const b of sh.bows){const a=t-(b.fired??-99),shotSoon=0;b.position.x=b.home-b.sd*(a<1.4?4.2*Math.exp(-a*3.2):0);b.rotation.z=a<1.4?-.16*Math.exp(-a*3.2)*Math.cos(a*16):0;b.bolt.visible=a>4.2;b.children[0].scale.x=a<.35?.72:1}
 tn=0; trailG.attributes.col.array.fill(0); for(const b of bolts){if(t<b.s[0]||t>b.end+.45)continue;const te=Math.min(t,b.end),fade=clamp(1-(t-b.end)/.45,0,1);ribbon(k=>at(b.s,Math.max(b.s[0],te-.02-(b.oil?.22:.13)*(1-k))),k=>(b.oil?1.1:.55)*k,k=>b.oil?[1.5,.17,.05,.75*k*fade]:[1.25,.62,.30,.6*k*k*fade])}
 if(KIND=='fight'){const ft=t-T0, shots=D.S.filter((s,q)=>s[9]=='a'&&s[10]==1).map(s=>s[0]-T0);const nx=shots.find(s=>s>ft-.15);const lead=nx==shots[0]?6.6:2.4,al=nx===undefined?0:ss(nx-lead,nx-lead+.5,ft)*(1-ss(nx-.05,nx+.12,ft));if(al>.01){const ends=[],HM=q=>foe.n.localToWorld(new V3(-10.6*Math.sign(foe.n.worldToLocal(own.n.position.clone()).x)*-1,5.5,-9+q)),A=D.A[i],yaw=A[1],pit=A[2];for(let q=0;q<6;q++){const z=-20+q*8,p0=wp(own,-12.5,5.6,z),hy=f[4];const dl=new V3(-Math.sin(yaw)*Math.cos(pit),Math.sin(pit),-Math.cos(yaw)*Math.cos(pit)).applyEuler(new THREE.Euler(f[5]*.5,f[4],f[6]*.5,'YXZ')).multiplyScalar(235);dl.x+=-Math.sin(f[4])*f[7];dl.z+=-Math.cos(f[4])*f[7];const s=[0,p0.x,p0.y,p0.z,dl.x,dl.y,dl.z,62];let e=.2;while(e<1.6){const p=at(s,e);if(p.y<hgt(p.x,p.z,t))break;const l=foe.n.worldToLocal(p.clone());if(Math.abs(l.x)<10.6&&Math.abs(l.z)<41&&l.y<13&&l.y>-5)break;e+=.012}const end=at(s,e),fix=HM(-10+q*4).sub(end);ribbon(k=>at(s,e*(.04+.96*k)).addScaledVector(fix,k*k),k=>.75-.35*k,k=>[1.15,.62,.26,al*.62*Math.pow(1-k,1.3)*Math.min(1,k*9)]);}
  const m=HM(0), fz=new V3(-Math.sin(D.G[i][4]),0,-Math.cos(D.G[i][4])), pul=1+.05*Math.sin(t*5), col=()=>[1.25,.70,.30,al*.95], put=p=>p.lerp(cam.position,.04);
  ribbon(k=>put(m.clone().addScaledVector(fz,Math.cos(k*6.2832)*10*pul).add(new V3(0,Math.sin(k*6.2832)*5*pul,0))),()=>.6,col); for(const q of [-1,1])ribbon(k=>put(m.clone().addScaledVector(fz,q*(10+4*k)*pul)),k=>.7*(1-k),col); ribbon(k=>put(m.clone().add(new V3(0,1.6-3.2*k,0))),k=>1.8*(1-Math.abs(k*2-1)),col)}}
 trailG.attributes.position.needsUpdate=trailG.attributes.col.needsUpdate=true;
 // far things first
 const cp=cam.position; for(const p of pp)p.d=(p.x-cp.x)**2+(p.y-cp.y)**2+(p.z-cp.z)**2; const so=pp.slice().sort((a,b)=>b.d-a.d); so.forEach((p,q)=>{const k=p.age/p.life,s=mix(p.s0,p.s1,Math.sqrt(k)),near=p.k==2?clamp((Math.sqrt(p.d)-1.5)/3,0,1):clamp((Math.sqrt(p.d)-5)/16,0,1);A.p.set([p.x,p.y,p.z],q*3);A.s.set([s,s*p.st,p.rot,p.k+(p.add?.4:0)],q*4);if(p.curve){const m=p.a*curve(ALPHA,k,1)*near;A.c.set([curve(TONE,k,1),curve(TONE,k,2),curve(TONE,k,3),m],q*4)}else A.c.set([p.r,p.gr,p.b,p.a*near*Math.min(1,k*9+(p.life>1e5?1:0))*(p.k==2?(k>.85?0:1):Math.pow(1-k,.9))],q*4)}); pg.instanceCount=so.length; for(const k of ['ip','is','ic'])pg.attributes[k].needsUpdate=true;
 sun.target.position.set(f[1],20,f[3]); if(foe)sun.target.position.x+=0; sun.position.copy(sun.target.position).addScaledVector(SUN,230);
 R.setRenderTarget(mrt); R.clear(); R.render(S,cam); pass(br,b1); bl.uniforms.t.value=b1.texture; bl.uniforms.d.value.set(4/W,0); pass(bl,b2); bl.uniforms.t.value=b2.texture; bl.uniforms.d.value.set(0,4/H); pass(bl,b1); pass(fin,null)}
window.go=(i,show=true)=>{while(last<i){last++;step(last)} if(show){draw(i);return R.domElement.toDataURL('image/jpeg',.94)}}; window.ready=1;
