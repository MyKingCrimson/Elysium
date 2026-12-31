// mining XP fit for the reworked minigame (proposal v2): heat carries to the next vein, crits rise with heat
const ores={Coal:[1,12,1,40],Copper:[1,15,1,40],Iron:[10,30,1,55],Lead:[15,35,2,60],Silver:[20,45,2,65],ColdIron:[35,70,3,85],Gold:[40,80,3,80],Amethyst:[45,90,3,90],Sapphire:[50,100,3,95],Obsidian:[50,105,3,80],Emerald:[55,115,4,105],Ruby:[60,130,4,115],Platinum:[65,150,4,120],Diamond:[70,165,4,135],Mithral:[75,190,4,140],Adamante:[85,240,5,190],GlacialObsidian:[95,320,7,230]};
const picks=[[1,1],[10,2],[20,3],[35,4],[60,6],[80,8]];
const J={pm:1.6,pc:2,cm:2,crit:(l,t)=>Math.min(0.2,0.04+0.0015*l)+0.02*t,heat:[[0,0],[3,0],[6,1],[10,2]],perOre:4,finish:1};
const P={interval:0.6,acc:0.85,perfect:0.3,walk:7,down:1.2};
function xpFor(L){let s=0;for(let l=1;l<L;l++)s+=Math.floor(l+300*Math.pow(2,l/7));return Math.floor(s/4);}
function best(level){let o=null;for(const [k,v] of Object.entries(ores)){if(v[0]<=level&&v[2]<=6&&(!o||v[1]>ores[o][1]))o=k}let p=1;for(const [l,pw] of picks)if(l<=level)p=pw;return [o,p];}
const tierOf=c=>{let t=0;J.heat.forEach((x,i)=>{if(c>=x[0])t=i});return t};
function run(level,veins){const [o,p]=best(level);const [,xp,,hp]=ores[o];let T=0,X=0,N=0,start=0;
 for(let v=0;v<veins;v++){let h=hp*3,c=start,bc=c,t=0,per=0,last=false;
  while(h>0){t+=P.interval;let d;if(Math.random()<P.acc){const pf=Math.random()<P.perfect;d=p*3*(1+0.18*Math.min(c,10));if(pf){d*=J.pm;per++}if(Math.random()<J.crit(level,tierOf(c)))d*=J.cm;c+=pf?J.pc:1;bc=Math.max(bc,c);last=pf}else{d=p*0.6;c=0;last=false}h-=d}
  const tier=tierOf(bc);let n=3+Math.floor(Math.random()*3);for(let i=0;i<3;i++)if(Math.random()<0.3)n++;n+=J.heat[tier][1]+Math.floor(per/J.perOre)+(last?J.finish:0);
  start=J.heat[Math.max(0,tier-1)][0]; // the heat carries, one step cooler
  T+=(t+P.walk)*P.down;X+=xp*n;N+=n}
 return {o,p,xph:X/T*3600,ore:N/veins,s:T/veins};}
module.exports={ores,J,P,xpFor,best,run};
if(require.main===module){
 const pts=JSON.parse(process.argv[2]||'[[1,6000],[10,8000],[30,18000],[50,40000],[60,60000],[70,120000],[85,190000],[95,220000],[100,230000]]');
 const target=L=>{for(let i=1;i<pts.length;i++)if(L<=pts[i][0]){const [a,x]=pts[i-1],[b,y]=pts[i];return Math.exp(Math.log(x)+(Math.log(y)-Math.log(x))*(L-a)/(b-a))}return pts[pts.length-1][1]};
 const spans={};for(let L=1;L<100;L++){const [o]=best(L);(spans[o]=spans[o]||[]).push(L)}
 const nx={};for(const [o,ls] of Object.entries(spans)){const mid=ls[Math.floor(ls.length/2)];const r=run(mid,3000);nx[o]=Math.max(1,Math.round(ores[o][1]*target(mid)/r.xph))}
 const old={};for(const o in ores)old[o]=ores[o][1];
 for(const o in nx)ores[o][1]=nx[o];
 // ores never best: keep their place between neighbours by value of xp per level
 ores.Coal[1]=Math.max(1,Math.round(old.Coal*nx.Copper/old.Copper));ores.Sapphire[1]=Math.round((nx.Amethyst+nx.Obsidian)/2+1);ores.GlacialObsidian[1]=Math.round(old.GlacialObsidian*nx.Adamante/old.Adamante);
 console.log(Object.entries(ores).map(([k,v])=>`${k} ${old[k]}->${v[1]}`).join(", "));
 let h=0;const marks=[20,40,60,80,90,100];let out=[];for(let L=1;L<100;L++){h+=(xpFor(L+1)-xpFor(L))/run(L,1500).xph;if(marks.includes(L+1))out.push(`L${L+1} ${h.toFixed(1)}h`)}
 console.log(out.join("  "));
 for(const L of [10,30,50,70,85,95]){const r=run(L,3000);console.log(`L${L} ${r.o} ${Math.round(r.xph)} xp/h, ${r.ore.toFixed(1)} ore/vein, ${r.s.toFixed(1)} s/vein`)}
}
