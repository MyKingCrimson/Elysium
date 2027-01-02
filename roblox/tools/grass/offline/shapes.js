const{chromium}=require('playwright'),fs=require('fs');const A=JSON.parse(fs.readFileSync('/tmp/q/shapes.json'));
(async()=>{const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']});const p=await b.newPage();p.on('pageerror',e=>console.log(e));
const g=[];for(let i=-60;i<=60;i++)for(let j=-60;j<=60;j++)g.push([i,j,.30,.29,.23]);
for(const n in A){const a=A[n];const D={mesh:{x:{v:a.v,n:a.n,c:a.c}},inst:{x:[-a.cx,0,-a.cz,1,0,0,0,1,0,0,0,1,1,1,1,...a.col]},ground:g,trees:[]};
for(const[t,w,h]of[['big',560,470],['man',190,190]]){await p.goto('file:///tmp/q/drawf.html');const r=Math.max(Math.max(a.w,a.d)*.5,a.h*.62,.8);const big=t=='big';const d=big?r/Math.tan(15*Math.PI/180)*1.02+r*.4:16.5;const pitch=big?-.36:-.16,eye=big?a.h*.44+d*.36:2.6+16.5*.16;
const o={flat:1,X:0,Z:0,w,h,cam:big?[0,d]:[big?0:-1.6,d],eye,dir:[0,pitch,-1],fov:big?27:25,fog:[.60,.63,.62],fogd:.0009,leaf:[.3,.3,.2],sun:[-.5,.75,.5],yaw:Math.PI/2*0+1.57,man:big?[300,300]:[-Math.max(a.w/2+1.3,2.3),0]};
const u=await p.evaluate(([D,o])=>draw(D,o),[D,o]);fs.writeFileSync(`/tmp/q/sh_${n}_${t}.jpg`,Buffer.from(u.split(',')[1],'base64'))}}await b.close()})()
