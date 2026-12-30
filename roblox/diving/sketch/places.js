// Eight places, 1280 x 720 each.
const P={},W=1280,H=720;
function water(cs){const g=G.createLinearGradient(0,0,0,H);cs.forEach((c,i)=>g.addColorStop(i/(cs.length-1),c));G.fillStyle=g;G.fillRect(0,0,W,H)}
function haze(c,a,y0=0,y1=H){const g=G.createLinearGradient(0,y0,0,y1);g.addColorStop(0,al(c,a*.5));g.addColorStop(1,al(c,a));G.fillStyle=g;G.fillRect(0,y0,W,y1-y0)}
function bands(c,n,a,k=.35,x0=-200,x1=W){G.save();G.globalCompositeOperation='screen';for(let i=0;i<n;i++){const x=R(x0,x1),w=R(40,150);const g=G.createLinearGradient(0,0,0,H);g.addColorStop(0,al(c,a));g.addColorStop(1,al(c,0));G.fillStyle=g;G.beginPath();G.moveTo(x,0);G.lineTo(x+w,0);G.lineTo(x+w*1.6+H*k,H);G.lineTo(x-w*.4+H*k,H);G.fill()}G.restore()}
function floor(y,c,o={}){const p=[[-60,H+60,1],[-60,y,1]];for(let i=0;i<=8;i++)p.push([i*160,y+(o.f?o.f(i*160):R(-22,22))]);p.push([W+60,y,1],[W+60,H+60,1]);shape(p,{c,facet:o.facet||44,ink:0,pat:()=>{for(let i=0;i<(o.n??70);i++){const v=R(y,H);dab(R(W),v,R(60,220)*(v-y+120)/H,R(3,11),R(-.06,.06),al(R()<.5?c[2]:c[0],.3))}}})}
function motes(c,n,r=2.6){for(let i=0;i<n;i++){G.fillStyle=al(c,R(.2,.8));G.beginPath();G.arc(R(W),R(H),R(.6,r),0,7);G.fill()}}
function put(n,x,y,s,flip,a=1,rot=0,hz){G.save();G.translate(x,y);G.rotate(rot);G.scale(flip?-s:s,s);const o=G;if(hz){const c=document.createElement('canvas');c.width=1100;c.height=760;G=c.getContext('2d');G.translate(50,90);B[n]();G.setTransform(1,0,0,1,0,0);G.globalCompositeOperation='source-atop';G.fillStyle=al(hz,a);G.fillRect(0,0,1100,760);G=o;G.drawImage(c,-50,-90)}else B[n]();G.restore()}
function vig(c,a=.55){const g=G.createRadialGradient(W/2,H*.48,H*.42,W/2,H/2,W*.66);g.addColorStop(0,al(c,0));g.addColorStop(1,al(c,a));G.fillStyle=g;G.fillRect(0,0,W,H)}
function diver(x,y,h,flip,l=1){glow(x+(flip?-h*.55:h*.55),y-h*.1,h*2.1*l,'#ffb35a',.75);man(x,y,h,{a:.35,flip});G.fillStyle='#ffd58c';G.fillRect(x+(flip?-h*.62:h*.5),y-h*.18,h*.12,h*.17)}
const quad=(p,c,o={})=>shape(p.map(q=>[q[0],q[1],1]),{c,...o});
function fish(x,y,n,sp,c,s,dir=1){for(let i=0;i<n;i++){const t=R(6.28),r=Math.sqrt(R())*sp,X=x+Math.cos(t)*r*2,Y=y+Math.sin(t)*r*.6+Math.sin(X*.02)*12;leaf(X,Y,s*R(.7,1.2)*dir,s*.4,-.1,[mix(c,'#000000',.4),c,mix(c,'#ffffff',.5)],{ink:0});}}
function kelp(x,y,h,c,sw=30,w=9){const p=[];for(let i=0;i<=6;i++)p.push([x+Math.sin(i*1.1+x)*sw*(i/6),y-h*i/6]);const L=limb(p,[w,3],{c,lw:1.4});for(let i=6;i<L.length;i+=6)leaf(L[i][0],L[i][1],h*.16,h*.045,(i%12?.5:2.7)-.35,c,{lw:1.1})}
function house(x,y,w,h,t,o={}){const pl=o.pl||['#8a7550','#d9c490','#f7ebc4'],rf=o.rf||['#5d2f1c','#b0643a','#e6a46e'],tm='#3a2616';G.save();G.translate(x,y);G.rotate(t);const d=w*.32;
 quad([[w,0],[w+d,-h*.12],[w+d,-h*1.0],[w,-h*.92]],pl.map(c=>mix(c,'#2c2a12',.45)),{facet:40});quad([[0,0],[w,0],[w,-h*.92],[w/2,-h*1.55],[0,-h*.92]],pl,{facet:40});
 quad([[w/2,-h*1.62],[w/2+d,-h*1.72],[w+d+14,-h*.98],[w+10,-h*.86]],rf,{facet:26,pat:()=>{for(let k=0;k<30;k++)dab(R(w/2,w+d),R(-h*1.7,-h*.9),R(12,26),7,.9,al(R()<.5?rf[2]:rf[0],.6))}});
 quad([[w/2-7,-h*1.64],[w/2+7,-h*1.6],[-8,-h*.86],[-18,-h*.92]],rf,{facet:26});G.strokeStyle=tm;G.lineWidth=Math.max(3,w*.04);[[0,-h*.92,w,-h*.92],[0,-h*.46,w,-h*.46],[w*.03,0,w*.03,-h*.92],[w*.97,0,w*.97,-h*.92],[w*.5,-h*.92,w*.5,-h*1.5],[w*.68,-h*.46,w*.97,-h*.9]].forEach(l=>{G.beginPath();G.moveTo(l[0],l[1]);G.lineTo(l[2],l[3]);G.stroke()});
 G.fillStyle='#231a12';G.fillRect(w*.36,-h*.43,w*.24,h*.43);G.fillRect(w*.14,-h*.8,w*.2,h*.22);G.fillRect(w*.42,-h*1.2,w*.16,h*.18);quad([[w*.6,0],[w*.74,-h*.03],[w*.74,-h*.45],[w*.6,-h*.43]],['#3a2616','#6d4a2a','#a37846'],{facet:20});for(let k=0;k<9;k++)leaf(R(0,w),-h*.92+R(8),h*R(.12,.3),h*.07,1.57+R(-.2,.2),['#3d4a1a','#7f8f35','#c6cf72'],{lw:1});G.restore()}
