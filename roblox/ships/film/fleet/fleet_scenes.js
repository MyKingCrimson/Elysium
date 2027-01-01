// The scenes of the fleet: hull = half length and half breadth in the water, how she rides (k: share of the Jaeger's motion, up: lift), low: how deep the water is pressed down under her.
const MOON=+(process.env.MOON||150);
const DAY={sky:'MistClearDay',az:300,el:24,hour:16,rough:.35,hemi:3.6,sunCol:'#ffe2b8',o:{toward:'#fae0ba',away:'#9288b8',sunI:4.2,nodisc:1},g:{},t:62,long:1,fov:40,ship:{x:-14848,z:1792,yaw:2.95,v:0},gl:-8};
const HULL={ghostwood:{l:.01,b:.01,k:.3,up:-2.4,low:400},titan:{l:205,b:50,k:.12,up:-20,low:60},deepmaw:{l:132,b:32,k:.3,up:-15,low:60},bulwark:{l:134,b:43,k:.16,up:-6,low:60},jaeger:{l:58,b:18,k:.8,up:1,low:-2}};
Object.assign(HULL,{skiff:{l:11,b:3.6,k:1,up:0,low:-.6},coaster:{l:18,b:5.8,k:1,up:-.8,low:.6},bellboat:{l:21,b:8.4,k:1,up:-.9,low:.8},cutter:{l:32,b:7.8,k:.9,up:-.8,low:1.4},lifter:{l:42,b:23,k:.8,up:-2.2,low:60},cog:{l:37,b:15,k:.8,up:-3,low:5},longship:{l:48,b:9.6,k:.9,up:0,low:.4},whiteoak:{l:84,b:20,k:.7,up:0,low:2},ironside:{l:86,b:22,k:.7,up:0,low:2}});
const A=(who,x,y,z,yaw,job,o={})=>({who,at:[x,y,z],yaw,job,...o}),P=Math.PI;
// the hands of the ghostwood ship: her deck is at 34.9, the hall deck at 47.9
const GCREW=[A('BoatWoman',0,47.9,81,0,'helm'),A('BoatCaptain',-8,47.9,79,.2,'officer'),A('SeCaller',2,44.2,-138,.15,'look'),A('BoatAesir',-6,34.9,-3,1.1,'haul'),A('Fisher',-7.5,34.9,8.5,.6,'haul',{ph:.35}),A('SeMender',7,34.9,-62,-.9,'haul',{ph:.6}),A('SeWright',21,34.9,8,-P/2,'rail'),A('BayMender',-22,34.9,20,P/2,'rail'),A('Fisher',6,34.9,52,.4,'officer'),A('SeMender',-10,34.9,-32,2.4,'officer')];
const GD={vapour:'#dfeaf2',lamp:'#ffb46a',sails:[.92,.92,.92],tone:{Ghostwood:[.92,.92,.92],Deck:[1.15,1.18,1.22]},crew:GCREW};
// people of the Titan: her street is at 30, the forecastle at 47.5, the hall deck at 55
const TCREW=[A('SeCaller',0,47.5,-196,.1,'look'),A('BoatAesir',30,47.5,-160,-P/2,'rail'),A('BoatWoman',-30,47.5,-160,P/2,'rail'),A('SeMender',26,47.5,-140,-1,'officer'),A('BayMender',-24,47.5,-146,1,'officer'),A('SeWright',34,55,100,-P/2,'rail'),A('BoatCaptain',-34,55,100,P/2,'rail'),A('Fisher',44,30,20,-P/2,'rail'),A('Fisher',-44,30,20,P/2,'rail'),A('SeMender',44,30,-40,-P/2,'rail'),A('SeWright',-44,30,-40,P/2,'rail')];
const TD=(x,y=-8)=>({crew:TCREW,mist:{n:60,y:-4,color:'#cfc6dc',a:.22,b:70,l:260},beside:{file:'fleet/beside.glb',at:[x,y,-40],yaw:.08}});
const TW=c=>({n:320,color:c,z0:-204,z1:60,b:66,h:14,s:30,y:-10});
const NIGHT={sky:'MistFullMoon',az:MOON,el:26,hour:0,storm:.1,rough:.5,hemi:1.5,sunCol:'#b4c8f0',o:{haze:[120,2400],dim:1,toward:'#4a5a74',away:'#1f2a3e',nodisc:1,warm:0,sunI:3.2},g:{lamp:[.52,.55,.68],sunC:[.34,.40,.52]},t:109,long:1,ship:{x:-21450,z:-6500,yaw:2.7,v:0},gl:-8};
const G=(o)=>({...DAY,n:64,c:12,model:'ghostwood',shade:260,hull:HULL.ghostwood,dress:GD,...o});
// a small ship close by; and the view from the wheel: the camera behind and above whoever steers
const S=(m,o)=>G({n:50,c:6.4,model:m,shade:70,hull:HULL[m],...o});
// side and up: where the camera stands from the wheel, in studs. Beside the mast, over the captain's shoulder, bow and horizon in view.
const W=(m,g,z,y,side=11,up=17,d=16,o={})=>G({model:m,aboard:1,shade:200,hull:HULL[m],helm:[z*g+d,y*g+up,side,y*g+up*.55],at:[-z*g+45,side*.25],fov:68,az:75,el:44,hemi:5,dress:{lamp:'#ffb46a',tone:{Deck:[2.3,2.15,2]},crew:[A('BoatWoman',0,y*g,z*g+4,0,'helm'),...(o.alone?[]:[A('BoatCaptain',-6,y*g,z*g+2,.2,'officer')])]},...o.s});
// the game's own camera at the wheel (ShipCamera): L = length over all in studs, straight behind, up = 36 studs per hundred, pitch -.2, 70 degrees. eye: [up, back] where a great ship needs her own.
const C=(m,g,L,z,y,o={})=>{const [up,back]=o.eye||[36*Math.max(L/100,.3),L*.62+30*Math.min(1,Math.max(.4,L/65))],p=o.pitch||.2,h=HULL[m];return G({model:m,aboard:1,shade:Math.max(90,L*.9),hull:{...h,...o.hull},helm:[back,up,0,up-p*(back+100)],at:[100,0],fov:70,az:75,el:44,hemi:4.4,dress:{lamp:'#ffb46a',clear:[up,back,-L*.42,y*g],crew:[A('BoatWoman',0,y*g,z*g+4*(o.k||1),0,'helm'),...(o.crew||[])]}})};
// class one: cool light from the sky in the shadows, so that planks, faces and clothes can be read
const AT=61.4,ROW={sail:1,at:AT},O=(m,id,o)=>S(m,{n:72,shade:80,t:AT,hemi:5,hemiCol:'#c3d4ea',rides:id,hull:{...HULL[m],k:1,up:0},...o,dress:{lamp:'#ffb46a',window:'#ffc878',...o.dress}});
const EYE={bulwark:[114,69],deepmaw:[84,122]},see=(m,id,L,z,y,d)=>{const c=C(m,1,L,z,y,{hull:{k:1,up:0},eye:EYE[m]});return{...c,t:AT,hemi:5,hemiCol:'#c3d4ea',rides:id,dress:{...c.dress,window:'#ffc878',...d}}};
const CUT=[A('BoatCaptain',0,3.51,29.3,0,'helm'),A('BoatAesir',1.9,3.51,-3,0,'haul'),A('Fisher',0,3.51,-17.6,0,'rail'),A('SeWright',-4.7,3.51,5,P/2,'rail'),A('SeCaller',4.2,3.51,-12.5,-.6,'look'),A('BoatWoman',-4.9,3.51,15,P/2,'rail',{ph:.4})];
const LIFT=[A('BoatWoman',0,9.65,33.8,0,'helm'),A('BoatAesir',15.6,9.65,-20.6,0,'haul',{to:[18.7,44,-26]}),A('Fisher',0,9.65,-27.6,0,'rail'),A('SeWright',-17.6,5.67,2,P/2,'rail'),A('SeCaller',9.5,9.65,-28.6,-.4,'look'),A('SeMender',-18.2,5.67,-10,P/2,'rail',{ph:.5}),A('BayMender',-5,9.65,-24,.3,'rail',{ph:.8})];
const COG=[A('BoatCaptain',0,25.3,42.2,0,'helm'),A('BoatAesir',2.8,8.64,3,0,'haul'),A('Fisher',0,23.4,-42.4,0,'rail'),A('SeWright',-11.4,8.64,10.4,P/2,'rail'),A('SeCaller',3.4,23.4,-35.5,-.6,'look'),A('BoatWoman',-8.6,25.3,36,P/2,'rail',{ph:.4}),A('SeMender',-11.2,8.64,-14,P/2,'rail',{ph:.7})];
// class three: people at the posts of Muster
const OAK=[A('BoatCaptain',0,22.2,41.2,0,'helm'),A('BoatAesir',3.6,11.8,-12.6,0,'haul',{ph:0.37}),A('Fisher',0,20.1,-46.9,0,'rail',{ph:0.74}),A('SeWright',-7.8,11.8,2,1.571,'caulk',{ph:1.11}),A('SeCaller',5.4,20.1,-38,-0.6,'look',{ph:1.48}),A('SeMender',-8.87,11.8,-18.8,0.5,'haul',{ph:1.85}),A('BoatCaptain',-7.7,22.2,38.2,0.2,'officer',{ph:2.22}),A('BayMender',12.6,11.8,-22.75,-1.571,'tend',{ph:2.59}),A('DeckOrc',-12.6,11.8,18.2,1.571,'tend',{ph:2.96}),A('BoatWoman',10.4,11.8,-9.1,-1.571,'tend',{ph:3.33}),A('SeMender',-10.1,11.8,4.55,1.571,'tend',{ph:3.70}),A('DeckTiefling',10.1,11.8,4.55,-1.571,'tend',{ph:4.07}),A('Fisher',-10.4,11.8,-9.1,1.571,'tend',{ph:4.44}),A('BoatAesir',12.6,11.8,18.2,-1.571,'tend',{ph:4.81}),A('BayMender',-12.6,11.8,-22.75,1.571,'tend',{ph:5.18})];
const IRON=[A('BoatCaptain',0,26.1,49.1,0,'helm'),A('SeCaller',0,13.5,-61,0,'look'),A('SeWright',3.4,26.1,72.6,P,'rail'),A('BoatAesir',-7,26.1,56,P/2,'rail'),A('Fisher',7,26.1,62,-P/2,'rail',{ph:.5}),A('BayMender',-5,26.1,43,.5,'officer')];
// class four: people at the game's posts (Muster, ShipCrew), heights from ShipDeck
const BUL=[A('BoatCaptain',0,87.9,55.9,0,'helm'),A('BayMender',33.4,44,-50,-.6,'look'),A('BoatAesir',7.6,31.5,13.4,0,'haul'),A('SeWright',-33.5,44,-19.8,P/2,'rail'),A('Fisher',33.5,44,-19.8,-P/2,'rail'),A('SeMender',7.8,47,-107.4,0,'rail'),A('SeCaller',-7.8,47,-107.4,0,'look'),A('BoatWoman',-33.4,44,32.2,P/2,'rail',{ph:.4}),A('SeWright',-33.4,44,-72.4,P/2,'rail',{ph:.7}),A('Fisher',33.4,44,32.2,-P/2,'rail',{ph:.6}),A('BoatAesir',-20,50.2,92,P/2,'rail',{ph:.2}),A('BoatWoman',-8,31.5,30,.4,'officer'),A('SeMender',5,31.5,-52,.5,'officer',{ph:.5})];
const DRA=[A('BoatCaptain',0,36.8,63.9,0,'helm'),A('BoatAesir',5.6,19.9,-52.6,0,'haul',{ph:0.37}),A('Fisher',11.7,32.8,-88.4,0,'rail',{ph:0.74}),A('BayMender',10,36.8,130,3.142,'lamp',{ph:1.11}),A('SeWright',-15.4,19.9,-11.6,1.571,'caulk',{ph:1.48}),A('SeCaller',-10,32.8,-83.6,0.5,'look',{ph:1.85}),A('BoatAesir',-23.7,19.9,-59.5,1.571,'rail',{ph:2.22}),A('BayMender',21.7,19.9,-44.6,-0.9,'scrub',{ph:2.59}),A('DeckOrc',23.2,19.9,-17,-1.571,'rail',{ph:2.96}),A('BoatWoman',-23.2,19.9,37.4,1.571,'rail',{ph:3.33}),A('SeMender',-11.7,32.8,-88.4,0,'rail',{ph:3.70}),A('DeckTiefling',5,19.9,14,3.142,'rail',{ph:4.07}),A('Fisher',-12.5,19.9,-45,0.9,'scrub',{ph:4.44}),A('BoatAesir',-15,36.8,76,1.571,'rail',{ph:4.81}),A('BayMender',9.6,36.8,62,0.2,'scrub',{ph:5.18})];
const JAE=[A('SeCaller',0,26.1,49.3,0,'helm'),A('BoatAesir',4.4,13.6,5.4,0,'haul',{ph:0.37}),A('Fisher',0,20.9,-59,0,'rail',{ph:0.74}),A('BayMender',9.8,26.1,70,3.142,'lamp',{ph:1.11}),A('SeWright',-9.4,13.6,20,1.571,'caulk',{ph:1.48}),A('SeCaller',6,20.9,-52,-0.5,'look',{ph:1.85}),A('SeMender',-9.35,13.6,6.4,0.5,'haul',{ph:2.22}),A('BoatCaptain',-7.7,26.1,46.3,0.2,'officer',{ph:2.59}),A('DeckOrc',14.45,13.6,-33.8,-1.571,'aim',{ph:2.96}),A('BoatWoman',-15,13.6,29.7,1.571,'aim',{ph:3.33}),A('SeMender',14.45,13.6,-22.97,-1.571,'aim',{ph:3.70}),A('DeckTiefling',-14.45,13.6,21.37,1.571,'aim',{ph:4.07}),A('Fisher',14.45,13.6,-12.13,-1.571,'aim',{ph:4.44}),A('BoatAesir',-14.45,13.6,9.53,1.571,'aim',{ph:4.81}),A('BayMender',14.45,13.6,-1.3,-1.571,'aim',{ph:5.18}),A('DeckOrc',-14.45,13.6,-1.3,1.571,'aim',{ph:5.55}),A('BoatWoman',14.45,13.6,9.53,-1.571,'aim',{ph:5.92}),A('SeMender',-14.45,13.6,-12.13,1.571,'aim',{ph:6.29}),A('DeckTiefling',14.45,13.6,21.37,-1.571,'aim',{ph:6.66}),A('Fisher',-14.45,13.6,-22.97,1.571,'aim',{ph:7.03}),A('BoatAesir',15,13.6,29.7,-1.571,'aim',{ph:7.40}),A('BayMender',-14.45,13.6,-33.8,1.571,'aim',{ph:7.77})];
const LOCKS=(()=>{try{return JSON.parse(require('fs').readFileSync(process.env.HOME+'/w/fleet2/longship.json')).bank}catch{return[]}})();
const BANK=sail=>({locks:LOCKS,drawn:7,sail,at:AT});
const LONG=sail=>[A('BoatCaptain',2.7,2.16,36,0,'tiller',{hold:{hull:'Longship',sail,rudder:0}}),...(sail>1?[A('BoatAesir',1.8,2.16,4.6,0,'haul')]:[]),A('SeCaller',1.4,2.16,-32.6,-.6,'look'),...[5,4,6,3,7,2,8].flatMap((n,i)=>[1,-1].map(sd=>{const l=LOCKS[n-1]||[9,0,0],who=['SeMender','BoatWoman','Fisher','BayMender','BoatAesir'][(2*i+(sd<0))%5];return A(who,sd*(l[0]-5.7),2.16,l[2]-1.55,P,'row',{hold:{hull:'Longship',sail,rudder:0,at:AT,oar:n}})}))];
module.exports={
 gside:G({helm:[-330,40,-330,60],at:[0,0],fov:44}),
 gbow:G({helm:[-330,16,-240,85],at:[-40,0],fov:52}),
 gnight:{...G({}),...NIGHT,helm:[300,14,150,85],at:[60,0],fov:52,dress:{...GD,vapour:'#a9c4dc',seam:'#c9f2ff'}},
 ghelm:G({aboard:1,helm:[84,61,17,52],at:[-10,4],fov:70,az:120,el:38}),
 gdeck:G({aboard:1,shade:150,helm:[38,41,-9,41],at:[-60,6],fov:62,az:200,el:42}),
 tbow:G({model:'titan',shade:330,hull:HULL.titan,dress:{...TD(185),wave:TW('#f2f0f4')},helm:[-520,22,-330,140],at:[-40,0],fov:48}),
 tnight:{...G({}),...NIGHT,model:'titan',shade:330,hull:HULL.titan,dress:{...TD(-185),wave:TW('#8fa3c8'),mist:{n:60,y:-4,color:'#5a6890',a:.22,b:70,l:260}},helm:[-520,24,330,140],at:[-40,0],fov:50},
 dbow:G({model:'deepmaw',hull:HULL.deepmaw,dress:{wave:{n:240,color:'#f2f0f4',z0:-120,z1:30,b:36,h:7,s:15,y:-7}},helm:[-330,24,-290,100],at:[-20,0],fov:52}),
 dside:G({model:'deepmaw',hull:HULL.deepmaw,dress:{wave:{n:240,color:'#f2f0f4',z0:-120,z1:30,b:36,h:7,s:15,y:-7}},helm:[-30,40,-380,90],at:[0,0],fov:46}),
 bbow:G({model:'bulwark',shade:240,hull:HULL.bulwark,dress:{wave:{n:200,color:'#f2f0f4',z0:-140,z1:20,b:49,h:9,s:19,y:-13}},helm:[-300,18,-265,105],at:[-10,0],fov:54}),
 bstern:G({model:'bulwark',shade:240,hull:HULL.bulwark,dress:{},helm:[300,40,-300,100],at:[0,0],fov:52}),
 bell:S('bellboat',{helm:[-32,6,-37,13],at:[0,0],fov:58,dress:{lamp:'#ffb46a',crew:[A('SeWright',4.6,2.2,7.4,P/2,'rail'),A('BayMender',-5,2.2,12,.6,'officer'),A('Fisher',0,2.2,-15,0,'look')]}}),
 lift:S('lifter',{helm:[-70,11,-68,24],at:[0,0],fov:58,dress:{lamp:'#ffb46a',crew:[A('SeWright',5,9.8,22,0,'officer'),A('BoatAesir',-5,9.8,22,.4,'rail'),A('SeMender',0,9.8,-22,0,'look'),A('Fisher',-14,9.8,-20,P/2,'rail'),A('BoatWoman',0,9.8,40,0,'helm')]}}),
 cut:S('cutter',{helm:[-84,8,-78,40],at:[-18,0],fov:62,dress:{crew:[A('BoatWoman',0,3.6,30,0,'helm'),A('Fisher',3,3.6,-20,0,'look')]}}),
 cogg:S('cog',{helm:[-78,12,-78,36],at:[-6,0],fov:60,dress:{crew:[A('BoatWoman',0,25.3,45,0,'helm'),A('SeMender',7,8.7,-4,.5,'officer'),A('Fisher',-8,8.7,6,P/2,'rail')]}}),
 coas:S('coaster',{helm:[-34,6,-42,17],at:[0,0],fov:58,dress:{crew:[A('Fisher',2,1.9,8,-P/2,'rail'),A('BayMender',0,1.9,16,0,'helm')]}}),
 coashelm:W('coaster',1.35,12,1.4,5,9,11,{alone:1,s:{hull:{...HULL.coaster,l:22,b:8,low:-3}}}),bellhelm:W('bellboat',1.35,12,1.6,3,9,2,{alone:1,s:{hull:{...HULL.bellboat,l:24,b:10,low:-3}}}),
 cuthelm:W('cutter',1.35,20,2.6,6,10,12,{alone:1}),lifthelm:W('lifter',1.35,27.4,7.1,8,12,13),coghelm:W('cog',1.35,31,18.7,9,12,10),
 oakhelm:W('whiteoak',1.3,29,17,12,13,8),ironhelm:W('ironside',1.3,46,20,11,15),jaehelm:W('jaeger',1.3,35,20,14,17,8),
 bulhelm:W('bulwark',1.55,33.5,56.7,20,17,12),drahelm:W('deepmaw',1.3,46,28,15,20),tithelm:W('titan',1.25,84,44,27,30,6,{s:{helm:[108,80,25,74]}}),
 ccoas:C('coaster',1.35,47,12.6,1.4,{hull:{l:22,b:8,low:-3}}),ccut:C('cutter',1.35,112,20,2.6),cjae:C('jaeger',1.3,243,35,20),
 // class one on her own ShipSim (rides), people at the game's posts
 one_skiff:O('skiff','Skiff',{helm:[-20,9,-24,3.4],at:[0,0],fov:48,dress:{row:ROW,crew:[A('Fisher',0,1.02,-.8,P,'row',{hold:{hull:'Skiff',...ROW,rudder:0}})]}}),
 one_coaster:O('coaster','Coaster',{helm:[-31,10,-38,14.5],at:[1,0],fov:62,dress:{net:1,crew:[A('BoatWoman',0,1.9,16,0,'tiller',{hold:{hull:'Coaster',sail:3,rudder:0}}),A('Fisher',4.4,1.9,-5.6,-.6,'look'),A('BayMender',0,3.95,-15.2,.1,'look',{ph:.4})]}}),
 one_bell:O('bellboat','BellTender',{helm:[-40,9,-44,13],at:[2,0],fov:56,dress:{crew:[A('BoatCaptain',-1.8,2.2,18.6,0,'tiller',{hold:{hull:'BellTender',sail:1,rudder:0}}),A('SeWright',-6.6,2.2,3.2,P/2,'rail'),A('SeCaller',0,2.2,-17.4,0,'look')]}}),
 // parts and damage, on the sea
 fit_coaster:O('coaster','Coaster',{helm:[-33,11,-40,16],at:[1,0],fov:62,dress:{furled:1,net:1,fit:['IronBeak','PaintedEyes','IronStrakes','RedLantern','ShodRudder','DeepKeel'],crew:[A('BoatWoman',0,1.9,16,0,'tiller',{hold:{hull:'Coaster',sail:0,rudder:0}})]}}),
 fit_bell:O('bellboat','BellTender',{helm:[-42,10,-48,15],at:[-2,0],fov:58,dress:{fit:['DrakeSkull','HidePlating','DrownedLantern'],fitLight:'#ffd9a0',crew:[A('BoatCaptain',-1.8,2.2,18.6,0,'tiller',{hold:{hull:'BellTender',sail:1,rudder:0}}),A('SeWright',-6.6,2.2,3.2,P/2,'rail')]}}),
 lost_coaster:O('coaster','Coaster',{helm:[-40,24,-46,4],at:[2,-14],fov:58,dress:{net:1,fallen:{foot:6.75,z:-4.71,turn:-1.78,parts:['MastMain','IronMain','SailLug']},crew:[A('BoatWoman',0,1.9,16,0,'tiller',{hold:{hull:'Coaster',sail:0,rudder:0}}),A('Fisher',-4.6,1.9,1.4,P/2,'rail')]}}),
 // the same three from the captain's own place, straight behind (ShipCamera)
 see_skiff:see('skiff','Skiff',27,-.8,1.02,{row:ROW,crew:[A('BoatWoman',0,1.02,-.8,P,'row',{hold:{hull:'Skiff',...ROW,rudder:0}})]}),
 see_coaster:see('coaster','Coaster',45,16,1.9,{net:1,crew:[A('BoatWoman',0,1.9,16,0,'tiller',{hold:{hull:'Coaster',sail:3,rudder:0}}),A('Fisher',-4.6,1.9,1.4,P/2,'rail'),A('BayMender',0,3.95,-15.2,.1,'look')]}),
 see_bell:see('bellboat','BellTender',51,18.6,2.2,{crew:[A('BoatWoman',-1.8,2.2,18.6,0,'tiller',{hold:{hull:'BellTender',sail:1,rudder:0}}),A('SeWright',-6.6,2.2,3.2,P/2,'rail'),A('SeCaller',0,2.2,-17.4,0,'look')]}),
 // class two, people at the game's posts (Muster, ShipCrew)
 one_cutter:O('cutter','StormCutter',{shade:110,helm:[-74,14,-74,35],at:[4,0],fov:62,dress:{crew:CUT}}),
 one_lifter:O('lifter','Lifter',{shade:110,helm:[-70,20,-74,28],at:[-2,0],fov:60,dress:{crew:LIFT}}),
 one_cog:O('cog','Cog',{shade:110,helm:[-88,17,-72,36],at:[0,0],fov:60,dress:{crew:COG}}),
 one_longship:O('longship','Longship',{shade:120,helm:[-92,13,-50,21],at:[-4,0],fov:62,dress:{bank:BANK(3),helm:0,crew:LONG(3)}}),
 row_longship:O('longship','Longship',{shade:120,helm:[-20,20,-90,14],at:[-2,2],fov:62,dress:{bank:BANK(1),furled:1,crew:LONG(1)}}),
 fit_cutter:O('cutter','StormCutter',{shade:110,helm:[-74,14,-74,35],at:[4,0],fov:62,dress:{sails:[.37,.42,.45],fit:['IronBeak','PaintedEyes','SeamLantern','IronStrakes'],fitLight:'#bfe6f4',crew:CUT}}),
 trade_lifter:O('lifter','Lifter',{shade:110,helm:[-84,20,-58,27],at:[4,0],fov:54,dress:{furled:1,crew:LIFT}}),
 lost_lifter:O('lifter','Lifter',{shade:110,helm:[-74,32,-90,14],at:[4,-8],fov:62,dress:{fallen:{foot:11.61,x:18.9,z:-26.09,turn:-1.78,parts:['MastMain','IronMain','SailStarboard']},crew:LIFT.slice(0,1).concat(LIFT.slice(3))}}),
 see_cutter:see('cutter','StormCutter',78,29.3,3.51,{crew:CUT}),
 see_lifter:see('lifter','Lifter',89,33.8,9.65,{crew:LIFT}),
 see_cog:see('cog','Cog',97,42.2,25.3,{crew:COG}),
 see_longship:see('longship','Longship',105,36,2.16,{bank:BANK(3),crew:LONG(3)}),
 // class three
 one_whiteoak:O('whiteoak','WhiteOak',{n:90,shade:150,helm:[-122,22,-100,46],at:[0,0],fov:60,dress:{crew:OAK}}),
 one_ironside:O('ironside','Ironside',{n:90,shade:160,helm:[-134,22,-104,50],at:[0,0],fov:62,dress:{crew:IRON}}),
 one_jaeger:O('jaeger','Jaeger',{n:90,shade:180,helm:[-160,24,-116,60],at:[6,0],fov:66,dress:{crew:JAE}}),
 fit_whiteoak:O('whiteoak','WhiteOak',{n:90,shade:150,helm:[-122,22,-100,46],at:[0,0],fov:60,dress:{fit:['IronBeak','PaintedEyes','IronStrakes','RedLantern'],furled:1,crew:OAK}}),
 lost_jaeger:O('jaeger','Jaeger',{n:90,shade:180,helm:[-120,54,-150,24],at:[4,-10],fov:62,dress:{fallen:{foot:26.52,z:8.38,turn:-1.78,parts:['MastMain','IronMain','YardsMain','SailB0','SailB1','SailB2']},crew:JAE.slice(0,1).concat(JAE.slice(3))}}),
 see_whiteoak:see('whiteoak','WhiteOak',130,41.2,22.2,{crew:OAK}),
 see_ironside:see('ironside','Ironside',146,49.1,26.1,{crew:IRON}),
 see_jaeger:see('jaeger','Jaeger',156,49.3,26.1,{crew:JAE}),
 // class four
 one_bulwark:O('bulwark','Bulwark',{shade:310,helm:[-285,60,-232,92],at:[4,0],fov:46,dress:{crew:BUL}}),
 one_deepmaw:O('deepmaw','Deepmaw',{shade:310,helm:[-300,44,-235,84],at:[14,0],fov:50,dress:{crew:DRA}}),
 fit_deepmaw:O('deepmaw','Deepmaw',{shade:310,helm:[-300,44,-235,84],at:[14,0],fov:50,dress:{furled:1,fit:['IronBeak','PaintedEyes','IronStrakes','RedLantern'],crew:DRA}}),
 lost_bulwark:O('bulwark','Bulwark',{shade:310,helm:[-215,95,-260,40],at:[4,-14],fov:62,dress:{fallen:{foot:57.35,z:3.1,turn:-1.96,parts:['MastMain','MastIronMain','MastRodMain','Sail10','Sail11']},scale:{RopeStay:1e-4},crew:BUL.slice(0,2).concat(BUL.slice(3))}}),
 see_bulwark:see('bulwark','Bulwark',273,55.9,87.9,{crew:BUL}),
 see_deepmaw:see('deepmaw','Deepmaw',255,63.9,36.8,{crew:DRA}),
 // close to the timber: the same ships, another place to stand
 ctit:C('titan',1.25,601,84,44,{eye:[91,124],pitch:.12,k:2,crew:TCREW}),
};

