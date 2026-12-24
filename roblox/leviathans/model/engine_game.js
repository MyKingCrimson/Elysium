// Leviathan viewer: sky, sea, mist, skinned painted bodies. One raster pipeline for stills and film.
import * as T from '/node_modules/three/build/three.module.js';
export const V=(x=0,y=0,z=0)=>new T.Vector3(x,y,z);
export const lerp=(a,b,t)=>a+(b-a)*t, clamp=(x,a=0,b=1)=>Math.min(b,Math.max(a,x)), sm=(a,b,x)=>{x=clamp((x-a)/(b-a));return x*x*(3-2*x)};
const NOISE=`
float h1(vec2 p){p=fract(p*vec2(123.34,456.21));p+=dot(p,p+45.32);return fract(p.x*p.y);}
float n2(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h1(i),h1(i+vec2(1,0)),f.x),mix(h1(i+vec2(0,1)),h1(i+vec2(1,1)),f.x),f.y);}
float fbm(vec2 p){float s=0.,a=.5;for(int i=0;i<5;i++){s+=a*n2(p);p=mat2(1.6,1.2,-1.2,1.6)*p+3.1;a*=.5;}return s;}
`;
const COMMON=NOISE+`
uniform vec3 uSunDir,uSunCol,uZen,uHor,uGlow,uDeep,uShal,uCam,uSun2; uniform float uTime,uFogD,uFogN,uMistH,uMistD,uCloud,uGlowP,uSunSize,uFlash,uSunLow;
uniform vec4 uDis[8]; uniform vec4 uDis2[8]; uniform vec4 uWaves[6]; uniform float uChop,uHush;uniform vec2 uHushP;uniform float uHushR;
vec3 skyBase(vec3 d){float y=max(d.y,0.);vec3 c=mix(uHor,uZen,pow(smoothstep(0.,.75,y),.62));float s=max(dot(d,uSunDir),0.);c+=uGlow*(pow(s,uGlowP)*.75+pow(s,uGlowP*7.)*.7)*uSunLow;return c;}
vec3 sky(vec3 d){vec3 c=skyBase(d);float s=max(dot(d,uSunDir),0.);
 if(uCloud>0.&&d.y>-.02){vec2 q=d.xz/(max(d.y,0.)+.16);float n=fbm(q*1.15+uTime*.004+fbm(q*2.1)*1.1);float m=smoothstep(.36,.60,n)*uCloud*smoothstep(-.02,.14,d.y);float li=smoothstep(.45,.9,fbm(q*1.15+uSunDir.xz*.35+fbm(q*2.1)*1.1));vec3 lit=mix(uHor*1.06+uGlow*.55*pow(s,4.),mix(uZen,uHor,.12)*.62,li);c=mix(c,lit,m*.80);}
 float ds=acos(clamp(dot(d,uSunDir),-1.,1.));c+=uSunCol*smoothstep(uSunSize,uSunSize*.86,ds)*2.2+vec3(1.,.42,.22)*smoothstep(uSunSize*1.18,uSunSize*.95,ds)*.5*uSunLow;
 float d2=acos(clamp(dot(d,uSun2),-1.,1.));c+=vec3(.55,.75,1.)*(smoothstep(uSunSize*.42,uSunSize*.34,d2)*1.2+pow(max(dot(d,uSun2),0.),900.)*.35)*uSunLow;
 return c+uFlash*vec3(.55,.55,.75)*(.35+.65*fbm(d.xz/(abs(d.y)+.2)*2.));}
vec3 fogIt(vec3 c,vec3 p){vec3 v=p-uCam;float D=length(v);vec3 d=v/D;float f=1.-exp(-pow(max(D-uFogN,0.)/uFogD,1.25));
 float hy=max(p.y,0.);float ml=exp(-hy/uMistH)*uMistD*(1.-exp(-max(D-uFogN*1.2,0.)/uFogD*2.2));ml*=.65+.7*n2(p.xz*.006+uTime*.02);
 f=1.-(1.-f)*(1.-clamp(ml,0.,.92));vec3 fd=normalize(vec3(d.x,max(d.y,.015),d.z));vec3 fc=skyBase(fd)+uFlash*vec3(.3,.3,.42);return mix(c,fc,f);}
float wave(vec2 p){float h=0.;for(int i=0;i<6;i++){vec4 w=uWaves[i];float a=dot(p,w.xy)-uTime*w.w;float s=sin(a+.35*sin(a*.5+float(i)));h+=w.z*(pow(s*.5+.5,1.5)*2.-.85);}
 float hu=uHush*(1.-smoothstep(uHushR*.75,uHushR*1.25,length(p-uHushP)));h*=1.-.97*hu;
 for(int i=0;i<8;i++){vec4 a=uDis[i],b=uDis2[i];if(a.w==0.)continue;vec2 q=p-a.xy;float r=length(q);
  if(b.x<.5){float cs=b.z,sn=b.w;vec2 l=vec2(q.x*cs+q.y*sn,-q.x*sn+q.y*cs);h+=a.w*exp(-dot(l*vec2(1./a.z,1./(a.z*b.y)),l*vec2(1./a.z,1./(a.z*b.y))));}
  else if(b.x<1.5){float e=(r-a.z)/b.y;h+=a.w*exp(-e*e);}
  else {h-=a.w*exp(-r*r/(a.z*a.z))-a.w*.25*exp(-pow((r-a.z*1.6)/(a.z*.5),2.));}}
 return h;}
`;
export const OV=`
in vec4 aCol;in vec4 aJ;in vec4 aW;in vec3 aUV;out vec3 vUV;uniform sampler2D uBones;uniform mat4 uObj;out vec3 vP;out vec3 vN;out vec4 vC;out vec3 vR;
mat4 bm(float i){int k=int(i+.5);return mat4(texelFetch(uBones,ivec2(0,k),0),texelFetch(uBones,ivec2(1,k),0),texelFetch(uBones,ivec2(2,k),0),texelFetch(uBones,ivec2(3,k),0));}
void main(){mat4 m=bm(aJ.x)*aW.x+bm(aJ.y)*aW.y+bm(aJ.z)*aW.z+bm(aJ.w)*aW.w;vec4 p=uObj*m*vec4(position,1.);vP=p.xyz;vR=position;vN=mat3(uObj)*mat3(m)*normal;vC=aCol;vUV=aUV;gl_Position=projectionMatrix*viewMatrix*p;}`;
const OF=COMMON+`
in vec3 vP;in vec3 vN;in vec4 vC;in vec3 vR;in vec3 vUV;out vec4 o;uniform float uHas;uniform sampler2D uTc,uTn,uTc2,uTn2;uniform float uCharge,uLive,uKey,uDark,uDet;uniform vec4 uWk;
float h3(vec3 p){p=fract(p*vec3(.1031,.1030,.0973));p+=dot(p,p.yxz+33.33);return fract((p.x+p.y)*p.z);}
float v3(vec3 p){p=mat3(.36,.48,-.8,-.8,.6,0.,.48,.64,.6)*p;vec3 i=floor(p),f=fract(p);f=f*f*f*(f*(f*6.-15.)+10.);return mix(mix(mix(h3(i),h3(i+vec3(1,0,0)),f.x),mix(h3(i+vec3(0,1,0)),h3(i+vec3(1,1,0)),f.x),f.y),mix(mix(h3(i+vec3(0,0,1)),h3(i+vec3(1,0,1)),f.x),mix(h3(i+vec3(0,1,1)),h3(i+vec3(1,1,1)),f.x),f.y),f.z);}
// hide: creases, pores and brush grain, in rest space so it stays on the moving body
float hide(vec3 p,float D){float a=1.-smoothstep(500.,1500.,D),b=1.-smoothstep(120.,420.,D),c=1.-smoothstep(40.,160.,D);float w=v3(p*.11)*2.;float r1=1.-abs(v3(p*vec3(.30,.30,.17)+w)*2.-1.),r2=1.-abs(v3(p*vec3(.95,.95,.6)+w*2.)*2.-1.);return a*(-pow(r1,7.)*.6+(v3(p*.2)*.6+v3(p*.47)*.4)*.8)+b*(-pow(r2,4.)*.40+v3(p*1.3)*.22)+c*v3(p*4.)*.12;}uniform vec3 uGlowCol;uniform sampler2D uSh;uniform float uMir;uniform mat4 uShM;uniform float uShOn;uniform vec4 uLamp[6];uniform vec4 uLampC[6];
float shadow(vec3 p,vec3 n){if(uShOn<.5)return 1.;vec4 q=uShM*vec4(p+n*1.5,1.);vec3 s=q.xyz*.5+.5;if(s.x<0.||s.y<0.||s.x>1.||s.y>1.||s.z>1.)return 1.;float r=0.;for(int i=-1;i<2;i++)for(int j=-1;j<2;j++)r+=step(s.z-.0022,texture(uSh,s.xy+vec2(i,j)*.0009).r);return r/9.;}
void main(){vec3 n=normalize(vN);vec3 v=normalize(uCam-vP);float nv0=dot(n,v);if(nv0<0.)n=normalize(n-v*nv0*1.02);vec3 c=pow(vC.rgb,vec3(2.2));if(uHas>.5){bool B2=vUV.z>.5;vec2 q=vUV.xy;c=pow((B2?texture(uTc2,q):texture(uTc,q)).rgb,vec3(2.2));vec3 tn=(B2?texture(uTn2,q):texture(uTn,q)).rgb*2.-1.;vec3 px=dFdx(vP),py=dFdy(vP);vec2 ux=dFdx(q),uy=dFdy(q);vec3 a1=cross(py,n),a2=cross(n,px);vec3 t_=a1*ux.x+a2*uy.x,b_=a1*ux.y+a2*uy.y;float k=inversesqrt(max(max(dot(t_,t_),dot(b_,b_)),1e-12));n=normalize(t_*k*tn.x+b_*k*tn.y+n*max(tn.z,.05));}if(uDet>0.){float DD=length(vP-uCam);float hh=hide(vR,DD);vec3 sx=dFdx(vP),sy=dFdy(vP);vec3 r1=cross(sy,n),r2=cross(n,sx);float dt=dot(sx,r1);vec3 gr=sign(dt)*(dFdx(hh)*r1+dFdy(hh)*r2);n=normalize(abs(dt)*n-clamp(gr*.55*uDet,-abs(dt)*.55,abs(dt)*.55));c*=clamp(1.+.42*uDet*(hh-.12),.5,1.35);}
 float wl=uLive>.5?wave(vP.xz):-1e4;if(uMir>.5&&vP.y<wl-1.)discard;float wet=1.-smoothstep(wl+2.,wl+15.+8.*n2(vR.xz*.08),vP.y);c*=mix(1.,.55,wet*uLive);
 float nl=dot(n,uSunDir);float sh=shadow(vP,n);float df=smoothstep(-.12,1.,nl)*sh;
 vec3 amb=mix(uDeep*1.2+uHor*.10,mix(uHor,uZen,.45)*1.15,n.y*.5+.5);amb*=mix(1.,.80,uDark);
 vec3 L=amb+uSunCol*df*uKey;float fr=pow(1.-max(dot(n,v),0.),3.);float bl=pow(max(dot(-v,uSunDir),0.),3.);
 vec3 r=c*L;r+=(uGlow*.6+uSunCol*.25)*fr*(.15+bl*.9)*mix(.55,1.,sh)*(.4+c*1.6);
 vec3 hv=normalize(uSunDir+v);r+=uSunCol*pow(max(dot(n,hv),0.),mix(18.,70.,wet))*mix(.05,.55,wet*uLive)*sh*uKey*.6;r+=skyBase(reflect(-v,n)*vec3(1,1,1))*fr*mix(.05,.28,wet*uLive);
 for(int i=0;i<6;i++){if(uLampC[i].a<=0.)continue;vec3 l=uLamp[i].xyz-vP;float d=length(l);r+=c*uLampC[i].rgb*max(dot(n,l/d)*.75+.25,0.)*uLampC[i].a/(1.+pow(d/uLamp[i].w,2.));}
 r+=uFlash*c*vec3(.8,.8,1.)*(max(n.y,0.)*.8+.2);
 float wk=1.;if(dot(uWk.xyz,uWk.xyz)>0.){float id=h3(floor(vR/34.)+7.);wk=smoothstep(0.,45.,uWk.w-dot(vP,uWk.xyz)-id*70.)*step(.42,id)*(.35+1.5*id*id);}
 r+=uGlowCol*vC.a*uCharge*wk*smoothstep(.30,.92,dot(n,v));
 o=vec4(fogIt(r,vP),1.);}`;
