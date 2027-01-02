"""CASK-BREAKER. Real: the peacock mantis shrimp, whose folded clubs strike faster than any fist and crack shells, here casks; eyes on stalks, cut in bands.
Creatures of Sonaria: one shout of colour per body part. Barotrauma: a hard back in plates over a soft pale underside, the place to hit."""
from sea import *
P=ramp('#171c10','#333c1c','#59652a','#8a8c44','#c9bd80'); OR=ramp('#4a2211','#8a3f1b','#bd6528','#e0a866'); TU=ramp('#0f3038','#1c5f66','#4fa79c','#c8e0cc'); CR=hx('#e6d6ac')
def ax(s): return V(s,.0,.0)
def build(M):
    prop(M,[(7,.82,.90,.84,0,.9),(3,.84,.90,.84,0,.6),(1.2,1,.96,.88,0,.4),(-4,1.05,1.06,.86,0,.0),(-9,1.1,1.16,.84,0,-.6),(-12,1.3,1.35,1,0,-.8)])
    SEG=[(1.6-1.35*i,.35+.05*i-.03*i*i,1.75-.03*i*i*.5) for i in range(8)]
    C=Clay2((-10.6,-2.8,-2.4),(7.6,2.8,3.4),.105); C.loft([(6.4,0,1.5,.2,.2,.2),(5.7,0,1.45,.95,.5,.6),(4.2,0,1.2,1.5,1.05,1.0),(2.4,0,.95,1.75,1.35,1.2),(1.2,0,.8,1.75,1.3,1.1)],.2,2.4); C.loft([(2.6,0,.4,1.0,1,.9),(-3,0,.1,1.2,.9,1.2),(-8.6,0,-.7,.9,.7,.8)],.3)
    for i in range(8):
        x=1.7-1.32*i; z=.62-.018*i*i; w=1.78-.02*i*i*.5; C.loft([(x-1.5,0,z+.10,w*1.10,1.34-.03*i,.85),(x-1.35,0,z+.08,w*1.09,1.33-.03*i,.85),(x-.6,0,z,w*.98,1.18-.03*i,.8),(x,0,z,w*.9,1.05-.03*i,.75)],.03,2.5)
    C.loft([(-8.7,0,-.45,1.45,.95,.6),(-9.8,0,-.55,1.5,.7,.45),(-10.4,0,-.65,1.0,.35,.3)],.05,2.5)
    for k in (-1,0,1): C.cone((-8.6,k*.55,.42),(-10.35,k*.62,-.1),.16,.12,.1)
    def col(p,n):
        x,y,z=p.T; w=wob(p,1.); i=np.floor((1.7-x)/1.32); u=((1.7-x)/1.32)%1; body=x<1.65; t=.40+.10*w-.12*n[:,2]; c=pal(t,P); c=np.where((body&(u>.80))[:,None],OR[2],c); c[body&(u>.93)]=CR; c[body&(np.abs(u-.80)<.035)]=P[0]
        sp=body&(np.hypot((u-.45)*1.32,np.abs(y)-1.15)<.30)&(n[:,2]>0); c[sp]=TU[2]; sp=body&(np.abs(np.hypot((u-.45)*1.32,np.abs(y)-1.15)-.33)<.05)&(n[:,2]>0); c[sp]=P[0]
        h=(x>1.65); d,_,k=cells(p,.62,5); c[h&(d<.26)&(k>.4)]=P[0]; c[h&(np.abs(d-.32)<.05)&(k>.4)]=P[4]; c[h&(np.abs(y)>1.25-.12*(x-4))&(np.abs(z-1.0)<.14)]=OR[2]; under=(z<-.12-.05*np.maximum(-x-3,0))&(np.abs(n[:,1])<.85); c[under]=mixc(CR,OR[3],.3); m=x<-8.75; c[m]=mixc(TU[1],TU[0],ss(-9,-10.3,x))[m]; m=(x<-10.1); c[m]=OR[2]; return c,np.zeros(len(p))
    skin(M,C,6600,col,cell=.08)
    # eyes: stalks and two-lobed bean eyes cut by a band
    for s in (1,-1):
        tube(M,[(5.5,s*.55,1.75),(6.0,s*.85,2.3),(6.25,s*1.15,2.85)] and [(5.5,s*.55,1.75,.24),(6.0,s*.85,2.3,.20),(6.25,s*1.15,2.75,.26)],solid('#59652a','#bd6528'),6,7); c=V(6.4,s*1.25,3.15); R=turn(s*18,12,s*24); th=np.linspace(0,np.pi,13); ph=np.linspace(0,2*np.pi,14,endpoint=False); L=np.stack([np.sin(th)[:,None]*np.cos(ph)*.50,np.sin(th)[:,None]*np.sin(ph)*.46,np.cos(th)[:,None]*np.ones(14)*.64],-1)
        def ey(p,x,n,c=c,R=R):
            q=(p-c)@R; band=np.abs(q[:,2])<.15; k=np.abs(q[:,2])<.035; col=np.tile(hx('#2d6b66'),(len(p),1)); d,d2,k_=cells(q,.17,2); col=mixc(col*.7,TU[2]*.9,ss(-.2,.9,q[:,2]+.3*k_)); col[d2-d<.16]*=.55; col[band]=hx('#d9ae58'); col[k]=hx('#3a1c0c'); pu=(q[:,0]>.32)&(np.abs(q[:,1])<.08)&(np.abs(q[:,2])<.42); col[pu]=.01; hi=np.hypot(q[:,1]-.18,q[:,2]-.34)<.07; col[hi&(q[:,0]>0)]=1; return col*(.75+.35*np.clip(n[:,2:3],0,1)),np.where(band&~k|hi&(q[:,0]>0),.25,0)
        M.grid(c+L@R.T,np.zeros((13,14,2)),ey,close=True,soft=True,cell=.05)
        # the smashing arm: long upper part, folded shin, and the club like a mason's hammer
        ready=s<0; o=V(4.4,s*1.15,.45); a=[o,V(3.2,s*2.0,-.9),V(5.4,s*2.05,-1.2),V(5.6,s*1.95,.15)] if not ready else [o,V(5.6,s*2.3,-.7),V(8.0,s*2.5,.1),V(9.9,s*2.2,-.5)]
        A=Clay((min(q[0] for q in a)-1.8,min(q[1] for q in a)-1.3,min(q[2] for q in a)-1.4),(max(q[0] for q in a)+1.8,max(q[1] for q in a)+1.3,max(q[2] for q in a)+1.4),.09); A.cone(a[0],a[1],.34,.42,.1); A.cone(a[1],a[2],.56,.40,.1); A.cone(a[2],a[3],.34,.42,.1); d=unit(a[3]-a[2]); hv=a[3]-d*.15; A.cone(hv-d*.6,hv+d*.05,.36,.50,.15); A.ball(hv-d*.05-V(0,0,.30),(.62,.40,.42),.2); A.cone(hv+d*.05,hv+d*.62,.48,.20,.12); 
        def ac(p,n,a=a,hv=hv,d=d):
            r=np.linalg.norm(p-hv,axis=1); u=(p-a[1])@unit(a[2]-a[1])/np.linalg.norm(a[2]-a[1]); c=pal(.45+.1*wob(p,1.5),P); m=r<1.12; near=np.linalg.norm(p-(a[1]*.45+a[2]*.55),axis=1)<1.3; c[near&~m]=TU[1]; dd,_,k=cells(p,.36,9); c[near&~m&(dd<.28)]=TU[3]; c[m]=mixc(OR[1],OR[3],ss(.2,1.0,(p-hv)@d+.2))[m]; c[m&(np.abs((p-hv)@d-.25)<.06)]=OR[0]; return c,np.zeros(len(p))
        skin(M,A,900,ac,cell=.06); tooth(M,a[3]+d*.45,d+V(0,0,.3),.75,.15,paint=solid('#bd6528','#e6d6ac'))
        for k in range(3): b=V(4.0-.5*k,s*.8,.1); e=V(4.9-.7*k,s*1.7,-1.5); tube(M,[(*b,.17),(*(b*.4+e*.6+V(.5,s*.4,.3)),.15),(*e,.12),(*(e+V(.7,-s*.2,-.1)),.03)],solid('#59652a','#c9bd80','#bd6528'),8,5)
        for k in range(3): b=V(.4-.9*k,s*1.2,-.2); tube(M,[(*b,.18),(*(b+V(.2,s*1.3,-.3)),.14),(*(b+V(-.3,s*1.9,-1.9)),.09),(*(b+V(-.6,s*1.8,-2.6)),.02)],solid('#4a2211','#8a3f1b','#d9b27a'),9,5)
        for k in range(5): x=-2.6-1.32*k; fin(M,[(x+.35,s*1.1,-.45-.05*k),(x-.35,s*1.1,-.5-.05*k)],[(x+.1,s*1.75,-2.0-.08*k),(x-1.0,s*1.6,-1.9-.08*k)],finp('#3a1c10','#9a5224','#e6d6ac',.72),5,.10)
        fin(M,[(5.6,s*.9,1.35),(5.0,s*1.2,1.3)],[(8.2,s*2.4,1.9),(7.0,s*3.2,1.8)],finp('#0f3038','#1f686c','#bd6528',.80),7,.08); 
        for q in ((11,3.4,4.6),(10,5.4,3.0)): tube(M,[(6.1,s*.4,1.45,.13),(7.6,s*.9,2.0,.10),(q[0]-1.4,s*q[1]*.6,q[2]*.8,.07),(q[0],s*q[1],q[2],.02)],lambda p,x,n:(np.where((np.abs((x[:,0]*9)%1-.5)<.25)[:,None],OR[2],CR),np.zeros(len(p))),16,4)
        for q,(ex,ey_,L) in enumerate(((-12.6,2.2,.95),(-11.4,3.6,1.),(-9.8,4.2,.9))): fin(M,[(-9.0,s*1.0,-.5),(-9.6,s*1.1,-.55)],[(ex+.9,s*(ey_+.5),-1.0),(ex-.5,s*(ey_-.5),-1.0)],finp('#0f3038','#1f686c','#bd6528',.76),6,.05,(0,0,.4))
    M.warp=None; cask(M,V(10.9,-1.75,-.75)); diver(M,(-3.5,-6.0,-2.9),12,8)
