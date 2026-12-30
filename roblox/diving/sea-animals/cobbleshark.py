"""COBBLE SHARK. Real: the tasselled wobbegong, a flat carpet shark that lies still on the ground with a beard like weed and opens its whole head.
Creatures of Sonaria: leaf-like frills and a bold broken pattern. Barotrauma: the wide sudden mouth of the Latcher."""
from sea import *
P=ramp('#241d10','#4c4420','#7d7434','#b3a354','#ddcf92','#f6eec8'); RU=hx('#a35a2c'); MO=hx('#d8b9a0'); MD=hx('#4a2620')
B=[(8.6,0,.5,.3,.10,.2),(8.1,0,.55,2.2,.45,.45),(7,0,.6,3.4,.85,.6),(5,0,.7,4.0,1.2,.7),(2.8,0,.75,3.5,1.45,.75),(.4,-.1,.75,2.5,1.4,.75),(-2.5,-.4,.75,1.7,1.15,.7),(-5.5,-.4,.8,1.05,.9,.6),(-8.5,.5,.85,.6,.7,.45),(-12.4,2.4,.9,.12,.45,.3)]
def build(M):
    prop(M,[(8.6,.80,.94,.80,0,.4),(5,.84,.96,.84,0,.4),(1.5,1,.92,.92,0,.5),(-2.5,1.3,1.02,.9,-.4,.6),(-8,1.4,1.05,1,.5,.7),(-13,1.15,1,1,2.4,.9)])
    C=Clay2((-13,-5.4,-.6),(9.4,5.4,3.4),.13); C.loft(B,.3,2.3)
    for s in (1,-1): C.cone((5.8,s*1.7,1.55),(3.4,s*2.0,1.75),.42,.5,.4); C.ball((3.0,s*2.35,1.75),(.5,.22,.3),.1,cut=True); C.cone((2,s*2.2,.7),(-1.5,s*1.6,.7),.75,.4,.6)
    C.ball((8.3,0,.72),(2.5,3.0,.42),.1,cut=True)                                   # the mouth is as wide as the head
    def col(p,n):
        x,y,z=p.T; w=wob(p,.7); d,d2,k=cells(p,.95,2,(1,1,.6)); e=d2-d; t=.42+.13*w+.12*(k-.5); c=pal(t,P); c[e<.10]=pal(np.full(len(p),.72),P)[e<.10]; c[(d<.26)&(k>.45)]=P[0]*1.2; ph=(x+.9*w)/3.7; bar=np.abs(ph%1-.5)<.20+.05*w
        c=np.where((bar)[:,None],mixc(c,P[0]*1.5,.72),c); lip=np.abs(np.abs(ph%1-.5)-(.22+.05*w))<.025; c[lip]=P[4]; d,_,k=cells(p,1.6,5); m=(d<.23)&(k>.5); c[m]=RU; b=ss(.25,-.1,z-.3+.1*w); c=mixc(c,P[4],b); m=(x>5.7)&(np.abs(z-.72)<.40)&(np.abs(y)<3.0)&(np.abs(n[:,2])>.45); c[m]=mixc(MO,MD,ss(8.2,6.4,x))[m]; return c,np.zeros(len(p))
    skin(M,C,5200,col)
    for s in (1,-1): eye(M,(4.7,s*2.0,2.0),(.35,s*.75,.9),.40,'#d9b04a',hide='#4c4420',open_=.6,pupil='bar')
    for i in range(23):
        a=math.radians((i-11)*6.6); q=V(5.55+2.75*math.cos(a),3.1*math.sin(a),1.06); L=.62-.18*(i%2); tooth(M,q,(.1,0,-1),L,.10,(-.5,0,0)); q[2]=.36; tooth(M,q-V(.2,0,0),(.1,0,1),L*.8,.09,(-.5,0,0))
    lf=lambda a,b,c:(lambda u,v,p:(mixc(hx(a),mixc(hx(b),hx(c),ss(.6,1,u)),ss(0,.5,u))*np.where(v>0,1.1,.8)[:,None],np.zeros(len(u))))
    pal3=[lf('#4c4420','#8f8a3c','#e2d68e'),lf('#4c4420','#b3a354','#f6eec8'),lf('#5a3418','#a35a2c','#e8b070')]
    for i in range(30):                                                             # the beard: every tassel branches
        a=math.radians((i-14.5)*7.4); o=V(4.6+3.95*math.cos(a),4.0*math.sin(a),.62); d=unit(V(math.cos(a),math.sin(a),-.10+.25*rng.uniform(-1,1))); sd=np.cross(d,V(0,0,1)); L=rng.uniform(.9,1.7); q=pal3[i%3]
        leaf(M,o-d*.2,d,sd,L,.42,q,bend=.12); 
        for k in (1,-1): leaf(M,o+d*L*.35,unit(d+sd*k*.9+V(0,0,.2)),sd,L*.62,.30,q,bend=.1)
    f=finp('#3c3518','#8d8139','#efe2ac',.88,'#2f2812',.24)
    for s in (1,-1): fin(M,[(3.2,s*2.9,.55),(1.4,s*2.6,.5),(-.4,s*1.9,.5)],[(3.4,s*7.0,.10),(.4,s*7.2,.10),(-2.2,s*4.0,.12)],f,11,.06,(0,0,.5),7); fin(M,[(-3.4,-.4+s*1.2,.5),(-4.9,-.45+s*.9,.5)],[(-3.8,-.4+s*3.4,.1),(-6.4,-.4+s*2.6,.1)],f,7,.06,(0,0,.3))
    fin(M,[(-4.6,-.45,1.55),(-6.2,-.2,1.5)],[(-5.9,-.7,3.5),(-7.6,0,3.0)],f,6,.07); fin(M,[(-7.3,.05,1.5),(-8.8,.6,1.4)],[(-8.6,.3,3.1),(-10.2,1.0,2.6)],f,6,.07); fin(M,[(-9.0,.7,1.4),(-10.8,1.5,1.3),(-12.4,2.4,1.1)],[(-10.6,1.2,2.2),(-13.2,2.9,2.0),(-15.4,4.4,1.2)],f,9,.08); fin(M,[(-10.8,1.5,.7),(-12.4,2.4,.8)],[(-13,2.7,.1),(-15.4,4.4,1.1)],f,6,.05)
    diver(M,(-6.5,-7.5,4.6),165,-6)
VIEWS=[((19,-24,14),(-1.6,-.6,.8),42,(1600,1000)),((19,-7,4),(5,0,.6),50,(1000,800))]
if __name__=='__main__': run('cobbleshark',build,VIEWS)
