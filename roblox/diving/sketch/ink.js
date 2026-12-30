// Painted 2D sketch kit: shapes, limbs, leaves, brush strokes. Needs a canvas context in G.
let G, seed=1; const R=(a=1,b)=>{seed=(seed*16807)%2147483647;const r=seed/2147483647;return b===undefined?r*a:a+r*(b-a)};
const mix=(a,b,t)=>{const p=h=>[1,3,5].map(i=>parseInt(h.substr(i,2),16));a=p(a);b=p(b);return'#'+a.map((v,i)=>Math.round(v+(b[i]-v)*t).toString(16).padStart(2,'0')).join('')};
const al=(h,a)=>h+Math.round(Math.max(0,Math.min(1,a))*255).toString(16).padStart(2,'0');
function path(p,closed=true){G.beginPath();const n=p.length,g=i=>closed?p[(i+n)%n]:p[Math.max(0,Math.min(n-1,i))];G.moveTo(...p[0]);
 for(let i=0;i<(closed?n:n-1);i++){const a=g(i-1),b=g(i),c=g(i+1),d=g(i+2),k=(b[2]||c[2])?0:1/6;
  G.bezierCurveTo(b[0]+(c[0]-a[0])*k*(b[2]?0:1),b[1]+(c[1]-a[1])*k*(b[2]?0:1),c[0]-(d[0]-b[0])*k*(c[2]?0:1),c[1]-(d[1]-b[1])*k*(c[2]?0:1),c[0],c[1])}
 if(closed)G.closePath()}
const box=p=>{const x=p.map(q=>q[0]),y=p.map(q=>q[1]);return[Math.min(...x),Math.min(...y),Math.max(...x),Math.max(...y)]};
function dab(x,y,l,w,a,c){G.save();G.translate(x,y);G.rotate(a);G.fillStyle=c;G.beginPath();G.moveTo(-l/2,-w*.2);G.lineTo(-l*.2,-w/2);G.lineTo(l/2,-w*.15);G.lineTo(l*.3,w/2);G.lineTo(-l*.4,w*.35);G.fill();G.restore()}
// o: c=[dark,mid,light], belly=colour under, n=dabs, a=angle or fn(x,y), size, ink, pat=fn
function shape(p,o){const[b0,b1,b2,b3]=box(p),[d,m,l]=o.c;G.save();path(p);const g=G.createLinearGradient(b0,b1,b0+(b2-b0)*(o.tilt||.1),b3);
 g.addColorStop(0,l);g.addColorStop(.42,m);g.addColorStop(o.belly?.68:1,d);if(o.belly)g.addColorStop(.84,o.belly);G.fillStyle=g;if(o.al)G.globalAlpha=o.al;G.fill();G.clip();
 const n=o.n??60,s=o.size||(b2-b0+b3-b1)*.06;for(let i=0;i<n;i++){const x=R(b0,b2),y=R(b1,b3),t=(y-b1)/(b3-b1);const c=R()<.5?mix(l,m,R()):mix(d,m,R());
  dab(x,y,s*R(.6,1.7),s*R(.15,.5),(typeof o.a=='function'?o.a(x,y):(o.a||0))+R(-.25,.25),al(o.belly&&t>.7?mix(o.belly,c,.25):c,R(.18,.5)))}
 if(o.pat)o.pat(b0,b1,b2,b3);
 if(!o.noedge){G.globalAlpha=1;path(p);G.lineWidth=(o.rim||s*.16);G.strokeStyle=al(d,.8);G.stroke()}
 G.restore();if(o.ink!==0){path(p);G.lineWidth=o.lw||2.4;G.lineJoin='round';G.strokeStyle=o.ink||'#15100f';G.stroke()}}
function line(p,k=14){const out=[],n=p.length,g=i=>p[Math.max(0,Math.min(n-1,i))];for(let i=0;i<n-1;i++)for(let j=0;j<k;j++){const t=j/k,a=g(i-1),b=g(i),c=g(i+1),d=g(i+2);
 out.push([0,1].map(q=>.5*(2*b[q]+(c[q]-a[q])*t+(2*a[q]-5*b[q]+4*c[q]-d[q])*t*t+(3*b[q]-a[q]-3*c[q]+d[q])*t*t*t)))}out.push(p[n-1].slice(0,2));return out}
