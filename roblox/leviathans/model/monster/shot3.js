const {chromium}=require('playwright');
(async()=>{const b=await chromium.launch();const p=await b.newPage({viewport:{width:1920,height:1200}});
await p.goto('file:///tmp/m/index2.html');await p.waitForTimeout(900);
const N=['0-five-leviathans','1-nuru','2-lotan','3-shaqum','4-kishar','5-labbu','6-true-sizes'];
for(let i=0;i<7;i++){const f='/tmp/m/r7-'+N[i]+'.jpg';await p.locator('#s'+i).screenshot({path:f,quality:91,type:'jpeg'});console.log(f)}
await b.close()})().catch(e=>{console.error(e);process.exit(1)})