function apple(x,y,s,lf){const bk=['#3a2a1a','#6e5434','#a88a58'];const br=(a,b,l,w,d)=>{const e=[a[0]+Math.cos(b)*l,a[1]+Math.sin(b)*l];limb([a,[(a[0]+e[0])/2+R(-6,6),(a[1]+e[1])/2],e],[w,w*.62],{c:bk,lw:1.4});if(d>0){br(e,b-R(.35,.75),l*.74,w*.62,d-1);br(e,b+R(.35,.75),l*.74,w*.62,d-1)}else for(let k=0;k<5;k++)leaf(e[0],e[1],s*R(.16,.34),s*.07,R(6.28),lf,{lw:1})};br([x,y],-1.57+R(-.15,.15),s*.42,s*.075,3);for(let k=0;k<9;k++){const X=x+R(-s*.6,s*.6),Y=y-s*R(.75,1.4);G.fillStyle='#8a4a18';G.beginPath();G.arc(X,Y,s*.036,0,7);G.fill();G.fillStyle='#f0a845';G.beginPath();G.arc(X-1,Y-2,s*.027,0,7);G.fill()}}

P.street=()=>{water(['#f6e8a0','#c9c263','#8fa04a','#6b8040']);bands('#fff3b0',9,.5,.3);
 [[90,430,90,70],[270,420,70,60],[960,424,85,70],[1110,440,95,75]].forEach(h=>house(...h,R(-.06,.06)));haze('#a9b257',.62,0,520);
 house(150,500,150,120,-.05);house(860,505,160,130,.05);apple(480,480,120,['#5d6a22','#9fae42','#dde08a']);apple(770,470,105,['#5d6a22','#9fae42','#dde08a']);haze('#a3a94a',.28,0,560);
 floor(505,['#6c6a33','#aea75a','#e6dc94'],{f:x=>10*Math.sin(x*.01)});quad([[560,506],[680,506],[860,725],[330,725]],['#74694a','#b3a578','#e8dcae'],{facet:36,ink:0,pat:()=>{for(let i=0;i<60;i++){const y=R(510,720),k=(y-506)/214;dab(R(560-230*k,680+180*k),y,60*k+14,18*k+4,0,al(R()<.5?'#6b6140':'#f0e6bc',.45))}}});
 house(-60,690,290,215,-.07);house(985,700,300,230,.08);apple(330,690,190,['#4c5a1c','#8b9c35','#d3d977']);bands('#fff6c4',5,.4,.3);fish(690,250,46,75,'#e9b35a',20);put('leafmare',560,250,.36,false);diver(770,560,56,true,.8);motes('#fff7cf',90);vig('#3c4418',.6)};
