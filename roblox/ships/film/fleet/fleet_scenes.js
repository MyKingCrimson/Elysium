// The scenes of the fleet: hull = half length and half breadth in the water, how she rides (k: share of the Jaeger's motion, up: lift), low: how deep the water is pressed down under her.
const MOON=+(process.env.MOON||150);
const DAY={sky:'MistClearDay',az:300,el:24,hour:16,rough:.35,hemi:3.6,sunCol:'#ffe2b8',o:{toward:'#fae0ba',away:'#9288b8',sunI:4.2,nodisc:1},g:{},t:62,long:1,fov:40,ship:{x:-14848,z:1792,yaw:2.95,v:0},gl:-8};
const HULL={ghostwood:{l:.01,b:.01,k:.35,up:1.5,low:400},titan:{l:166,b:42,k:.3,up:0,low:-2},drakewing:{l:120,b:30,k:.45,up:0,low:-2},jaeger:{l:58,b:18,k:.8,up:1,low:-2}};
const A=(who,x,y,z,yaw,job,o={})=>({who,at:[x,y,z],yaw,job,...o}),P=Math.PI;
// the hands of the ghostwood ship: her deck is at 34.9, the hall deck at 47.9
const GCREW=[A('BoatWoman',0,47.9,88.2,0,'helm'),A('BoatCaptain',-7,47.9,80,.2,'officer'),A('SeCaller',2,44.2,-138,.15,'look'),A('BoatAesir',-6,34.9,-3,1.1,'haul'),A('Fisher',-7.5,34.9,8.5,.6,'haul',{ph:.35}),A('SeMender',7,34.9,-62,-.9,'haul',{ph:.6}),A('SeWright',21,34.9,8,-P/2,'rail'),A('BayMender',-22,34.9,20,P/2,'rail'),A('Fisher',6,34.9,52,.4,'officer'),A('SeMender',-10,34.9,-32,2.4,'officer')];
const GD={vapour:'#dfeaf2',lamp:'#ffb46a',sails:[.92,.92,.92],tone:{Ghostwood:[.92,.92,.92],Deck:[1.25,1.2,1.15]},crew:GCREW};
const NIGHT={sky:'MistFullMoon',az:MOON,el:26,hour:0,storm:.1,rough:.5,hemi:1.5,sunCol:'#b4c8f0',o:{haze:[120,2400],dim:1,toward:'#4a5a74',away:'#1f2a3e',nodisc:1,warm:0,sunI:3.2},g:{lamp:[.52,.55,.68],sunC:[.34,.40,.52]},t:109,long:1,ship:{x:-21450,z:-6500,yaw:2.7,v:0},gl:-8};
const G=(o)=>({...DAY,model:'ghostwood',shade:260,hull:HULL.ghostwood,dress:GD,...o});
module.exports={
 gside:G({helm:[-330,40,-330,60],at:[0,0],fov:44}),
 gbow:G({helm:[-330,16,-240,85],at:[-40,0],fov:52}),
 gnight:{...G({}),...NIGHT,helm:[300,14,150,85],at:[60,0],fov:52,dress:{...GD,vapour:'#a9c4dc',seam:'#c9f2ff'}},
 ghelm:G({aboard:1,helm:[-104,58,5,51],at:[40,-4],fov:66,az:250,el:38}),
 gdeck:G({aboard:1,shade:150,helm:[38,41,-9,41],at:[-60,6],fov:62,az:200,el:42}),
 tbow:G({model:'titan',shade:330,hull:HULL.titan,dress:{},helm:[-440,14,-300,125],at:[-50,0],fov:52}),
 tnight:{...G({}),...NIGHT,model:'titan',shade:330,hull:HULL.titan,dress:{},helm:[-400,14,260,120],at:[-40,0],fov:56},
 dbow:G({model:'drakewing',hull:HULL.drakewing,dress:{},helm:[-330,14,-290,95],at:[-20,0],fov:52}),
 dside:G({model:'drakewing',hull:HULL.drakewing,dress:{},helm:[-30,40,-380,90],at:[0,0],fov:46}),
};
