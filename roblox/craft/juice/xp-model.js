// Monte Carlo of the reworked active mining (PR 80) for a "normal" player
const ores={Coal:[1,12,1,40],Copper:[1,15,1,40],Iron:[10,30,1,55],Lead:[15,35,2,60],Silver:[20,45,2,65],ColdIron:[35,70,3,85],Gold:[40,80,3,80],Amethyst:[45,90,3,90],Sapphire:[50,100,3,95],Obsidian:[50,105,3,80],Emerald:[55,115,4,105],Ruby:[60,130,4,115],Platinum:[65,150,4,120],Diamond:[70,165,4,135],Mithral:[75,190,4,140],Adamante:[85,240,5,190],GlacialObsidian:[95,320,7,230]};
const picks=[[1,1],[10,2],[20,3],[35,4],[60,6],[80,8],[90,9]];
const A={hpMult:3,weak:0.6,spot:3,step:0.18,cmax:10,pm:1.6,pc:2,crit:(l)=>Math.min(0.2,0.04+0.0015*l),cm:2,heat:[[0,0,1],[3,1,1.1],[6,2,1.25],[10,3,1.5]]};
const P={interval:0.6,acc:0.85,perfect:0.3,walk:7}; // seconds per strike, on-spot share, perfect share of on-spot hits, s between veins
const args=process.argv.slice(2); if(args[0]) Object.assign(P,JSON.parse(args[0]));
function xpFor(L){let s=0;for(let l=1;l<L;l++)s+=Math.floor(l+300*Math.pow(2,l/7));return Math.floor(s/4);}
function best(level){let o=null;for(const [k,v] of Object.entries(ores)){if(v[0]<=level&&v[2]<=6&&(!o||v[1]>ores[o][1]))o=k}let p=1;for(const [l,pw] of picks)if(l<=level&&pw<=8)p=pw;return [o,p];}
function vein(level,ore,power){const [,xp,,hp]=ores[ore];let h=hp*A.hpMult,c=0,bestc=0,t=0,per=0,last=false;
 while(h>0){t+=P.interval;let d;if(Math.random()<P.acc){const pf=Math.random()<P.perfect,cr=Math.random()<A.crit(level);d=power*A.spot*(1+A.step*Math.min(c,A.cmax));if(pf){d*=A.pm;per++}if(cr)d*=A.cm;c+=pf?A.pc:1;bestc=Math.max(bestc,c);last=pf}else{d=power*A.weak;c=0;last=false}h-=d}
 let tier=0;A.heat.forEach((x,i)=>{if(bestc>=x[0])tier=i});let n=3+Math.floor(Math.random()*3);for(let i=0;i<3;i++)if(Math.random()<0.3)n++;n+=A.heat[tier][1]+Math.floor(per/3)+(last?1:0);
 return {t:t+P.walk,xp:xp*n*A.heat[tier][2],n,tier};}
function rate(level){const [o,p]=best(level);let T=0,X=0,N=0;for(let i=0;i<4000;i++){const v=vein(level,o,p);T+=v.t;X+=v.xp;N+=v.n}return {o,p,xph:X/T*3600,orePerVein:N/4000,secPerVein:T/4000};}
const bands=[[1,20,8000],[20,40,20000],[40,60,50000],[60,80,120000],[80,90,190000],[90,100,220000]];
let hours=0;const out=[];
for(const [a,b,target] of bands){let h=0;for(let L=a;L<b;L++){const r=rate(L);h+=(xpFor(L+1)-xpFor(L))/r.xph}hours+=h;const m=rate(Math.floor((a+b)/2));out.push(`${a}-${b}: mid L${Math.floor((a+b)/2)} ${m.o} pick${m.p} ${Math.round(m.xph)} xp/h (target ${target}), ${m.secPerVein.toFixed(1)} s/vein, ${m.orePerVein.toFixed(1)} ore; band ${h.toFixed(1)} h, reach ${b} at ${hours.toFixed(1)} h`)}
console.log(out.join("\n"));console.log("xp to 100:",xpFor(100));