P.barge=()=>{water(['#e7c08d','#b98a86','#7d5577','#4a2f57']);bands('#ffe0b0',7,.45,-.25,200,1400);
 for(let i=0;i<7;i++)kelp(80+i*190,560,300,['#5a3f5c','#8c6684','#bb95a4'],26,7);haze('#9b6d86',.55);
 floor(540,['#3d2747','#6d4b6b','#a98295']);
 // barge, broad river hull on her side, black iron, window of coloured glass
 G.save();G.translate(660,470);G.rotate(.13);const wd=['#2b1a1c','#644038','#a5765a'];shape([[-520,-60,1],[-430,30],[-200,86],[200,92],[420,40],[520,-90,1],[430,-70],[0,-40],[-420,-40]],{c:wd,n:0,facet:46,pat:()=>{for(let k=0;k<6;k++){G.strokeStyle='#1c1012bb';G.lineWidth=4;G.beginPath();G.moveTo(-520,-46+k*24);G.quadraticCurveTo(0,20+k*24,520,-70+k*24);G.stroke()}}});
 quad([[170,-52],[400,-72],[392,-200],[180,-190]],wd,{facet:34});quad([[150,-190],[410,-204],[430,-222],[140,-212]],['#1a1518','#38303a','#756a78'],{});
 const gl=['#f0b04a','#7fae5a','#e9dfc0','#4f9b98','#d98a4a','#8c5a92'];for(let a=0;a<4;a++)for(let b=0;b<3;b++){G.fillStyle=gl[(a*2+b)%6];G.fillRect(206+a*42,-172+b*30-a*3,36,25)}glow(290,-130,190,'#ffc06a',.7);G.strokeStyle='#17101a';G.lineWidth=5;G.strokeRect(202,-176,172,96);
 limb([[-120,-40],[-126,-190],[-110,-300]],[13,8],{c:wd});limb([[-260,-250],[-110,-240],[60,-262]],[7,5],{c:wd});quad([[-250,-246],[-110,-236],[-140,-120],[-190,-150],[-235,-90]],['#5d4550','#a88c84','#dcc6ae'],{al:.95});G.restore();
 const cask=(x,y,s,t)=>{G.save();G.translate(x,y);G.rotate(t);G.scale(s,s);shape([[-60,-36,1],[0,-50],[60,-36,1],[68,0],[60,36,1],[0,50],[-60,36,1],[-68,0]],{c:['#3f2420','#8a5a40','#cc9a6c'],facet:22,pat:()=>{[-40,-12,16,42].forEach(q=>{G.fillStyle='#211a1f';G.fillRect(q,-60,7,120)})}});G.restore()};
 [[250,610,1.1,.2],[380,640,1.3,-.3],[960,630,1.2,.5],[1090,590,.9,-.1],[880,680,1.4,.1],[150,680,1.4,-.2]].forEach(c=>cask(...c));put('kraken',480,375,.46,true);
 G.save();for(let i=0;i<9;i++){const y=590+i*16;G.fillStyle=al(i%2?'#7a4a78':'#54305c',.34);G.beginPath();G.moveTo(-10,y);for(let x=0;x<=W;x+=80)G.quadraticCurveTo(x+40,y-R(8,38),x+80,y+R(-6,8));G.lineTo(W,H);G.lineTo(0,H);G.fill()}G.restore();diver(330,230,58,false);motes('#ffe6bd',80);vig('#281433',.6)};
