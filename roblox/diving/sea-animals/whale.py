"""DWARF WHALE (sourcebook), one of a peaceful herd. Real: the bowhead (arched mouth, white chin, no back fin) wearing the grey whale's barnacles and the
yellow film of algae whales carry from cold water. Creatures of Sonaria: long trailing threads from the fins. Barotrauma: only the feeling of its bulk in the dark."""
from sea import *
P=ramp('#14232a','#24434c','#3c6a72','#6f9ea0','#c4d6c6','#f6f1dc'); YE=hx('#d9a92e'); YD=hx('#8f7420'); BA=ramp('#6f6a58','#cfc6a8','#f3ecd4')
B=[(20.5,0,.4,.3,.5,.5),(19.2,0,.5,2.2,1.9,2.2),(16,0,.7,3.7,3.5,3.7),(12,0,.9,4.6,4.5,4.4),(7.5,0,.5,5.1,4.4,4.7),(2,0,.4,5.4,5.0,4.8),(-4,0,.5,4.7,4.6,4.3),(-10,0,.9,3.2,3.4,3.0),(-16,0,1.6,1.7,2.0,1.8),(-21,0,2.5,.9,1.0,.9),(-23.5,0,3.0,.8,.5,.5),(-24.6,0,3.2,.4,.25,.25)]
lip=lambda x:np.interp(x,[7.0,8.2,9.6,12,15,18,20.5],[-2.7,-1.3,.6,2.2,2.6,1.7,.2])
def build(M):
    prop(M,[(20.5,1.16,.96,.98,0,.5),(9,1.18,.98,1,0,.5),(5,1,1,1,0,.4),(-6,.98,.98,.98,0,.6),(-14,1,.86,.90,0,1.4),(-20,1,.9,.9,0,2.3),(-24,1,1,1,0,3)])
    C=Clay2((-25.5,-6.6,-6),(21.5,6.6,7.6),.26); C.loft(B,.3,2.15)
    for s in (1,-1): C.cone((7.0,s*4.4,-2.4),(8.4,s*4.9,-1.5),.7,.7,.7); C.ball((7.6,s*4.7,-1.2),(1.5,.9,1.0),.6); C.cone((3,s*4.0,-2.0),(5.2,s*3.8,-2.3),1.6,1.4,1.2)
    x,y,z=[C.X[...,i] for i in range(3)]; g=np.abs(z-np.interp(x,[7.0,8.2,9.6,12,15,18,20.5],[-2.7,-1.3,.6,2.2,2.6,1.7,.2]))-.16; g=np.where(x>6.8,g,9); C.F=np.maximum(C.F,-np.maximum(g,-(C.F+.55))).astype('f')
    for s in (1,-1): C.cone((10.6,s*.45,5.35),(12.0,s*.85,5.25),.42,.34,.3)
    def col(p,n):
        x,y,z=p.T; w=wob(p,.28); w2=wob(p,.8); hd=x>6.6; low=hd&(z<lip(x)); t=.30-.18*n[:,2]+.10*w; c=pal(t,P)
        b=ss(-1.9,-2.5,z+.9*w+.03*(x-2)); c=np.where((~hd)[:,None],mixc(c,P[4],b),c); c=np.where(low[:,None],mixc(c,P[5],ss(8.6,10.5,x+1.1*w-.35*z)),c); d,_,k=cells(p,1.5,3); c[low&(d<.17)&(k>.35)&(x>10.5)]=P[0]; c[hd&(np.abs(z-lip(x))<.30)]=P[0]*.8
        # algae in long bands that follow the water over the body, and rain-spots
        q=(z*.55+.75*np.sin(x*.23+1)+.25*w2); m=(np.abs(q%2.3-1.15)<.30+.12*w)&(x<8.5)&(x>-19)&(b<.4)&(n[:,2]>-.5); c[m]=YE; e=(np.abs(np.abs(q%2.3-1.15)-.30-.12*w)<.05)&(x<8.5)&(x>-19)&(b<.4)&(n[:,2]>-.5); c[e]=YD; d,_,k=cells(p,1.15,8); c[(d<.13)&(k>.45)&~low&(b<.3)]=P[4]
        m=(x<-17.5)&(x>-20.5+.6*w); c[m]=P[5]; return c,np.zeros(len(p))
    skin(M,C,6800,col,cell=.19,jit=.05)
    for s in (1,-1): eye(M,(7.75,s*5.42,-1.15),(.25,s,-.05),.55,'#c98f3c',hide='#24434c',open_=.55,pupil='bar',gaze=(.1,0))
    F=C.F; 
    def on(x,th):                                                                   # a point on the hide: from the axis outwards at angle th from up
        r=np.linspace(0,8,240); o=V(x,0,.6); d=V(0,math.sin(th),math.cos(th)); q=o+r[:,None]*d; f=C.at(q); i=np.argmax(f>0); return q[i],d
    r_=np.random.default_rng(4); n0=0
    for cx,ct,sp,num in ((17.6,.25,1.5,20),(13.5,.75,1.8,24),(4.5,.5,2.4,20),(-6,-.55,2.2,16),(11,-.7,1.9,22),(16.5,-.3,1.2,10),(1,1.9,1.8,10)):
        for _ in range(num):
            q,d=on(cx+r_.normal(0,sp),ct+r_.normal(0,.14)); R=r_.uniform(.22,.62); tube(M,[(*(q-d*.2),R*1.15),(*(q+d*R*.7),R*.78),(*(q+d*R*.72),R*.40),(*(q+d*R*.3),R*.3)],lambda p,x,n:(np.where((x[:,0]>.86)[:,None],hx('#2b2a26'),np.where((np.abs((x[:,1]*6)%1-.5)<.16)[:,None],BA[0],pal(.2+.8*x[:,0],BA)))*(.8+.25*np.clip(n[:,2:3],0,1)),np.zeros(len(p))),5,7,cell=.13)
    f=finp('#14232a','#2f5963','#f6f1dc',.86); ft=finp('#24434c','#2f5963','#d9a92e',.86)
    for s in (1,-1):
        fin(M,[(5.4,s*4.6,-2.5),(3.8,s*4.6,-2.8),(2.2,s*4.2,-2.9)],[(4.9,s*8.4,-5.0),(2.6,s*11.9,-7.6),(.2,s*12.0,-7.9),(-1.4,s*9.4,-6.6)],f,8,.03,(0,0,.9),8,.16,cell=.2)
        fin(M,[(-22.0,s*.6,2.75),(-23.4,s*.75,3.0),(-24.2,s*.2,3.2)],[(-24.0,s*8.0,5.0),(-27.8,s*11.4,6.6),(-27.6,s*7.0,4.6),(-25.6,s*1.4,3.2)],ft,10,.03,(0,0,-.5),8,.16,cell=.2)
        for (o,L) in (((3.0,s*12.0,-7.6),11),((-.4,s*11.4,-7.6),8),((-27.8,s*11.3,6.6),12),((-27.6,s*8.0,5.0),8)):   # threads
            o=V(*o); tube(M,[(*o,.16),(*(o+V(-L*.35,s*.6,.9)),.12),(*(o+V(-L*.7,-s*.3,.1)),.08),(*(o+V(-L,s*.5,1.2)),.03)],solid('#f6f1dc','#d9a92e','#f6f1dc'),12,4); leaf(M,o+V(-L,s*.5,1.2),V(-1,0,.1),V(0,.4,1),1.5,.5,lambda u,v,p:(np.where((u>.5)[:,None],P[5],YE),np.zeros(len(u))))
    diver(M,(15,-13,-5.5),165,4)
VIEWS=[((30,-62,14),(-3.6,0,-.8),38,(1600,1000)),((47,-25,2),(10,0,-.4),46,(1000,800))]
if __name__=='__main__': run('whale',build,VIEWS)
