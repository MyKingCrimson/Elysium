// node mesh.js [id ...]  -> <id>.json : the floor of a tidal beach as large facets, within TOL of the sea thread's heights.json
const fs=require('fs'),H=require('./heights.json'),C=H.cell,[OX,OZ]=H.origin,TOL=.5,OUT=2.5,SINK=1.5,TILE=480;
const LOW={long_strand:-27,wine_sands:-27,dalbry_flats:-30,merfolk_tables:-24,beleth_skerries:-18,silent_shore:-14};
const rnd=s=>{s=Math.sin(s*127.1+311.7)*43758.5453;return s-Math.floor(s)};
function delaunay(P){ // incremental Bowyer-Watson with a walk; P grows by add()
 const T=[],mk=(a,b,c,x,y,z)=>{T.push({v:[a,b,c],n:[x,y,z],on:true});return T.length-1};let last;
 const or=(a,b,c)=>(P[b][0]-P[a][0])*(P[c][1]-P[a][1])-(P[b][1]-P[a][1])*(P[c][0]-P[a][0]);
 const inc=(t,p)=>{const[a,b,c]=T[t].v,ax=P[a][0]-P[p][0],ay=P[a][1]-P[p][1],bx=P[b][0]-P[p][0],by=P[b][1]-P[p][1],cx=P[c][0]-P[p][0],cy=P[c][1]-P[p][1];return(ax*ax+ay*ay)*(bx*cy-cx*by)-(bx*bx+by*by)*(ax*cy-cx*ay)+(cx*cx+cy*cy)*(ax*by-bx*ay)>1e-7};
 last=mk(0,1,2,-1,-1,-1);
 const find=p=>{let t=last;for(let g=0;g<1e5;g++){const v=T[t].v;let go=-1;for(let i=0;i<3;i++)if(or(v[i],v[(i+1)%3],p)<0){go=i;break}if(go<0)return t;const n=T[t].n[go];if(n<0)return t;t=n}throw'walk'};
 const add=p=>{const s=find(p),bad=[s],seen=new Set(bad);for(let i=0;i<bad.length;i++)for(const n of T[bad[i]].n)if(n>=0&&!seen.has(n)&&inc(n,p)){seen.add(n);bad.push(n)}
  const edge=[];for(const t of bad)for(let i=0;i<3;i++){const n=T[t].n[i];if(n<0||!seen.has(n))edge.push([T[t].v[i],T[t].v[(i+1)%3],n,t])}
  for(const t of bad)T[t].on=false;const at=new Map(),made=[];for(const[a,b,n,o]of edge){const t=mk(a,b,p,n,-1,-1);if(n>=0)T[n].n[T[n].n.indexOf(o)]=t;at.set(a,t);made.push(t)}
  for(const t of made){const n=at.get(T[t].v[1]);T[t].n[1]=n;T[n].n[2]=t}last=made[0];return made};
 return{T,add,find}}