P.gardens=()=>{water(['#d9fbe6','#79dcc6','#38aca4','#227f86']);bands('#ffffff',9,.45,.25);
 // white merfolk stairs and towers far off
 [[200,170],[330,240],[455,150],[900,200],[1030,270],[1140,170]].forEach(([x,h])=>{shape([[x-34,470,1],[x-30,470-h*.6],[x-16,470-h],[x,470-h-46,1],[x+16,470-h],[x+30,470-h*.6],[x+34,470,1]],{c:['#8fb8a8','#e9e6cf','#ffffff'],facet:26});for(let k=0;k<4;k++){G.fillStyle='#4aa39c';G.beginPath();G.ellipse(x,470-h*(.25+k*.2),7,11,0,0,7);G.fill()}});haze('#62cdbb',.6,0,500);
 const co=[['#a4552f','#ee9358','#ffd3a0'],['#a58a22','#efcf55','#fff3b0'],['#a8a08a','#f2ead2','#ffffff'],['#1d7068','#45b89c','#b8f0d0'],['#9a5a6a','#e5a3a0','#ffe0d4']];
 const fan=(x,y,s,c)=>{for(let k=-4;k<=4;k++)limb([[x,y],[x+k*s*.1,y-s*.5],[x+k*s*.2+R(-6,6),y-s*(1-.03*k*k)]],[s*.045,s*.05],{c,lw:1.4})},shelf=(x,y,s,c)=>{for(let k=0;k<3;k++)shape([[x-s*(1-k*.22),y-k*s*.34,1],[x-s*.5,y-s*.16-k*s*.34],[x+s*.5,y-s*.17-k*s*.34],[x+s*(1-k*.2),y-k*s*.34,1],[x,y+s*.13-k*s*.34]],{c,facet:20})},clam=(x,y,s)=>{shape([[x-s,y,1],[x-s*.7,y-s*.75],[x,y-s],[x+s*.7,y-s*.75],[x+s,y,1]],{c:['#a89a84','#f1e8d4','#ffffff'],facet:18,pat:()=>{for(let k=-3;k<4;k++){G.strokeStyle='#b59a7caa';G.lineWidth=3;G.beginPath();G.moveTo(x,y);G.lineTo(x+k*s*.3,y-s);G.stroke()}}});glow(x,y-s*.08,s*.9,'#fff6df',.9);G.fillStyle='#fffaf0';G.beginPath();G.arc(x,y-s*.12,s*.23,0,7);G.fill();shape([[x-s*1.05,y,1],[x-s*.5,y+s*.36],[x+s*.5,y+s*.36],[x+s*1.05,y,1],[x,y+s*.1]],{c:['#a89a84','#e8dcc4','#ffffff'],facet:18})};
 [[430,['#a08a5c','#e2cfa0','#fff2cf']],[520,['#a58c60','#ecd8a8','#fff6d8']],[625,['#a08658','#e8d09a','#fff2cc']]].forEach(([y,c],r)=>{floor(y,c,{f:x=>12*Math.sin(x*.008+r)});G.fillStyle='#fff';const n=8-r,s=26+r*15;for(let i=0;i<n;i++){const x=60+i*(W/n)+r*40;i%2?clam(x,y+22+r*10,s):(i%4?fan(x,y+22+r*8,s*3.2,co[(i+r)%5]):shelf(x,y+22+r*8,s*1.35,co[(i+r*2+1)%5]))}if(r==0)haze('#7fd8c4',.35,0,560)});
 fish(300,210,60,85,'#ffd36a',19);fish(980,130,40,65,'#ff9d62',17,-1);put('petal',560,355,.44,false);diver(470,330,56,false,.5);motes('#ffffff',70);bands('#ffffff',4,.3,.25);vig('#0f4c55',.4)};
P.jaeger=()=>{water(['#c5ab83','#927556','#5e4736','#352720']);bands('#f1d9a8',4,.3,.15,300,900);
 const bn=['#7a6547','#cdb98f','#f8ecc9'];const rib=(x,y,h,l,w,c)=>limb([[x,y],[x-l*.9,y-h*.35],[x-l,y-h*.75],[x-l*.25,y-h*1.12]],[w,w*.4],{c,lw:2});
 const far=bn.map(c=>mix(c,'#7d6349',.62));for(let i=0;i<8;i++){rib(330+i*95,480,210+60*Math.sin(i*.45),-85,9,far)}haze('#80664b',.35);
 floor(500,['#453427','#7a614a','#ad9270']);limb([[90,590],[420,560],[800,548],[1130,500],[1230,400]],[26,20],{c:bn,band:'#8a7350',every:9});
 for(let i=0;i<8;i++){const x=300+i*108,h=270+80*Math.sin(i*.45),k=i==3||i==5?.55:1;rib(x,575-i*5,h*k,110,19-i*.5,bn);}
 // black hide and planks still on the bow
 for(let i=0;i<4;i++)quad([[900-i*8,320+i*48],[1130+i*4,270+i*54],[1136+i*4,304+i*54],[900-i*6,356+i*48]],['#17110e','#3b2d24','#77604b'],{facet:30});
 // skull at the prow: dwarf whale
 shape([[905,250],[985,196],[1080,186],[1130,130],[1205,110],[1262,150],[1275,230],[1240,300],[1160,318],[1080,286],[960,284]],{c:bn,facet:30});
 G.fillStyle='#1c130d';path([[1128,196],[1166,176],[1200,200],[1190,246],[1146,252],[1118,226]]);G.fill();path([[1010,214],[1052,206],[1060,222],[1020,232]]);G.fill();
 limb([[900,330],[1010,352],[1140,346],[1240,300]],[8,17],{c:bn});for(let k=0;k<7;k++)leaf(925+k*30,330+k*1.5,26,9,-1.5,bn,{lw:1.4});
 // lost oil still burning, amber
 [[520,560,130],[700,545,90],[250,610,110]].forEach(([x,y,r])=>{glow(x,y,r*1.7,'#ff9a3c',.85);glow(x,y-6,r*.4,'#ffe2a0',.9);shape([[x-26,y+20],[x-22,y-8],[x,y-16],[x+22,y-8],[x+26,y+20]],{c:['#2a1c12','#6c4c2c','#b98d54'],facet:14})});
 floor(640,['#33261c','#675039','#a0835d']);put('saltdrake',600,275,.42,false,1,-.05);diver(330,400,56,false);
 for(let i=0;i<190;i++){const s=R(2,7);dab(R(W),R(H),s*1.7,s,R(3),al(R()<.7?'#e8d9bb':'#2c211a',R(.35,.85)))}vig('#1c120c',.62)};
