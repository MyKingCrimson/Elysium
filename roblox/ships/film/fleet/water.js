// The water round a ship in a film, from the game's own ShipWash (splash.luau, washrun.luau): plan() writes the scene for them, read() takes their numbers, sea() lets the sea thread's viewer raise the sea's own surface with it, page() draws in the browser.
const fs=require('fs'),HOME=process.env.HOME+'/w/';
exports.plan=(s,name,id,F0,N)=>{const g=s.ship,h=s.helm,b=s.dress?.bank;const t=`return {x=${g.x},z=${g.z},yaw=${g.yaw},v=${g.v},t=${s.t},rough=${s.rough||1},id='${id}',level=${s.level??3},pace={${(s.pace||[4,4,0,0]).join(',')}},eye={${-h[0]},${h[1]},${h[2]}},row=${b?'true':'nil'},rowAt=${b?b.at:0}}`;fs.writeFileSync(HOME+'scene_'+name+'.luau',t);return['scene_'+name,F0,N||1].map(String)};
exports.read=(buf,s,name)=>{let o=0;const line=()=>{const e=buf.indexOf(10,o),l=buf.toString('latin1',o,e);o=e+1;return l};const h=line().slice(2).split(' ').map(Number),[corners,,sw,sh,fs_,first,many]=h,faces=line().slice(2).split(' ').map(Number),ride=[],parts=[];const size=corners*36+1+sw*sh*4+1+fs_*fs_*4+1;
 for(let i=0;i<many;i++){ride[first+i]=line().slice(2).split(' ').map(Number);line();parts.push(buf.subarray(o,o+size));o+=size}for(let i=0;i<first;i++)ride[i]=ride[first];
 fs.writeFileSync(name+'.wash',Buffer.concat(parts));s.wash={corners,sw,sh,fs:fs_,first,many,size,faces};return ride.map(r=>[...r.slice(0,5),r[5],0,0,0,r[6],r[7]])};
exports.sea=(s,F0,name)=>{let d=fs.readFileSync(HOME+'dump.luau','utf8');const put=(a,b)=>{if(!d.includes(a))throw Error('viewer changed: '+a);d=d.split(a).join(b)};
 put('require("./run/SeaSurface")','require("./SeaSurfaceWash")');put('g:follow(v[4],v[5])',`g:follow(v[4],v[5])\nlocal R=require('./washrun')(require('./scene_${name}')) g.wash=function(x,z) return R.wash.window:rise(x,z) end`);
 put('g:update(v[6]+f*v[7],1,v[3])',`R.frame(f+${F0}) g:update(R.s.t,1,v[3])`);d=d.replace(/if v\[13\] then local T=f\*v\[7\] g\.ships=\{\{.*?\}\} end/,'');fs.writeFileSync(HOME+'dump_'+name+'.luau',d);
 let m=fs.readFileSync(HOME+'run/SeaSurface.luau','utf8');const sw=(a,b)=>{if(!m.includes(a))throw Error('sea changed: '+a);m=m.replace(a,b)};
 m=m.replace(/require\("\.\/(\w+)"\)/g,'require("./run/$1")');sw('local minL = self.cell * 2 ^ (self.level[i] - 1) * 2.5','local minL = max(self.cell * 2 ^ (self.level[i] - 1) * 2.5, 16)');
 // the raised water is the sea's own surface: same colour, same light, its thin crest lets light through
 sw('local rim = edge[i]','local up = 0\n\t\t\tif self.wash and self.level[i] <= 2 then local h = self.wash(x, z) up = h y += h fold += max(h, 0) * 0.09 end\n\t\t\tlocal rim = edge[i]');
 fs.writeFileSync(HOME+'SeaSurfaceWash.luau',m)};
