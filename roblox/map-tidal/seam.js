// step between the new floor's rim and today's ground (old export of 22 Dec: new land of 23 Dec is not in it)
const M=require('../look/map.js'),fs=require('fs'),{H}=require('./mesh.js');
for(const b of H.beaches){const W=b.cols,R=b.rows,is=(i,j)=>i>=0&&j>=0&&i<W&&j<R&&b.new[j*W+i]==='1';let n=0,big=0,mx=0,at,none=0;const seen=[];
for(let j=0;j<R;j++)for(let i=0;i<W;i++){if(!is(i,j)||b.y[j*W+i]<-14)continue;for(const[p,q]of[[1,0],[-1,0],[0,1],[0,-1]]){if(is(i+p,j+q)||i+p<0||j+q<0||i+p>=W||j+q>=R)continue;const x=H.origin[0]+(b.col0+i+p*.5+.5)*20,z=H.origin[1]+(b.row0+j+q*.5+.5)*20,g=M.ground(x,z);if(g===0){none++;continue}const y=(b.y[j*W+i]+b.y[(j+q)*W+i+p])/2,d=Math.abs(g-y);n++;if(d>2)big++;if(d>mx){mx=d;at=[x,z,+g.toFixed(1),+y.toFixed(1)]}}}
console.log(b.id,'rim points',n,'over 2 studs',big,'largest',mx.toFixed(1),JSON.stringify(at),'no ground in the export',none)}
