// Sea strike: one real body of water (position-based fluid) on the sword's leash. It is strung along the path the blade has travelled, so it
// always arrives late, gains water with every hit, and when the sword stops it cannot: it rolls on over the victim and breaks on the ground.
// In Roblox: skinned water meshes swapped along the arc, like the blood strike; this simulation is where their shapes come from.
import * as T from 'three';
import {edgeTable,triTable} from 'three/addons/objects/MarchingCubes.js';
const cl=(x,a=0,b=1)=>Math.min(b,Math.max(a,x)),ss=(a,b,x)=>{x=cl((x-a)/(b-a));return x*x*(3-2*x)};
export function makeSea({sc,cam,V,R,RR,HITS,SD,CON,blade,FOE,NIGHT,NOISE,DT,parts}){
 const MAX=1750,ADD=[330,290,640],H=.60,SPC=.335,H2=H*H;
 const px=new Float32Array(MAX*3),x=new Float32Array(MAX*3),v=new Float32Array(MAX*3),lam=new Float32Array(MAX),dp=new Float32Array(MAX*3),foam=new Float32Array(MAX),size=new Float32Array(MAX).fill(1),nn=new Float32Array(MAX);
 const S=[],free=new Uint8Array(MAX),land=new Float32Array(MAX).fill(-1);let N=0,born=[0,0,0];
 for(let i=0;i<MAX;i++)S.push({s:R(),a:R()*6.283,r:Math.sqrt(R()),w:RR(-1,1),d:RR(-1,1)});
 // ---- the leash: tip positions by travelled length, then (after the last hit) an arc of its own over the victim
 const TR=HITS[2][0]+.045,samp=[];{let L=0,p=null;for(let i=0;i<=TR*240;i++){const t=i/240,b=blade(t);const q=b.hand.clone().lerp(b.tip,.93);q.y=Math.max(1.05,q.y);if(p)L+=q.distanceTo(p);samp.push({L,p:q});p=q}}
 const L0=samp[samp.length-1].L,p0=samp[samp.length-1].p;const tailP=[];for(let i=0;i<=7;i++){const b=blade(TR+(HITS[2][0]+SD*.92-TR)*i/7);const q=b.hand.clone().lerp(b.tip,.93);q.y=Math.max(1.05,q.y);tailP.push(q)}const REL=HITS[2][0]+.17;const over=new T.CatmullRomCurve3(tailP);const OL=over.getLength();
 const headL=t=>t<TR?samp[Math.max(0,Math.min(samp.length-1,Math.round(t*240)))].L:L0+Math.min(OL,(t-TR)*60);
 const at=(L,o)=>{if(L>L0)return over.getPointAt(cl((L-L0)/OL),o);let a=0,b=samp.length-1;while(b-a>1){const m=(a+b)>>1;if(samp[m].L<=L)a=m;else b=m}const f=cl((L-samp[a].L)/Math.max(1e-5,samp[b].L-samp[a].L));return o.copy(samp[a].p).lerp(samp[b].p,f)};
 // cross-section of the wave: x forward, y up; z returns the way its thickness points
 const PR=[[-3.4,.15],[-1.7,.7],[-.5,2.0],[.05,3.7],[.75,5.1],[1.9,5.75],[2.9,5.3],[3.45,4.3],[3.3,3.4]];const prof=(s,c,o)=>{const u=cl(s)*(PR.length-1),a=Math.min(PR.length-2,Math.floor(u)),f=u-a,p=PR[a],q=PR[a+1];const y=p[1]+(q[1]-p[1])*f,xx=p[0]+(q[0]-p[0])*f;const k=1-c;const lift=s>.6?(s-.6)*k*5.5:0;return o.set(xx-(s>.55?(s-.55)*k*3.2:0),y+lift,1)};
 // ---- neighbours
 const hash=new Map(),nb=Array.from({length:MAX},()=>[]);const key=(a,b,c)=>(a+512)*1048576+(b+512)*1024+(c+512);
 const poly=315/(64*Math.PI*Math.pow(H,9)),spik=-45/(Math.PI*Math.pow(H,6));let RHO=0;{for(let a=-2;a<=2;a++)for(let b=-2;b<=2;b++)for(let c=-2;c<=2;c++){const r2=(a*a+b*b+c*c)*SPC*SPC;if(r2<H2)RHO+=poly*Math.pow(H2-r2,3)}}
 function neighbours(){hash.clear();for(let i=0;i<N;i++){const k=key(Math.floor(px[i*3]/H),Math.floor(px[i*3+1]/H),Math.floor(px[i*3+2]/H));let L=hash.get(k);if(!L)hash.set(k,L=[]);L.push(i)}
  for(let i=0;i<N;i++){const l=nb[i];l.length=0;const a=Math.floor(px[i*3]/H),b=Math.floor(px[i*3+1]/H),c=Math.floor(px[i*3+2]/H);for(let da=-1;da<=1;da++)for(let db=-1;db<=1;db++)for(let dc=-1;dc<=1;dc++){const L=hash.get(key(a+da,b+db,c+dc));if(L)for(const j of L){if(j===i)continue;const dx=px[i*3]-px[j*3],dy=px[i*3+1]-px[j*3+1],dz=px[i*3+2]-px[j*3+2];if(dx*dx+dy*dy+dz*dz<H2&&l.length<48)l.push(j)}}}}
 const BOD=[[FOE.x,FOE.z,1.2,5.2],[0,0,1.5,5.5]];
 function collide(i){const k=i*3;if(px[k+1]<.12)px[k+1]=.12+.0*R();for(const[bx,bz,r,h]of BOD){const dx=px[k]-bx,dz=px[k+2]-bz,d=Math.hypot(dx,dz);if(d<r&&px[k+1]<h){if(h-px[k+1]<.5)px[k+1]=h;else{const f=(r-d)/(d+1e-4)*.35;px[k]+=dx*f;px[k+2]+=dz*f}}}}
 const g=V(0,0,0),g2=V(0,0,0),tg=V(0,0,0);let crash=-1;
 function step(t){
  // every hit pulls more water out of the air along the blade
  HITS.forEach(([s],k)=>{const u=cl((t-s+.01)/(SD+.03));const want=Math.floor(ADD[k]*u);while(born[k]<want&&N<MAX){const q=at(headL(t)-R()*(headL(t)-headL(t-DT)),V(0,0,0));const i=N++,j=i*3;born[k]++;x[j]=q.x+RR(-.25,.25);x[j+1]=Math.max(.3,q.y+RR(-.25,.25));x[j+2]=q.z+RR(-.25,.25);v[j]=v[j+1]=v[j+2]=0}});
  if(!N)return;const HL=headL(t),BL=[10.,13.,15.][t<HITS[1][0]?0:t<HITS[2][0]?1:2]*(.5+.5*cl(N/340)),RAD=.33+.00026*N;
  // after the last hit the whole body gathers into one breaking wave: a sheet with a hollow front and a curling lip, rolling over the victim
  const tau=t-REL,X0=1.6+13.6*Math.max(0,tau)-1.5*Math.exp(-6*Math.max(0,tau)),rise=ss(0,.26,tau),curl=ss(.18,.50,tau);
  for(let i=0;i<N;i++){const k=i*3,q=S[i];
   if(!free[i]&&tau>0){const w=q.w,edge=1-.42*w*w,sN=q.s;prof(sN,curl,g);const hh=edge*(.35+.65*rise);const th=(.62-.38*sN)*q.d;tg.set(X0+g.x*(.75+.25*edge)-1.5*w*w+g.z*th,Math.max(.25,g.y*hh+th*.35),.35+w*(1.7+1.1*rise));
    foam[i]=Math.max(foam[i],.62*ss(.62,.98,sN)*rise);const K=300,C=26,vx=13.6;v[k]+=(K*(tg.x-x[k])-C*(v[k]-vx))*DT;v[k+1]+=(K*(tg.y-x[k+1])-C*v[k+1])*DT;v[k+2]+=(K*(tg.z-x[k+2])-C*v[k+2])*DT;
    if(tau>.44){free[i]=1;v[k]=7.5+8.*sN;v[k+1]=v[k+1]*.4-5*ss(.75,1,sN);v[k+2]=w*1.2}}
   else if(!free[i]){const L=HL-q.s*BL;at(L,g);at(L-.25,g2);tg.copy(g).sub(g2);if(tg.lengthSq()<1e-8)tg.set(0,1,0);tg.normalize();const e1=Math.abs(tg.z)<.9?V(0,0,1):V(1,0,0);const n1=e1.cross(tg).normalize(),n2=tg.clone().cross(n1);
    const thick=RAD*(.35+1.15*Math.sin(Math.PI*Math.pow(cl(q.s*.92+.05),.7)));const an=q.a+t*3.4;const w=1+.22*Math.sin(q.s*9-t*11);g.addScaledVector(n1,Math.cos(an)*q.r*thick*1.45*w).addScaledVector(n2,Math.sin(an)*q.r*thick*.5*w);g.y-=.35*Math.sin(q.s*3);
    const K=250,C=23;v[k]+=(K*(g.x-x[k])-C*v[k])*DT;v[k+1]+=(K*(Math.max(.5,g.y)-x[k+1])-C*v[k+1])*DT;v[k+2]+=(K*(g.z-x[k+2])-C*v[k+2])*DT;const sp=Math.hypot(v[k],v[k+1],v[k+2]);if(sp>60){const f=60/sp;v[k]*=f;v[k+1]*=f;v[k+2]*=f}
    }
   else v[k+1]-=40*DT;
   px[k]=x[k]+v[k]*DT;px[k+1]=x[k+1]+v[k+1]*DT;px[k+2]=x[k+2]+v[k+2]*DT;collide(i)}
  neighbours();
  for(let it=0;it<2;it++){
   for(let i=0;i<N;i++){let rho=poly*H2*H2*H2,gx=0,gy=0,gz=0,s2=0;const a=i*3;for(const j of nb[i]){const b=j*3,dx=px[a]-px[b],dy=px[a+1]-px[b+1],dz=px[a+2]-px[b+2],r2=dx*dx+dy*dy+dz*dz;if(r2>=H2)continue;const q=H2-r2;rho+=poly*q*q*q;const r=Math.sqrt(r2)+1e-6,f=spik*(H-r)*(H-r)/r/RHO;gx+=f*dx;gy+=f*dy;gz+=f*dz;s2+=f*f*r2}
    const C=rho/RHO-1;lam[i]=-Math.max(C,-.05)/(s2+gx*gx+gy*gy+gz*gz+60)}
   for(let i=0;i<N;i++){let a=i*3,X=0,Y=0,Z=0;for(const j of nb[i]){const b=j*3,dx=px[a]-px[b],dy=px[a+1]-px[b+1],dz=px[a+2]-px[b+2],r=Math.sqrt(dx*dx+dy*dy+dz*dz)+1e-6;if(r>=H)continue;const f=spik*(H-r)*(H-r)/r/RHO*(lam[i]+lam[j]);X+=f*dx;Y+=f*dy;Z+=f*dz}const m=Math.hypot(X,Y,Z),c=m>.08?.08/m:1;dp[a]=X*c;dp[a+1]=Y*c;dp[a+2]=Z*c}
   for(let i=0;i<N;i++){const a=i*3;px[a]+=dp[a];px[a+1]+=dp[a+1];px[a+2]+=dp[a+2];collide(i)}}
  for(let i=0;i<N;i++){const a=i*3;let nv=[(px[a]-x[a])/DT,(px[a+1]-x[a+1])/DT,(px[a+2]-x[a+2])/DT];const da=Math.hypot(nv[0]-v[a],nv[1]-v[a+1],nv[2]-v[a+2]);
   // water keeps to its neighbours (thickness of the liquid)
   let ax=0,ay=0,az=0,n=nb[i].length;if(free[i]&&land[i]<0&&n&&n<26){let mx=0,my=0,mz=0;for(const j of nb[i]){mx+=px[j*3];my+=px[j*3+1];mz+=px[j*3+2]}const T_=45*DT;nv[0]+=(mx/n-px[a])*T_;nv[1]+=(my/n-px[a+1])*T_;nv[2]+=(mz/n-px[a+2])*T_}nn[i]+=(n-nn[i])*.2;for(const j of nb[i]){const b=j*3;ax+=v[b];ay+=v[b+1];az+=v[b+2]}if(n){const c=free[i]?(land[i]<0?.10:.05):.10;nv[0]+=(ax/n-nv[0])*c;nv[1]+=(ay/n-nv[1])*c;nv[2]+=(az/n-nv[2])*c}
   const sp=Math.hypot(...nv);foam[i]+=((da>16?.35:0)+(sp>16&&n<20?.30:0)+(n<8&&!free[i]?.35:0)+(free[i]&&x[a+1]>5.2&&n<24?.18:0))*DT*7;foam[i]=cl(foam[i]*(1-3.2*DT),0,1);
   if(free[i]&&px[a+1]<.4){if(land[i]<0){land[i]=t;foam[i]=.6;if(crash<0)crash=t;if(R()<.13)parts().push({k:'drop',p:V(px[a],.35,px[a+2]),v:V(RR(2,11),RR(4,12.5),RR(-5.5,5.5)),life:RR(.45,.85),age:0,s:R(),sz:RR(.03,.085)});if(R()<.075)parts().push({k:'mist',p:V(px[a],.5,px[a+2]),v:V(RR(2,8),RR(1,4),RR(-3,3)),life:RR(.5,.95),age:0,s:R(),sz:RR(.6,1.1)});if(R()<.05)parts().push({k:'lace',p:V(px[a]+RR(0,1),.10,px[a+2]),v:V(RR(2,6),0,RR(-2.4,2.4)),life:RR(1.0,1.6),age:0,s:R(),sz:RR(.7,1.2)})}
    nv[0]*=1-1.7*DT;nv[2]*=1-1.7*DT}
   if(land[i]>0)size[i]=1-ss(.35+.5*S[i].s,.95+.7*S[i].s,t-land[i]);
   v[a]=nv[0];v[a+1]=nv[1];v[a+2]=nv[2];x[a]=px[a];x[a+1]=px[a+1];x[a+2]=px[a+2]}
  // spray torn off the outside while the blade whips it round
  if(R()<DT*110){const i=Math.floor(R()*N),a=i*3;const sp=Math.hypot(v[a],v[a+1],v[a+2]);if(sp>14&&nn[i]<16)parts().push({k:'drop',p:V(x[a],x[a+1],x[a+2]),v:V(v[a]*.6+RR(-2,2),v[a+1]*.6+RR(0,3),v[a+2]*.6+RR(-2,2)),life:RR(.35,.7),age:0,s:R(),sz:RR(.025,.06)})}
 }
 // ---- skin: marching cubes over a sparse grid, normals from the field
 const CS=.16,MX=124,MY=74,MZ=60,f=new Float32Array(MX*MY*MZ),fo=new Float32Array(MX*MY*MZ);const geo=new T.BufferGeometry(),CAP=120000;for(const[k,s]of[['position',3],['normal',3],['fm',1]])geo.setAttribute(k,new T.BufferAttribute(new Float32Array(CAP*s),s));
 const mat=new T.ShaderMaterial({transparent:true,uniforms:{t:{value:0},night:{value:NIGHT?1:0},shade:{value:0}},vertexShader:`attribute float fm;varying vec3 n,p;varying float m;void main(){n=normal;p=position;m=fm;gl_Position=projectionMatrix*viewMatrix*vec4(position,1.);}`,
  fragmentShader:NOISE+`varying vec3 n,p;varying float m;uniform float t,night;void main(){vec3 N=normalize(n),E=normalize(cameraPosition-p);if(dot(N,E)<0.)N=-N;vec3 pq=p*2.6+vec3(-t*2.2,t*1.1,t*.7);vec3 rp=vec3(vn(pq.xy+3.),vn(pq.yz+9.),vn(pq.zx+5.))-.5+.5*(vec3(vn(pq.xy*2.7),vn(pq.yz*2.7),vn(pq.zx*2.7))-.5);N=normalize(N+rp*.62);vec3 L=normalize(vec3(-17.,11.,7.));vec3 R=reflect(-E,N);
   float fr=.03+.97*pow(1.-max(dot(N,E),0.),4.);float nl=dot(N,L)*.5+.5;
   vec3 deep=vec3(.003,.024,.055),body=vec3(.012,.115,.18),lit=vec3(.07,.40,.43);
   vec3 c=mix(deep,body,smoothstep(.1,.75,nl));c=mix(c,lit,pow(max(dot(E,-L)*.5+.5,0.),2.)*.35+smoothstep(.72,1.,nl)*.45); // light coming through thin water
   vec3 sky=mix(vec3(.13,.15,.08),vec3(.42,.35,.42),smoothstep(-.25,.25,R.y));c=mix(c,sky*1.15,fr*.85);
   float s=pow(max(dot(R,L),0.),90.)*2.6+pow(max(dot(R,normalize(vec3(.2,1.,.4))),0.),30.)*.25;c+=vec3(1.,.93,.82)*s;
   vec2 q=vec2(p.x*1.7+p.z*1.1,p.y*1.7-p.z*.7);float w=fbm(q*1.5+vec2(-t*1.2,t*.6));float lace=smoothstep(.0,.16,m*1.15-abs(w-.5)*3.6-.10)*smoothstep(.12,.5,m);
   vec3 fc=vec3(.80,.88,.89)*(.55+.55*nl);c=mix(c,fc,lace*.92);c*=mix(1.,.19,night);c+=night*vec3(.05,.08,.12)*(fr+s*.4);gl_FragColor=vec4(c,mix(.80,.96,max(lace,fr)));}`});
 const mesh=new T.Mesh(geo,mat);mesh.frustumCulled=false;mesh.renderOrder=4;mesh.castShadow=true;sc.add(mesh);
 const EV=[[0,1],[1,2],[3,2],[0,3],[4,5],[5,6],[7,6],[4,7],[0,4],[1,5],[2,6],[3,7]],CO=[[0,0,0],[1,0,0],[1,1,0],[0,1,0],[0,0,1],[1,0,1],[1,1,1],[0,1,1]],CI=CO.map(([a,b,c])=>a+b*MX+c*MX*MY);
 function build(t){mat.uniforms.t.value=t;if(!N){geo.setDrawRange(0,0);return 0}f.fill(0);fo.fill(0);let lo=[1e9,1e9,1e9],n=0;for(let i=0;i<N;i++)if(size[i]>.02)for(let c=0;c<3;c++)lo[c]=Math.min(lo[c],x[i*3+c]);if(lo[0]>1e8){geo.setDrawRange(0,0);return 0}lo=lo.map(q=>Math.floor((q-.9)/CS)*CS);lo[0]=Math.max(lo[0],-7);
  const act=new Set();for(let i=0;i<N;i++){if(size[i]<.02)continue;const a=i*3;let X=x[a],Y=x[a+1],Z=x[a+2];const l=nb[i];if(l&&l.length>5){let mx=0,my=0,mz=0;for(const j of l){mx+=x[j*3];my+=x[j*3+1];mz+=x[j*3+2]}const q=.38;X+=(mx/l.length-X)*q;Y+=(my/l.length-Y)*q;Z+=(mz/l.length-Z)*q}
   const lone=cl((nn[i]-1)/11),RR0=(.13+.39*lone)*Math.pow(size[i],.45);const sp=Math.hypot(v[a],v[a+1],v[a+2])+1e-5,st=Math.min(.75,sp*.028),ux=v[a]/sp,uy=v[a+1]/sp,uz=v[a+2]/sp,RM=RR0*(1+st);
   const x0=Math.max(1,Math.ceil((X-RM-lo[0])/CS)),x1=Math.min(MX-3,Math.floor((X+RM-lo[0])/CS)),y0=Math.max(1,Math.ceil((Y-RM-lo[1])/CS)),y1=Math.min(MY-3,Math.floor((Y+RM-lo[1])/CS)),z0=Math.max(1,Math.ceil((Z-RM-lo[2])/CS)),z1=Math.min(MZ-3,Math.floor((Z+RM-lo[2])/CS));
   for(let c=z0;c<=z1;c++)for(let b=y0;b<=y1;b++)for(let d=x0;d<=x1;d++){const dx=lo[0]+d*CS-X,dy=lo[1]+b*CS-Y,dz=lo[2]+c*CS-Z;const al=dx*ux+dy*uy+dz*uz;const r2=(dx*dx+dy*dy+dz*dz-al*al)*(1+st*.5)+al*al/((1+st)*(1+st));const q=1-r2/(RR0*RR0);if(q<=0)continue;const w=q*q,id=d+b*MX+c*MX*MY;f[id]+=w;fo[id]+=w*foam[i]}}
  const P=geo.attributes.position.array,Nn=geo.attributes.normal.array,F=geo.attributes.fm.array,ISO=.42;const YS=MX,ZS=MX*MY;
  for(let c=1;c<MZ-2;c++)for(let b=1;b<MY-2;b++)for(let d=1;d<MX-2;d++){const id=d+b*YS+c*ZS;let cube=0;for(let q=0;q<8;q++)if(f[id+CI[q]]<ISO)cube|=1<<q;if(cube===0||cube===255)continue;const E=edgeTable[cube];if(!E)continue;const vt=[];
   for(let e=0;e<12;e++)if(E&(1<<e)){const[a0,a1]=EV[e],i0=id+CI[a0],i1=id+CI[a1],m=cl((ISO-f[i0])/((f[i1]-f[i0])||1e-6));const o=[];for(let q=0;q<3;q++)o.push(lo[q]+([d,b,c][q]+CO[a0][q]+(CO[a1][q]-CO[a0][q])*m)*CS);const G=(ii,s)=>f[ii-s]-f[ii+s];for(const s of[1,YS,ZS])o.push(G(i0,s)*(1-m)+G(i1,s)*m);o.push((fo[i0]*(1-m)+fo[i1]*m)/ISO);vt[e]=o}
   for(let q=cube*16;triTable[q]!==-1;q++){if(n>=CAP)break;const o=vt[triTable[q]];const l=Math.hypot(o[3],o[4],o[5])||1;P[n*3]=o[0];P[n*3+1]=o[1];P[n*3+2]=o[2];Nn[n*3]=o[3]/l;Nn[n*3+1]=o[4]/l;Nn[n*3+2]=o[5]/l;F[n]=o[6];n++}}
  geo.setDrawRange(0,n);for(const k in geo.attributes)geo.attributes[k].needsUpdate=true;return n}
 return{step,build,crashAt:()=>crash,info:()=>({N,free:free.reduce((a,b)=>a+b,0)})}}