exports.page=()=>{window.washIn=async(s,name)=>{const k=K,T=k.T,w=s.wash,N=w.corners,g=new T.BufferGeometry(),L=window.HS.lines;
 const data=await(await fetch(name+'.wash?'+Math.random())).arrayBuffer();
 const A={position:3,normal:3,uv2:2,much:1},B={};for(const n in A){B[n]=new T.BufferAttribute(new Float32Array(N*A[n]),A[n]);g.setAttribute(n,B[n])}g.setIndex(w.faces);
 const tex=(W,H,x,y)=>{const t=new T.DataTexture(new Uint8Array(W*H*4),W,H);t.colorSpace=T.NoColorSpace;t.wrapS=x;t.wrapT=y;t.magFilter=T.LinearFilter;t.minFilter=T.LinearFilter;t.generateMipmaps=false;return t};
 const sheet=tex(w.sw,w.sh,T.ClampToEdgeWrapping,T.RepeatWrapping),foam=tex(w.fs,w.fs,T.RepeatWrapping,T.RepeatWrapping);foam.minFilter=T.LinearMipmapLinearFilter;foam.generateMipmaps=true;foam.anisotropy=8;
 const lamp=new T.Vector3(...(s.g?.lamp||[.62,.62,.70])),sunC=new T.Vector3(...(s.g?.sunC||[.62,.52,.38])),U={...k.U,sheet:{value:sheet},foamT:{value:foam},lamp:{value:lamp},sunC:{value:sunC},tone:{value:new T.Color(s.glass||'#5fa39d').convertLinearToSRGB()},white:{value:new T.Vector3(...(s.foam||[.94,.97,.96]))},mid:{value:new T.Vector2()}};
 const vs='attribute vec2 uv2;attribute float much;varying vec3 vW,vN;varying vec2 vU;varying float vM;void main(){vW=(modelMatrix*vec4(position,1.)).xyz;vN=normal;vU=uv2;vM=much;gl_Position=projectionMatrix*viewMatrix*vec4(vW,1.);}';
 // a sheet: sea-coloured and clear where it is whole, white where it breaks up; light falls through it from behind
 const m=new T.Mesh(g,new T.ShaderMaterial({uniforms:U,vertexShader:vs,side:T.DoubleSide,transparent:true,depthWrite:true,alphaTest:.02,fragmentShader:'varying vec3 vW,vN;varying vec2 vU;varying float vM;uniform sampler2D sheet;uniform vec3 lamp,sunC,tone,white;'+k.COMMON+`void main(){if(vM<.02)discard;vec4 q=vU.x<0.?vec4(1.,1.,0.,smoothstep(1.,.55,length(vec2(vU.x+2.,vU.y)))):texture2D(sheet,vU);vec3 n=normalize(vN);vec3 rel=vW-cameraPosition;if(dot(n,-rel)<0.)n=-n;n=normalize(n+vec3(0.,.7,0.));float d=dot(n,sun);
 float front=max(d,0.),through=max(-d,0.)*.75;vec3 li=lamp*1.05+sunC*(front*.8+through+.12);vec3 glass=tone*(1.05-.35*q.g);vec3 c=mix(glass,white,q.r)*li;float a=q.a*mix(.6,.97,q.r)*min(vM*1.5,1.);if(a<.03)discard;gl_FragColor=vec4(haze(c*dim,rel),a);}`}));
 m.frustumCulled=false;m.renderOrder=7;m.position.set(s.ship.x,0,s.ship.z);k.S.add(m);
 // foam lies on the sea's own corners and is carried by them
 let sea;k.S.traverse(q=>{if(q.isMesh&&q.geometry.attributes.position===k.attrs().position&&!sea)sea=q.geometry});
 const near=[];{const r=sea.attributes.rest.array,I=sea.index.array,[X,Z]=[s.cx??s.ship.x,s.cz??s.ship.z];for(let i=0;i<I.length;i+=3){if(Math.max(Math.abs(r[I[i]*2]-X),Math.abs(r[I[i]*2+1]-Z))<300)near.push(I[i],I[i+1],I[i+2])}}
 const fg=new T.BufferGeometry();for(const n in sea.attributes)fg.setAttribute(n,sea.attributes[n]);fg.setIndex(near);
 const f=new T.Mesh(fg,new T.ShaderMaterial({uniforms:U,side:T.DoubleSide,transparent:true,depthWrite:false,polygonOffset:true,polygonOffsetFactor:-3,polygonOffsetUnits:-6,vertexShader:'attribute vec2 rest;varying vec3 vW,vN;varying vec2 vR;void main(){vW=(modelMatrix*vec4(position,1.)).xyz;vN=normal;vR=rest;gl_Position=projectionMatrix*viewMatrix*vec4(vW,1.);}',
  fragmentShader:'varying vec3 vW,vN;varying vec2 vR;uniform vec2 mid;uniform sampler2D foamT;uniform vec3 lamp,sunC,white;'+k.COMMON+'void main(){vec2 o=abs(vR-mid);if(max(o.x,o.y)>122.)discard;vec4 q=texture2D(foamT,vR/256.);vec3 n=normalize(vN);if(n.y<0.)n=-n;vec3 li=lamp+sunC*max(dot(n,sun),0.);vec3 rel=vW-cameraPosition;float a=q.a*.96*smoothstep(122.,100.,max(o.x,o.y));if(a<.01)discard;gl_FragColor=vec4(haze(q.rgb*1.02*li*dim,rel),a);}'}));
 f.frustumCulled=false;f.renderOrder=6;k.S.add(f);
 const Rn=window.ride,y=s.ship.yaw;
 window.washAt=t=>{const i=Math.max(0,Math.min(w.many-1,Math.round(t*24)-w.first)),o=i*w.size,q=new Float32Array(data.slice(o,o+N*36));for(let c=0,j=0;c<N;c++,j+=9){B.position.array.set([q[j],q[j+1],q[j+2]],c*3);B.normal.array.set([q[j+3],q[j+4],q[j+5]],c*3);B.uv2.array.set([q[j+6],q[j+7]],c*2);B.much.array[c]=q[j+8]}for(const n in B)B[n].needsUpdate=true;
  let p=o+N*36+1;sheet.image.data.set(new Uint8Array(data,p,w.sw*w.sh*4));sheet.needsUpdate=true;p+=w.sw*w.sh*4+1;foam.image.data.set(new Uint8Array(data,p,w.fs*w.fs*4));foam.needsUpdate=true;
  const r=Rn[Math.min(Rn.length-1,w.first+i)][9]-46;U.mid.value.set(s.ship.x+Math.cos(y)*r,s.ship.z-Math.sin(y)*r)}}};
