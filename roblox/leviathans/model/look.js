import {Engine,V,path,lerp,sm,clamp,T} from '/src/engine.js';
export let E;const B={};
export async function init(w,h,ss){E=new Engine(w,h,ss)}
const STUDIO={sunDir:V(.45,.62,.62).normalize(),sun2:V(-.8,.3,-.5).normalize(),sunCol:'#fff2dc',zen:'#7f93a8',hor:'#c3ccd2',glow:'#6b6257',deep:'#8a939b',shal:'#8a939b',sunLow:0,cloud:0,mistD:0,fogN:4000,fogD:9000,key:2.0,exp:1.0};
export async function frame(name,t){const [b,v]=name.split('_');for(const x of E.bodies)x.mesh.visible=false;if(!B[b]){B[b]=E.add(await E.body(b))}const o=B[b];o.mesh.visible=true;E.set(STUDIO);o.un.uLive.value=0;o.glow('#bcc6ff',.9);const P=(await import('/src/views.js')).default[b];(P.pose||(()=>{}))(o,t);o.solve();const c=P[v];E.focus(V(...c.at),c.r||c.d*.7);const a=c.az*Math.PI/180,e=(c.el||12)*Math.PI/180;E.view(V(c.at[0]+Math.sin(a)*Math.cos(e)*c.d,c.at[1]+Math.sin(e)*c.d,c.at[2]+Math.cos(a)*Math.cos(e)*c.d),V(...c.at),c.fov||28);E.draw(false)}