P.press=()=>{water(['#7fae5c','#2f7a4c','#12503a','#082d27']);bands('#d8f58a',6,.38,.2);const kp=['#1b3a18','#4c7a2a','#a9c25a'];
 for(let i=0;i<13;i++)kelp(R(W),560,R(420,640),kp.map(c=>mix(c,'#1d5c42',.6)),40,8);haze('#1c6446',.45);
 floor(560,['#132d1f','#33563a','#6f8c55']);const br=['#4a3a20','#93763f','#d8b96c'];
 // the vault: brick arches in ochre, cellar full of bottles
 const arch=(x,y,w,h)=>{G.fillStyle='#07201a';path([[x,y,1],[x,y-h*.6],[x+w*.18,y-h*.92],[x+w/2,y-h],[x+w*.82,y-h*.92],[x+w,y-h*.6],[x+w,y,1]]);G.fill();for(let r=0;r<5;r++)for(let c=0;c<Math.floor(w/20);c++){const X=x+12+c*20,Y=y-14-r*h*.155;if(Y<y-h*.85)continue;const col=['#3fae62','#9bd04a','#1f8f74','#cfe06a'][(r*3+c*5)%4];G.fillStyle=al(col,.9);G.beginPath();G.arc(X,Y,7,0,7);G.fill();G.fillStyle='#eaffc0';G.beginPath();G.arc(X-2,Y-2,2,0,7);G.fill();if((r+c)%5==0)glow(X,Y,46,col,.55)}
  for(let k=0;k<15;k++){const t=Math.PI*(1-k/14),X=x+w/2+Math.cos(t)*w*.56,Y=y-h*.5-Math.sin(t)*h*.58;G.save();G.translate(X,Y);G.rotate(-t+1.57);quad([[-w*.065,-20],[w*.065,-20],[w*.055,20],[-w*.055,20]],br,{facet:20,lw:1.8});G.restore()}};
 quad([[250,590],[250,300],[330,262],[520,285],[560,230],[760,250],[800,300],[985,268],[1050,330],[1050,590]],br,{facet:38,pat:()=>{for(let k=0;k<16;k++){G.strokeStyle='#33270f88';G.lineWidth=3;G.beginPath();G.moveTo(240,270+k*22);G.lineTo(1060,274+k*22);G.stroke()}for(let k=0;k<120;k++)dab(R(250,1050),R(240,600),R(20,60),R(8,18),R(3),al(kp[k%3],.55))}});
 arch(300,592,200,240);arch(560,592,210,270);arch(830,592,180,225);
 // the great screw press
 limb([[665,300],[665,120]],[17,17],{c:['#4d2e17','#a86f35','#e9b46c'],band:'#4d2e17',every:4,bw:1});quad([[560,140],[770,120],[772,84],[558,104]],['#3a2413','#7c5128','#c28d50'],{facet:26});quad([[590,300],[740,300],[752,262],[578,262]],['#3a2413','#7c5128','#c28d50'],{facet:26});
 for(let i=0;i<9;i++)kelp([40,120,205,1090,1160,1240,470,790,1010][i],720,R(480,700),kp,46,12);put('cellarer',470,440,.46,true);diver(880,395,56,true);fish(420,150,44,60,'#d6d25a',17);motes('#e6ffb0',70);vig('#03201a',.62)};