{const E=module.exports,near=(k,from,helm,at,fov)=>{E[k]={...E[from],helm,at,fov}};
 near('near_skiff','one_skiff',[15,10,-11,2],[0,0],48);near('near_coaster','one_coaster',[-36,10,-19,6],[11,0],44);near('near_bell','one_bell',[-6,13,-30,5],[2,0],50);
 near('near_whiteoak','one_whiteoak',[-96,26,-34,16],[44,0],46);near('near_ironside','one_ironside',[-104,24,-40,16],[50,0],46);near('near_jaeger','one_jaeger',[-128,30,-44,24],[66,0],48);near('near_bulwark','one_bulwark',[-226,52,-118,36],[74,0],50);near('near_deepmaw','one_deepmaw',[-335,48,-120,46],[150,0],46);near('aft_deepmaw','one_deepmaw',[372,74,-250,70],[-10,0],46);
 near('crew_oak','one_deepmaw',[-3.5,23.6,18,19],[11,15.2],42);near('crew_side','one_deepmaw',[-57.5,24.5,20,18.8],[44.6,11.6],42);near('crew_jaeger','one_jaeger',[-26,19.6,0,16],[6,-11.5],50);near('crew_far','one_jaeger',[-30,18.6,-9.5,16.6],[-20,-15.5],50);for(const k of['crew_oak','crew_side','crew_jaeger','crew_far'])E[k].hemi=7.5;near('near_cutter','one_cutter',[-58,13,-24,8],[31,0],44);near('near_lifter','trade_lifter',[-22,40,-58,14],[2,3],50);near('near_cog','one_cog',[74,30,-46,19],[-22,0],46);near('near_longship','one_longship',[-82,20,-26,19],[46,0],42)}
