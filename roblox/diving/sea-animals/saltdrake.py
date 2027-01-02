"""SALT-DRAKE (sourcebook). Real: the marine iguana (blunt grazing head, sneezes salt until its crown is white), with the crocodile's sprawl and sculling tail.
Creatures of Sonaria: big plain colour blocks, saddle bars, a sail of blades. Barotrauma: the Mudraptor's plates, that crack off and bare soft hide."""
from sea import *
P=ramp('#17120f','#3a251b','#7a3d22','#b9683a','#dba46a','#f0dcae'); SALT=hx('#f4efe2'); BL=hx('#1a1513')
B=[(11.3,.0,.9,.25,.3,.3),(10.6,.0,.95,1.15,.75,.55),(9.2,0,1.05,1.45,1.15,.65),(7.6,0,1.1,1.75,1.45,.8),(6.2,0,.8,1.45,1.3,1.0),(4.4,0,.4,1.85,1.7,1.5),(1.2,0,.15,2.7,2.1,2.0),(-2,0,.15,2.5,2.0,1.9),(-4.6,.1,.3,1.7,1.6,1.4),(-8,.6,.5,1.0,1.5,1.2),(-12,1.7,.5,.62,1.55,1.25),(-16,2.2,.3,.38,1.35,1.15),(-20,1.2,.1,.2,.8,.7),(-22.5,-.1,.1,.06,.2,.2)]
top=PC([b[0] for b in B][::-1],[b[2]+b[4] for b in B][::-1]); mid=PC([b[0] for b in B][::-1],[b[1] for b in B][::-1]); wid=PC([b[0] for b in B][::-1],[b[3] for b in B][::-1])
LEG=[]
for s in (1,-1): LEG+=[[(3.0,s*1.8,-.3),(2.0,s*3.8,-1.3),(.0,s*4.5,-2.6),(-.8,s*4.7,-2.9)],[(-3.4,s*1.6,-.3),(-4.2,s*3.9,-.9),(-6.6,s*4.0,-2.2),(-7.5,s*4.2,-2.6)]]
def build(M):
    prop(M,[(11.3,.74,.98,.94,0,.8),(7.6,.78,.96,.92,0,.8),(5.6,1,1,.96,0,.5),(0,1,1.02,.98,0,.1),(-4.6,1.1,1,.95,.1,.3),(-9,1.5,1.05,.98,.9,.5),(-20,1.55,1,.9,1.2,.1)])
    C=Clay2((-23,-6.6,-4.4),(12,6.6,4.2),.16); C.loft(B,.3,2.3); C.loft([(6.4,0,-.05,1.1,.4,.5),(8.2,0,-.35,1.35,.32,.42),(10.0,0,-.45,1.0,.28,.32),(10.8,0,-.4,.3,.15,.15)],.2)
    for s in (1,-1): C.cone((9.9,s*.85,1.75),(7.2,s*1.45,2.25),.30,.42,.35); C.ball((6.7,s*1.55,.7),(.9,.6,.9),.4); C.ball((10.75,s*.55,1.35),(.2,.16,.16),.08,cut=True)
    for L,(a,b) in zip(LEG,((.86,.60),(1.12,.70))*2): C.cone(L[0],L[1],a,b,.8); C.cone(L[1],L[2],b*.95,.40,.3); C.cone(L[2],L[3],.40,.46,.3); C.ball((V(*L[0])*.6+V(*L[1])*.4),(a*1.1,a*1.0,a*.9),.5)
    def col(p,n):
        x,y,z=p.T; w=wob(p,.6); h=(z-top(np.clip(x,-22.5,11.3)))/3.4; t=.52+.5*h+.07*w; leg=np.abs(y)>wid(np.clip(x,-22.5,11.3))+.9; c=pal(np.where(leg,.36+.07*w,.20-.5*np.clip(h+.18,-1,0)*1.05+.05*w),P)
        d,d2,k=cells(p,.62,2); ph=(x*.36+.10*w); bar=(np.abs(ph%1-.5)<.17*np.clip(1.25+h*1.4,0,1))&~leg&(x<5); c[bar]=P[3]; m=np.abs(np.abs(ph%1-.5)-.17*np.clip(1.25+h*1.4,0,1))<.018; c[m&~leg&(x<5)&(h>-.8)]=P[5]; c[(d2-d<.10)&(x>-6)&(h>-.75)]*=.62; c=np.where((n[:,2]<-.45)[:,None],pal(.86+.05*w,P),c)
        lb=np.abs((y*np.sign(y)*.9+x*.15)%1.1-.55)<.13; c[leg&lb]=BL
        d,d2,k=cells(p,.62,11); s=(z+.75*w-1.62-.05*(9-x)>0)&(x>5.6)&(n[:,2]>-.1)&(d2-d>.13)&(k>.22+.12*np.maximum(7.4-x,0)); c[s]=np.where((k>.62)[:,None],SALT,hx('#cfc3a8'))[s]; d,_,k=cells(p,.45,6); c[(d<.25)&(k>.55)&(x>1.5)&(x<8)&(h>-.35)]=SALT; c[(d<.3)&(k>.4)&(x>8)&(z<.9)&(z>.3)]=SALT
        mo=(x>7)&(z<.55)&(z>-.12)&(np.abs(n[:,2])>.5)&(np.abs(y)<1.3); c[mo]=hx('#5a3024'); return c,np.zeros(len(p))
    skin(M,C,7600,col)
    for s in (1,-1): eye(M,(8.35,s*1.42,1.55),(.3,s,.15),.44,'#8fd0c0',hide='#3a251b',open_=.7,pupil='round')
    for i in range(24):
        a=(i%12)/11; s=1 if i<12 else -1; x=10.7-2.9*a; tooth(M,(x,s*np.interp(x,[7.8,9.2,10.6,11],[1.35,1.28,.95,.6]),.47),(0,s*.1,-1),.40-.12*(i%2),.10); tooth(M,(x-.2,s*np.interp(x,[7.8,9.2,10.6,11],[1.15,1.08,.75,.4]),-.15),(0,s*.1,1),.34,.09)
    bl=lambda u,v,p:(np.where((np.abs(v)<.12)[:,None],.65,1)*mixc(mixc(BL*1.3,P[2],ss(.05,.5,u)),mixc(P[4],SALT,ss(.8,.95,u)),ss(.55,.66,u))*np.where(v>0,1.1,.85)[:,None],np.zeros(len(u)))
    x=7.4; i=0
    while x>-20.5:
        L=(.95 if x>4 else 1.75 if x>-3 else 1.35 if x>-12 else .9)*(1 if i%2 else .72); leaf(M,V(x,float(mid(x)),float(top(x))-.25),V(-.62,0,1),V(0,1,0),L,.5+.12*L,bl,bend=-.12,fold=.35,shape=(.8,1.,.9,.7,.4,0)); x-=.62 if x>-12 else .8; i+=1
    # shell plates on neck, back and hips: they crack off in a fight
    pl=ramp('#4a3020','#8a5230','#d09a62','#f0dcae')
    for r,xx in enumerate(np.linspace(4.9,-6.6,9)):
        for s in (1,-1):
            for q,(ay,sz) in enumerate(((.42,1.05),(.86,.9))):
                a=ay+(.2 if r%2 else 0); w_=float(wid(xx)); b=V(xx,float(mid(xx))+s*w_*math.sin(a)*1.02,float(top(xx))-(1-math.cos(a))*float(top(xx))*.95); n=unit(V(0,s*math.sin(a),math.cos(a))); sd=unit(np.cross(n,V(-1,0,0))); leaf(M,b+n*.02+V(.5,0,0),unit(V(-1,0,.0)+n*.34),sd,1.45*sz,1.0*sz,lambda u,v,p:(np.where((u>.86)[:,None],pl[3],mixc(pl[0],pl[1],ss(.1,.9,u)))*np.where(np.abs(v)<.06,.7,1)[:,None],np.zeros(len(u))),bend=-.02,fold=.22,shape=(.9,1.,1.,.95,.7,.15))
    for L in LEG:
        d=unit(V(*L[3])-V(*L[2])); s=np.sign(L[3][1])
        for k in range(5):
            a=(k-2)*.36; e=unit(d*math.cos(a)+V(.5,s*.9,-.1)*math.sin(a)); b=V(*L[3]); tube(M,[(*b,.30),(*(b+e*1.1),.21),(*(b+e*2.05-V(0,0,.12)),.15)],solid('#7a3d22','#3a251b'),6,6); tooth(M,b+e*2.05-V(0,0,.12),e-V(0,0,.35),.95,.17,(0,0,-.2),solid('#1a1513','#4a3a30','#d9caa0'))
    diver(M,(8,-8.0,-2.9),165,6)
VIEWS=[((17,-34,12),(-4.6,0,-.4),41,(1600,1000)),((25,-13,3.5),(5.5,0,.2),46,(1000,800))]
if __name__=='__main__': run('saltdrake',build,VIEWS)