P.toll=()=>{water(['#6f6d92','#3b3a63','#25223f','#171428']);
 // lightning coming down through the water
 const bolt=(x,y,a,l,w,d)=>{let p=[[x,y]];for(let k=0;k<4;k++){x+=Math.cos(a+R(-.5,.5))*l/4;y+=Math.sin(a+R(-.5,.5))*l/4;p.push([x,y]);if(d&&R()<.6)bolt(x,y,a+R(-.9,.9),l*.55,w*.5,d-1)}G.save();G.globalCompositeOperation='lighter';[[w*3.4,.12],[w*1.6,.25],[w*.7,.95]].forEach(([q,o])=>{G.strokeStyle=al('#fbf6b8',o);G.lineWidth=q;G.lineJoin='round';G.beginPath();p.forEach((v,i)=>i?G.lineTo(...v):G.moveTo(...v));G.stroke()});G.restore()};
 G.fillStyle='#ffffff18';for(let i=0;i<9;i++){G.beginPath();G.moveTo(i*170-60,0);G.quadraticCurveTo(i*170+20,46+R(30),i*170+120,0);G.fill()}glow(700,0,520,'#f4f0a6',.55);bolt(700,-10,1.6,330,7,3);bolt(300,-10,1.4,200,4,2);
 const cu=['#1c4a45','#3f9a82','#a8e6c6'],wd=['#1b1622','#40364a','#7d7088'];
 const hull=(x,y,s,t,c)=>{G.save();G.translate(x,y);G.rotate(t);G.scale(s,s);shape([[-300,-90,1],[-250,30],[-120,80],[120,86],[250,30],[330,-130,1],[230,-86],[0,-66],[-200,-70]],{c,facet:32,pat:()=>{for(let k=0;k<7;k++){G.strokeStyle='#10282699';G.lineWidth=2.5;G.beginPath();G.moveTo(-310,-88+k*28);G.quadraticCurveTo(0,-30+k*28,335,-120+k*30);G.stroke()}for(let k=0;k<16;k++){const x=R(-280,300),y=R(-60,70);quad([[x,y],[x+R(24,52),y-5],[x+R(20,46),y+R(16,28)],[x-4,y+20]],R()<.3?['#4a2a18','#a8653a','#e2a676']:c,{facet:14,lw:1.2})}}});quad([[-296,-92],[-180,-72],[-184,-150],[-306,-172]],wd,{facet:30});[[-120,-330,.5],[60,-250,-.35],[190,-190,.3]].forEach(([a,b,t])=>{limb([[a,-60],[a+20,b*.6],[a+34,b]],[12,6],{c:wd});[.55,.85].forEach((q,k)=>{const y=b*q,X=a+24;limb([[X-90+k*30,y-60*t],[X,y],[X+70-k*30,y+46*t]],[6,3],{c:wd});if(k==0)shape([[X-84,y-56*t,1],[X+60,y+40*t,1],[X+40,y+84,1],[X+12,y+50,1],[X-14,y+96,1],[X-40,y+44,1],[X-70,y+70,1]],{c:['#3c4a55','#7f8f8c','#cfd8c4'],facet:18,al:.92})})});G.restore()};
 hull(230,430,.55,-.16,cu.map(c=>mix(c,'#34315a',.6)));hull(1090,420,.55,.2,cu.map(c=>mix(c,'#34315a',.6)));haze('#322f55',.35);floor(545,['#1d1930','#443c5e','#8a7f9e']);
 hull(700,500,1.02,.1,cu);
 // glass the lightning left in the sand
 const tree=(x,y,l,w,a,d)=>{const e=[x+Math.cos(a)*l,y+Math.sin(a)*l];glow(...e,l*.6,'#f4f0a6',.3);limb([[x,y],[(x+e[0])/2+R(-6,6),(y+e[1])/2],e],[w,w*.55],{c:['#8f8a4a','#e8e08e','#ffffff'],lw:1.6});if(d){tree(...e,l*.72,w*.58,a-R(.3,.75),d-1);tree(...e,l*.72,w*.58,a+R(.3,.75),d-1)}};
 tree(190,660,95,15,-1.5,3);tree(1090,640,85,13,-1.65,3);tree(1210,700,70,11,-1.4,2);tree(470,690,56,10,-1.6,2);
 for(let i=0;i<60;i++){const x=R(W),y=R(600,710);G.save();G.translate(x,y);G.scale(1,.45);G.fillStyle='#6fc3a4';G.beginPath();G.arc(0,0,R(4,9),0,7);G.fill();G.fillStyle='#d3f7e0';G.beginPath();G.arc(-1,-2,2.4,0,7);G.fill();G.restore()}
 put('sailspear',560,120,.5,true,1,.1);diver(940,250,56,true);motes('#f7f3c0',70);vig('#0b0818',.6)};
