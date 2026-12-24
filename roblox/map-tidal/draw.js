// node draw.js : the Wine Sands at the lowest water, today and with the new floor (drawing, not the game)
const fs=require('fs'),M=require('../look/map.js'),{H}=require('./mesh.js'),COL={Sand:'c2ad86',SandDamp:'a08c6c',SandWet:'84765f',Reef:'5f6259'};
const id='wine_sands',b=H.beaches.find(q=>q.id===id),fl=(x,z)=>b.y[Math.floor((z-H.origin[1])/20-b.row0)*b.cols+Math.floor((x-H.origin[0])/20-b.col0)];
const B=JSON.parse(fs.readFileSync(__dirname+'/'+id+'.json')),c={};for(const k in COL)c[k]=M.hex(COL[k]);const rn=i=>{const v=Math.sin(i*91.7)*43758.5;return v-Math.floor(v)};
const add=T=>{B.tris.forEach((f,i)=>T.push({p:[B.V[f[0]],B.V[f[1]],B.V[f[2]]],c:c[f[3]].map(v=>v*(.94+.12*rn(i)))}));for(const[x,z]of[[-9330,2830],[-9210,2790]]){const y=fl(x,z);for(const[w,h,o]of[[2,3,1.5],[2,2,4],[1.2,1.2,5.4]])for(const s of[-1,1])T.push({p:[[x-w/2,y+o-h/2,z],[x+w/2,y+o-h/2,z],[x+s*w/2,y+o+h/2,z]],c:M.hex('4a3a34')},{p:[[x-w/2,y+o-h/2,z],[x+w/2,y+o+h/2,z],[x-w/2,y+o+h/2,z]],c:M.hex('4a3a34')})}};
const fy=fl(-9120,2700);console.log('floor under the foot view',fy,'at -9330',fl(-9330,2830));
const V={high:{eye:[-8700,420,1500],tgt:[-9400,-30,2900],fov:62,sr:1300,far:4200},foot:{eye:[-9120,fy+6,2700],tgt:[-9420,fy-3,2930],fov:70,sr:700,far:3000}};
for(const k in V)for(const s of['now','new']){if(k==='foot'&&s==='now')continue;M.view({...V[k],abs:true,water:-26.5,look:{fogNear:1200,fogFar:6500,fog:'c8d3cf'},W:1200,H:600,SS:2,name:'../tidal/'+id+'-'+k+'-'+s,add:s==='new'?add:null})}
