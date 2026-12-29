const q9=new URLSearchParams(location.search);await import('./world.js');const {T,S}=K;K.U.region.value.set('#5FB0AE');await floorMesh(-50,'#B0A98E');K.mote();window.sightK=2.2;const nm=q9.get('m');const g=await K.glb(nm+'.glb');
const Y={Reefback:-40,Shroud:-38,Lampwarden:-46.2}[nm];g.position.y=Y;window.shadowAt=new T.Vector3(0,-50,0);
K.hemi.groundColor.set('#c8d4dc');const key=new T.DirectionalLight('#EAF4FF',2.4);key.position.set(-60,45,-70);S.add(key);const rim=new T.DirectionalLight('#9FD0E8',1.1);rim.position.set(60,10,50);S.add(rim);
const R={Reefback:31,Shroud:32,Lampwarden:19}[nm];const A=[[-.75,.18,-.75],[-1,.05,.05],[.35,.55,-.9],[.6,-.25,-.8]];window.nFrames=5;
window.frame=async i=>{if(i<4){const a=A[i],n=Math.hypot(...a);K.look([a[0]/n*R,Y+a[1]/n*R+1,a[2]/n*R],[0,Y+.5,nm==='Shroud'?2:0],58)}else{const h={Reefback:[-6,Y+3.5,-20,0,Y+1.8,-13],Shroud:[-6,Y+3,-13,0,Y+.6,-5],Lampwarden:[-7,Y+2.8,-13,0,Y+2,-5]}[nm];K.look(h.slice(0,3),h.slice(3),50)}K.draw(12)};