const norm=(L,i)=>{const a=L[Math.max(0,i-1)],b=L[Math.min(L.length-1,i+1)],x=b[0]-a[0],y=b[1]-a[1],h=Math.hypot(x,y)||1;return[-y/h,x/h]};
function limb(p,w,o){const L=line(p),n=L.length,W=typeof w=='function'?w:t=>w[0]+(w[1]-w[0])*t,A=[],B=[];L.forEach((q,i)=>{const v=norm(L,i),r=W(i/(n-1));A.push([q[0]+v[0]*r,q[1]+v[1]*r]);B.unshift([q[0]-v[0]*r,q[1]-v[1]*r])});
 const poly=A.concat(B);G.save();G.beginPath();poly.forEach((q,i)=>i?G.lineTo(...q):G.moveTo(...q));G.closePath();G.fillStyle=o.c[1];G.fill();G.save();G.clip();
 L.forEach((q,i)=>{if(i==n-1)return;const v=norm(L,i),r=W(i/(n-1)),s=v[1]>0?1:-1;G.lineWidth=r*.9;G.strokeStyle=al(o.c[0],.55);G.beginPath();G.moveTo(q[0]+v[0]*r*.75*s,q[1]+v[1]*r*.75*s);const u=L[i+1];G.lineTo(u[0]+v[0]*r*.75*s,u[1]+v[1]*r*.75*s);G.stroke();
  G.lineWidth=r*.5;G.strokeStyle=al(o.c[2],.6);G.beginPath();G.moveTo(q[0]-v[0]*r*.6*s,q[1]-v[1]*r*.6*s);G.lineTo(u[0]-v[0]*r*.6*s,u[1]-v[1]*r*.6*s);G.stroke()});
 if(o.band)for(let i=0;i<n;i+=o.every||6){const v=norm(L,i),r=W(i/(n-1)),q=L[i],e=L[Math.min(n-1,i+(o.bw||2))];G.fillStyle=o.band;G.beginPath();G.moveTo(q[0]+v[0]*r,q[1]+v[1]*r);G.lineTo(e[0],e[1]);G.lineTo(q[0]-v[0]*r,q[1]-v[1]*r);G.lineTo(q[0]-(e[0]-q[0])*.4,q[1]-(e[1]-q[1])*.4);G.fill()}
 G.restore();if(o.ink!==0){G.lineWidth=o.lw||2.4;G.strokeStyle=o.ink||'#15100f';G.lineJoin='round';G.stroke()}
 if(o.dots)for(let i=3;i<n-2;i+=o.dstep||4){const v=norm(L,i),r=W(i/(n-1));G.fillStyle=o.dots;G.beginPath();G.ellipse(L[i][0]+v[0]*r*(o.dside||.7),L[i][1]+v[1]*r*(o.dside||.7),r*.32,r*.26,Math.atan2(-v[0],v[1]),0,7);G.fill();G.lineWidth=1.2;G.strokeStyle='#15100f88';G.stroke()}
 G.restore();return L}
function leaf(x,y,l,w,a,c,o={}){G.save();G.translate(x,y);G.rotate(a);const k=G.globalAlpha;shape([[0,0,1],[l*.3,-w*.5],[l*.72,-w*.36],[l,0,1],[l*.66,w*.4],[l*.28,w*.46]],{c,n:o.n??5,size:l*.25,ink:o.ink,lw:o.lw||1.6,rim:1});
 G.strokeStyle=al(c[0],.7);G.lineWidth=1.4;G.beginPath();G.moveTo(0,0);G.lineTo(l*.9,0);G.stroke();G.restore()}
function glow(x,y,r,c,a=.8){const g=G.createRadialGradient(x,y,0,x,y,r);g.addColorStop(0,al(c,a));g.addColorStop(.35,al(c,a*.35));g.addColorStop(1,al(c,0));G.save();G.globalCompositeOperation='lighter';G.fillStyle=g;G.fillRect(x-r,y-r,2*r,2*r);G.restore()}
function eye(x,y,r,c,o={}){G.save();G.translate(x,y);G.rotate(o.a||0);G.fillStyle='#120d0d';G.beginPath();G.ellipse(0,0,r*1.5,r*1.15,0,0,7);G.fill();G.fillStyle=c;G.beginPath();G.ellipse(0,r*.1,r*1.05,r*.8,0,0,7);G.fill();G.fillStyle='#0c0808';G.beginPath();o.bar?G.ellipse(0,r*.1,r*.75,r*.24,0,0,7):G.ellipse(0,r*.1,r*.34,r*.62,0,0,7);G.fill();
 G.fillStyle=o.lid||'#2a211d';G.beginPath();G.moveTo(-r*1.7,-r*.1);G.quadraticCurveTo(0,-r*1.0,r*1.7,-r*.25);G.quadraticCurveTo(0,-r*1.9,-r*1.7,-r*.1);G.fill();G.fillStyle='#ffffffcc';G.beginPath();G.arc(-r*.3,-r*.1,r*.15,0,7);G.fill();G.restore()}
