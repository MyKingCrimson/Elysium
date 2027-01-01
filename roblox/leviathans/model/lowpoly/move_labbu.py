"""How Labbu moves: a ship on a still sea. Eight stones rise in a ring round it, shut like a bud. They lean back, the sea inside sinks away and there is a mouth under it. The legs feel along the rim, one after another, and the ship slides."""
import sys; sys.path[:0]=['/tmp/g','/tmp/m']; from pose import *; import labbu
J=json.load(open('/tmp/g/out/labbu/bones.json')); DUR=14.; NAMES=[b['n'] for b in J['bones']]; H0={b['n']:np.array(b['h'])/SC for b in J['bones']}; PAR={b['n']:b['p'] for b in J['bones']}
hump=lambda t,a,d:float(ss(0,1,(t-a)/d)); OPEN=6.0; UP=[1.5,2.5,1.9,3.1,2.2,2.9,1.7,2.7]; SHUT=11.2
AXZ=-6.6
def tilt(i,t):
    """degrees a stone leans in (+) or out (-): in while it rises, out as the mouth opens, then in again"""
    lag=.16*((i*3)%8); k=hump(t,4.6+lag,3.0); over=3.0*math.exp(-((t-7.9-lag)/.55)**2); b=hump(t,SHUT+lag*.6,3.2); return 10*(1-k)-3.*k-over+11.*b+.5*math.sin(.9*t+i)
def lift(i,t): return -27.*(1-hump(t,UP[i],3.3))-.6*math.exp(-((t-UP[i]-3.9)/.4)**2)
def leg(k,t):
    """each leg opens out, reaches over the rim and rakes in; the reach runs round the mouth"""
    a=math.atan2(H0[f'Leg{k+1}A'][1],H0[f'Leg{k+1}A'][0]); ph=(.27*(t-OPEN)-a/(2*math.pi)*2+.07*math.sin(k*5.1))%1.; f=lambda q:(ss(0,.42,q%1.)-ss(.50,.80,q%1.)); g=hump(t,6.2,1.6); A,B,C=[float(f(ph-l)) for l in (0,.07,.14)]; r=1-hump(t,5.2+.05*(k%5),2.2)
    return a,(-24*A*g+26*r+1.2*math.sin(1.7*t+k),-20*B*g+20*r+1.5*math.sin(1.9*t+k+1),-26*C*g+16*r)
def at(t,b=None):
    """b = another blow (blows.py): how the stones lean, how the legs stand, how far the throat shuts and lifts"""
    sink=-24*(1-hump(t,2.2,3.6))+(b.get('lift',0.) if b else 0.); br=.12*math.sin(1.0*t); base=np.eye(4); base[2,3]=(AXZ+sink+br)*SC; W={}
    for n in NAMES:
        p=PAR[n]; L=np.eye(4); h=H0[n]*SC; T_=np.eye(4); T_[:3,3]=h; I=np.eye(4); I[:3,3]=-h; Q=np.eye(4)
        if n.startswith('Stone'):
            i=int(n[5:])-1; a=labbu.ang(i); Q=spin((-math.sin(a),math.cos(a),0),-tilt(i,t)-(b.get('stone',0.) if b else 0.)); T_[2,3]+=(lift(i,t)-sink)*SC
        elif n.startswith('Leg'): k=int(n[3:-1])-1; a,q=leg(k,t); q=b['leg'](k,q) if b and 'leg' in b else q; Q=spin((-math.sin(a),math.cos(a),0),-q['ABC'.index(n[-1])]); Q=spin((0,0,1),q[3])@Q if len(q)>3 and n[-1]=='A' else Q      # a leg can swivel at its root
        elif n.startswith('Eye'): Q=spin((0,0,1),9*math.sin(.8*t+int(n[3:])*1.7)+4*math.sin(2.1*t+int(n[3:])))
        elif n.startswith('Fold'): i=int(n[4:])-1; a=2*math.pi*i/8; sw_=math.sin(.8*t-.785*i*2)*hump(t,OPEN,2); Q=spin((-math.sin(a),math.cos(a),0),4.*sw_+25.*(b.get('swallow',0.) if b else hump(t,11.6,1.6)))      # the throat swallows, fold after fold
        elif n[0]=='S' and n!='S00': Q=spin((0,1,0),1.1*math.sin(.8*t-.5*int(n[1:])))
        W[n]=(W[p] if p in W else base)@T_@Q@I
    return W,None,None
