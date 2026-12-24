// One entry per scene: see sea/viewer/README.md; helm -> helm2 and at -> at2 move the camera over `long` seconds. voyage = what voyage.js puts aboard.
const P=Math.PI,A=(who,x,y,z,yaw,job,o={})=>({who,at:[x,y,z],yaw,job,...o});
const WHEEL=A('BoatWoman',0,15.4,30.3,0,'helm',{name:'Marrow',role:'at the wheel'}),OFFICER=A('BoatCaptain',-5.6,15.4,28,.2,'officer'),
 LOOK=A('SeCaller',1.6,11.7,-34.5,.15,'look'),LAMP=A('BayMender',3.4,15.4,42.5,2.7,'lamp');
const HAUL=[A('BoatAesir',-6.2,8.1,8.5,1.1,'haul',{name:'Iskander',role:'on the sails'}),A('Fisher',-5.2,8.1,13,.6,'haul',{ph:.35}),A('SeMender',5.6,8.1,-13,-.9,'haul',{ph:.6})];
const CREW=[WHEEL,OFFICER,LOOK,LAMP,...HAUL,A('SeWright',6.6,8.1,3,-P/2,'rail')];
// on deck: Iskander and two hired hands on the halyards by the main mast, the shipwright sees to the rail
const CREW2=[WHEEL,A('BoatCaptain',-5.6,15.4,24.6,.1,'officer'),LOOK,LAMP,A('BoatAesir',-7.2,8.1,1.2,.5,'haul',{name:'Iskander',role:'on the sails',to:[-8.6,40,-1]}),A('Fisher',-3.9,8.1,5.2,.35,'haul',{ph:.35,to:[-6,40,2]}),A('SeMender',4.6,8.1,7.5,-.4,'haul',{ph:.6,to:[8.6,40,4]}),A('SeWright',7.4,8.1,1.2,-P/2,'mend')];
// over the side: Iskander and the shipwright on a slung plank
const SIDE=A('BoatAesir',-14.2,6.6,-1.3,-P/2+.12,'mend',{name:'Iskander',role:'at the repairs',stage:12.5,mid:-4,glow:5}),WRIGHT=A('SeWright',-14.2,6.6,-6.7,-P/2-.1,'mend',{ph:.45});
const MENDERS=[WHEEL,OFFICER,LOOK,LAMP,HAUL[1],HAUL[2],SIDE,WRIGHT];
const FIT=['RedLantern','DrakeSkull','HidePlating','IronStrakes'];
// after dark the fog closes in round the ship and her lanterns are the only safe circle (Company.mood)
const CLOSED=[[30,105,.93]];
const night={fog:CLOSED,sky:'MistFullMoon',az:140,el:34,hour:0,storm:.35,rough:1.25,hemi:1.25,sunCol:'#b4c8f0',o:{haze:[120,1900],dim:1,toward:'#4a5a74',away:'#1f2a3e',nodisc:1,warm:0,sunI:1.3},g:{lamp:[.52,.55,.68],sunC:[.34,.40,.52]}};
const MOON=+(process.env.MOON||60);
const lamps={lamps:[[0,19.5,-74],[0,27,48]],range:60,power:9,onWater:.32,lampColor:'#ff8f45'};
const show={gl:-8,sky:'MistClearDay',az:300,el:24,hour:16,rough:.32,hemi:3.6,sunCol:'#ffe2b8',o:{toward:'#fae0ba',away:'#9288b8',sunI:4.2,nodisc:1},g:{},t:62,long:1,fov:40,ship:{x:-14848,z:1792,yaw:2.95,v:0},helm:[-118,16,-108,27],at:[4,0]};
const part=(fit,color='#ff8f45')=>({...show,voyage:{fit,crew:CREW,...lamps,power:0,lit:true,lampColor:color}});
module.exports={
 // pictures of the parts, one close picture of the deck, then the film in its order: refit, sail, dusk, blow, mend
 parts0:part([]),parts1:part(FIT),parts2:part(['SilentTusk','DrownedLantern','ShoreShellPlating','DrownedBell','ShellRudder']),parts3:part(['StandingTooth','SeamLantern','IronStrakes','WreckBell','CoilKeel']),
 deck:{...show,aboard:1,stick:.45,hemi:4.8,t:66,az:262,el:40,fov:43,helm:[-16.5,19.2,5.4,14.2],at:[-20,-1.3],voyage:{fit:FIT,crew:CREW2,...lamps,power:0,lit:false}},
 refit:{...show,t:60,long:6,fov:44,helm:[-128,15,-104,25],helm2:[-122,14,-97,24],at:[-66,76],at2:[-64,73],voyage:{fit:FIT,fitAt:{RedLantern:1.9},crew:CREW.map(c=>({...c,name:undefined})),...lamps,power:0,lit:false}},
 sail:{...show,aboard:1,stick:.45,hemi:4.8,t:66,az:262,el:40,long:5.5,rough:.5,fov:52,ship:{...show.ship,v:12},helm:[-19,19.4,6.6,14.8],helm2:[-15,20,5.6,15.2],at:[-20,-1.5],at2:[-22,-1],voyage:{fit:FIT,crew:CREW2,...lamps,power:0,lit:false}},
 dusk:{...night,fog:[[120,1900,0],[55,150,.8]],sky:'MistClearDusk',az:200,el:3,hour:18.9,hemi:2.3,sunCol:'#d8a08c',o:{haze:[120,1900],dim:.85,toward:'#c08a88',away:'#56568a',nodisc:1,warm:.25,sunI:1.3},g:{lamp:[.50,.50,.66],sunC:[.5,.36,.34]},t:100,long:8,fov:60,ship:{x:-21450,z:-6500,yaw:2.7,v:18},helm:[104,31,-14,26],helm2:[84,29,-30,23],voyage:{fit:FIT,crew:CREW.map(c=>({...c,name:undefined})),...lamps,lit:5}},
 // nothing left of the sea but what her lantern reaches
 alone:{...night,fog:[[88,42,1]],hemi:.9,az:MOON,el:22,o:{...night.o,sunI:.7,toward:'#0f1620',away:'#080c12'},g:{lamp:[.17,.19,.25],sunC:[.08,.10,.14]},t:109,long:5,fov:50,rough:1.1,ship:{x:-21450,z:-6500,yaw:2.7,v:14},helm:[100,34,66,16],helm2:[92,31,60,16],at:[-14,4],at2:[-10,2],voyage:{fit:FIT,crew:CREW.map(c=>({...c,name:undefined})),...lamps,lamps:[[0,19.5,-62],[0,27,40]],range:92,power:9,onWater:.75,lit:true}},
 blow:{...night,hemi:3.6,az:MOON,el:22,o:{...night.o,sunI:6},t:112,long:5.5,fov:46,ship:{x:-21450,z:-6500,yaw:2.7,v:16},helm:[-30,14,46,11.5],helm2:[-20,13.5,40,10.5],at:[-3,8],at2:[-8,8],voyage:{fit:FIT,crew:CREW,...lamps,lit:true,holes:[[-11.65,11.5,-4.3,0,99,0,2],[-10.8,11.5,20.2,-.06,99,0,2.35]]}},
 mend:{...night,hemi:2.8,az:MOON,el:22,o:{...night.o,sunI:3.6},stick:.55,t:131,long:9,fov:40,rough:.9,ship:{x:-21450,z:-6500,yaw:2.7,v:5},helm:[-25,15.5,37,6.6],helm2:[-19,15,34,6.4],at:[1,12],at2:[2,12],voyage:{fit:FIT,crew:MENDERS,...lamps,lit:true,holes:[[-11.65,11.5,-4.3,0,1.4,2.2],[-10.8,11.5,20.2,-.06,99]]}},
};
