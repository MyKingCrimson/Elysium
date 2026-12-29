// the great whirlpool from below: the sea thread's shape and turn (SeaConfig.Whirls.upper), its painted strokes, underground-sea/A's darkness
await import('./world.js');const {T,S}=K;await import('./diver.js');K.U.region.value.set('#33434c');window.sightK=9;window.eyeK=.8;K.mote(2200,60);K.top.visible=false;
const J=await(await fetch('dive.json')).json(),A=await makeDiver();const V3=T.Vector3;
const dep=r=>r>=190?-272*Math.pow(190/r,1.05)*(1-K.sm(1900,2400,r))-6:-278-135*Math.pow(1-r/190,.75);
const n=210,m=260,p=[],ix=[];for(let i=0;i<=n;i++){const u=i/n,r=20+Math.pow(u,2.1)*2380;for(let j=0;j<=m;j++){const a=j/m*6.28319,arm=Math.max(0,Math.cos(2*(a+2.05*Math.log(r/190))-.6));p.push(Math.cos(a)*r,dep(r)+13*arm*K.sm(190,320,r),Math.sin(a)*r)}}for(let i=0;i<n;i++)for(let j=0;j<m;j++){const a=i*(m+1)+j;ix.push(a,a+1,a+m+1,a+1,a+m+2,a+m+1)}
const g=new T.BufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute(p,3));g.setIndex(ix);g.computeVertexNormals();
const q=new T.Mesh(g,new T.ShaderMaterial({side:T.DoubleSide,uniforms:K.U,vertexShader:'varying vec3 w,n;void main(){w=position;n=normal;gl_Position=projectionMatrix*viewMatrix*vec4(w,1.);}',fragmentShader:'varying vec3 w,n;'+K.COMMON+`
void main(){float r=length(w.xz),a=atan(w.z,w.x),L=log(r/190.);float s=a+2.05*L,al=a*.6-L*1.1;
float arm=smoothstep(.05,.85,cos(2.*s-.6));float per=6.28319;
vec2 e=vec2(cos(s),sin(s));
float b1=cn(e*7.+vec2(al*1.3,3.))*.6+cn(e*19.+vec2(al*2.,9.))*.4;
float st=cn(e*46.+vec2(al*1.6,1.)),st2=cn(e*120.+vec2(al*2.6,5.)),gap=cn(e*11.+vec2(al*7.,17.));
vec3 deep=vec3(.040,.066,.085),mid=vec3(.085,.135,.165),lite=vec3(.15,.225,.26),foam=vec3(.74,.88,.90);
float thin=smoothstep(-290.,-70.,w.y); // daylight still comes through where the water above is thin
vec3 c=mix(deep,mid,smoothstep(.42,.46,b1));c=mix(c,lite,smoothstep(.57,.60,b1+.10*arm));c*=.55+.95*thin;
float f=step(.60-.20*arm,st)*step(.36,gap)*step(.10,arm+.12);f=max(f,step(.70-.13*arm,st2)*step(.44,gap)*smoothstep(.0,.4,arm+.12));
c=mix(c,foam*(.42+.62*thin),f*(.35+.65*arm));
vec3 v=normalize(w-eye);float rim=pow(1.-abs(dot(v,normalize(n))),3.);c+=rim*vec3(.05,.085,.10)*thin;
c*=mix(.10,1.,smoothstep(-400.,-235.,w.y)); // the middle is black
float d=length(w-eye);c=mix(c,fogC*.9,smoothstep(420.,1500.,d)*.92);gl_FragColor=vec4(c,1.);}`}));q.frustumCulled=false;S.add(q);
let sd=11;const rr=()=>(sd=(sd*16807)%2147483647)/2147483647;
const at=(o,r,a,dy,tw=0,s=1,pitch=0,roll=0)=>{o.position.set(Math.cos(a)*r,dep(r)+dy,Math.sin(a)*r);o.rotation.set(pitch,-a+Math.PI+tw,roll,'YXZ');o.scale.setScalar(s)};
const wood=await K.mat('wood_hull',{vc:false,x:{color:new T.Color(4.2,4.2,4.1)}});
const ship=await K.glb('whiteoak_s.glb');at(ship,400,1.22,-10,.35,1.35,.10,-.5);for(const m of [ship]){m.traverse(o=>{if(o.isMesh){o.material=o.material.clone();K.patch(o.material);o.material.color.multiplyScalar(2.6)}})}const under=new T.PointLight('#9FC0CC',5,420,.6);under.position.set(150,-230,470);S.add(under);
const h1=await K.glb('wreck_a.glb');at(h1,545,1.02,-95,.7,1,-.6,1.0);const h2=await K.glb('wreck_b.glb');at(h2,470,1.62,-88,2.2,1,.9,.5);const h3=await K.glb('wreck_a.glb');at(h3,300,.95,-40,1.2,1,.7,2.);
for(let i=0;i<230;i++){const u=rr(),r=205+Math.pow(rr(),.8)*400,a=.75+rr()*1.35,big=Math.pow(rr(),5);const L=1.5+rr()*5+big*40;const w0=(big>.35?1.4+rr():.35+rr()*.9),o=new T.Mesh(big>.35?new T.CylinderGeometry(w0*.5,w0*.75,L,7):new T.BoxGeometry(w0,.22+.2*rr(),L),wood);const gg=o.geometry.attributes.position;for(let k=0;k<gg.count;k++){const y=gg.getZ(k);gg.setZ(k,y+(rr()-.5)*w0*1.4)}at(o,r,a,-8-Math.pow(rr(),1.2)*110,rr()*.8-.4,1,rr()*1.2-.6,rr()*3);S.add(o)}
const put=(x,y,z,yaw,pitch,fr)=>{const F=J.frames[fr].b,e=new T.Euler().setFromQuaternion(new T.Quaternion(F[4],F[5],F[6],F[3]),'YXZ');const q=new T.Quaternion().setFromEuler(new T.Euler(pitch,yaw,0,'YXZ')).multiply(new T.Quaternion().setFromAxisAngle(new V3(0,1,0),-e.y));const G=[...F],p0=new V3(F[0],F[1],F[2]);for(let k=0;k<15;k++){const j=k*7,p=new V3(F[j],F[j+1],F[j+2]).sub(p0).applyQuaternion(q);G[j]=p.x+x;G[j+1]=p.y+y;G[j+2]=p.z+z;const w=q.clone().multiply(new T.Quaternion(F[j+4],F[j+5],F[j+6],F[j+3]));G[j+3]=w.w;G[j+4]=w.x;G[j+5]=w.y;G[j+6]=w.z}A.set(G,[0,0,0],.3);
const c=document.createElement('canvas');c.width=c.height=64;const g=c.getContext('2d'),r=g.createRadialGradient(32,32,2,32,32,32);r.addColorStop(0,'rgba(255,205,130,1)');r.addColorStop(.35,'rgba(240,165,85,.42)');r.addColorStop(1,'rgba(200,120,50,0)');g.fillStyle=r;g.fillRect(0,0,64,64);const h=new T.Sprite(new T.SpriteMaterial({map:new T.CanvasTexture(c),blending:T.AdditiveBlending,depthWrite:false,transparent:true,opacity:.62}));h.scale.setScalar(4.2);h.position.copy(A.lampM.position);S.add(h);A.lampM.material.color.set('#e8b878');A.lampM.scale.set(.72,.9,.72)};
const E=[150,-262,600];put(E[0]-5,E[1]+1.5,E[2]-17,.2,.15,680);
window.shadowAt=new V3(0,-100,300);window.lightY=-6;window.frame=async()=>{K.look(E,[20,-168,0],74);K.draw(12);hud(null)};window.nFrames=1;