def well(t): k=hump(t,OPEN-.6,3.2); e=max(t-OPEN,0); return 8*k,15.,11.5,min(.9*e+2.2*e*e,60.)
zw=lambda r,t:-well(t)[0]*math.exp(-(r/15.)**1.4)
def rings(t): return []
class Curtain:
    """the sea going over the edge: a point falls as water falls, so its streaks stretch as they drop, and the sheet tears"""
    def __init__(s,P):
        s.P=P; th=np.linspace(0,2*np.pi,561)[:-1]; s.T,s.I=np.meshgrid(th,np.linspace(0,1,56)); r,c=s.T.shape; k=np.arange(r*c).reshape(r,c); F=np.stack([k[:-1],np.roll(k[:-1],-1,1),np.roll(k[1:],-1,1),k[1:]],-1).reshape(-1,4); me=bpy.data.meshes.new('pour'); me.from_pydata(np.zeros((r*c,3)).tolist(),[],F.tolist()); me.polygons.foreach_set('use_smooth',np.ones(len(F),bool)); s.col=me.color_attributes.new('c','FLOAT_COLOR','POINT'); s.me=me
        m=bpy.data.materials.new('pour'); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']; n=nt.nodes.new('ShaderNodeAttribute'); n.attribute_name='c'; nt.links.new(n.outputs['Color'],b.inputs['Base Color']); nt.links.new(n.outputs['Alpha'],b.inputs['Alpha']); b.inputs['Roughness'].default_value=.6; b.inputs['Specular IOR Level'].default_value=0.; me.materials.append(m); s.o=bpy.data.objects.new('pour',me); bpy.context.collection.objects.link(s.o)
    def set(s,t):
        s.o.hide_render=t<OPEN+.15
        if s.o.hide_render: return
        T,I=s.T,s.I; dr=well(t)[3]; g=7.; z0=zw(11.5,t); H=min(dr,13.); fall=np.clip((I-.22)/.78,0,1); d=H*fall**1.6; tau=np.sqrt(2*(d+.15)/g); w=.10*t; u,v=np.cos(T+w)*12,np.sin(T+w)*12; fo=np.sin((T+w)*11+1.5*np.sin((T+w)*3))+.6*np.sin((T+w)*27); r=np.where(I<.22,13.2-I/.22*1.7,11.5-.55*np.sqrt(np.clip(d,0,3)))+.18*fo*ss(.1,.6,I); z=np.where(I<.22,0,0.)-np.array([[-zw(q,t) for q in row] for row in r[:, :1]])+0*r-d+.04
        a=wob(np.stack([u,v,(tau-t)*2.4],-1).reshape(-1,3),.9).reshape(T.shape); b=wob(np.stack([u,v,(tau-t)*2.4],-1).reshape(-1,3),2.1,1).reshape(T.shape); c=wob(np.stack([u,v,(tau-t)*1.3],-1).reshape(-1,3),3.,5).reshape(T.shape); n1=.5*a+.6*b; th_=1.9-2.3*ss(.35,1.,I); ed=ss(.55,0,th_-n1)*ss(.3,.6,I); al=ss(-.02,.10,th_-n1)*ss(0,.12,I); q=np.clip(.24+.18*c+.12*ss(.05,.25,I)*ss(.5,.25,I),0,1); C=tone(s.P[:-1],q.ravel()).reshape(T.shape+(3,)); k=np.clip(.75*ed+.35*ss(.55,1.,I)*(c>.0),0,1)[...,None]; C=C*(1-k)+s.P[-1]*.62*k
        s.me.vertices.foreach_set('co',np.stack([r*np.cos(T),r*np.sin(T),z],-1).astype('f').ravel()); s.col.data.foreach_set('color',np.dstack([C,al]).astype('f').ravel()); s.me.update()
