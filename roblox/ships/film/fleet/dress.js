// What stands on a ship of the fleet besides her model: lit lamps, cold light in ghostwood, people for scale, vapour under a hull that never touches the sea.
window.dress=async(j,s)=>{const k=K,T=k.T,by={};j.traverse(q=>{by[q.name]=q});const o=s.dress||{};
 const mat=(n,f)=>j.traverse(m=>{if(m.isMesh&&(m.material.name===n||m.name.startsWith(n)||m.parent?.name.startsWith(n)))f(m)});
 mat('Lamp',m=>{m.material=new T.MeshBasicMaterial({color:o.lamp||'#ff5a30'})});mat('Glow',m=>{m.material=new T.MeshBasicMaterial({color:o.window||'#e89a4c'})});
 mat('Panes',m=>{m.material=new T.MeshBasicMaterial({color:o.pane||'#9fc4cc',transparent:true,opacity:.62,side:T.DoubleSide,depthWrite:false})});
 for(const [n,c] of Object.entries(o.tone||{}))mat(n,m=>{m.material.color.setRGB(...c)});
 mat('Sail',m=>{m.receiveShadow=false});
 if(o.sails)mat('Sail',m=>{m.material.color.setRGB(...o.sails)});
 mat('Seam',m=>{m.material=new T.MeshBasicMaterial({color:o.seam||'#a9dcea'});m.castShadow=false});
 if(o.vapour){const c=document.createElement('canvas');c.width=c.height=128;const x=c.getContext('2d'),g=x.createRadialGradient(64,64,0,64,64,64);g.addColorStop(0,'rgba(255,255,255,.55)');g.addColorStop(.5,'rgba(255,255,255,.2)');g.addColorStop(1,'rgba(255,255,255,0)');x.fillStyle=g;x.fillRect(0,0,128,128);const tx=new T.CanvasTexture(c);
  const r=(n,q)=>{const v=Math.sin(n*12.98+q*78.2)*43758.5;return v-Math.floor(v)};for(let i=0;i<120;i++){const z=-150+310*r(i,1),w=(1-Math.pow(Math.abs(z)/170,2))*16,m=new T.Sprite(new T.SpriteMaterial({map:tx,color:o.vapour,transparent:true,opacity:.20+.16*r(i,2),depthWrite:false}));m.scale.set(34+34*r(i,3),7+6*r(i,4),1);m.position.set((r(i,5)-.5)*2.6*w,1+3*r(i,6),z);j.add(m)}}
 const L=window.lampU,ls=(o.lights||[]).map(([x,y,z,pw,r,c])=>{const l=new T.PointLight(new T.Color(c||'#ff8f45'),pw,r,1);l.position.set(x,y,z);j.add(l);return l});
 const work=await crewAboard(j,o.crew||[]);window.crewWork=work;
 const was=window.step2;window.step2=(t=0)=>{was(t);j.updateWorldMatrix(true,true);work(t);if(o.each)o.each(t)}};