def cask(M,o):
    th=np.linspace(0,2*np.pi,12,endpoint=False); z=np.linspace(-1.7,1.7,8); r=1.25-.13*z*z; R=turn(20,68,10); Q=np.stack([r[:,None]*np.cos(th),r[:,None]*np.sin(th),z[:,None]*np.ones(12)],-1)
    def f(p,x,n):
        q=(p-o)@R; a=(np.arctan2(q[:,1],q[:,0])/(2*np.pi)*12)%1; c=np.tile(hx('#7a5230'),(len(p),1)); c[a<.07]*=.4; h=np.abs(np.abs(q[:,2])-1.1)<.16; c[h]=hx('#4b5148'); hole=np.hypot(q[:,2]-.1,((np.arctan2(q[:,1],q[:,0])-1.2+np.pi)%(2*np.pi)-np.pi)*1.1)<.62+.16*np.sin(np.arctan2(q[:,2],q[:,1])*7); c[hole]=hx('#1a100a'); return c*(.75+.35*np.clip(n[:,2:3],0,1)),np.zeros(len(p))
    M.grid(o+Q@R.T,np.zeros((8,12,2)),f,close=True,cell=.07)
    for e in (-1.6,1.6): M.add(np.array([[o+V(0,0,e)@R.T,o+(V(math.cos(a),math.sin(a),0)*.92+V(0,0,e))@R.T,o+(V(math.cos(b),math.sin(b),0)*.92+V(0,0,e))@R.T] for a,b in zip(th,np.roll(th,-1))]),lambda p,x,n:(np.tile(hx('#93683e'),(len(p),1)),np.zeros(len(p))),None,None,cell=.2)
VIEWS=[((13,-23,9),(1.7,0,.1),34,(1600,1000)),((19,-10,4),(4.2,0,.6),42,(1000,800))]
if __name__=='__main__': run('caskbreaker',build,VIEWS)