P.grave=()=>{water(['#ffffff','#dff1ea','#a9d3cc','#5f9a9b']);
 // the ceiling is the floor of this place: ice, pushed up in keels
 glow(880,40,620,'#ffe3c0',.7);const ic=['#8fc4c0','#e2f5ee','#ffffff'];const keel=(p,c=ic)=>shape(p.map(q=>[...q,1]),{c,facet:44,lw:1.6,ink:'#5f9a9b'});
 // held in the ice: a longship upside down and its rowers
 const fz=(c)=>mix(c,'#d5ece6',.42);G.save();G.translate(330,150);G.rotate(Math.PI-.08);shape([[-300,-120,1],[-270,-20],[-150,34],[150,36],[275,-20],[310,-130,1],[240,-30],[0,-6],[-230,-26]],{c:['#3a2a22','#80604a','#b99a78'].map(fz),facet:34});limb([[-300,-116],[-322,-160],[-290,-190],[-268,-166]],[9,5],{c:['#3a2a22','#80604a','#b99a78'].map(fz)});for(let i=0;i<7;i++){G.save();G.translate(-190+i*62,-24);man(0,-10,52,{sil:['#54706e','#6d5a4c'][i%2]});G.restore()}for(let i=0;i<7;i++){G.fillStyle=['#c99a4a','#5c8a8c','#b9764a'][i%3];G.beginPath();G.arc(-180+i*60,4,17,0,7);G.fill();G.strokeStyle='#3b4b4a';G.lineWidth=3;G.stroke()}G.restore();
 G.globalAlpha=.3;keel([[0,0],[720,0],[640,120],[560,210],[420,262],[300,244],[180,276],[60,214],[0,230]]);G.globalAlpha=1;
 keel([[640,-5],[1290,-5],[1290,150],[1180,120],[1120,230],[1040,110],[940,150],[880,90],[780,124],[720,60]]);keel([[-5,0],[90,0],[70,150],[20,310],[-5,300]]);keel([[1200,-5],[1290,-5],[1290,400],[1240,260]]);
 haze('#bfe0d8',.25);[[150,520,130],[1080,540,150]].forEach(([x,y,s])=>keel([[x-s,y+90],[x-s*.6,y-s*.5],[x-s*.1,y-s*.95],[x+s*.3,y-s*.4],[x+s*.9,y+90]],['#6fa5a3','#b9dcd3','#f4fffa']));haze('#a9d3cc',.35);
 floor(590,['#4f8284','#a3cbc3','#f0fbf5']);
 // things of the Aesir let down on chains: bronze on white
 const bz=['#5e3a16','#b87c34','#f2c878'];const ch=(x,y0,y1)=>{for(let y=y0;y<y1;y+=17){G.strokeStyle='#4b3a24';G.lineWidth=4;G.beginPath();G.ellipse(x,y,(y/17|0)%2?5:2,9,0,0,7);G.stroke()}};ch(690,60,385);
 shape([[628,470],[634,410],[690,385],[746,410],[752,470],[764,520,1],[616,520,1]],{c:bz,facet:20,pat:()=>{[436,492].forEach(y=>{G.fillStyle='#4b2e14';G.fillRect(600,y,180,6)})}});G.fillStyle='#0f3b40';G.beginPath();G.ellipse(690,462,22,17,0,0,7);G.fill();glow(690,462,60,'#ffcf7a',.8);
 [[210,650,34,'#c99a4a'],[420,672,40,'#4f8f92'],[900,655,38,'#b9764a'],[1050,685,44,'#c99a4a'],[560,690,30,'#8a5a3a']].forEach(([x,y,q,c])=>{G.save();G.translate(x,y);G.scale(1,.42);G.fillStyle=mix(c,'#000000',.5);G.beginPath();G.arc(0,12,q,0,7);G.fill();for(let k=0;k<8;k++){G.fillStyle=k%2?c:'#f2ead2';G.beginPath();G.moveTo(0,0);G.arc(0,0,q,k*.785,(k+1)*.785);G.fill()}G.strokeStyle='#2a2018';G.lineWidth=5;G.beginPath();G.arc(0,0,q,0,7);G.stroke();G.fillStyle='#d9b25e';G.beginPath();G.arc(0,-3,q*.24,0,7);G.fill();G.restore()});
 limb([[330,640],[352,560],[400,520]],[8,3],{c:bz});for(let i=0;i<9;i++)kelp(R(200,1100),720,R(60,130),['#6b5222','#b8923e','#f0d490'],14,6);
 G.save();G.translate(745,366);G.scale(.46,-.46);B.rimeox();G.restore();diver(430,420,56,false,.5);motes('#ffffff',120,3.6);vig('#3d7a7e',.42)};
