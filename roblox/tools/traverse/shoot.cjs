const { chromium } = require('playwright'); const fs=require('fs');
(async()=>{ const b=await chromium.launch(); const p=await b.newPage({viewport:{width:1280,height:720}}); await p.goto('file://' + __dirname + '/page.html');
fs.rmSync('frames',{recursive:true,force:true}); fs.mkdirSync('frames'); let n=0;
const save=async(i,slow)=>{ const d=await p.evaluate(([i,s])=>window.frame(i,s),[i,slow]); fs.writeFileSync('frames/'+String(n++).padStart(5,'0')+'.jpg',Buffer.from(d.split(',')[1],'base64')); };
const end=Math.round(8.2*60);
for(let i=0;i<end;i+=2) await save(i,false);
for(let i=Math.round(0.9*60);i<Math.round(7.3*60);i+=1) await save(i,true);
await b.close(); console.log(n); })();
