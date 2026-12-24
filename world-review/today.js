// today's plan of every town at one scale: footprints taken from the playtest file of 24 December
const fs=require('fs');const P={};let cur;
for(const f of ['V','Vessina Sangrata','Auramvale','Lumengard',"Siren's End",'StormWall','Arrendell','Astorre City','The City of Kairos'])for(const l of fs.readFileSync(__dirname+'/'+f+'.txt','utf8').split('\n')){if(l.startsWith('## ')){cur=l.slice(3).replace(/ \d+$/,'');P[cur]=[];continue}const a=l.split(',');if(a.length>7&&P[cur])P[cur].push({k:a[0],x:+a[1],z:+a[2],top:+a[3],w:+a[4],d:+a[5],r:+a[6],c:'#'+a[7]})}
module.exports=P;
const med=q=>{q=[...q].sort((a,b)=>a-b);return q[q.length>>1]};
const plan=(name,S,W)=>{const q=P[name],b=q.filter(o=>o.k==='b');const cx=(Math.min(...b.map(o=>o.x))+Math.max(...b.map(o=>o.x)))/2,cz=(Math.min(...b.map(o=>o.z))+Math.max(...b.map(o=>o.z)))/2;
 q.sort((a,b)=>({w:0,s:1,q:2,W:3,b:4}[a.k]-{w:0,s:1,q:2,W:3,b:4}[b.k])||a.top-b.top);
 return q.filter(o=>Math.abs(o.x-cx)*S<W/2&&Math.abs(o.z-cz)*S<W/2&&o.w<900&&o.d<900).map(o=>`<rect x="${-o.w/2}" y="${-o.d/2}" width="${o.w}" height="${o.d}" fill="${o.c}" ${o.k==='b'?'stroke="#0006" stroke-width="1"':''} transform="translate(${o.x-cx} ${o.z-cz}) rotate(${-o.r})"/>`).join('')};
module.exports.plan=plan;
if(require.main===module){const C=['Vessina Sangrata','Auramvale','Lumengard',"Siren's End",'StormWall','Arrendell','Astorre City','The City of Kairos'],V=Object.keys(P).filter(k=>!C.includes(k)&&k!=='plan');
 let s='',i=0;const cell=(n,S,W,x,y)=>{s+=`<svg x="${x}" y="${y}" width="${W}" height="${W}" viewBox="${-W/2/S} ${-W/2/S} ${W/S} ${W/S}"><rect x="-9999" y="-9999" width="19999" height="19999" fill="#6f7358"/>${plan(n,S,W)}</svg><text x="${x+8}" y="${y+22}" fill="#fff" stroke="#000" stroke-width="3" paint-order="stroke" font-family="Georgia" font-size="19">${n}</text>`};
 C.forEach((n,i)=>cell(n,.24,480,(i%4)*488,Math.floor(i/4)*488));V.forEach((n,i)=>cell(n,.48,320,(i%6)*325.4,980+Math.floor(i/6)*326));
 const H=980+Math.ceil(V.length/6)*326;fs.writeFileSync(__dirname+'/today.html',`<body style="margin:0;background:#221f1d"><svg xmlns="http://www.w3.org/2000/svg" width="1948" height="${H}">${s}</svg>`);console.log(H);
 for(const n of [...C,...V]){const b=P[n].filter(o=>o.k==='b'&&o.w<90&&o.d<90),h=b.filter(o=>o.w>=8&&o.d>=8);if(h.length)console.log(n.padEnd(22),'pieces',P[n].length,'bodies',h.length,'width med',med(h.map(o=>Math.min(o.w,o.d))),'span',Math.max(...b.map(o=>o.x))-Math.min(...b.map(o=>o.x)),'x',Math.max(...b.map(o=>o.z))-Math.min(...b.map(o=>o.z)))}}
