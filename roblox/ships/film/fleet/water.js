// The water a ship throws up in a film, from the game's own ShipSplash (splash.luau): read() takes its lines, sea() writes the ship's track for the sea thread's viewer so that their wake and churn follow it, draw() runs in the page.
const fs=require('fs'),HOME=process.env.HOME+'/w/';
exports.read=(text,s)=>{const o={at:[],events:[],track:[]};for(const l of text.trim().split('\n')){const a=l.slice(2);if(l[0]=='F')o.faces=a.split(' ').map(Number);else if(l[0]=='T'){const[w,h,x]=a.split(' ');o.picture=[+w,+h,x]}else if(l[0]=='C')o.at.push(a.split(' ').map(Number));else o.track.push(a.split(' ').map(Number))}
 s.splash=o;s.track=o.track;return o.track.filter(r=>r[0]>=0).map(r=>r.slice(1))};
exports.sea=(s,T0,size,name)=>{const g=s.ship,c=Math.cos(g.yaw),n=Math.sin(g.yaw);
 fs.writeFileSync(HOME+'track_'+name+'.luau','return {start='+Math.round(T0*24)+',list={'+s.track.filter(r=>r[0]>=-150).map(r=>{const X=g.x+c*r[10],Z=g.z-n*r[10];return `[${r[0]}]={${X},${Z},${r[4]},${r[5]},${r[6]},${r[7]},${r[9]}}`}).join(',')+'}}');
 let d=fs.readFileSync(HOME+'dump.luau','utf8');const put=(a,b)=>{if(!d.includes(a))throw Error('viewer changed: '+a);d=d.replace(a,b)};
 put('g:follow(v[4],v[5])',`g:follow(v[4],v[5])
local TR,churn=require('./track_${name}'),require('./run/SeaChurn').new() g.churn=churn local me={yaw=v[15],speed=v[16],length=${size[0]},beam=${size[1]},splash=true}
local function track(f) local r=TR.list[TR.start+f] if r then me.x,me.z,me.slam,me.dig,me.port,me.star,me.fore=r[1],r[2],r[3],r[4],r[5],r[6],r[7] churn:step(v[6]+f*v[7],{me}) end end
for f=-150,-1 do track(f) end`);
 d=d.replace(/if v\[13\] then local T=f\*v\[7\] g\.ships=\{\{.*?\}\} end/,'track(f) g.ships={me}');if(!d.includes('g.ships={me}'))throw Error('viewer changed: ships');
 fs.writeFileSync(HOME+'dump_'+name+'.luau',d)};
exports.page=()=>{window.splashIn=s=>{const k=K,T=k.T,w=s.splash,N=w.at[0].length/6,[W,H,hex]=w.picture,g=new T.BufferGeometry(),P=new Float32Array(N*3),U=new Float32Array(N*2),A=new Float32Array(N*4),tint=s.foam||[1,.99,.96];
 const D=new Uint8Array(W*H*4);for(let i=0;i<D.length;i++)D[i]=parseInt(hex.substr(i*2,2),16);const tx=new T.DataTexture(D,W,H);tx.colorSpace=T.NoColorSpace;tx.wrapS=T.RepeatWrapping;tx.wrapT=T.ClampToEdgeWrapping;tx.magFilter=T.LinearFilter;tx.minFilter=T.LinearMipmapLinearFilter;tx.generateMipmaps=true;tx.anisotropy=8;tx.needsUpdate=true;
 g.setAttribute('position',new T.BufferAttribute(P,3));g.setAttribute('uv',new T.BufferAttribute(U,2));g.setAttribute('color',new T.BufferAttribute(A,4));g.setIndex(w.faces);const m=new T.Mesh(g,k.fogged(new T.MeshBasicMaterial({map:tx,vertexColors:true,transparent:true,side:T.DoubleSide,depthWrite:false})));m.frustumCulled=false;m.renderOrder=4;m.position.set(s.ship.x,0,s.ship.z);k.S.add(m);
 window.splashAt=t=>{const a=w.at[Math.max(0,Math.min(w.at.length-1,Math.round(t*24)))];for(let i=0;i<N;i++){P[i*3]=a[i*6];P[i*3+1]=a[i*6+1];P[i*3+2]=a[i*6+2];U[i*2]=a[i*6+3];U[i*2+1]=a[i*6+4];A[i*4]=tint[0];A[i*4+1]=tint[1];A[i*4+2]=tint[2];A[i*4+3]=a[i*6+5]}for(const n in g.attributes)g.attributes[n].needsUpdate=true;}}};
