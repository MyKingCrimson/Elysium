const P=Math.PI,A=(who,x,y,z,yaw,job,o={})=>({who,at:[x,y,z],yaw,job,...o});
const CREW=[A('BoatWoman',0,15.4,30.3,0,'helm'),A('BoatCaptain',-5.6,15.4,28,.2,'officer'),A('SeCaller',1.6,11.7,-34.5,.15,'look'),A('BoatAesir',-6.2,8.1,8.5,1.1,'haul'),A('Fisher',-5.2,8.1,13,.6,'haul',{ph:.35}),A('SeMender',5.6,8.1,-13,-.9,'haul',{ph:.6}),A('SeWright',6.6,8.1,3,-P/2,'rail')];
const DAY={sky:'MistCloudyDay',az:340,el:34,hour:15,hemi:3.8,sunCol:'#e6ddf0',foam:[.74,.80,.84],fov:62,o:{haze:[500,5200],dim:.95,toward:'#c9c3d6',away:'#6f7690',warm:.35,sunI:4},g:{lamp:[.60,.62,.70],sunC:[.40,.37,.36]}};
const J=(...r)=>({file:'jaeger.glb',ride:['Jaeger',...r],dress:{lamp:'#ff9a50',crew:CREW}});
const CLEAR=[38,92,-50,15.4];
const WH={...DAY,wheel:[38,92,-.26],fov:70};
const seen=q=>({...q,dress:{...q.dress,clear:CLEAR}});
const A0=+(process.env.A0||3),AT0=+(process.env.AT0||15);
module.exports={
 // the film: in from the race, out again, and over the brim
 f1:{...WH,ships:[seen(J(1000,1,'down',2,100,60))],at:10.5},
 f2:{...DAY,ships:[J(620,1,'good',4,100,60)],at:3,beside:[-150,46,-90,16,10],fov:58},
 f3:{...DAY,ships:[J(300,1,'adrift',3,100,60)],at:1.4,post:[4.3,135,200,25],fov:62},
 // straight down, under the chart
 chart:{...DAY,ships:[J(720,1,'good',3,100,2)],eye:[0,4600,1],aim:[0,0,0],fov:44,mid:[9770,2260],shade:200,o:{...DAY.o,haze:[9000,90000]},g:{lamp:[.62,.64,.72],sunC:[.40,.37,.36]},bare:1},
 arrive:{...WH,ships:[seen(J(1000,1,'down',2,100,60))],at:13.5},
 white:{...WH,ships:[seen(J(720,1,'good',3,100,90))],at:22},
 dark:{...WH,ships:[seen(J(720,1,'good',3,100,90))],at:30},
 line:{...DAY,ships:[{file:'fleet/coaster.glb',scale:.72,ride:['pair',1,620,A0,'-','-',100,80],hull:[13,5,2],dress:{crew:[]}},{...J(0),ride:['pair',2,620,A0,'-','-',100,80]}],line:[[0,9,46],[0,5,-11]],at:AT0,both:[165,120,22,2],wake:1,fov:64},
 race:{...DAY,ships:[J(620,1,'good',4,100,60)],at:6,beside:[-150,46,-90,16,10],fov:58},
 edge:{...DAY,ships:[J(330,1,'adrift',3,100,60)],at:3,beside:[-150,60,-120,-10,0],fov:60},
 brim:{...DAY,ships:[J(300,1,'adrift',3,100,60)],at:4,post:[4.3,135,200,25],fov:62},
};
