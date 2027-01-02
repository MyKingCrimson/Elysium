// Draws what the game's own strike code asked Roblox for (strikeschools/viewer/record.luau): Beams, particle bursts, point
// lights and skinned meshes, frame by frame, with the uploaded textures. Close to Roblox, not equal to it: check the last look in Studio.
export async function gameView(T,sc,cam,url,{night,sun,hemi,keep}){
 const D=await (await fetch(url)).json(),V=a=>new T.Vector3(...a),mix=(a,b,k)=>a+(b-a)*k;
 if(!night&&!keep){sc.background=new T.Color('#b4aed0');sc.fog=new T.Fog('#b4aed0',30,95);hemi.intensity=1.9;hemi.groundColor.set('#6f7a55')}
 const tex={},load=async n=>{if(!n||tex[n])return;const t=await new T.TextureLoader().loadAsync('tex/'+D.tex[n]);t.wrapS=T.ClampToEdgeWrapping;t.wrapT=T.RepeatWrapping;t.colorSpace=T.SRGBColorSpace;tex[n]=t};
 for(const f of D.frames){for(const b of f.beams)await load(b.tex);for(const b of f.bursts)await load(b.tex);for(const m of f.meshes)await load(m.tex)}
 const mat=new Map(),white=new T.DataTexture(new Uint8Array([255,255,255,255]),1,1);white.needsUpdate=true;
 const matOf=n=>{if(!mat.has(n))mat.set(n,new T.ShaderMaterial({transparent:true,depthWrite:false,side:T.DoubleSide,blending:T.CustomBlending,blendSrc:T.OneFactor,blendDst:T.OneMinusSrcAlphaFactor,uniforms:{m:{value:tex[n]||white}},
  vertexShader:`attribute vec2 q;attribute vec4 c;attribute float e;varying vec2 u;varying vec4 k;varying float g;void main(){u=q;k=c;g=e;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}`,
  fragmentShader:`uniform sampler2D m;varying vec2 u;varying vec4 k;varying float g;void main(){vec4 t=texture2D(m,u);float a=t.a*k.a;if(a<.003)discard;vec3 c=t.rgb*k.rgb;gl_FragColor=vec4(c,1.);
#include <colorspace_fragment>
vec3 seen=gl_FragColor.rgb*a;gl_FragColor=vec4(c*a,1.);
#include <colorspace_fragment>
gl_FragColor=vec4(mix(seen,gl_FragColor.rgb,g),a*(1.-g));}`}));return mat.get(n)};
 const pool=[];let used=0;const layer=(n,z)=>{let o=pool[used++];if(!o){o=new T.Mesh(new T.BufferGeometry(),matOf(n));o.frustumCulled=false;sc.add(o);pool.push(o)}o.material=matOf(n);o.renderOrder=10+z;o.visible=true;return o};
 const put=(o,pos,q,c,e,id)=>{const g=o.geometry;g.setAttribute('position',new T.Float32BufferAttribute(pos,3));g.setAttribute('q',new T.Float32BufferAttribute(q,2));g.setAttribute('c',new T.Float32BufferAttribute(c,4));g.setAttribute('e',new T.Float32BufferAttribute(e,1));g.setIndex(id)};
 const at=(keys,s)=>{for(let i=1;i<keys.length;i++)if(s<=keys[i][0]){const a=keys[i-1],b=keys[i],k=(s-a[0])/Math.max(1e-6,b[0]-a[0]);return a.slice(1).map((v,j)=>mix(v,b[j+1],k))}return keys[keys.length-1].slice(1)};
 const lin=c=>new T.Color().setRGB(c[0],c[1],c[2],T.SRGBColorSpace).toArray();
 function beam(b,t){const P0=V(b.a),P3=V(b.b),P1=P0.clone().addScaledVector(V(b.ax),b.c[0]),P2=P3.clone().addScaledVector(V(b.bx),-b.c[1]),N=Math.max(1,b.seg);const pos=[],q=[],c=[],e=[],id=[];const eye=cam.position;
  for(let i=0;i<=N;i++){const s=i/N,r=1-s;const p=P0.clone().multiplyScalar(r*r*r).addScaledVector(P1,3*r*r*s).addScaledVector(P2,3*r*s*s).addScaledVector(P3,s*s*s);
   const tg=P1.clone().sub(P0).multiplyScalar(r*r).addScaledVector(P2.clone().sub(P1),2*r*s).addScaledVector(P3.clone().sub(P2),s*s);if(tg.lengthSq()<1e-9)tg.copy(P3).sub(P0);
   const to=eye.clone().sub(p).normalize();let side=b.fc?tg.clone().cross(to).normalize():V(b.ay).lerp(V(b.by),s).normalize();const w=mix(b.w[0],b.w[1],s)/2;p.addScaledVector(to,b.z);
   const v=1-(s*b.tl+b.to-t*b.ts);const col=lin(at(b.col,s)).map(v=>v*(b.br||1)*(1-(b.lit||0)*(night?.85:.12))),al=1-at(b.al,s)[0];
   for(const k of[-1,1]){const x=p.clone().addScaledVector(side,k*w);pos.push(x.x,x.y,x.z);q.push((b.fc?k>0:k<0)?1:0,v);c.push(...col,al);e.push(b.em)}
   if(i<N){const k=i*2;id.push(k,k+1,k+2,k+1,k+3,k+2)}}
  put(layer(b.tex,b.z),pos,q,c,e,id)}
 // particles: born once from the recorded bursts, then moved in closed form per call (small fixed steps)
 let seed=11;const R=()=>{seed=(seed*16807)%2147483647;return seed/2147483647};const parts=[];
 for(const f of D.frames)for(const b of f.bursts)for(let i=0;i<b.n;i++){const d=V(b.d),x=new T.Vector3(1,0,0).cross(d);if(x.lengthSq()<1e-4)x.set(0,0,1);x.normalize();const y=d.clone().cross(x);const sp=b.spread*Math.PI/180;
  const dir=d.clone().applyAxisAngle(x,(R()*2-1)*sp).applyAxisAngle(y,(R()*2-1)*sp);parts.push({b,t0:f.t,life:mix(b.life[0],b.life[1],R()),p:V(b.p),v:dir.multiplyScalar(mix(b.speed[0],b.speed[1],R())),rot:R()*6.28})}
 function place(o,a){const p=o.p.clone(),v=o.v.clone(),h=1/120;for(let s=0;s<a;s+=h){v.addScaledVector(V(o.b.acc),h);v.multiplyScalar(Math.pow(.5,o.b.drag*h));p.addScaledVector(v,h)}return[p,v]}
 function particles(t){const by={};for(const o of parts){const a=t-o.t0;if(a<0||a>=o.life)continue;const k=o.b.tex+'|'+o.b.z;(by[k]=by[k]||[]).push([o,a])}
  for(const k in by){const pos=[],q=[],c=[],e=[],id=[];for(const[o,a]of by[k]){const b=o.b,u=a/o.life,[p,v]=place(o,a);const to=cam.position.clone().sub(p).normalize();let up=b.vel&&v.lengthSq()>.01?v.clone().projectOnPlane(to).normalize():new T.Vector3(0,1,0).projectOnPlane(to).normalize();const sd=up.clone().cross(to).normalize();
    if(b.turn&&!b.vel){const w=(o.rot/3.14-1)*b.turn*Math.PI/180;up.applyAxisAngle(to,w);sd.applyAxisAngle(to,w)}const s=at(b.size,u)[0]*.9,sx=Math.pow(2,-(b.sq||0)),sy=1/sx,col=lin(at(b.col,u)).map(v=>v*(b.br||1)).map(v=>(D.tex[b.tex]=='dust_puff.png'&&b.lit!==0)?v*(night?.03:.35):v*(1-(b.lit||0)*(night?.75:.12))),al=(1-at(b.alpha,u)[0])*((D.tex[b.tex]=='dust_puff.png'&&b.lit!==0)?.12:1);p.addScaledVector(to,b.z);let q0=[0,1,0,1];if(b.flip){const n=b.flip,i=Math.min(n*n-1,Math.floor(u*n*n)),fx=i%n,fy=Math.floor(i/n);q0=[fx/n,(fx+1)/n,1-(fy+1)/n,1-fy/n]}
    const k0=pos.length/3;for(const[x,y]of[[-1,-1],[1,-1],[1,1],[-1,1]]){const w=p.clone().addScaledVector(sd,x*s*sx).addScaledVector(up,y*s*sy);pos.push(w.x,w.y,w.z);q.push(x<0?q0[0]:q0[1],y<0?q0[2]:q0[3]);c.push(...col,al);e.push(b.em)}id.push(k0,k0+1,k0+2,k0,k0+2,k0+3)}
   const[n,z]=k.split('|');put(layer(n,+z),pos,q,c,e,id)}}
 const lights=[0,1,2,3].map(()=>{const l=new T.PointLight('#fff',0,16,1.2);sc.add(l);return l});
 // skinned meshes: the vertices follow the recorded joints
 let S=null,meshes=[];if(D.frames.some(f=>f.meshes.length)){S=await (await fetch('splashes.json')).json();
  const env=new T.Scene();env.background=new T.Color(night?'#1b1a2a':'#b4aed0');{const m=new T.Mesh(new T.SphereGeometry(40,24,12,0,6.3,1.75,1.4),new T.MeshBasicMaterial({color:night?'#0b0f0c':'#5f6b45',side:T.DoubleSide}));env.add(m);const u=new T.Mesh(new T.SphereGeometry(5),new T.MeshBasicMaterial({color:'#fff4e0'}));u.position.set(-17,16,7);if(!night)env.add(u)}
  const pm=new T.PMREMGenerator(window.gl);var envMap=pm.fromScene(env).texture}
 const inv={};const skins=f=>{f.meshes.forEach((m,i)=>{const d=S[m.mesh],g=m.mesh.endsWith('Glow');let o=meshes[i];if(!o||o.name!==m.mesh){if(o)sc.remove(o);const geo=new T.BufferGeometry();geo.setIndex(d.f.flat());geo.setAttribute('position',new T.Float32BufferAttribute(d.v.flat(),3));geo.setAttribute('normal',new T.Float32BufferAttribute(d.n.flat(),3));if(d.uv)geo.setAttribute('uv',new T.Float32BufferAttribute(d.uv.flat(),2));
    o=new T.Mesh(geo,g?new T.MeshBasicMaterial({transparent:true}):new T.MeshStandardMaterial({roughness:.28,metalness:0,envMap,envMapIntensity:night?.5:.9,transparent:true}));if(m.tex){o.material.side=T.DoubleSide;const tx=tex[m.tex];o.material.onBeforeCompile=s=>{s.uniforms.skin={value:tx};s.vertexShader='varying vec2 vS;\n'+s.vertexShader.replace('#include <begin_vertex>','#include <begin_vertex>\nvS=uv;');s.fragmentShader='uniform sampler2D skin;varying vec2 vS;\n'+s.fragmentShader.replace('#include <color_fragment>','#include <color_fragment>\nvec4 sk=texture2D(skin,vS);diffuseColor.rgb=mix(diffuseColor.rgb,sk.rgb,sk.a);')}}o.name=m.mesh;o.frustumCulled=false;o.renderOrder=g?3:4;sc.add(o);meshes[i]=o}
   o.visible=true;o.material.color.setRGB(...m.col,T.SRGBColorSpace);o.material.opacity=1-m.tr;const P=o.geometry.attributes.position.array,N=o.geometry.attributes.normal.array;
   for(let v=0;v<d.v.length;v++){let x=0,y=0,z=0,a=0,b=0,c=0;for(let k=0;k<4;k++){const w=d.w[v][k];if(!w)continue;const B=m.bones[d.j[v][k]],r=d.rest[d.j[v][k]],q=[d.v[v][0]-r[0],d.v[v][1]-r[1],d.v[v][2]-r[2]],n=d.n[v];
     x+=w*(B[0]+B[3]*q[0]+B[6]*q[1]+B[9]*q[2]);y+=w*(B[1]+B[4]*q[0]+B[7]*q[1]+B[10]*q[2]);z+=w*(B[2]+B[5]*q[0]+B[8]*q[1]+B[11]*q[2]);
     a+=w*(B[3]*n[0]+B[6]*n[1]+B[9]*n[2]);b+=w*(B[4]*n[0]+B[7]*n[1]+B[10]*n[2]);c+=w*(B[5]*n[0]+B[8]*n[1]+B[11]*n[2])}
    P.set([x,y,z],v*3);const l=Math.hypot(a,b,c)||1;N.set([a/l,b/l,c/l],v*3)}
   o.geometry.attributes.position.needsUpdate=true;o.geometry.attributes.normal.needsUpdate=true});for(let i=f.meshes.length;i<meshes.length;i++)meshes[i].visible=false};
 const shaft=D.stick?new T.Mesh(new T.CylinderGeometry(.07,.09,1,8),new T.MeshStandardMaterial({color:'#4a3a2c'})):null;if(shaft)sc.add(shaft); // --stab: the spear itself
 const stick=t=>{const p=D.stick[Math.max(0,Math.min(D.stick.length-1,Math.round(t*D.fps)))],b=V(p.slice(0,3)),e=V(p.slice(3)),d=e.clone().sub(b),l=d.length()+2;d.normalize();shaft.scale.set(1,l,1);shaft.position.copy(e).addScaledVector(d,-l/2);shaft.quaternion.setFromUnitVectors(new T.Vector3(0,1,0),d)};
 const solid=t=>{const g=new T.BufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute(t.flat(2),3));g.computeVertexNormals();return g},A_=[-.5,-.5,-.5],B_=[.5,-.5,-.5],C_=[.5,-.5,.5],D_=[-.5,-.5,.5],E_=[-.5,.5,.5],F_=[.5,.5,.5],G_=[.5,.5,-.5];
  // Roblox's shapes: block, wedge, corner wedge, ball, cylinder (along x)
  const stoneBox=[new T.BoxGeometry(1,1,1),solid([[A_,B_,C_],[A_,C_,D_],[A_,E_,F_],[A_,F_,B_],[D_,C_,F_],[D_,F_,E_],[A_,D_,E_],[B_,F_,C_]]),solid([[A_,B_,C_],[A_,C_,D_],[A_,G_,B_],[B_,G_,C_],[C_,G_,D_],[D_,G_,A_]]),new T.SphereGeometry(.5,10,7),new T.CylinderGeometry(.5,.5,1,18).rotateZ(Math.PI/2)],stones=[];// pictures on the front (-z) and back of a flat piece: 2 ruled linen in front, 3 behind, 4 both, 5 a face in front
  const facePic=(()=>{const c=document.createElement('canvas');c.width=c.height=64;const g=c.getContext('2d');g.fillStyle='#1d1715';g.fillRect(16,20,8,15);g.fillRect(40,20,8,15);return new T.CanvasTexture(c)})(),linen=Object.keys(D.tex).find(k=>D.tex[k]=='wish_sheet.png');
  const skin=(o,k,clear)=>{for(const s of[0,1]){const on=s?k==3||k==4:k==2||k==4||k==5;o.skins??=[];let p=o.skins[s];if(!p){if(!on)continue;p=o.skins[s]=new T.Mesh(new T.PlaneGeometry(1,1),new T.MeshStandardMaterial({transparent:true,roughness:1,polygonOffset:true,polygonOffsetFactor:-2}));p.position.z=s?.52:-.52;if(!s)p.rotation.y=Math.PI;o.add(p)}p.visible=on;if(on){const m=k==5?facePic:tex[linen];if(p.material.map!==m){p.material.map=m;p.material.needsUpdate=true}p.material.opacity=1-clear}}};
  const stoneDraw=L=>{L.forEach((a,i)=>{let o=stones[i];if(!o){o=new T.Mesh(stoneBox[0],new T.MeshStandardMaterial({roughness:1,transparent:true,flatShading:true,side:T.DoubleSide}));sc.add(o);stones.push(o)}o.visible=true;o.geometry=stoneBox[a[16]||0];o.material.color.setRGB(a[12],a[13],a[14],T.SRGBColorSpace);o.material.opacity=1-a[15];const x=V(a.slice(3,6)),y=V(a.slice(6,9));o.position.set(a[0],a[1],a[2]);o.setRotationFromMatrix(new T.Matrix4().makeBasis(x,y,x.clone().cross(y)));o.scale.set(a[9],a[10],a[11]);skin(o,a[17]||0,a[15]);if(a[17]==1&&!o.rim){o.rim=new T.Mesh(o.geometry,new T.MeshBasicMaterial({color:'#5a3bff',side:T.BackSide,fog:false}));o.add(o.rim)}if(o.rim){o.rim.visible=a[17]==1;o.rim.geometry=o.geometry;o.rim.scale.set(1+.09/a[9],1+.09/a[10],1+.09/a[11])}});for(let i=L.length;i<stones.length;i++)stones[i].visible=false};
 return t=>{used=0;const f=D.frames[Math.max(0,Math.min(D.frames.length-1,Math.round(t*D.fps)))];if(shaft)stick(t);f.beams.forEach(b=>beam(b,t));particles(t);stoneDraw(f.stones||[]);
  lights.forEach((l,i)=>{const b=f.lights[i];l.intensity=b?b.b*5:0;if(b){l.position.set(...b.p);l.color.setRGB(...b.col,T.SRGBColorSpace);l.distance=b.r}});
  skins(f);for(let i=used;i<pool.length;i++)pool[i].visible=false};
}
