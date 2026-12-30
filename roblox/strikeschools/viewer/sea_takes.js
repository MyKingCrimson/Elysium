// Rough takes of ONE sea hit, made of moving drops instead of painted ribbons (duel.py --take breach|wall|breaker). Not game code: they show
// how water under pressure behaves, so that the owner can pick one; the chosen one is then drawn into flipbooks for the game.
// Every drop has a start, a speed, drag and weight; it is drawn as long as it travels while the shutter is open, mist as soft round puffs.
export function seaTake(T,sc,D,kind,HIT,night){
 let sd=11;const R=()=>{sd=(sd*16807)%2147483647;return sd/2147483647},N=()=>Math.sqrt(-2*Math.log(R()+1e-9))*Math.cos(6.2832*R()),L=(a,b)=>a+(b-a)*R();
 const P=[],V=[],A=[],B=[]; // start, speed; birth, life, size, drag; weight, light on it, mist 0..1, body (how solid)
 const drop=(p,v,o)=>{P.push(...p);V.push(...v);A.push(HIT+o.t,o.life,o.size,o.k??3);B.push(o.g??20,Math.max(0,Math.min(1,o.lit??.85)),o.mist??0,o.a??1)};
 const C=[D.foe.frames[Math.round(HIT*60)][7],3.05,D.foe.frames[Math.round(HIT*60)][9]],away=[0,0,-1];
 // what the blade throws while it comes round: a thin flat fan, torn off its edge
 const rot=(q,v)=>{const[w,x,y,z]=q,t=[2*(y*v[2]-z*v[1]),2*(z*v[0]-x*v[2]),2*(x*v[1]-y*v[0])];return[v[0]+w*t[0]+y*t[2]-z*t[1],v[1]+w*t[1]+z*t[0]-x*t[2],v[2]+w*t[2]+x*t[1]-y*t[0]]};
 const blade=(f,u)=>{const i=Math.max(0,Math.min(D.frames.length-2,Math.floor(f))),k=f-i,g=j=>{const F=D.frames[j].slice(105,112),a=rot(F.slice(3),[0,u,0]);return[F[0]+a[0],F[1]+a[1],F[2]+a[2]]},a=g(i),b=g(i+1);return a.map((v,j)=>v+(b[j]-v)*k)};
 for(let i=0;i<9000;i++){const t=L(-.035,.05),u=.9+4.4*Math.sqrt(R()),f=(HIT+t)*60,a=blade(f,u),b=blade(f-.5,u),v=a.map((x,j)=>(x-b[j])*120),s=Math.hypot(...v);if(s<14||v[2]>.15*s)continue;const m=R()<.25,q=L(.12,.4);drop(a.map(x=>x+N()*.04),v.map(x=>x*q+N()*1.6),{t,life:L(.05,.13),size:m?L(.25,.5):L(.03,.06),k:7,g:12,mist:m?1:0,a:m?.08:.6,lit:L(.35,.85)})}
 const ball=()=>{const z=L(-1,1),a=6.2832*R(),r=Math.sqrt(1-z*z);return[r*Math.cos(a),z,r*Math.sin(a)]};
 if(kind=='breach'){ // a burst main: dead straight, white, through them; it opens like a tap thrown open and is shut as hard
  const run=.24,foe=t=>6.5*(1-Math.exp(-Math.max(0,t)/.16*2.2)),S=[C[0]+.9,C[1]+.1,C[2]+1.9],d=(()=>{const v=C.map((c,j)=>c-S[j]),l=Math.hypot(...v);return v.map(x=>x/l)})(),e1=(()=>{const l=Math.hypot(d[2],d[0]);return[d[2]/l,0,-d[0]/l]})(),e2=[d[1]*e1[2]-d[2]*e1[1],d[2]*e1[0]-d[0]*e1[2],d[0]*e1[1]-d[1]*e1[0]],up=e2[1]<0?-1:1;
  const on=(q,z,x,y)=>[0,1,2].map(j=>q[j]+d[j]*z+e1[j]*x+e2[j]*y*up);
  for(let i=0;i<70000;i++){const t=run*R(),core=R()<.6,s=core?.008:.04,sp=core?L(180,205):L(110,170),x=N()*(core?.13:.2),y=N()*(core?.13:.2),stop=R()<.6;drop(on(S,0,x,y),on([0,0,0],sp,N()*s*sp,N()*s*sp),{t,life:stop?(1.6+foe(t+.03))/sp:L(.12,.24),size:core?L(.05,.12):L(.03,.07),k:.3,g:3,a:.9,lit:.4+1.1*y/.4+.5*R()})}
  for(let i=0;i<22000;i++){const t=run*R(),a=6.2832*R(),w=30*Math.sqrt(R())*(.7+.3*Math.sin(a*7+2*Math.sin(a*3))),z=2+foe(t)+.6;drop(on(S,z,Math.cos(a)*.35,Math.sin(a)*.5),on([0,0,0],L(60,150),Math.cos(a)*w,Math.sin(a)*w),{t:t+.01,life:L(.08,.24),size:R()<.08?L(.3,.6):L(.03,.07),k:4,g:14,mist:R()<.08?1:0,a:.5,lit:.4+.35*Math.sin(a)+.3*R()})} // what tears past them, out behind their back
  for(let i=0;i<8000;i++){const t=run*R(),z=L(0,26)*Math.sqrt(R()),a=6.2832*R(),r=.2+.03*z,w=L(4,11);drop(on(S,z,Math.cos(a)*r,Math.sin(a)*r),on([0,0,0],L(20,60),Math.cos(a)*w,Math.sin(a)*w+1),{t:t+z/180,life:L(.16,.4),size:L(.25,.7),k:6,g:-1,mist:1,a:.045,lit:.5+.35*Math.sin(a)+.2*R()})} // air it tears along
  for(let i=0;i<14000;i++){const t=run*R(),a=6.2832*R(),w=L(14,40);drop(on(S,1.3+foe(t+.02),Math.cos(a)*.6,Math.sin(a)*.8),on([0,0,0],-L(0,7),Math.cos(a)*w,Math.sin(a)*w),{t:t+.02,life:L(.06,.18),size:L(.03,.06),k:8,g:14,a:.5,lit:.45+.3*Math.sin(a)+.25*R()})} // where it meets them it can only go sideways: a flat sheet
 }else if(kind=='wall'){ // a storm wave against a sea wall: one mass, stopped dead, and all of it goes straight up
  for(let i=0;i<30000;i++){const x=4.6*(2*R()-1),e=1-Math.abs(x)/5.2,y=3.6*R()*e+.1,z=C[2]+1.5+.7*R();drop([C[0]+x,y,z],[N()*2,L(0,3),-L(34,40)],{t:-.045+.012*R(),life:.045,size:L(.08,.2),k:0,g:0,a:.95,lit:.02+.6*y/3.6+.25*(1-(z-C[2]-1.5)/.7)*R()})} // the front, on its way
  const jet=x=>.55+.45*Math.sin(x*3.1+2*Math.sin(x*1.3))*Math.sin(x*1.7+1);
  for(let i=0;i<72000;i++){const x=N()*2.1,e=Math.exp(-x*x/9),t=.13*Math.pow(R(),1.4),j=jet(x),up=L(18,84)*e*(.62+.5*j)*(1-1.8*t),big=R()<.1;drop([C[0]+x,L(.4,4.2)*e,C[2]-.4+N()*.22],[x*L(1.5,5),up,-L(-2,9)],{t,life:L(.3,.85),size:big?L(.4,1.1):L(.04,.12),k:big?2.6:1.7,g:46,mist:big?1:0,a:big?.07:.7,lit:.12+.55*R()+.35*j-.12*x*.5})}
  for(let i=0;i<9000;i++){const a=L(-1.25,1.25),w=L(20,60);drop([C[0]+N()*1.5,L(1,4),C[2]-.6],[Math.sin(a)*w,L(4,24),-Math.cos(a)*w],{t:.02*R(),life:L(.15,.4),size:R()<.2?L(.3,.7):L(.03,.08),k:6,g:20,mist:R()<.2?1:0,a:.11,lit:.3+.6*R()})}
 }else{ // the blade carries the sea: one breaker comes round with it, takes them along and is torn off where the cut ends
  const F=D.frames[Math.round(HIT*60)],hx=F[0],hz=F[2]-.6,fa=Math.atan2(C[0]-hx,-(C[2]-hz));
  const T0=-.075,W=.15; // the front comes to them at the hit
  for(let i=0;i<78000;i++){const q=R(),t=T0+W*q,front=fa-1.15+2.5*Math.pow(q,.85),lag=Math.pow(R(),1.7),th=front-.15*lag,r=2.2+4.6*Math.pow(R(),.75),swell=Math.sin(Math.PI*Math.min(1,.25+.8*q)),h=(.35+1.15*(r-2.2)/4.6)*swell;
   const face=1-lag,hh=(.5+2.1*face*face)*(.35+.65*(r-2.2)/4.6)*swell,k=R(),y=2.1+hh*(1.5*k-.45),lip=k>.8&&face>.7,dir=[Math.cos(th),0,Math.sin(th)],out=[Math.sin(th),0,-Math.cos(th)],w=L(62,92)*(.45+.55*(r-2)/4.8)*(lip?1.25:1),o=L(4,15),big=R()<.06;const v=[dir[0]*w+out[0]*o,(lip?L(8,20):L(-2,7))*(.5+q*.6),dir[2]*w+out[2]*o];if(v[2]>w*.55)continue;
   drop([hx+out[0]*r,y,hz+out[2]*r],v,{t,life:L(.08,.24),size:big?L(.3,.7):L(.03,.1),k:big?6:3.6,g:10,mist:big?1:0,a:big?.07:.8,lit:(lip?.75:.02+.5*k*k+.25*lag)+.25*R()})}
 }
 const g=new T.InstancedBufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute([-1,-1,0,1,-1,0,1,1,0,-1,1,0],3));g.setIndex([0,1,2,0,2,3]);
 const n=A.length/4;g.instanceCount=n;for(const[k,a,s]of[['p0',P,3],['v0',V,3],['aa',A,4],['bb',B,4]])g.setAttribute(k,new T.InstancedBufferAttribute(new Float32Array(a),s));
 const c=(h)=>new T.Color(h).multiplyScalar(night?.42:1);
 const m=new T.ShaderMaterial({transparent:true,depthWrite:false,uniforms:{t:{value:0},lo:{value:c('#25566e')},mid:{value:c('#9fc2cf')},hi:{value:c('#f7fbfb')}},
  vertexShader:`attribute vec3 p0,v0;attribute vec4 aa,bb;uniform float t;varying vec2 u;varying float al,li,mi;
  vec3 at(float a){float k=aa.w;float s=k<.01?a:(1.-exp(-k*a))/k;vec3 p=p0+v0*s;p.y-=.5*bb.x*a*a/(1.+k*a*.5);vec3 w=p*.9+vec3(0.,t*2.,0.);p+=min(a*2.2,.6)*bb.z*vec3(sin(w.y*2.+w.z),sin(w.z*2.3+w.x)*.6,sin(w.x*2.1+w.y));return p;}
  void main(){float a=t-aa.x;float q=a/aa.y;if(a<0.||q>1.){gl_Position=vec4(2.,2.,2.,1.);return;}
   vec4 A=modelViewMatrix*vec4(at(a),1.),B=modelViewMatrix*vec4(at(max(0.,a-.013)),1.);vec2 d=A.xy-B.xy;float l=length(d);vec2 x=l>1e-4?d/l:vec2(1.,0.),y=vec2(-x.y,x.x);
   float s=aa.z*(1.+bb.z*1.6*sqrt(q))*(bb.z>.5?1.:1.-.55*q);float h=max(s,s*.6+l*.5*(1.-bb.z*.6));vec4 c=vec4((A.xyz+B.xyz)*.5,1.);c.xy+=x*position.x*h+y*position.y*s;u=position.xy;li=bb.y;mi=bb.z;
   float px=s*620./-A.z;al=bb.w*(1.-pow(q,bb.z>.5?1.2:4.))*min(1.,px/1.2)*(bb.z>.5?min(1.,a/.03):1.)*smoothstep(4.,11.,-A.z);gl_Position=projectionMatrix*c;}`,
  fragmentShader:`varying vec2 u;varying float al,li,mi;uniform vec3 lo,mid,hi;void main(){float r=dot(u,u);if(r>1.)discard;float a=al*(mi>.5?pow(1.-r,1.6):smoothstep(1.,.35,r));vec3 c=li<.5?mix(lo,mid,li*2.):mix(mid,hi,li*2.-1.);gl_FragColor=vec4(c,a);
#include <colorspace_fragment>
}`});
 const o=new T.Mesh(g,m);o.frustumCulled=false;o.renderOrder=12;sc.add(o);return t=>{m.uniforms.t.value=t};
}