function build(b){const W=b.cols,R=b.rows,isN=(i,j)=>i>=0&&j>=0&&i<W&&j<R&&b.new[j*W+i]==='1',raw=(i,j)=>b.y[Math.max(0,Math.min(R-1,j))*W+Math.max(0,Math.min(W-1,i))];
 const D=new Int8Array(W*R).fill(9);for(let j=0;j<R;j++)for(let i=0;i<W;i++)if(isN(i,j))for(let q=-2;q<=2;q++)for(let p=-2;p<=2;p++)if(i+p>=0&&i+p<W&&j+q>=0&&j+q<R)D[(j+q)*W+i+p]=Math.min(D[(j+q)*W+i+p],Math.max(Math.abs(p),Math.abs(q)));
 const h=(i,j)=>D[j*W+i]===0?raw(i,j):raw(i,j)-SINK,px=i=>OX+(b.col0+i+.5)*C,pz=j=>OZ+(b.row0+j+.5)*C;
 const P=[[-1e4,-1e4,0],[3e4,-1e4,0],[-1e4,3e4,0]],key=new Map(),X=delaunay(P);const put=(i,j)=>{const k=j*W+i;if(key.has(k))return null;P.push([i+(rnd(k)-.5)*2e-3,j+(rnd(k+.5)-.5)*2e-3,h(i,j),i,j]);key.set(k,P.length-1);return X.add(P.length-1)};
 for(const[i,j]of[[0,0],[W-1,0],[0,R-1],[W-1,R-1]])put(i,j);for(let j=0;j<R;j+=8)for(let i=0;i<W;i+=8)if(D[j*W+i]<3)put(i,j);
 const at=(t,x,y)=>{const[a,c,d]=X.T[t].v.map(q=>P[q]),k=(c[0]-a[0])*(d[1]-a[1])-(d[0]-a[0])*(c[1]-a[1]),u=((x-a[0])*(d[1]-a[1])-(d[0]-a[0])*(y-a[1]))/k,v=((c[0]-a[0])*(y-a[1])-(x-a[0])*(c[1]-a[1]))/k;return a[2]+u*(c[2]-a[2])+v*(d[2]-a[2])};
 P.push([0,0,0]);const Q=P.length-1;P.pop();
 const loc=(x,y)=>{P.push([x,y,0]);const t=X.find(P.length-1);P.pop();return t};let worst=0;
 for(let r=0;r<60;r++){const best=new Map();worst=0;for(let j=0;j<R;j++)for(let i=0;i<W;i++){const d=D[j*W+i];if(d>1||key.has(j*W+i))continue;const t=loc(i,j),e=Math.abs(at(t,i,j)-h(i,j))/(d?OUT:TOL);if(d===0)worst=Math.max(worst,e*TOL);if(e>1&&(!best.has(t)||best.get(t)[0]<e))best.set(t,[e,i,j])}if(!best.size)break;for(const[,i,j]of best.values())put(i,j)}
 // smoothed height tells reef heads from sand
 const S=(i,j)=>{let s=0,n=0;for(let q=-5;q<=5;q++)for(let p=-5;p<=5;p++)if(isN(i+p,j+q)){s+=raw(i+p,j+q);n++}return n?s/n:raw(i,j)};
 const tris=[];for(const t of X.T){if(!t.on||t.v.some(q=>q<3))continue;const v=t.v.map(q=>P[q]),cx=(v[0][0]+v[1][0]+v[2][0])/3,cy=(v[0][1]+v[1][1]+v[2][1])/3,near=v.filter(q=>D[q[4]*W+q[3]]===0).length,mid=D[Math.round(cy)*W+Math.round(cx)];if(!(mid===0||near>=2))continue;
  const lift=raw(Math.round(cx),Math.round(cy))-S(Math.round(cx),Math.round(cy)),y=(v[0][2]+v[1][2]+v[2][2])/3,L=LOW[b.id],k=lift>1.9&&y<-4?'Reef':y>-3?'Sand':y>L-1?'SandDamp':'SandWet';
  tris.push([t.v[0],t.v[1],t.v[2],k,Math.floor(px(cx)/TILE)+'_'+Math.floor(pz(cy)/TILE)])}
 const V=P.map(q=>q.length<5?null:[px(q[3]),q[2],pz(q[4])]);let steep=0;for(const t of tris){const a=V[t[0]],c=V[t[1]],d=V[t[2]],u=c.map((q,i)=>q-a[i]),w=d.map((q,i)=>q-a[i]),n=[u[1]*w[2]-u[2]*w[1],u[2]*w[0]-u[0]*w[2],u[0]*w[1]-u[1]*w[0]],l=Math.hypot(...n);if(n[1]<0)[t[1],t[2]]=[t[2],t[1]];const y=(a[1]+c[1]+d[1])/3;if(Math.abs(n[1])/l<Math.cos(.7)&&y>LOW[b.id])steep++}
 return{id:b.id,name:b.name,V,tris,worst,steep,cells:[...b.new].filter(c=>c==='1').length}}
module.exports={H,LOW,TILE,build};
if(require.main===module){let all=0;for(const b of H.beaches){if(process.argv[2]&&!process.argv.slice(2).includes(b.id))continue;const r=build(b),n={},m=new Set(),mt={};for(const t of r.tris){n[t[3]]=(n[t[3]]||0)+1;m.add(t[4]+t[3]);mt[t[4]]=(mt[t[4]]||0)+1}all+=r.tris.length;fs.writeFileSync(__dirname+'/'+b.id+'.json',JSON.stringify(r));console.log(b.id,'cells',r.cells,'triangles',r.tris.length,JSON.stringify(n),'tiles',Object.keys(mt).length,'meshes',m.size,'largest tile',Math.max(...Object.values(mt)),'worst',r.worst.toFixed(2),'steep above low water',r.steep)}console.log('all',all)}