const WV=COMMON+`out vec3 vP;out float vH;void main(){vec3 p=position+vec3(uCam.x,0.,uCam.z);float r=length(position.xz);p.y=wave(p.xz)*(1.-smoothstep(3200.,6500.,r)*.6);vH=p.y;vP=p;gl_Position=projectionMatrix*viewMatrix*vec4(p,1.);}`;
const WF=COMMON+`
in vec3 vP;in float vH;out vec4 o;uniform sampler2D uC,uD,uRf;uniform vec2 uRes;uniform mat4 uInvPV;uniform float uFoam,uClear,uSpark;uniform vec4 uLamp[6];uniform vec4 uLampC[6];uniform float uSeal,uSealR;uniform vec2 uSealP;uniform vec3 uSealC;uniform sampler2D uSealT,uRip,uLace;uniform vec4 uTrail[4];
vec3 wp(vec2 uv,float d){vec4 q=uInvPV*vec4(uv*2.-1.,d*2.-1.,1.);return q.xyz/q.w;}
// painted water, as in the game: broad brush strokes along the swell, a few quiet tones, foam with a clear edge, no net of glitter
void main(){float D=length(vP-uCam);float e=max(3.,D*.010);float hx=wave(vP.xz+vec2(e,0.))-vH,hz=wave(vP.xz+vec2(0.,e))-vH;vec3 n=normalize(vec3(-hx/e,1.,-hz/e));
 float hu=uHush*(1.-smoothstep(uHushR*.75,uHushR*1.25,length(vP.xz-uHushP)));vec2 q=vP.xz;vec3 v=normalize(uCam-vP);
 float nv0=max(v.y,0.);vec2 wd0=normalize(uWaves[0].xy+vec2(1e-4,0.)),wd1=vec2(-wd0.y,wd0.x);vec2 bw=vec2(n2(q*.006+uTime*.02),n2(q*.006+7.-uTime*.02))-.5;
 vec2 uvS=vec2(dot(q,wd0)/190.-uTime*.012,dot(q,wd1)/300.)+bw*.22;float mu=textureLod(uRip,vec2(.5),9.).r;
 float s1=texture(uRip,uvS).r-mu,s2=texture(uRip,uvS*vec2(3.1,2.3)+vec2(uTime*.010,.37)).r-mu,s3=texture(uRip,uvS*.27+.61).r-mu;
 float st=mix(1.,.34,smoothstep(.35,.7,nv0))*(s1*1.0+s2*.55*(1.-smoothstep(300.,1400.,D))+s3*.9)*(1.-.75*hu);
 n=normalize(n+vec3(wd0.x,0.,wd0.y)*st*.22*uChop*(1.-.8*hu));
 vec2 uv=gl_FragCoord.xy/uRes;float dz=texture(uD,uv).r;vec3 bp=wp(uv,dz);float th=dz>=1.?1e4:length(bp-vP);
 vec2 uv2=clamp(uv+vec2(st*.020,st*.012)*clamp(th/30.,0.,1.)*(1./(1.+D*.003)),.001,.999);float dz2=texture(uD,uv2).r;vec3 bp2=wp(uv2,dz2);if(dz2<1.&&length(bp2-uCam)<D){uv2=uv;dz2=dz;bp2=bp;}float th2=dz2>=1.?1e4:length(bp2-vP);
 float rough=smoothstep(.6,1.,uChop)*(1.-hu);float nv=max(dot(normalize(mix(n,vec3(0.,1.,0.),.55*rough)),v),0.);float fr=mix(.04+.60*pow(1.-nv,3.2),.02+.9*pow(1.-nv,4.),hu);fr*=1.-.45*rough;fr=mix(fr,min(fr,.30),rough);
 vec3 sn=normalize(mix(n,vec3(0.,1.,0.),.45+.40*rough));vec3 rd=reflect(-v,sn);rd.y=abs(rd.y)+.04;vec3 rf=skyBase(normalize(rd))*(.80+st*.5);vec4 mr=texture(uRf,clamp(uv+vec2(st*.05,-st*.035)*(1.-.6*hu),.001,.999));rf=mix(rf,mr.rgb/max(mr.a,.001),mr.a*smoothstep(.72,.95,n.y)*.85);
 float crest=smoothstep(2.,20.,vH);float back=pow(max(dot(-v,normalize(uSunDir*vec3(1.,.2,1.))),0.),2.);float face=clamp(dot(n.xz,wd0)*1.6+.5,0.,1.);
 vec3 body=mix(uDeep,uShal,clamp(.10+crest*.50*(.4+back)+face*.24+st*1.15,0.,1.));body+=uShal*uGlow*crest*back*.7;body*=1.+st*.9;
 float tr=exp(-th2*uClear)*step(dz2,.99999);vec3 under=texture(uC,uv2).rgb*mix(vec3(1.),uShal*2.6+.12,clamp(th2*uClear*1.3,0.,1.));body=mix(body,under,tr*(1.-clamp(abs(st)*1.2,0.,.4)));
 for(int i=0;i<6;i++){if(uLampC[i].a<=0.)continue;vec3 l=uLamp[i].xyz-vP;float d=length(l);float under_=uLamp[i].y<vH?1.:0.;body+=uLampC[i].rgb*uLampC[i].a*(uShal*1.6+.05)*(under_>.5?exp(-d/uLamp[i].w*1.3)*1.3:.25/(1.+pow(d/uLamp[i].w,2.)));vec3 hv=normalize(l/d+v);float gl=smoothstep(.02,.07,st+pow(max(dot(sn,hv),0.),70.)*.16-.09);rf+=uLampC[i].rgb*uLampC[i].a*pow(max(dot(sn,hv),0.),70.)*(gl*3.2*(1.-.85*rough)+.5*(1.-.6*rough))*(1.-under_)/(1.+d*.004);}
 if(rough>0.){float q0=fr*6.+st*2.5,qf=fract(q0);fr=mix(fr,max(0.,(floor(q0)+smoothstep(.35,.65,qf)-st*2.5)/6.),.7*rough);}
 vec3 c=mix(body,rf,fr);
 // the sun's road: a soft glow and single flat strokes of light
 vec3 hv=normalize(uSunDir+v);vec2 vr=normalize(vec2(uSunDir.z,-uSunDir.x)+1e-4),qc=q-uCam.xz;float road=pow(max(dot(sn,hv),0.),90.);float sg=texture(uRip,vec2(dot(qc,vr)/150.,dot(qc,vec2(-vr.y,vr.x))/40.-uTime*.03)+bw*.1).r-mu;
 c+=uSunCol*min(uSpark,1.2)*road*(1.-rough*smoothstep(.5,.9,uFoam))*smoothstep(.75,.35,nv)*(.16+1.1*smoothstep(.055,.085,sg))*mix(1.,.6,hu);
 vec2 fuv=q/92.+bw*.30;float la=texture(uLace,fuv).a,lb=texture(uLace,fuv*.43+.3).a;float fn=n2(q*.012+uTime*.03)*.6+n2(q*.035-uTime*.02)*.4;
 float m=smoothstep(.45,1.,crest*.95+fn*.55-.42+uFoam*.22)*(1.-hu)*step(.01,uFoam);float fo=max(la*smoothstep(.10,.42,m),step(.55,m)*step(.5,lb)*.85);
 float edge=(1.-smoothstep(2.,20.+16.*fn,th));fo=max(fo,step(-.5,uFoam)*max(la*smoothstep(.1,.5,edge),smoothstep(.62,.72,edge+.25*(la-.3))));
 for(int i=0;i<8;i++){vec4 a=uDis[i],b2=uDis2[i];if(a.w==0.)continue;float r=length(q-a.xy);if(b2.x>.5&&b2.x<1.5){float k=exp(-pow((r-a.z)/(b2.y*1.2),2.))*clamp(abs(a.w)/9.,0.,1.);fo=max(fo,max(la*smoothstep(.1,.45,k),step(.6,k+.3*(lb-.4))));}if(b2.x>1.5){vec2 p2=q-a.xy;float an=atan(p2.y,p2.x);float k=exp(-pow(r/(a.z*1.45),2.));float sp=texture(uLace,vec2(an/6.2832*3.+log(r+1.)*.55+uTime*.06,log(r+1.)*.9+uTime*.04)).a;fo=max(fo,sp*smoothstep(.08,.45,k)*.9);}}
 for(int i=0;i<4;i++){vec4 w=uTrail[i];if(w.z==0.&&w.w==0.)continue;vec2 p2=q-w.xy;float L=length(w.zw);vec2 dr=w.zw/L;float al=-dot(p2,dr),ac=abs(dot(p2,vec2(-dr.y,dr.x)));float wd=12.+al*.16;float k=smoothstep(-8.,10.,al)*(1.-smoothstep(L*.35,L,al));float kk=k*max(exp(-pow((ac-wd)/(6.+al*.05),2.)),(1.-smoothstep(wd*.5,wd,ac))*.75);fo=max(fo,la*smoothstep(.12,.5,kk));}
 float fine=clamp(.5+st*2.,0.,1.);fo*=1.-smoothstep(900.,2600.,D);
 float dn=max(dot(vec3(0,1,0),uSunDir),0.);vec3 fc=mix(uHor,uSunCol,.35)*.80;c=mix(c,fc,clamp(fo,0.,1.)*.86*(1.-smoothstep(1500.,5000.,D)));
 if(uSeal>0.){vec2 s=(q-uSealP)/uSealR*.5+.5;if(s.x>0.&&s.y>0.&&s.x<1.&&s.y<1.){float a=texture(uSealT,s+n.xz*.02).r;c+=uSealC*a*uSeal*(.75+.5*fine);}float r=length(q-uSealP)/uSealR;c+=uSealC*uSeal*.10*exp(-r*r*1.5);}
 o=vec4(fogIt(c,vP),1.);}`;
