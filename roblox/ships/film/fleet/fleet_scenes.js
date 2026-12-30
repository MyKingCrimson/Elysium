// The scenes of the fleet: hull = half length and half breadth in the water, how she rides (k: share of the Jaeger's motion, up: lift), low: how deep the water is pressed down under her.
const MOON=+(process.env.MOON||150);
const DAY={sky:'MistClearDay',az:300,el:24,hour:16,rough:.35,hemi:3.6,sunCol:'#ffe2b8',o:{toward:'#fae0ba',away:'#9288b8',sunI:4.2,nodisc:1},g:{},t:62,long:1,fov:40,ship:{x:-14848,z:1792,yaw:2.95,v:0},gl:-8};
const HULL={ghostwood:{l:.01,b:.01,k:.3,up:-2.4,low:400},titan:{l:205,b:50,k:.12,up:-20,low:60},drakewing:{l:132,b:32,k:.3,up:-15,low:60},bulwark:{l:134,b:43,k:.16,up:-6,low:60},jaeger:{l:58,b:18,k:.8,up:1,low:-2}};
Object.assign(HULL,{skiff:{l:11,b:3.6,k:1,up:0,low:-.6},coaster:{l:18,b:5.8,k:1,up:-.8,low:.6},bellboat:{l:21,b:8.4,k:1,up:-.9,low:.8},cutter:{l:32,b:7.8,k:.9,up:-.8,low:.8},lifter:{l:42,b:23,k:.8,up:-2.2,low:60},cog:{l:37,b:15,k:.8,up:-3,low:5},longship:{l:52,b:10.4,k:.9,up:0,low:-.8},whiteoak:{l:84,b:20,k:.7,up:0,low:2},ironside:{l:86,b:22,k:.7,up:0,low:2}});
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
const see=(m,id,L,z,y,d)=>{const c=C(m,1,L,z,y,{hull:{k:1,up:0}});return{...c,t:AT,hemi:5,hemiCol:'#c3d4ea',rides:id,dress:{...c.dress,window:'#ffc878',...d}}};
module.exports={
 gside:G({helm:[-330,40,-330,60],at:[0,0],fov:44}),
 gbow:G({helm:[-330,16,-240,85],at:[-40,0],fov:52}),
 gnight:{...G({}),...NIGHT,helm:[300,14,150,85],at:[60,0],fov:52,dress:{...GD,vapour:'#a9c4dc',seam:'#c9f2ff'}},
 ghelm:G({aboard:1,helm:[84,61,17,52],at:[-10,4],fov:70,az:120,el:38}),
 gdeck:G({aboard:1,shade:150,helm:[38,41,-9,41],at:[-60,6],fov:62,az:200,el:42}),
 tbow:G({model:'titan',shade:330,hull:HULL.titan,dress:{...TD(185),wave:TW('#f2f0f4')},helm:[-520,22,-330,140],at:[-40,0],fov:48}),
 tnight:{...G({}),...NIGHT,model:'titan',shade:330,hull:HULL.titan,dress:{...TD(-185),wave:TW('#8fa3c8'),mist:{n:60,y:-4,color:'#5a6890',a:.22,b:70,l:260}},helm:[-520,24,330,140],at:[-40,0],fov:50},
 dbow:G({model:'drakewing',hull:HULL.drakewing,dress:{wave:{n:240,color:'#f2f0f4',z0:-120,z1:30,b:36,h:7,s:15,y:-7}},helm:[-330,24,-290,100],at:[-20,0],fov:52}),
 dside:G({model:'drakewing',hull:HULL.drakewing,dress:{wave:{n:240,color:'#f2f0f4',z0:-120,z1:30,b:36,h:7,s:15,y:-7}},helm:[-30,40,-380,90],at:[0,0],fov:46}),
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
 bulhelm:W('bulwark',1.55,33.5,56.7,20,17,12),drahelm:W('drakewing',1.3,46,28,15,20),tithelm:W('titan',1.25,84,44,27,30,6,{s:{helm:[108,80,25,74]}}),
 ccoas:C('coaster',1.35,47,12.6,1.4,{hull:{l:22,b:8,low:-3}}),ccut:C('cutter',1.35,112,20,2.6),cjae:C('jaeger',1.3,243,35,20),
 // class one on her own ShipSim (rides), people at the game's posts
 one_skiff:O('skiff','Skiff',{helm:[-20,9,-24,3.4],at:[0,0],fov:48,dress:{row:ROW,crew:[A('Fisher',0,1.02,-.8,P,'row',{hold:{hull:'Skiff',...ROW,rudder:0}})]}}),
 one_coaster:O('coaster','Coaster',{helm:[-31,10,-38,14.5],at:[1,0],fov:62,dress:{net:1,spray:{z:-23.5,b:1.2,n:34},crew:[A('BoatWoman',0,1.9,16,0,'tiller',{hold:{hull:'Coaster',sail:3,rudder:0}}),A('Fisher',4.4,1.9,-5.6,-.6,'look'),A('BayMender',0,3.95,-15.2,.1,'look',{ph:.4})]}}),
 one_bell:O('bellboat','BellTender',{helm:[-40,9,-44,13],at:[2,0],fov:56,dress:{spray:{z:-26,b:2.2,s:3.4,n:34},crew:[A('BoatCaptain',-1.8,2.2,18.6,0,'tiller',{hold:{hull:'BellTender',sail:1,rudder:0}}),A('SeWright',-6.6,2.2,3.2,P/2,'rail'),A('SeCaller',0,2.2,-17.4,0,'look')]}}),
 // parts and damage, on the sea
 fit_coaster:O('coaster','Coaster',{helm:[-33,11,-40,16],at:[1,0],fov:62,dress:{furled:1,net:1,fit:['IronBeak','PaintedEyes','IronStrakes','RedLantern','ShodRudder','DeepKeel'],crew:[A('BoatWoman',0,1.9,16,0,'tiller',{hold:{hull:'Coaster',sail:0,rudder:0}})]}}),
 fit_bell:O('bellboat','BellTender',{helm:[-42,10,-48,15],at:[-2,0],fov:58,dress:{fit:['DrakeSkull','HidePlating','DrownedLantern'],fitLight:'#ffd9a0',crew:[A('BoatCaptain',-1.8,2.2,18.6,0,'tiller',{hold:{hull:'BellTender',sail:1,rudder:0}}),A('SeWright',-6.6,2.2,3.2,P/2,'rail')]}}),
 lost_coaster:O('coaster','Coaster',{helm:[-40,24,-46,4],at:[2,-14],fov:58,dress:{net:1,fallen:{foot:6.75,z:-4.71,turn:-1.78,parts:['MastMain','IronMain','SailLug']},crew:[A('BoatWoman',0,1.9,16,0,'tiller',{hold:{hull:'Coaster',sail:0,rudder:0}}),A('Fisher',-4.6,1.9,1.4,P/2,'rail')]}}),
 // the same three from the captain's own place, straight behind (ShipCamera)
 see_skiff:see('skiff','Skiff',27,-.8,1.02,{row:ROW,crew:[A('BoatWoman',0,1.02,-.8,P,'row',{hold:{hull:'Skiff',...ROW,rudder:0}})]}),
 see_coaster:see('coaster','Coaster',45,16,1.9,{net:1,spray:{z:-23.5,b:1.2,n:34},crew:[A('BoatWoman',0,1.9,16,0,'tiller',{hold:{hull:'Coaster',sail:3,rudder:0}}),A('Fisher',-4.6,1.9,1.4,P/2,'rail'),A('BayMender',0,3.95,-15.2,.1,'look')]}),
 see_bell:see('bellboat','BellTender',51,18.6,2.2,{spray:{z:-26,b:2.2,s:3.4,n:34},crew:[A('BoatWoman',-1.8,2.2,18.6,0,'tiller',{hold:{hull:'BellTender',sail:1,rudder:0}}),A('SeWright',-6.6,2.2,3.2,P/2,'rail'),A('SeCaller',0,2.2,-17.4,0,'look')]}),
 ctit:C('titan',1.25,601,84,44,{eye:[91,124],pitch:.12,k:2,crew:TCREW}),
};

// films of class one: N=120 frames, five seconds; two strokes, and the coaster going past
{const E=module.exports,go=(k,v,o={})=>({...E[k],...o,long:5,ship:{...E[k].ship,v}});
 E.film_skiff=go('one_skiff',12);E.film_coaster=go('one_coaster',24);E.film_bell=go('one_bell',15)}