// films of class one: N=120 frames, five seconds; two strokes, and the coaster going past
{const E=module.exports,go=(k,v,o={})=>({...E[k],...o,long:5,ship:{...E[k].ship,v}});
 E.film_skiff=go('one_skiff',12);E.film_coaster=go('one_coaster',24);E.film_bell=go('one_bell',15);E.film_cutter=go('one_cutter',26);E.film_lifter=go('one_lifter',15);E.film_cog=go('one_cog',17);E.film_longship=go('one_longship',24);E.film_whiteoak=go('one_whiteoak',22);E.film_ironside=go('one_ironside',20);E.film_jaeger=go('one_jaeger',27);E.film_bulwark=go('one_bulwark',20);E.film_deepmaw=go('one_deepmaw',30);E.film_row=go('row_longship',14)}
// ships meeting the water, small to large, calm to storm: what ShipSplash throws up. STORM is the sea thread's gale.
{const E=module.exports,STORM={sky:'MistCloudyDay',storm:1,az:215,el:38,hour:12,grey:1,rough:1.4,hemi:4.8,sunCol:'#e8ebf0',foam:[.93,.95,.96],o:{haze:[90,1700],dim:.86,toward:'#c9c3c0',away:'#6f7288',nodisc:1,warm:.35}},ROUGH={rough:.95};
 // peak: where she is and what the sea's clock says when her bow strikes hardest (found by sailing her round, scan in film/fleet/moments.luau); the scene starts `lead` seconds before
 const go=(k,helm,at,v,[yaw,t,x,z],w={},o={})=>{const d=v*(o.lead||2.3);return{...E[k],...w,helm,at,stick:.3,fov:o.fov||56,long:5,t:t-(o.lead||2.3),ship:{yaw,v,x:x-Math.cos(yaw)*d,z:z+Math.sin(yaw)*d}}};
 E.wet_skiff=go('one_skiff',[-25,6,-14,2.5],[5,0],13,[2.506,47.7,-14929,1733],{...ROUGH,rough:.9},{lead:1});
 E.wet_coaster=go('one_coaster',[-88,30,-70,8],[6,0],24,[2.899,71.2,-15574,1612],{...STORM,grey:0,n:120,c:6.4/3,gl:null,g:{}});
 E.wet_cutter=go('one_cutter',[-84,11,-46,10],[12,0],30,[3.292,101,-16657,2065],{...STORM,hull:{...E.one_cutter.hull,low:2.8}});
 E.wet_cog=go('one_cog',[-96,14,56,14],[14,0],20,[2.506,49,-14992,1686],STORM);
 E.wet_longship=go('one_longship',[-104,12,-54,9],[16,0],24,[3.292,48.2,-15043,1821],STORM);
 E.wet_jaeger=go('one_jaeger',[-185,48,-150,14],[20,0],26,[2.899,78.8,-15826,1550],STORM);E.wet_whiteoak=go('one_whiteoak',[-150,40,-125,10],[14,0],24,[2.899,79.1,-15834,1548],STORM);E.wet_ironside=go('one_ironside',[-165,42,-140,10],[20,0],24,[2.899,79,-15833,1548],STORM);
 E.wet_bulwark={...go('one_bulwark',[-225,88,-335,46],[10,8],22,[2.506,67.3,-15330,1436],STORM,{fov:44,lead:3.4}),long:9.5};
 E.wet_deepmaw={...go('one_deepmaw',[-250,84,-345,50],[30,0],30,[2.506,87.4,-15992,949],STORM,{fov:57,lead:3.4}),long:9.5};
 // three fitted ships as one meets them in a fight
 E.fight_whiteoak={...E.one_whiteoak,...STORM,rough:undefined,storm:0,o:{...STORM.o,haze:[40,700]},helm:[-225,38,-70,27],at:[75,0],fov:50,ship:{...E.one_whiteoak.ship,v:22},long:5};E.fight_whiteoak.dress={...E.fight_whiteoak.dress,fit:['SilentTusk','WaveBoard','WhirlKeel'],others:[{model:'cog',at:[90,0,190],yaw:.25,roll:.05,fit:['ShoreShellPlating','BoardingBridge']},{model:'ironside',at:[-225,-33,60],yaw:-.5,roll:-.04,pitch:.03,fit:['StandingTooth','CoilKeel','BoardingBridge']}]};
 // new, and after many voyages: the same ship from the same place, as one meets them in a fight
 const ALL=['Caulking','StemBands','BoltRacks','TakenBoards','RunningGear','DeckLamps','LashedBarrels','Grapnels','StormLines','SandBuckets'].flatMap(w=>[1,2,3].map(n=>'Work_'+w+n));
 for(const [k,d,up,m] of [['cutter',135,20,[2.899,78.8,-15826,1550]],['cog',150,24,[2.506,49,-14992,1686]],['longship',150,22,[3.292,48.2,-15043,1821]],['jaeger',260,40,[2.899,78.8,-15826,1550]]])for(const [n,fit] of [['new',[]],['old',ALL]]){const q=n+'_'+k;E[q]=go('one_'+k,[d*.28,up,-d*.95,up*1.25],[0,0],14,m,{...STORM,grey:0,o:{...STORM.o,haze:[40,d*5.5]}},{fov:50});E[q].dress={...E[q].dress,fit}}
 // the same from the captain's own place (ShipCamera)
 E.wet_wheel=go('see_longship',E.see_longship.helm,E.see_longship.at,24,[3.292,48.2,-15043,1821],{...STORM,az:75,el:44},{fov:70});E.wet_wheel.stick=.75;
 // the same seas from the wheel of each great hull
 for(const [k,m] of [['bulwark',[2.506,67.3,-15330,1436]],['deepmaw',[2.506,87.4,-15992,949]],['jaeger',[2.899,79,-15833,1548]],['whiteoak',[2.506,72.4,-15474,1330]],['ironside',[2.506,72.5,-15476,1329]]]){const f='see_'+k,q='wheel_'+k;E[q]=go(f,E[f].helm,E[f].at,{bulwark:20,deepmaw:30,jaeger:26}[k]||24,m,{...STORM,az:300},{fov:70});E[q].stick=.75;if(/bul|drak/.test(k)){E[q].tips=1;E[q].long=7.5}E['deck_'+k]={...E[q],tips:0,helm:[-70,78,-46,6],at:[30,0],stick:.9,fov:60}}
 // the longship alone, her bow close by (30 pictures a second, a second of it four times slower), and from the captain's place
 const fine={n:120,c:6.4/3,gl:null,g:{}};
 E.wash_bow={...go('one_longship',[-74,20,-52,1],[38,0],24,[3.292,48.2,-15043,1821],STORM,{lead:3.4,fov:56}),...fine,pace:[4,1,62,182]};
 E.grey_helm={...go('see_longship',E.see_longship.helm,[20,0],24,[3.292,48.2,-15043,1821],{...STORM,az:75,el:44},{fov:44,lead:2.6}),...fine,pace:[4,1,42,402],grey:1};E.grey_helm.stick=.75;E.grey_side={...go('one_longship',[-74,20,-52,1],[38,0],24,[3.292,48.2,-15043,1821],STORM,{lead:3.4,fov:44}),...fine,pace:[4,1,66,426],grey:1};
 E.hit_helm={...E.grey_helm,grey:0};E.hit_helm.stick=.75;E.hit_side={...E.grey_side,grey:0};
 E.wash_helm={...go('see_longship',E.see_longship.helm,E.see_longship.at,24,[3.292,48.2,-15043,1821],{...STORM,az:75,el:44},{fov:56,lead:2.6}),...fine,pace:[4,4,0,0]};E.wash_helm.stick=.75}
// class three on the fine sea, so that the water meets their sides cleanly (n x c = 256, the hole the far sea leaves)
{const E=module.exports,f={grey:0,n:120,c:6.4/3,gl:null,g:{}};for(const k in E)if(/whiteoak|ironside|jaeger|bulwark|deepmaw/.test(k)){Object.assign(E[k],f,/bulwark|deepmaw/.test(k)?{n:192}:{});if(/^(one|near|aft|see|fit)_/.test(k)){const v={whiteoak:22,ironside:20,jaeger:27,bulwark:20,deepmaw:30}[k.split('_')[1]];E[k].ship={...E[k].ship,v};E[k].long=5}
 // the viewer's clear water is a square of 256 studs: it goes round her fore part, where the water is thrown
 const g=E[k].ship,m=g.v*(E[k].long||0)/2+24,on=v=>Math.floor(v/51.2+.5)*51.2;E[k].cx=on(g.x+Math.cos(g.yaw)*m);E[k].cz=on(g.z-Math.sin(g.yaw)*m)}}