const SV=`out vec2 vU;void main(){vU=position.xy*.5+.5;gl_Position=vec4(position.xy,1.,1.);}`;
const SF=COMMON+`in vec2 vU;out vec4 o;uniform mat4 uInvPV;void main(){vec4 a=uInvPV*vec4(vU*2.-1.,1.,1.);vec3 d=normalize(a.xyz/a.w-uCam);vec3 c=sky(d);if(d.y<.12)c=mix(c,skyBase(normalize(vec3(d.x,max(d.y,.015),d.z))),1.-smoothstep(.0,.12,d.y));o=vec4(c,1.);}`;
const PV=`in vec4 aI;in vec4 aK;out vec2 vU;out vec4 vK;out vec3 vP;out float vZ;uniform vec3 uR,uU;void main(){vU=position.xy;float s=sin(aI.w),c=cos(aI.w);vec2 q=mat2(c,s,-s,c)*position.xy;vP=aI.xyz+(uR*q.x*aK.x+uU*q.y*aK.y);vK=aK;gl_Position=projectionMatrix*viewMatrix*vec4(vP,1.);}`;
const PF=COMMON+`in vec2 vU;in vec4 vK;in vec3 vP;out vec4 o;uniform sampler2D uD;uniform vec2 uRes;uniform mat4 uInvPV;uniform vec3 uTint;uniform float uKind;
void main(){float r=length(vU);if(r>1.)discard;float d=texture(uD,gl_FragCoord.xy/uRes).r;vec4 q=uInvPV*vec4(gl_FragCoord.xy/uRes*2.-1.,d*2.-1.,1.);float th=length(q.xyz/q.w-uCam)-length(vP-uCam);if(d<1.&&th<0.)discard;float soft=d>=1.?1.:clamp(th/(vK.y*.35),0.,1.);
 float n=fbm(vU*1.6+vK.w*17.+uTime*.05);float a;vec3 c;vec3 dir=normalize(vP-uCam);
 if(uKind<.5){a=smoothstep(1.,.1,r)*smoothstep(.28,.75,n)*vK.z*soft;c=skyBase(normalize(vec3(dir.x,max(dir.y,.03),dir.z)))*uTint;o=vec4(c,a);}
 else if(uKind<1.5){a=smoothstep(1.,.2,r)*smoothstep(.34,.66,n+.25*(1.-r))*vK.z*soft;c=mix(uHor,uSunCol,.25)*.85*uTint*(.75+.4*vU.y);o=vec4(fogIt(c,vP),a);}
 else {a=exp(-r*r*5.)*vK.z*(1.-smoothstep(.8,1.,r))+exp(-r*r*90.)*vK.z*3.;o=vec4(uTint*a,0.);}}`;
