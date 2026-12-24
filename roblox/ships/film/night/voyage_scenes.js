// One entry per scene: see sea/viewer/README.md; helm -> helm2 and at -> at2 move the camera over `long` seconds. voyage = what voyage.js puts aboard.
const HANDS=[[0,15.4,30.9,0,'helm'],[-6.5,15.4,20,.4,'stand'],[5.2,15.4,36,-.5,'officer'],[-7.7,8.1,-19,Math.PI/2,'rail'],[7.7,8.1,-13,-Math.PI/2,'rail'],[-7.7,8.1,-3,Math.PI/2,'rail'],[7.7,8.1,3,-Math.PI/2,'rail'],[7.7,8.1,11,-Math.PI/2,'rail'],[1.5,8.1,-2,.2,'stand'],[2,11.7,-34,.1,'stand']];
const FIT=['RedLantern','DrakeSkull','HidePlating','IronStrakes'];
const night={sky:'MistFullMoon',az:140,el:34,hour:0,storm:.35,rough:1.25,hemi:1.25,sunCol:'#b4c8f0',o:{haze:[120,1900],dim:1,toward:'#5a6c94',away:'#33406a',nodisc:1,warm:0,sunI:1.3},g:{lamp:[.52,.55,.68],sunC:[.34,.40,.52]}};
const lamps={lamps:[[0,25,-56],[0,27,48]],range:60,power:9,onWater:.32,lampColor:'#ff5434'};
const show={sky:'MistClearDay',az:300,el:24,hour:16,rough:.32,hemi:3.6,sunCol:'#ffe2b8',o:{toward:'#fae0ba',away:'#9288b8',sunI:4.2,nodisc:1},g:{},t:62,long:1,fov:40,ship:{x:-14848,z:1792,yaw:2.95,v:0},helm:[-118,16,-108,27],at:[4,0]};
const part=(fit,color='#ff5434')=>({...show,voyage:{fit,hands:HANDS,...lamps,power:0,lit:true,lampColor:color}});
module.exports={
 parts0:part([]),parts1:part(FIT),parts2:part(['SilentTusk','DrownedLantern','ShoreShellPlating','DrownedBell','ShellRudder']),parts3:part(['StandingTooth','SeamLantern','IronStrakes','WreckBell','CoilKeel']),
 refit:{sky:'MistClearDay',az:300,el:24,hour:16,rough:.32,hemi:3.6,sunCol:'#ffe2b8',o:{toward:'#fae0ba',away:'#9288b8',sunI:4.2,nodisc:1},g:{},t:60,long:15,fov:44,ship:{x:-14848,z:1792,yaw:2.95,v:0},helm:[-128,15,-104,25],helm2:[-116,14,-92,24],at:[-66,76],at2:[-62,70],voyage:{fit:FIT,fitAt:{DrakeSkull:2,RedLantern:4,HidePlating:6,IronStrakes:6},hands:HANDS,...lamps,power:0,lit:false}},
 dusk:{...night,sky:'MistClearDusk',az:200,el:3,hour:18.9,hemi:1.5,sunCol:'#d8a08c',o:{haze:[120,1900],dim:.85,toward:'#c08a88',away:'#56568a',nodisc:1,warm:.25,sunI:1.3},g:{lamp:[.50,.50,.66],sunC:[.5,.36,.34]},t:100,long:7,fov:64,ship:{x:-21450,z:-6500,yaw:2.7,v:18},helm:[104,31,-14,26],helm2:[92,30,-30,24],voyage:{fit:FIT,hands:HANDS,...lamps,lit:3}},
 beam:{...night,t:112,long:7,fov:58,ship:{x:-21450,z:-6500,yaw:2.7,v:18},helm:[-66,17,74,20],helm2:[-20,20,98,24],at:[14,0],at2:[-2,0],voyage:{fit:FIT,hands:HANDS,...lamps,lit:true}},
 mend:{...night,t:131,long:8,fov:46,ship:{x:-21450,z:-6500,yaw:2.7,v:7},helm:[-30,13,66,12],helm2:[4,17,56,12],at:[-2,0],at2:[-10,0],voyage:{fit:FIT,hands:HANDS.slice(0,3).concat([[-8.2,8.1,-5,Math.PI/2,'mend'],[-8.2,8.1,6,Math.PI/2,'rail'],[-8,8.1,19,Math.PI/2,'mend'],[3,8.1,10,Math.PI,'carry'],[7.7,8.1,-13,-Math.PI/2,'mend'],[1.5,8.1,-8,.6,'stand']]),...lamps,lit:true,holes:[[-11.65,11.5,-4.3,0,2.2],[-10.8,11.5,20.2,-.06,5.2]]}},
};
