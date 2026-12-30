"""PEARL RAY. Real: the spotted eagle ray, which digs up shells with a duck's snout and crushes them between flat plates of teeth.
Creatures of Sonaria: long trailing fin feathers with lit-looking tips. Barotrauma: barbed spines at the root of the tail, the part you must not swim behind."""
from sea import *
P=ramp('#0d2226','#174046','#1f646a','#3a9390','#a9dccb','#fbf6e2'); AP=hx('#ee9458'); CR=hx('#fdf3d4')
def le(y): return np.interp(np.abs(y),[0,1.4,3,5.5,8.5,11,12.6],[4.2,4.0,3.75,3.1,1.5,-.9,-4.4])
def tr(y): return np.interp(np.abs(y),[0,1.0,2.4,4,6.5,9.5,12.6],[-4.8,-4.6,-3.4,-2.5,-2.4,-2.9,-4.2])
def zw(x,y): a=np.abs(y); return .016*a**2.05*np.where(y>0,1.35,.8)-.10*(x+1)*a/12
def build(M):
    prop(M,[(8,1.02,1.12,1.16,0,.3),(4.6,1.08,1.12,1.14,0,.3),(2.6,1.06,1.0,1.0,0,.2),(-4,1,1,1,0,.1),(-6,1.22,1,1,0,.4),(-28,1.25,1,1,0,1)])
    C=Clay2((-6.4,-13,-2),(8.4,13,6.4),.16); X,Y=C.X[...,0],C.X[...,1]; l,t=le(Y),tr(Y); s=(X-t)/np.maximum(l-t,.2); ch=np.clip(4*s*(1-s),0,1)**.55*np.clip(1.3-.6*(1-s),.6,1.3); th=(.10+1.35*np.exp(-(np.abs(Y)/2.6)**1.5)+.42*np.clip(1-np.abs(Y)/12,0,1))*ch; out=np.maximum(np.maximum(t-X,X-l),np.abs(Y)-12.5); th=np.where(out>0,-out,th)
    C.slab(zw(X,Y),th,.2); C.loft([(6.9,0,.25,.12,.1,.1),(6.4,0,.28,.9,.28,.24),(5.6,0,.4,1.15,.5,.42),(4.6,0,.5,1.3,1.05,.8),(3,0,.45,1.7,1.35,1.1),(0,0,.35,1.7,1.35,1.1),(-3,0,.2,.9,.8,.6),(-5.2,0,.15,.35,.35,.3)],.7)
    for q in (1,-1): C.ball((4.35,q*1.25,.75),(.8,.42,.55),.3); C.ball((3.0,q*1.45,1.15),(.55,.25,.3),.1,cut=True)
    C.ball((5.2,0,-.35),(.8,.9,.22),.08,cut=True)
    def col(p,n):
        x,y,z=p.T; a=np.abs(y); w=wob(p,.7); up=n[:,2]>-.12; u=(x-tr(y))/np.maximum(le(y)-tr(y),.2); t=.16+.32*ss(3,12,a+w)+.06*w; c=pal(t,P)
        d,_,k=cells(p,1.35,4,(1,1,.02)); r=.17+.13*k; nf=~((x>2.2)&(a<2.4)); m=(d<r+.09)&(d>r-.02)&(k>.3)&nf; c[m]=CR; m=(d<.10)&(k<=.75)&nf; c[m]=CR; c[(d<r-.02)&(k>.3)&nf]=P[0]*.8; d,_,k=cells(p,.5,9,(1,1,.3)); c[~nf&(d<.2)&(k>.45)&(z>.5)]=CR
        ed=ss(.16,.10,u+.03*w)*(a>1.5); c=mixc(c,AP,ed); c[(np.abs(u-.17-.03*w)<.012)&(a>1.6)]=CR; b=pal(.93+.05*w,P); b=mixc(b,AP,ss(.30,.12,u+.05*w)*(a>1.5)); b=mixc(b,P[2],ss(9.5,12,a+w)); c=np.where(up[:,None],c,b); m=(x>4.5)&(z<-.05)&(z>-.62)&(a<.85)&(np.abs(n[:,2])>.4)&(x<5.9); c[m]=hx('#6a3c38'); m=(x+.25*w>5.55)&up; c[m]=hx('#d8d9bd')
        for i in range(5): c[(~up)&(np.abs(x-(2.6-.62*i))<.09)&(a>.75)&(a<1.45)]=P[1]
        return c,np.zeros(len(p))
    skin(M,C,6400,col,cell=.12)
    for q in (1,-1): eye(M,(4.45,q*1.52,.82),(.3,q,.15),.40,'#f0b45a',hide='#174046',open_=.85,pupil='round')
    fe=lambda u,v,p:(np.where((np.abs(v)<.09)[:,None],.6,1)*mixc(mixc(P[1],P[3],ss(0,.6,u)),mixc(AP,CR,ss(.88,.97,u)),ss(.66,.74,u))*np.where(v>0,1.1,.82)[:,None],np.zeros(len(u)))
    for q in (1,-1):
        for i,(y,L) in enumerate(((2.2,2.0),(3.2,2.9),(4.4,3.8),(5.7,3.2),(7.2,2.5),(8.8,1.9),(10.3,1.4))): x=tr(y)+.5; leaf(M,V(x,q*y,zw(x,q*y)),V(-1,q*(.05+.02*i),.10+.02*i),V(0,1,.1*q),L,1.15-.06*i,fe,bend=-.05*q,fold=.25,shape=(.5,.8,1.,.9,.6,0))
        fin(M,[(-3.4,q*.9,.1),(-4.8,q*.4,.1)],[(-5.6,q*2.8,-.1),(-6.9,q*1.3,0)],finp('#174046','#1f646a','#ee9458',.8),6,.08)
    q=[(-4.3,0,.2,.40),(-7.5,.4,.6,.28),(-12,1.7,1.6,.19),(-17.5,1.2,2.4,.12),(-23,-1.4,2.0,.07),(-27.5,-2.2,.9,.02)]; tube(M,q,lambda p,x,n:(np.where((np.abs((x[:,0]*17)%1-.5)<.22)[:,None],CR,P[1])*(.8+.25*np.clip(n[:,2:3],0,1)),np.zeros(len(p))),30,6)
    fin(M,[(-4.6,0,.5),(-5.8,.1,.6)],[(-6.0,0,2.0),(-7.0,.1,1.7)],finp('#174046','#1f646a','#ee9458',.8),5,.08)
    for i in range(3): tooth(M,(-6.3-.5*i,.2+.05*i,.75),(-1,.05,.42-.08*i),2.4-.4*i,.15,paint=solid('#a9dccb','#fbf6e2','#ee9458'))
    diver(M,(-9,-7.5,-3.0),12,8)
VIEWS=[((22,-26,17),(-4.4,0,.2),42,(1600,1000)),((21,-8,-1.5),(2,0,.9),46,(1000,800))]
if __name__=='__main__': run('ray',build,VIEWS)