function man(x,y,h,o={}){const u=h/5.5;G.save();G.translate(x,y);G.scale(o.flip?-u:u,u);G.rotate(o.a||0);const q=(c,a,b,w,t,r=0)=>{G.save();G.translate(a,b);G.rotate(r);G.fillStyle=c;G.fillRect(-w/2,0,w,t);G.restore()};
 const k=o.sil;q(k||'#3a2c22',-.35,.9,.85,2.1,o.a?.25:0);q(k||'#4b3828',.45,.9,.85,2.1,o.a?-.2:0);q(k||'#cfc4ae',0,-1.1,2,2.05);q(k||'#7a5a34',0,.75,2.05,.3);q(k||'#b9ad98',1.05,-1,.8,1.9,o.a?-1:-.4);q(k||'#b9ad98',-1.05,-1,.8,1.9,o.a?1.6:.3);q(k||'#9a6c4c',0,-2.35,1.15,1.2);q(k||'#1d1512',0,-2.55,1.35,.62);
 G.restore()}
// Planes: a shape is lit as cut facets, like the drake, instead of a soft gradient.
const hash=(x,y)=>{const s=Math.sin(x*12.9898+y*78.233)*43758.5453;return s-Math.floor(s)};
function ramp(o,t){const[d,m,l]=o.c;t=Math.max(0,Math.min(1,t));return t<.5?mix(d,m,t*2):mix(m,l,t*2-1)}
shape=function(p,o){const[b0,b1,b2,b3]=box(p),d=o.c[0],W=b2-b0,H=b3-b1,s=o.facet||Math.max(14,Math.min(40,Math.sqrt(W*H)*.115));
 const c=[...p,p[0]],out=[];const n=p.length;for(let i=0;i<n;i++){const a=p[(i-1+n)%n],b=p[i],e=p[(i+1)%n],f=p[(i+2)%n];for(let j=0;j<5;j++){const t=j/5,cr=(b[2]||e[2]);out.push([0,1].map(q=>cr?b[q]+(e[q]-b[q])*t:.5*(2*b[q]+(e[q]-a[q])*t+(2*a[q]-5*b[q]+4*e[q]-f[q])*t*t+(3*b[q]-a[q]-3*e[q]+f[q])*t*t*t)))}}
 G.save();if(o.al)G.globalAlpha=o.al;path(p);G.fillStyle=o.c[1];G.fill();G.clip();const th=Math.min(W,H)*.34;
 const at=(i,j)=>[b0+(i-.5+(j%2)*.5+(hash(i+b0,j+b1)-.5)*.75)*s,b1+(j-.5+(hash(j+b1,i+b0)-.5)*.75)*s];
 const tri=(a,b,e)=>{const x=(a[0]+b[0]+e[0])/3,y=(a[1]+b[1]+e[1])/3;let m=1e9,q=out[0];for(const k of out){const v=(k[0]-x)**2+(k[1]-y)**2;if(v<m){m=v;q=k}}m=Math.sqrt(m)||1;const ox=(q[0]-x)/m,oy=(q[1]-y)/m,k=Math.exp(-m/th);
  const lit=(-.42*ox-.9*oy)*k;let t=.5+lit*.62+(hash(x,y)-.5)*.3;let col=ramp(o,t);if(o.belly){const w=Math.max(0,Math.min(1,((y-b1)/H-.6)*4+(hash(y,x)-.5)*.5));if(w>.1)col=mix(col,mix(o.belly,d,Math.max(0,(oy*k)*.55)),w)}
  G.fillStyle=col;G.strokeStyle=col;G.lineWidth=.8;G.beginPath();G.moveTo(...a);G.lineTo(...b);G.lineTo(...e);G.closePath();G.fill();G.stroke()};
 for(let j=0;j<=H/s+2;j++)for(let i=-1;i<=W/s+2;i++){const a=at(i,j),b=at(i+1,j),e=at(i,j+1),f=at(i+1,j+1);j%2?(tri(a,b,f),tri(a,f,e)):(tri(a,b,e),tri(b,f,e))}
 if(o.pat)o.pat(b0,b1,b2,b3);G.restore();
 if(o.ink!==0){path(p);G.lineWidth=o.lw||2.4;G.lineJoin='round';G.strokeStyle=o.ink||'#15100f';G.stroke()}};