const FF=NOISE+`in vec2 vU;out vec4 o;uniform sampler2D uC,uB,uD;uniform vec2 uRes;uniform float uExp,uSat,uWhite;vec3 aces(vec3 x){return clamp((x*(2.35*x+.05))/(x*(2.2*x+.62)+.14),0.,1.);}
void main(){vec3 c=texture(uC,vU).rgb+texture(uB,vU).rgb*.16;c*=uExp;c=aces(c);c=mix(c,c*c*(3.-2.*c),.35);float l=dot(c,vec3(.3,.59,.11));c=mix(vec3(l),c,uSat);vec2 q=vU-.5;c*=1.-dot(q,q)*.28;c=pow(c,vec3(1./2.2));c+=(h1(gl_FragCoord.xy)-.5)/255.;if(uWhite>.5&&texture(uD,vU).r>=1.)c=vec3(.937,.929,.906);o=vec4(c,1.);}`;
const BF=`in vec2 vU;out vec4 o;uniform sampler2D uC;uniform vec2 uS;uniform float uTh;void main(){vec3 s=vec3(0.);float w=0.;for(int i=-8;i<=8;i++){float g=exp(-float(i*i)/28.);vec3 c=min(texture(uC,vU+uS*float(i)).rgb,vec3(6.));if(uTh>0.)c=max(c-uTh,0.);s+=c*g;w+=g;}o=vec4(s/w,1.);}`;
const DF=`out vec4 o;void main(){o=vec4(1.);}`;
export class Engine{
 constructor(w,h,ss=1){this.W=w*ss;this.H=h*ss;this.w=w;this.h=h;const c=document.createElement('canvas');c.width=this.W;c.height=this.H;document.body.appendChild(c);this.cv=c;
  const r=this.r=new T.WebGLRenderer({canvas:c,preserveDrawingBuffer:true,antialias:false});r.setSize(this.W,this.H,false);r.outputColorSpace=T.LinearSRGBColorSpace;r.autoClear=false;
  const rt=(W,H,d)=>{const t=new T.WebGLRenderTarget(W,H,{type:T.HalfFloatType,depthBuffer:!!d,samples:0});if(d){t.depthTexture=new T.DepthTexture(W,H,T.UnsignedIntType);}return t};
  this.rA=rt(this.W,this.H,1);this.rB=rt(this.W,this.H,1);this.b1=rt(this.W>>2,this.H>>2);this.b2=rt(this.W>>2,this.H>>2);this.sh=rt(2048,2048,1);
  const U=this.U={};const u=(k,v)=>U[k]={value:v};
  for(const k of ['uSunDir','uSunCol','uZen','uHor','uGlow','uDeep','uShal','uCam','uSun2','uSealC','uTint','uR','uU'])u(k,V());
  for(const [k,v] of Object.entries({uTime:0,uFogD:900,uFogN:60,uMistH:20,uMistD:.5,uCloud:1,uGlowP:6,uSunSize:.045,uFlash:0,uSunLow:1,uChop:1,uHush:0,uHushR:300,uFoam:.5,uClear:.02,uSpark:1,uSeal:0,uSealR:60,uExp:1,uSat:1,uTh:0,uKey:1,uDark:0,uShOn:1}))u(k,v);
  u('uHushP',new T.Vector2());u('uSealP',new T.Vector2());u('uRes',new T.Vector2(this.W,this.H));u('uS',new T.Vector2());u('uInvPV',new T.Matrix4());u('uShM',new T.Matrix4());
  const v4=n=>Array.from({length:n},()=>new T.Vector4());u('uDis',v4(8));u('uDis2',v4(8));u('uWaves',v4(6));u('uLamp',v4(6));u('uLampC',v4(6));u('uTrail',v4(4));u('uC',null);u('uD',null);u('uB',null);u('uSh',this.sh.depthTexture);u('uSealT',null);u('uRip',null);u('uLace',null);u('uRf',null);u('uMir',0);u('uWhite',0);this.rm=new T.WebGLRenderTarget(this.W>>1,this.H>>1,{type:T.HalfFloatType,depthBuffer:true});this.mc=new T.PerspectiveCamera();this.mc.matrixWorldAutoUpdate=false;this.mc.matrixAutoUpdate=false;
  this.quad=new T.Mesh(new T.BufferGeometry().setAttribute('position',new T.BufferAttribute(new Float32Array([-1,-1,0,3,-1,0,-1,3,0]),3)));this.quad.frustumCulled=false;this.qs=new T.Scene();this.qs.add(this.quad);
  const M=(vs,fs,o={})=>new T.ShaderMaterial({glslVersion:T.GLSL3,vertexShader:vs,fragmentShader:'precision highp float;\n'+fs,uniforms:{...U,...(o.un||{})},side:T.DoubleSide,...o.p});this.M=M;
  this.mSky=M(SV,SF,{p:{depthTest:false,depthWrite:false}});this.mFin=M(SV,FF,{p:{depthTest:false,depthWrite:false}});this.mBl=M(SV,BF,{p:{depthTest:false,depthWrite:false}});this.mCp=M(SV,`in vec2 vU;out vec4 o;uniform sampler2D uC,uD;void main(){o=texture(uC,vU);gl_FragDepth=texture(uD,vU).r;}`,{p:{depthFunc:T.AlwaysDepth}});
  this.solid=new T.Scene();this.waterS=new T.Scene();this.parts=new T.Scene();this.cam=new T.PerspectiveCamera(40,w/h,2,20000);this.shc=new T.OrthographicCamera(-400,400,400,-400,1,4000);
  const R=230,S=420,pos=new Float32Array(R*S*3),ix=[];for(let i=0;i<R;i++){const rr=1.2*Math.pow(12000/1.2,i/(R-1));for(let j=0;j<S;j++){const a=j/S*6.2831853,k=(i*S+j)*3;pos[k]=Math.cos(a)*rr;pos[k+2]=Math.sin(a)*rr;if(i<R-1){const q=(j+1)%S;ix.push(i*S+j,i*S+q,(i+1)*S+j,i*S+q,(i+1)*S+q,(i+1)*S+j)}}}
  const g=new T.BufferGeometry();g.setAttribute('position',new T.BufferAttribute(pos,3));g.setIndex(ix);const wm=new T.Mesh(g,M(WV,WF));wm.frustumCulled=false;this.water=wm;this.waterS.add(wm);this.bodies=[];this.sprites=[];
 }
 async paint(){for(const [k,f] of [['uRip','ripples'],['uLace','lace']]){const t=await new T.TextureLoader().loadAsync('/out/'+f+'.png');t.wrapS=t.wrapT=T.RepeatWrapping;t.generateMipmaps=true;t.minFilter=T.LinearMipmapLinearFilter;t.anisotropy=8;t.premultiplyAlpha=false;t.needsUpdate=true;this.U[k].value=t}}
 set(o){for(const [k,v] of Object.entries(o)){const u=this.U['u'+k[0].toUpperCase()+k.slice(1)];if(!u)throw k;if(typeof v==='string')u.value.copy(col(v));else if(v&&v.isVector3)u.value.copy(v);else u.value=v}}
 waves(list){list.forEach(([len,amp,deg,sp],i)=>{const k=6.2832/len,a=deg*Math.PI/180;this.U.uWaves.value[i].set(Math.cos(a)*k,Math.sin(a)*k,amp,(sp||1)*Math.sqrt(38*k))});for(let i=list.length;i<6;i++)this.U.uWaves.value[i].set(0,0,0,0)}
 height(x,z){const U=this.U;let h=0;U.uWaves.value.forEach((w,i)=>{const a=x*w.x+z*w.y-U.uTime.value*w.w,s=Math.sin(a+.35*Math.sin(a*.5+i));h+=w.z*(Math.pow(s*.5+.5,1.5)*2-.85)});const hp=U.uHushP.value;h*=1-.97*U.uHush.value*(1-sm(U.uHushR.value*.75,U.uHushR.value*1.25,Math.hypot(x-hp.x,z-hp.y)));
  for(let i=0;i<8;i++){const a=U.uDis.value[i],b=U.uDis2.value[i];if(!a.w)continue;const qx=x-a.x,qy=z-a.y,r=Math.hypot(qx,qy);if(b.x<.5){const lx=(qx*b.z+qy*b.w)/a.z,ly=(-qx*b.w+qy*b.z)/(a.z*b.y);h+=a.w*Math.exp(-lx*lx-ly*ly)}else if(b.x<1.5){const e=(r-a.z)/b.y;h+=a.w*Math.exp(-e*e)}else h-=a.w*Math.exp(-r*r/(a.z*a.z))-a.w*.25*Math.exp(-(((r-a.z*1.6)/(a.z*.5))**2))}return h}
 dis(i,kind,x,z,r,h,w=1,ang=0){this.U.uDis.value[i].set(x,z,r,h);this.U.uDis2.value[i].set(kind,w,Math.cos(ang),Math.sin(ang))}
 clearDis(){for(let i=0;i<8;i++)this.U.uDis.value[i].set(0,0,0,0);for(let i=0;i<4;i++)this.U.uTrail.value[i].set(0,0,0,0);for(let i=0;i<6;i++)this.U.uLampC.value[i].set(0,0,0,0)}
 lamp(i,p,r,c,k){this.U.uLamp.value[i].set(p.x,p.y,p.z,r);const q=col(c);this.U.uLampC.value[i].set(q.x,q.y,q.z,k)}
 async body(name){const j=await (await fetch('/out/'+name+'.json')).json(),b=await (await fetch('/out/'+name+'.bin')).arrayBuffer(),n=j.n,g=new T.BufferGeometry();let o=0;const at=(k,A,s,nm,norm)=>{g.setAttribute(k,new T.BufferAttribute(new A(b,o,n*s),nm||s,norm));o+=n*s*A.BYTES_PER_ELEMENT};
  at('position',Float32Array,3);g.setAttribute('normal',new T.InterleavedBufferAttribute(new T.InterleavedBuffer(new Int8Array(b,o,n*4),4),3,0,true));o+=n*4;at('aCol',Uint8Array,4,4,true);at('aJ',Uint8Array,4);at('aW',Uint8Array,4,4,true);if(j.uv)at('aUV',Float32Array,3);const B_=new Body(this,g,j,name);if(j.uv){const L=async f=>{const t=await new T.TextureLoader().loadAsync('/out/'+f+'.png');t.generateMipmaps=true;t.minFilter=T.LinearMipmapLinearFilter;t.anisotropy=8;t.needsUpdate=true;return t};const u=B_.tx_=[await L(name+'_c'),await L(name+'_n')];if(name=='g_deep'||name=='g_lotan')u.push(await L(name+'B_c'),await L(name+'B_n'));B_.setTex(u)}return B_}
 add(b){this.solid.add(b.mesh);this.bodies.push(b);return b}
 sprites_(kind,list,tint=[1,1,1],add=false){const n=list.length;if(!n)return;const g=new T.InstancedBufferGeometry();g.setAttribute('position',new T.BufferAttribute(new Float32Array([-1,-1,0,1,-1,0,1,1,0,-1,-1,0,1,1,0,-1,1,0]),3));const I=new Float32Array(n*4),K=new Float32Array(n*4);const c=this.cam.position;list.sort((a,b)=>b.p.distanceToSquared(c)-a.p.distanceToSquared(c));list.forEach((s,i)=>{I.set([s.p.x,s.p.y,s.p.z,s.r||0],i*4);K.set([s.w,s.h||s.w,s.a,s.s||0],i*4)});g.setAttribute('aI',new T.InstancedBufferAttribute(I,4));g.setAttribute('aK',new T.InstancedBufferAttribute(K,4));
  const m=this.M(PV,PF,{un:{uTint:{value:V(...tint)},uKind:{value:kind}},p:{transparent:true,depthWrite:false,depthTest:false,blending:T.CustomBlending,blendSrc:kind==2?T.OneFactor:T.SrcAlphaFactor,blendDst:kind==2?T.OneFactor:T.OneMinusSrcAlphaFactor,blendEquation:T.AddEquation}});const e=new T.Mesh(g,m);e.frustumCulled=false;e.renderOrder=kind;this.parts.add(e);this.sprites.push(e)}
 view(p,at,fov=40,roll=0){this.cam.position.copy(p);this.cam.fov=fov;this.cam.up.set(Math.sin(roll),Math.cos(roll),0);this.cam.lookAt(at);this.cam.updateProjectionMatrix();this.cam.updateMatrixWorld(true)}
 focus(p,r=400){this.fp=p;this.fr=r}
 pass(scene,cam,target,clear=true){this.r.setRenderTarget(target);if(clear)this.r.clear();this.r.render(scene,cam)}
 q(m,target){this.quad.material=m;this.r.setRenderTarget(target);this.r.render(this.qs,this.cam)}
 draw(water=true){const U=this.U,r=this.r,c=this.cam;for(const b of this.bodies)b.push();U.uCam.value.copy(c.position);U.uInvPV.value.multiplyMatrices(c.projectionMatrix,c.matrixWorldInverse).invert();U.uR.value.set(1,0,0).applyQuaternion(c.quaternion);U.uU.value.set(0,1,0).applyQuaternion(c.quaternion);
  if(U.uShOn.value>.5&&this.fp){const s=this.shc,f=this.fr;s.left=s.bottom=-f;s.right=s.top=f;s.near=1;s.far=f*6;s.position.copy(this.fp).addScaledVector(U.uSunDir.value,f*3);s.up.set(0,1,.01);s.lookAt(this.fp);s.updateProjectionMatrix();s.updateMatrixWorld(true);U.uShM.value.multiplyMatrices(s.projectionMatrix,s.matrixWorldInverse);for(const b of this.bodies)b.mesh.material=b.md;U.uSh.value=null;this.pass(this.solid,s,this.sh);U.uSh.value=this.sh.depthTexture;for(const b of this.bodies)b.mesh.material=b.mt}
  U.uRf.value=null;if(water){const m=this.mc,F=new T.Matrix4().makeScale(1,-1,1);m.projectionMatrix.copy(c.projectionMatrix);m.projectionMatrixInverse.copy(c.projectionMatrixInverse);m.matrixWorldInverse.multiplyMatrices(c.matrixWorldInverse,F);m.matrixWorld.multiplyMatrices(F,c.matrixWorld);U.uCam.value.y*=-1;U.uMir.value=1;for(const b of this.bodies)b.mt.side=T.BackSide;r.setClearColor(0,0);this.pass(this.solid,m,this.rm);for(const b of this.bodies)b.mt.side=T.FrontSide;U.uMir.value=0;U.uCam.value.y*=-1;U.uRf.value=this.rm.texture}
  U.uC.value=null;U.uD.value=null;r.setRenderTarget(this.rA);r.clear();this.q(this.mSky,this.rA);r.render(this.solid,c);let cur=this.rA;
  if(water){U.uC.value=this.rA.texture;U.uD.value=this.rA.depthTexture;r.setRenderTarget(this.rB);r.clear();this.q(this.mCp,this.rB);r.setRenderTarget(this.rB);r.render(this.waterS,c);cur=this.rB}
  if(this.sprites.length){const D=this.sprD||(this.sprD=new T.WebGLRenderTarget(this.W,this.H,{type:T.HalfFloatType,depthBuffer:false}));U.uC.value=cur.texture;this.mCp2=this.mCp2||this.M(SV,`in vec2 vU;out vec4 o;uniform sampler2D uC;void main(){o=texture(uC,vU);}`,{p:{depthTest:false,depthWrite:false}});this.q(this.mCp2,D);U.uD.value=cur.depthTexture;r.setRenderTarget(D);r.render(this.parts,c);cur=D}
  U.uC.value=cur.texture;U.uTh.value=.95;U.uS.value.set(4/this.W,0);this.q(this.mBl,this.b1);U.uTh.value=0;U.uC.value=this.b1.texture;U.uS.value.set(0,5/this.H);this.q(this.mBl,this.b2);U.uC.value=this.b2.texture;U.uS.value.set(10/this.W,0);this.q(this.mBl,this.b1);
  U.uC.value=cur.texture;if(U.uWhite.value>.5)U.uD.value=cur.depthTexture;U.uB.value=this.b1.texture;this.q(this.mFin,null);U.uB.value=null;
  for(const s of this.sprites){this.parts.remove(s);s.geometry.dispose();s.material.dispose()}this.sprites=[]}
}
export function col(h){const c=[1,3,5].map(i=>parseInt(h.slice(i,i+2),16)/255).map(x=>x<=.04045?x/12.92:Math.pow((x+.055)/1.055,2.4));return V(...c)}
const basis=(t,n)=>{t.normalize();const s=n.clone().cross(t).normalize();const u=t.clone().cross(s);return new T.Matrix4().makeBasis(s,u,t)};
function frames(P,up){const n=P.length,F=[];let u=up.clone();for(let i=0;i<n;i++){const t=P[Math.min(i+1,n-1)].clone().sub(P[Math.max(i-1,0)]).normalize();u.addScaledVector(t,-u.dot(t));if(u.lengthSq()<1e-6)u.set(0,0,1).addScaledVector(t,-t.z);u.normalize();F.push(basis(t,u))}return F}
// Living limbs. A bend is pulled in at the root and runs out to the tip; the next one is another size and another length, so nothing repeats and no two limbs keep the same time.
// Each pull gathers speed slowly, goes a little past its goal, settles, and now and then listens for a moment.
const h1=n=>{const x=Math.sin(n*127.1+11.7)*43758.5453;return x-Math.floor(x)},seedOf=k=>{let q=7;for(const c of k)q=(q*31+c.charCodeAt(0))%9973;return q};
const pull=(t,per,s)=>{const q=t/per+h1(s)+40,k=Math.floor(q),mv=.80+.2*h1(s+k*3.1),x=Math.min(1,(q-k)/mv),y=Math.min(1,x/.74),z=Math.max(0,(x-.56)/.44),e=y*y*y*(y*(6*y-15)+10)+.12*Math.sin(Math.PI*z)**2,g=j=>((j&1)?1:-1)*(.55+.45*h1(s*1.7+j*5.3));return g(k)+(g(k+1)-g(k))*e};
const muscle=(t,u,o,k)=>{const s=(o.seed||0)+seedOf(k),per=o.per*(.84+.34*h1(s+.5)),q=t-u*per*(o.run??.9);return [pull(q,per*.6,s),pull(q-per*.25,per*.74,s+91)*.7]};
const n0=(i,n)=>i==0?.25/n:(.55+1.1*i/n)/n;               // stiff root, supple end
export class Body{
 constructor(E,g,j,name){this.E=E;this.j=j;this.name=name;this.b=j.bones.map(b=>V(...b));this.n=this.b.length;this.D=this.b.map(()=>new T.Matrix4());this.obj=new T.Matrix4();const N=this.n;this.tx=new T.DataTexture(new Float32Array(N*16),4,N,T.RGBAFormat,T.FloatType);
  const un={uHas:{value:0},uTc:{value:null},uTn:{value:null},uTc2:{value:null},uTn2:{value:null},uBones:{value:this.tx},uObj:{value:this.obj},uCharge:{value:0},uWk:{value:new T.Vector4(0,0,0,0)},uLive:{value:1},uDet:{value:/seye|ship|boat|man|harpoon|rope|gull|standin/.test(name)?0:name=='labbulow'?.8:name=='thalasys'?.55:name=='floes'?.32:1},uGlowCol:{value:V(1,1,1)}};this.un=un;this.mt=E.M(OV,OF,{un,p:{side:T.FrontSide}});this.md=E.M(OV,DF,{un});this.mesh=new T.Mesh(g,this.mt);this.mesh.frustumCulled=false;
  this.rest={};this.up={};for(const [k,[i0,n]] of Object.entries(j.chains)){const P=this.b.slice(i0,i0+n);const dir=n>1?P[n-1].clone().sub(P[0]).normalize():V(0,0,1);const up=Math.abs(dir.y)>.9?V(0,0,-1):V(0,1,0);this.up[k]=up;if(n>1)this.rest[k]=frames(P,up.clone())}this.reset()}
 setTex(u){this.un.uHas.value=1;this.un.uDet.value=0;['uTc','uTn','uTc2','uTn2'].forEach((k,i)=>this.un[k].value=u[i]||u[i-2])}
 clone(){const b=new Body(this.E,this.mesh.geometry,this.j,this.name);if(this.tx_){b.tx_=this.tx_;b.setTex(this.tx_)}return this.E.add(b)}
 side(k){this.sd??={};if(!this.sd[k]){const [i0,n]=this.j.chains[k],d=this.b[i0+n-1].clone().sub(this.b[i0]).normalize(),p=d.clone().cross(Math.abs(d.y)>.9?V(0,0,1):V(0,1,0)).normalize();this.sd[k]=[p,d.cross(p).normalize()]}return this.sd[k]}
 reset(){this.live=null;for(const d of this.D)d.identity();this.done=new Set();this.loc={}}
 place(p,yaw=0,pitch=0,roll=0,s=1){this.obj.compose(p,new T.Quaternion().setFromEuler(new T.Euler(pitch,yaw,roll,'YXZ')),V(s,s,s));return this}
 // turn a chain joint by joint in rest space: f(i,u) -> [axis Vector3, angle] | list of those
 bend(name,f){this.loc[name]=f}
 // lay a chain along a curve (points in body space, resampled by the rest lengths); roll in radians
 lay(name,fn,up=V(0,1,0),roll=0,scale=1){const [i0,n]=this.j.chains[name];const P=[];if(typeof fn==='function')for(let i=0;i<n;i++)P.push(fn(i/(n-1),i));else P.push(...fn);const lo=this.live&&this.live.of(name);if(lo){const F0=frames(P,up.clone()),e=new T.Vector3(),g=new T.Vector3();for(let i=0;i<n;i++){const u=i/(n-1),m=muscle(this.live.t,lo.back?1-u:u,lo,name),w=lo.w?lo.w(u):u;P[i]=P[i].clone();P[i].add(e.setFromMatrixColumn(F0[i],0).multiplyScalar(m[0]*lo.a*w)).add(g.setFromMatrixColumn(F0[i],1).multiplyScalar(m[1]*lo.a*w*.6))}}const F=frames(P,up.clone()),R=this.rest[name];for(let i=0;i<n;i++){const ro=typeof roll==='function'?roll(i/(n-1)):roll;const sc=typeof scale==='function'?scale(i/(n-1)):scale;const m=F[i].clone();if(ro)m.multiply(new T.Matrix4().makeRotationZ(ro));if(sc!==1)m.scale(V(sc,sc,sc));m.multiply(R[i].clone().transpose());const b=this.b[i0+i];const d=this.D[i0+i];d.copy(m);const q=b.clone().applyMatrix4(m);d.setPosition(P[i].clone().sub(q))}this.done.add(name)}
 solve(){const lv=this.live;for(const [k,[i0,n]] of Object.entries(this.j.chains)){if(this.done.has(k))continue;const f0=this.loc[k],lo=lv&&n>1&&lv.of(k);const f=lo?(i,u)=>{let r=f0?f0(i,u):null;r=r?(Array.isArray(r[0])?[...r]:[r]):[];const [p,q]=this.side(k),m=muscle(lv.t,u,lo,k),a=lo.a*n0(i,n)*(lv.s?.[k.replace(/[LR]?\d*$/,'')]??1)*(lo.late?Math.min(1,u/.35)**2:1);r.push([p,m[0]*a],[q,m[1]*a]);return r}:f0;const pa=this.j.parent[i0];const M=(pa>=0?this.D[pa]:new T.Matrix4()).clone();for(let i=0;i<n;i++){if(f){let r=f(i,n>1?i/(n-1):0);if(r){if(!Array.isArray(r[0]))r=[r];const b=this.b[i0+i];const q=new T.Quaternion();for(const [a,g] of r)q.multiply(new T.Quaternion().setFromAxisAngle(a,g));M.multiply(new T.Matrix4().makeTranslation(b.x,b.y,b.z)).multiply(new T.Matrix4().makeRotationFromQuaternion(q)).multiply(new T.Matrix4().makeTranslation(-b.x,-b.y,-b.z))}}this.D[i0+i].copy(M)}}}
 point(bone,p){const v=p?p.clone():this.b[bone].clone();return v.applyMatrix4(this.D[bone]).applyMatrix4(this.obj)}
 joint(name,i=0){return this.j.chains[name][0]+i}
 glow(c,k){this.un.uGlowCol.value.copy(col(c));this.un.uCharge.value=k}
 push(){const a=this.tx.image.data;this.D.forEach((d,i)=>a.set(d.elements,i*16));this.tx.needsUpdate=true}
}
// a curve through points, sampled by arc length
export function path(P){const c=new T.CatmullRomCurve3(P,false,'centripetal');const L=c.getLength();return {c,L,at:s=>{const u=clamp(s/L);const p=c.getPointAt(u);if(s>L)p.addScaledVector(c.getTangentAt(1),s-L);if(s<0)p.addScaledVector(c.getTangentAt(0),s);return p}}}
export {T};
