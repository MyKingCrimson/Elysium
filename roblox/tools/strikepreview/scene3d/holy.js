// Holy strike: a drawing. Nothing moves. Each cut leaves two perfectly straight wedges of light standing in the air; the third hit presses the
// star in the middle and the Wholeness sign (the user's pick for holy magic) is whole. Everything holds its breath, then light comes down.
import * as T from 'three';
const cl=(x,a=0,b=1)=>Math.min(b,Math.max(a,x)),ss=(a,b,x)=>{x=cl((x-a)/(b-a));return x*x*(3-2*x)};
export function makeHoly({sc,V,HITS,SD,CON,FOE,NIGHT,NOISE,PRE}){
 const C=V(FOE.x+1.0,6.55,FOE.z-1.0),NRM=V(-1,0,.8).normalize(),U=V(0,1,0).cross(NRM).normalize(),UPV=V(0,1,0),SC=3.3;
 const W=[[-.86,.13,-.12,.76],[.86,-.13,.12,-.76],[.13,.86,.76,.12],[-.13,-.86,-.76,-.12]]; // head -> tail, sign units
 const hit=HITS.map(([s])=>s+CON),T2=hit[2],LIGHT=T2+.36,OUT=LIGHT+.62;
 const outline=(w,g=0)=>{const[a,b,c,d]=w;const L=Math.hypot(c-a,d-b),dx=(c-a)/L,dy=(d-b)/L,hd=.145+g,nk=.30;const e=[[-.03-g,-hd],[.05,-hd*.42],[.065,0],[.05,hd*.42],[-.03-g,hd],[nk*.4,hd*.45],[nk,.040+g],[L+g,.022+g],[L+g,-.022-g],[nk,-.040-g],[nk*.4,-hd*.45]];if(g){e.splice(1,3,[-.0-g,0])}return e.map(([p,q])=>[a+dx*p-dy*q,b+dy*p+dx*q])};
 const star=(g=0)=>{const o=[];for(let i=0;i<16;i++){const r=(i%2?.075:(i%4==0?.31:.22))+g,a=Math.PI*i/8;o.push([Math.sin(a)*r,Math.cos(a)*r])}return o};
 const pieces=[];const mk=(pts,k,flat,dark,head)=>{const g=new T.ShapeGeometry(new T.Shape(pts.map(([a,b])=>new T.Vector2(a,b))));const p=g.attributes.position,q=[];for(let i=0;i<p.count;i++){const a=p.getX(i),b=p.getY(i);q.push(Math.hypot(a-head[0],b-head[1])/.99);const w=flat?V(FOE.x+a*4.3,.13,FOE.z-b*4.3):C.clone().addScaledVector(U,a*SC).addScaledVector(UPV,b*SC).addScaledVector(NRM,dark?-.03:0);p.setXYZ(i,w.x,w.y,w.z)}g.setAttribute('q',new T.Float32BufferAttribute(q,1));
  const m=new T.ShaderMaterial({...PRE,uniforms:{k:{value:0},draw:{value:0},white:{value:0},dark:{value:dark?1:0},flat_:{value:flat?1:0}},vertexShader:`attribute float q;varying float v;void main(){v=q;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}`,
   fragmentShader:`uniform float k,draw,white,dark,flat_;varying float v;void main(){if(v>draw)discard;if(dark>.5){float a=.42*min(k,1.);gl_FragColor=vec4(vec3(.06,.035,.015)*a,a);return;}vec3 g=mix(vec3(1.35,.82,.25),vec3(1.5,1.45,1.3),white);vec3 c=g*k;gl_FragColor=vec4(c,min(1.,k)*mix(.9,.35,flat_));}`});
  const o=new T.Mesh(g,m);o.frustumCulled=false;o.renderOrder=flat?3:dark?4.4:4.6;sc.add(o);pieces.push({o,m,k,flat,dark,i:pieces.length})};
 W.forEach((w,i)=>{const k=i<2?0:1;mk(outline(w,.022),k,0,1,w);mk(outline(w),k,0,0,w);mk(outline(w),k,1,0,w)});mk(star(.02),2,0,1,[0,0]);mk(star(),2,0,0,[0,0]);mk(star(),2,1,0,[0,0]);
 // five straight, parallel shafts, a fixed order, uneven gaps; the middle one leads
 const SH=[[-3.1,.34,.30],[-1.55,.55,.55],[.1,1.15,1.],[1.85,.45,.48],[3.0,.28,.26]].map(([u,w,p],i)=>{const g=new T.PlaneGeometry(1,1,1,1);const m=new T.ShaderMaterial({transparent:true,depthWrite:false,side:T.DoubleSide,blending:T.AdditiveBlending,uniforms:{k:{value:0},fr:{value:0},t:{value:0},s:{value:i*3.1}},vertexShader:`varying vec2 u;void main(){u=uv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}`,
  fragmentShader:NOISE+`varying vec2 u;uniform float k,fr,t,s;void main(){float x=abs(u.x*2.-1.);float a=pow(1.-x,1.5)*.55+exp(-x*x*26.)*.75;float y=1.-u.y;if(y>fr)discard;a*=smoothstep(fr,fr-.10,y)*mix(1.,.0,step(1.,fr)*0.);float st=.82+.18*vn(vec2(u.x*9.+s,s));gl_FragColor=vec4(vec3(1.05,.72,.30)*a*st*k,1.);}`});
  const o=new T.Mesh(g,m);o.frustumCulled=false;o.renderOrder=4.8;sc.add(o);return{o,m,u,w,p,i}});
 const lamp=new T.PointLight('#ffd275',0,17,1.2);lamp.position.set(FOE.x-.6,7.0,FOE.z+2.0);sc.add(lamp);
 function draw(t,cam){
  const gone=i=>ss(OUT+.13*i,OUT+.13*i+.16,t); // the lines go out one by one
  const ord={0:0,1:2,2:1,3:3};let idx=0;for(const p of pieces){const a=t-hit[p.k];const wi=Math.floor(p.i/3);const quiet=ss(T2+.06,T2+.30,t);const b=1-gone(wi==4?4.6:ord[wi]);
   if(a<0){p.o.visible=false;continue}p.o.visible=b>.01;p.m.uniforms.draw.value=wi==4?9:cl(a/.07)*1.6;const press=Math.exp(-a*16);let k=(p.k==2?1.15:.95)*(1-.25*quiet*(t<LIGHT?1:0))+.8*press+.75*ss(LIGHT,LIGHT+.05,t)*Math.exp(-(t-LIGHT)*3.);if(p.flat){k=(.10+.10*p.k)*(1-press)+.95*ss(LIGHT+.05,LIGHT+.14,t)}p.m.uniforms.k.value=k*b;p.m.uniforms.white.value=cl(press*1.2+.35*ss(LIGHT,LIGHT+.05,t)*Math.exp(-(t-LIGHT)*4.))}
  const vd=cam.position.clone().sub(C).setY(0).normalize(),sd=V(0,1,0).cross(vd).normalize();let L=0;
  for(const s of SH){const d=t-LIGHT-.05*Math.abs(s.i-2);const k=cl(d/.05)*(1-ss(.55-.07*Math.abs(s.i-2),1.05-.12*Math.abs(s.i-2),d));s.m.uniforms.k.value=.95*s.p*k*(NIGHT?.62:.9);s.m.uniforms.fr.value=cl(d/.11)*1.12;s.m.uniforms.t.value=t;const c=V(FOE.x,0,FOE.z).addScaledVector(sd,s.u).addScaledVector(vd,-.9);const HT=26;s.o.position.set(c.x,HT/2,c.z);s.o.scale.set(s.w*2.1,HT,1);s.o.rotation.y=Math.atan2(vd.x,vd.z);if(s.i==2)L=k}
  lamp.intensity=(NIGHT?26:34)*L+4*Math.max(...hit.map(h=>t>h?Math.exp(-(t-h)*7):0))*(NIGHT?1.4:1);return L}
 return{draw,hit,LIGHT,OUT,C,U,SC,T2}}
