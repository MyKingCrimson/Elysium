// The scenes of the fleet: hull = half length and half breadth in the water, how she rides (k: share of the Jaeger's motion, up: lift), low: how deep the water is pressed down under her.
const MOON=+(process.env.MOON||150);
const DAY={sky:'MistClearDay',az:300,el:24,hour:16,rough:.35,hemi:3.6,sunCol:'#ffe2b8',o:{toward:'#fae0ba',away:'#9288b8',sunI:4.2,nodisc:1},g:{},t:62,long:1,fov:40,ship:{x:-14848,z:1792,yaw:2.95,v:0},gl:-8};
const HULL={ghostwood:{l:.01,b:.01,k:.3,up:-2.4,low:400},titan:{l:205,b:50,k:.12,up:-20,low:60},drakewing:{l:132,b:32,k:.3,up:-15,low:60},jaeger:{l:58,b:18,k:.8,up:1,low:-2}};
const A=(who,x,y,z,yaw,job,o={})=>({who,at:[x,y,z],yaw,job,...o}),P=Math.PI;
// the hands of the ghostwood ship: her deck is at 34.9, the hall deck at 47.9
const GCREW=[A('BoatWoman',0,47.9,88.2,0,'helm'),A('BoatCaptain',-7,47.9,80,.2,'officer'),A('SeCaller',2,44.2,-138,.15,'look'),A('BoatAesir',-6,34.9,-3,1.1,'haul'),A('Fisher',-7.5,34.9,8.5,.6,'haul',{ph:.35}),A('SeMender',7,34.9,-62,-.9,'haul',{ph:.6}),A('SeWright',21,34.9,8,-P/2,'rail'),A('BayMender',-22,34.9,20,P/2,'rail'),A('Fisher',6,34.9,52,.4,'officer'),A('SeMender',-10,34.9,-32,2.4,'officer')];
const GD={vapour:'#dfeaf2',lamp:'#ffb46a',sails:[.92,.92,.92],tone:{Ghostwood:[.92,.92,.92],Deck:[1.25,1.2,1.15]},crew:GCREW};
// people of the Titan: her street is at 30, the forecastle at 47.5, the hall deck at 55
const TCREW=[A('SeCaller',0,47.5,-196,.1,'look'),A('BoatAesir',30,47.5,-160,-P/2,'rail'),A('BoatWoman',-30,47.5,-160,P/2,'rail'),A('SeMender',26,47.5,-140,-1,'officer'),A('BayMender',-24,47.5,-146,1,'officer'),A('SeWright',34,55,100,-P/2,'rail'),A('BoatCaptain',-34,55,100,P/2,'rail'),A('Fisher',44,30,20,-P/2,'rail'),A('Fisher',-44,30,20,P/2,'rail'),A('SeMender',44,30,-40,-P/2,'rail'),A('SeWright',-44,30,-40,P/2,'rail')];
const TD=(x,y=-8)=>({crew:TCREW,mist:{n:60,y:-4,color:'#cfc6dc',a:.22,b:70,l:260},beside:{file:'fleet/beside.glb',at:[x,y,-40],yaw:.08}});
const TW=c=>({n:320,color:c,z0:-204,z1:60,b:66,h:14,s:30,y:-10});
const NIGHT={sky:'MistFullMoon',az:MOON,el:26,hour:0,storm:.1,rough:.5,hemi:1.5,sunCol:'#b4c8f0',o:{haze:[120,2400],dim:1,toward:'#4a5a74',away:'#1f2a3e',nodisc:1,warm:0,sunI:3.2},g:{lamp:[.52,.55,.68],sunC:[.34,.40,.52]},t:109,long:1,ship:{x:-21450,z:-6500,yaw:2.7,v:0},gl:-8};
const G=(o)=>({...DAY,n:64,c:12,model:'ghostwood',shade:260,hull:HULL.ghostwood,dress:GD,...o});
module.exports={
 gside:G({helm:[-330,40,-330,60],at:[0,0],fov:44}),
 gbow:G({helm:[-330,16,-240,85],at:[-40,0],fov:52}),
 gnight:{...G({}),...NIGHT,helm:[300,14,150,85],at:[60,0],fov:52,dress:{...GD,vapour:'#a9c4dc',seam:'#c9f2ff'}},
 ghelm:G({aboard:1,helm:[-104,58,5,51],at:[40,-4],fov:66,az:250,el:38}),
 gdeck:G({aboard:1,shade:150,helm:[38,41,-9,41],at:[-60,6],fov:62,az:200,el:42}),
 tbow:G({model:'titan',shade:330,hull:HULL.titan,dress:{...TD(185),wave:TW('#f2f0f4')},helm:[-520,22,-330,140],at:[-40,0],fov:48}),
 tnight:{...G({}),...NIGHT,model:'titan',shade:330,hull:HULL.titan,dress:{...TD(-185),wave:TW('#8fa3c8'),mist:{n:60,y:-4,color:'#5a6890',a:.22,b:70,l:260}},helm:[-520,24,330,140],at:[-40,0],fov:50},
 dbow:G({model:'drakewing',hull:HULL.drakewing,dress:{wave:{n:240,color:'#f2f0f4',z0:-120,z1:30,b:36,h:7,s:15,y:-7}},helm:[-330,24,-290,100],at:[-20,0],fov:52}),
 dside:G({model:'drakewing',hull:HULL.drakewing,dress:{wave:{n:240,color:'#f2f0f4',z0:-120,z1:30,b:36,h:7,s:15,y:-7}},helm:[-30,40,-380,90],at:[0,0],fov:46}),
};