def boat(t):
    """rides in slow circles, is drawn along the rim, goes bow first over it and hangs"""
    k=hump(t,7.0,3.6); a=math.radians(-128+65*hump(t,2.5,7.6)+.8*max(t-10.5,0)); r=11.9-.7*k; hd=(1-hump(t,8.1,3.0))*(math.degrees(a)+90)+hump(t,8.1,3.0)*168; x,y=r*math.cos(a),r*math.sin(a); p=hump(t,8.6,2.8); return x,y,hd,zw(r,t)*(1-.2*p)+.25*p,-1.9*p,-.18*p+.10*math.sin(1.3*t)*p
def stage(k):
    import dread; from dread import heaven,sun,lamp; from common import ship_on
    lk.EYEK=.6; heaven('#76756f','#33373b',(20,0),0.,amb=.32); bpy.data.objects['s'].data.energy=0; sun(24,-165,2.2,(1.,.94,.85)); sun(52,30,2.4,(.85,.92,1.)); old=set(bpy.data.objects); lamp((0,0,-12),23000,hx('#ffa27c'),2.); L=[o for o in bpy.data.objects if o not in old and o.type=='LIGHT']
    c=dict(lo='#4a4944',hi='#121417',glow='#8f8878',glowdir=(-.1,1,.10),top=.6,gk=.5,gp=6,gw=.4,sea=.05,mist=.12,run=.25,fw=.42,fog=(36,130,6,1.0),ck=.6,cs=1.3,seed=3,exp=.95,rain=dread.RAIN[:2]); pal='#060a0b #0d1516 #182324 #31403f #b4bab0'; E,T_,ln=dread.LABCAM; cur=Curtain(ramp(pal)); ride=ship_on(E,.5,boat,rings,40); e0=[l.data.energy for l in L]
    def ship(t):
        ride(t); cur.set(t); g=hump(t,OPEN,2.2)*(1+.10*math.sin(1.0*t)+.05*math.sin(2.7*t))
        for l,e in zip(L,e0): l.data.energy=e*g
    dr=[(UP[i]+.15,2.4,900,(lambda a:lambda t:(17*math.cos(a),17*math.sin(a)))(labbu.ang(i)),3.6,4.2,1.2,.05) for i in range(8)]
    return dict(pal=pal,E=E,T=T_,h=.5,c=c,ship=ship,drops=dr,amb=.32,spray=(.42,.44,.42))
def weather_at(t,cur,c):
    c['surf']=[(17.6*math.cos(labbu.ang(i)),17.6*math.sin(labbu.ang(i)),1.2+1.0*hump(t,UP[i],2.),1.2+1.0*hump(t,UP[i],2.),4.5) for i in range(8) if t>UP[i]+.1]; w=well(t)
    if t>OPEN-.5: c.update(whirl=(w[0],15.,15.),wk=hump(t,OPEN-.5,2.)); 
    if w[3]>2: c.update(pit=-9.,pitk=6.)
    k=hump(t,1.2,5.5); E=V(6,-37,8.0)+V(.12*math.sin(.5*t),0,.16*math.sin(.7*t)-3.2*(1-k)); Tg=V(3.5,0,1.8)*(1-k)+V(-.5,0,4.6)*k; sh=sum(.05*math.exp(-((t-a-1.2)/.9)**2) for a in UP); Tg=Tg+V(math.sin(t*61),0,math.cos(t*53))*sh; c['roll']=.5*math.sin(.6*t); return c,tuple(E),tuple(Tg),21.
if __name__=='__main__':
    z=[(p,np.load(f'/tmp/g/out/labbu/{p}.npz')) for p in ('StonesA','StonesB')]
    from scipy.spatial import cKDTree
    for t in np.arange(0,DUR+.1,2):
        D=at(t)[0]; Q={}
        for p,a in z:
            P,_=bend(a,D); w=a['j'][:,0]
            for j in set(w): Q[int(a['bones'][j][5:])]=P[w==j]/SC
        m=min((cKDTree(Q[i]).query(Q[i%8+1])[0].min(),i) for i in range(1,9)); print(t,'stones nearest',round(m[0],2),m[1],'tips',[round(float(Q[i][:,2].max()),1) for i in range(1,9)],'boat',np.round(boat(t),2))