P.offering=()=>{water(['#10201f','#0c1a1b','#081011','#050a0b']);const st=['#4a3416','#a57c3a','#ecc983'],jd=['#0d4a3c','#2fa67f','#b0ffdc'];
 glow(640,330,560,'#2fa67f',.35);glow(640,250,260,'#c8ffdf',.35);
 // stone jungle: trees turned to stone, crowns gone
 const tr=(x,y,h,c)=>{limb([[x,y],[x+R(-14,14),y-h*.5],[x+R(-20,20),y-h]],t=>h*.075*(1.7-1.3*Math.sqrt(t)),{c});for(let k=0;k<4;k++){const a=-1.57+(k-1.5)*.55;limb([[x,y-h*.94],[x+Math.cos(a)*h*.2,y-h*.94+Math.sin(a)*h*.2],[x+Math.cos(a)*h*.4,y-h*.94+Math.sin(a)*h*.22+k*4]],[h*.028,4],{c,lw:1.4})}for(let k=-2;k<3;k++)limb([[x,y-h*.1],[x+k*h*.08,y-4],[x+k*h*.14,y+12]],[h*.035,5],{c,lw:1.4})};
 [[70,520,400],[210,500,330],[1050,500,340],[1210,520,420],[340,490,240],[930,490,250]].forEach(t=>tr(...t,['#0c1d1b','#1c3a33','#3c6a58']));haze('#0c2a26',.4);
 // the step pyramid
 for(let k=0;k<6;k++){const w=360-k*56,y=560-k*54;quad([[640-w,y],[640+w,y],[640+w-22,y-54],[640-w+22,y-54]],st.map(c=>mix(c,'#10302a',.32-.04*k)),{facet:34,pat:()=>{for(let i=0;i<16;i++){const X=640-w+30+i*w/8;G.fillStyle='#1c1408aa';if(i%2)G.fillRect(X,y-40,w/20,22);else{G.strokeStyle='#1c1408aa';G.lineWidth=4;G.strokeRect(X,y-38,w/18,18)}}}})}
 quad([[596,560],[684,560],[668,236],[612,236]],st,{facet:22,pat:()=>{for(let k=0;k<26;k++){G.fillStyle='#1c140899';G.fillRect(590,240+k*12.5,100,4)}}});
 quad([[566,238],[714,238],[706,150],[574,150]],st,{facet:26});quad([[554,152],[726,152],[700,118],[640,100],[580,118]],st,{facet:26});G.fillStyle='#062019';G.fillRect(616,172,48,66);glow(640,205,150,'#8affd0',.95);G.fillStyle='#d6fff0';G.beginPath();G.moveTo(640,182);G.lineTo(653,205);G.lineTo(640,230);G.lineTo(627,205);G.fill();
 floor(565,['#15160f','#3b3a26','#7d7450'],{n:90});
 for(let i=0;i<40;i++){const x=640+(R()-.5)*1150,y=585+Math.pow(R(),.7)*125;if(Math.abs(x-640)<60)continue;const s=.5+(y-585)/130;shape([[x-15*s,y,1],[x-11*s,y+12*s],[x+11*s,y+12*s],[x+15*s,y,1]],{c:['#4a2f1a','#9c6a3a','#dca86a'],facet:12,lw:1.4});const c=i%4?'#ffd27a':'#7dffd0';glow(x,y-6*s,58*s,c,.75);G.fillStyle='#fff6d8';G.beginPath();G.ellipse(x,y-5*s,4*s,6*s,0,0,7);G.fill()}
 for(let i=0;i<26;i++){const x=R(W),y=R(60,440);glow(x,y,R(8,26),i%3?'#6dffce':'#ffd58a',.7)}
 put('swallower',800,250,.46,false);tr(-10,720,560,['#0a1413','#1a302a','#3a5a4b']);diver(410,430,56,false);motes('#bfffe4',60);vig('#020606',.6)};
