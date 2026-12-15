// Same equations and numbers as PoleSwing.lua / Grapple.lua (TraverseData), in a side view (x along the swing, y up).
const P={Reach:2.6,HandsUp:2.4,Arm:3.3,Damp:0.35,Pump:7.5,MaxSpin:9,StartBoost:1.1,HangSpin:0.5,HangAngle:0.22,ReleaseBoost:1.45,ReleaseUp:10,Gravity:0.6,MaxRelease:50,PullTime:0.55,StandUp:3.1,SameBarLock:0.55};
const G={MinLength:4.5,MaxSpeed:52,Tighten:8,RopeFly:0.12,RopeSpeed:170,TapTime:0.18,Range:75,Swing:{GroundClear:3.5,Shorten:3,Boost:22,BoostTo:46,ReleaseBoost:1.08,ReleaseUp:14,ReleaseKick:6,AutoRelease:0.2},Zip:{ReelSpeed:45,Pull:60,Arrive:6,ArriveHop:16,ReleaseBoost:1.05,ReleaseUp:8}};
const REL2=(typeof RELW!=='undefined')?RELW:9, REL=(typeof RELV!=='undefined')?RELV:0.6, GRAV=196.2, HIP=3, DT=1/60;
const bars=[{x:34,y:12.5},{x:42,y:13},{x:48,y:16}];
const rings=[{x:74,y:50},{x:124,y:54},{x:172,y:50,zip:true}]; const ring=rings[0];
function attach(s,a,t){ const d=Math.hypot(a.x-s.x,a.y-s.y); s.rope={at:a,t0:t,fly:Math.min(d/G.RopeSpeed,G.RopeFly),len:a.zip?d:Math.max(G.MinLength,Math.min(d,a.y-G.Swing.GroundClear))}; s.mode=a.zip?'zip':'rope'; s.next=(s.next||0)+1; }
function simulate(){
  const out=[]; let s={x:0,y:HIP,vx:24,vy:0,mode:'run',theta:0,omega:0,bar:null,lock:null,lockT:0,t:0,rope:null,pull:0,from:null,lean:0,speed:24,catches:0,stoodAt:0};
  for(let i=0;i<60*16;i++){
    const t=s.t=i*DT;
    if(s.mode==='run'){ s.x+=s.vx*DT; if(s.x>=bars[0].x-6.5){s.mode='air';s.vy=50;} }
    else if(s.mode==='air'){
      s.vy-=GRAV*DT; s.x+=s.vx*DT; s.y+=s.vy*DT;
      for(const b of bars){ if(b===s.lock&&t<s.lockT) continue;
        const dx=b.x-s.x, dy=b.y-(s.y+P.HandsUp);
        if(Math.hypot(dx,dy)<=P.Reach){ const ax=s.x-b.x, ay=s.y-b.y; s.theta=Math.atan2(ax,-ay);
          const tx=Math.cos(s.theta), ty=Math.sin(s.theta); s.omega=Math.max(-P.MaxSpin,Math.min(P.MaxSpin,(s.vx*tx+s.vy*ty)/P.Arm*P.StartBoost)); s.bar=b; s.mode='swing'; s.since=t; s.catches++; break; } }
      if(s.mode==='air'&&s.y<=HIP&&s.vy<0){ s.y=HIP; s.vy=0; s.mode='land'; s.vx*=0.9; }
    }
    else if(s.mode==='swing'||s.mode==='hang'){
      const last=s.bar===bars[2];
      const way=Math.abs(s.omega)>0.25?Math.sign(s.omega):1; let push = (last ? (Math.abs(s.omega)>0.3||Math.abs(s.theta)>0.1? -1:0) : 1)*way; // back held on the last bar, forward on the others
      const pull=-(GRAV*P.Gravity/P.Arm)*Math.sin(s.theta)-P.Damp*s.omega+P.Pump*push*Math.cos(s.theta);
      s.omega=Math.max(-P.MaxSpin,Math.min(P.MaxSpin,s.omega+pull*DT)); s.theta+=s.omega*DT;
      s.x=s.bar.x+Math.sin(s.theta)*P.Arm; s.y=s.bar.y-Math.cos(s.theta)*P.Arm;
      s.vx=Math.cos(s.theta)*P.Arm*s.omega; s.vy=Math.sin(s.theta)*P.Arm*s.omega;
      const still=Math.abs(s.omega)<P.HangSpin&&Math.abs(Math.sin(s.theta))<P.HangAngle&&Math.cos(s.theta)>0;
      s.mode=still?'hang':(s.mode==='hang'&&!(Math.abs(s.omega)>P.HangSpin*1.6||Math.abs(Math.sin(s.theta))>P.HangAngle*1.6)?'hang':'swing');
      if(!last&&s.omega>0&&s.theta>REL&&t-s.since>0.25){ let vx=s.vx*P.ReleaseBoost, vy=s.vy*P.ReleaseBoost+P.ReleaseUp; const m=Math.hypot(vx,vy); if(m>P.MaxRelease){vx*=P.MaxRelease/m;vy*=P.MaxRelease/m;} s.vx=vx;s.vy=vy;s.lock=s.bar;s.lockT=t+P.SameBarLock;s.bar=null;s.mode='air'; }
      else if(last&&s.mode==='hang'&&t-s.since>1.6){ s.mode='pullup'; s.pull=t; s.from={x:s.x,y:s.y}; }
    }
    else if(s.mode==='pullup'){
      const u=Math.min(1,(t-s.pull)/P.PullTime), e=u*u*(3-2*u), lift=Math.min(1,e*1.6);
      s.x=s.from.x+(s.bar.x-s.from.x)*e; s.y=s.from.y+(s.bar.y+P.StandUp-s.from.y)*lift; s.vx=s.vy=0;
      if(u>=1){ s.mode='stand'; s.stoodAt=t; }
    }
    else if(s.mode==='stand'){ if(t-s.stoodAt>0.6){ attach(s,rings[0],t); s.vy=Math.max(s.vy,12); s.vx=10; } }
    else if(s.mode==='rope'||s.mode==='zip'){
      const r=s.rope, a=r.at, dx=a.x-s.x, dy=a.y-s.y, d=Math.hypot(dx,dy), ux=dx/d, uy=dy/d, zip=s.mode==='zip';
      s.vy-=GRAV*DT;
      r.len=Math.max(G.MinLength,Math.min(r.len,d)-(zip?G.Zip.ReelSpeed:G.Swing.Shorten)*DT);
      if(d>r.len){ const inward=s.vx*ux+s.vy*uy, need=Math.min(G.MaxSpeed,(d-r.len)*G.Tighten); if(inward<need){s.vx+=ux*(need-inward);s.vy+=uy*(need-inward);} if(zip){s.vx+=ux*G.Zip.Pull*DT;s.vy+=uy*G.Zip.Pull*DT;} }
      if(!zip&&Math.hypot(s.vx,s.vy)<G.Swing.BoostTo){ const h=s.vx>=0?1:-1, ax=h-ux*(h*ux), ay=-uy*(h*ux), m=Math.hypot(ax,ay); if(m>0.05){s.vx+=ax/m*G.Swing.Boost*DT;s.vy+=ay/m*G.Swing.Boost*DT;} }
      let m=Math.hypot(s.vx,s.vy); if(m>G.MaxSpeed){s.vx*=G.MaxSpeed/m;s.vy*=G.MaxSpeed/m;}
      s.x+=s.vx*DT; s.y+=s.vy*DT; if(s.y<HIP){s.y=HIP; if(s.vy<0)s.vy=0;}
      const el=t-r.t0;
      if(zip){ if(d<=G.Zip.Arrive){ s.vx*=G.Zip.ReleaseBoost; s.vy=s.vy*G.Zip.ReleaseBoost+G.Zip.ArriveHop; s.rope=null; s.mode='fly'; s.next=99; } }
      else if(el>G.TapTime&&s.vy>0&&(uy<G.Swing.AutoRelease||ux<-0.5)){ // the player lets go on the way up
        const f=Math.abs(s.vx)||1; s.vx=s.vx*G.Swing.ReleaseBoost+Math.sign(s.vx)*G.Swing.ReleaseKick; s.vy=s.vy*G.Swing.ReleaseBoost+G.Swing.ReleaseUp;
        m=Math.hypot(s.vx,s.vy); if(m>G.MaxSpeed){s.vx*=G.MaxSpeed/m;s.vy*=G.MaxSpeed/m;} s.rope=null; s.mode='fly'; s.released=t; }
    }
    else if(s.mode==='fly'){ s.vy-=GRAV*DT; s.x+=s.vx*DT; s.y+=s.vy*DT;
      const nx=rings[s.next];
      if(nx&&t-s.released>0.22&&nx.x-s.x<(nx.zip?46:34)&&nx.x>s.x+6&&Math.hypot(nx.x-s.x,nx.y-s.y)<G.Range){ attach(s,nx,t); }
      else if(s.y<=HIP&&s.vy<0){s.y=HIP;s.vy=0;s.mode='land';} }
    else if(s.mode==='land'){ s.x+=s.vx*DT; s.vx=Math.max(16,s.vx-30*DT); }
    s.speed=Math.hypot(s.vx,s.vy);
    out.push({t,x:s.x,y:s.y,vx:s.vx,vy:s.vy,mode:s.mode,theta:s.theta,bar:s.bar,speed:s.speed,rope:s.rope?{...s.rope}:null});
  }
  return out;
}
if(typeof module!=='undefined'){ module.exports={simulate,bars,rings,P,G}; }