limb=function(p,w,o){const L=line(p),n=L.length,W=typeof w=='function'?w:t=>w[0]+(w[1]-w[0])*t,E=[-1,-.42,.35,1],P=L.map((q,i)=>{const v=norm(L,i),r=W(i/(n-1));return E.map(e=>[q[0]+v[0]*r*e,q[1]+v[1]*r*e])}),st=3;
 const V=L.map((q,i)=>norm(L,i));G.save();
 for(let i=0;i<n-1;i+=st){const j=Math.min(n-1,i+st);for(let k=0;k<3;k++){const m=(E[k]+E[k+1])/2,lit=-(V[i][0]*-.0+V[i][1]*1)*m*-1;let t=.5-(V[i][1]*m*.9+V[i][0]*m*.42)*.6*1;t+= (hash(i,k+n)-.5)*.26;const col=(o.band&&Math.floor(i/st)%Math.max(2,Math.round((o.every||6)/st))==0)?mix(ramp(o,t),o.band.slice(0,7),.62):ramp(o,t);
  G.fillStyle=col;G.strokeStyle=col;G.lineWidth=.8;G.beginPath();G.moveTo(...P[i][k]);G.lineTo(...P[i][k+1]);G.lineTo(...P[j][k+1]);G.lineTo(...P[j][k]);G.closePath();G.fill();G.stroke()}}
 if(o.ink!==0){G.beginPath();P.forEach((q,i)=>i>1?G.lineTo(...q[3]):G.moveTo(...q[3]));[...P].reverse().slice(0,-1).forEach(q=>G.lineTo(...q[0]));G.lineWidth=o.lw||2.4;G.strokeStyle='#15100f';G.lineJoin='round';G.stroke()}
 if(o.dots)for(let i=3;i<n-2;i+=o.dstep||4){const v=V[i],r=W(i/(n-1));G.fillStyle=o.dots;G.beginPath();G.ellipse(L[i][0]+v[0]*r*(o.dside||.7),L[i][1]+v[1]*r*(o.dside||.7),r*.32,r*.26,Math.atan2(-v[0],v[1]),0,7);G.fill();G.lineWidth=1.2;G.strokeStyle='#15100f88';G.stroke()}
 G.restore();return L};
eye=function(x,y,r,c,o={}){r*=.85;const l=o.lid||'#2a211d';G.save();G.translate(x,y);G.rotate(o.a||0);G.fillStyle='#0f0a0a';G.beginPath();[[-2.2,.35],[-1.2,-.9],[.6,-1.15],[2.3,-.1],[1.2,1.1],[-.8,1.2]].forEach(([a,b],i)=>i?G.lineTo(a*r,b*r):G.moveTo(a*r,b*r));G.fill();
 G.fillStyle=c;G.beginPath();G.ellipse(0,r*.15,r*.95,r*.68,0,0,7);G.fill();G.fillStyle='#0c0808';G.beginPath();o.bar?G.ellipse(0,r*.15,r*.7,r*.18,0,0,7):G.ellipse(0,r*.15,r*.2,r*.56,0,0,7);G.fill();
 G.fillStyle=mix(l,'#000000',.15);G.beginPath();[[-2.5,.3],[-1.3,-1.4],[.8,-1.7],[2.7,-.3],[1.1,-.35],[-.7,-.3]].forEach(([a,b],i)=>i?G.lineTo(a*r,b*r):G.moveTo(a*r,b*r));G.fill();G.fillStyle='#ffffffaa';G.beginPath();G.arc(-r*.35,0,r*.12,0,7);G.fill();G.restore()};

leaf=function(x,y,l,w,a,c,o={}){G.save();G.translate(x,y);G.rotate(a);const up=[[0,0],[l*.3,-w*.5],[l*.72,-w*.36],[l,0]],dn=[[0,0],[l*.28,w*.46],[l*.66,w*.4],[l,0]],f=(q,k)=>{G.fillStyle=k;G.beginPath();q.forEach((v,i)=>i?G.lineTo(...v):G.moveTo(...v));G.fill()};const t=Math.cos(a)>0?1:0,j=hash(x,y)*.4;
 f(up,mix(c[1],c[2],t?.35+j:j*.5));f(dn,mix(c[0],c[1],t?.35+j:.75+j*.5));f([[l*.72,-w*.36],[l,0],[l*.55,0]],mix(c[1],c[2],.6*j+.3));
 if(o.ink!==0){G.strokeStyle='#15100f';G.lineWidth=o.lw||1.6;G.lineJoin='round';G.beginPath();[...up,...dn.slice(1,3).reverse()].forEach((v,i)=>i?G.lineTo(...v):G.moveTo(...v));G.closePath();G.stroke()}G.restore()};
