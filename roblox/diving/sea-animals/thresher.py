"""STORM THRESHER. Real: common thresher shark (tail as long as its body, stuns shoals with one whip) and the electric ray's muscle cells.
Creatures of Sonaria: long blade fins with pale lips. Barotrauma: the Hammerhead's four eyes left out, its blunt battering weight kept in the brow."""
from sea import *
P=ramp('#171c1c','#22403a','#2f6b5c','#5d9c80','#c9b98c','#f1e6c4'); CU=hx('#c0703a'); LE=hx('#fbf3a0')
def zc(x): return 0
B=[(9.3,0,-.15,.05,.05,.05),(8.6,0,-.1,.75,.55,.40),(7.2,0,0,1.35,1.10,.95),(5.4,0,.05,1.75,1.65,1.55),(3,0,.1,2.05,2.15,2.0),(0,0,.1,2.0,2.2,2.1),(-3,.1,.15,1.5,1.7,1.5),(-6,.35,.35,.95,1.1,.9),(-8.6,.8,.75,.6,.75,.6),(-10.2,1.2,1.2,.35,.7,.5)]
def build(M):
    C=Clay2((-11.5,-4,-4),(10,4,4.2),.13); C.loft(B,.3,2.2)
    for s in (1,-1): C.cone((7.6,s*.7,.75),(5.2,s*1.25,1.15),.32,.35,.4); C.cone((2.6,s*1.5,-1.2),(-1.6,s*1.3,-1.0),.9,.4,.6); C.cone((-7,.4+s*.75,.5),(-10,1.2+s*.45,1.15),.22,.2,.3)
    C.ball((7.1,0,-1.0),(1.35,1.15,.40),.10,cut=True); C.loft([(4.6,0,-1.35,.9,.3,.25),(6.0,0,-1.42,1.05,.28,.3),(7.1,0,-1.36,.8,.24,.26),(7.7,0,-1.28,.1,.08,.08)],.12)
    for s in (1,-1):
        for i in range(5): C.cone((4.3-.5*i,s*(1.95+.02*i),.95-.02*i),(4.05-.5*i,s*(1.95+.03*i),-1.0+.06*i),.10,.10,.08,cut=True)
    def col(p,n):
        x,y,z=p.T; yc=np.interp(x,[-10,-6,-3,0],[1.2,.35,.1,0]); w=wob(p,.8); h=z-np.interp(x,[-10,-6,0],[1.2,.35,.1])
        line=-.35+.55*np.sin(x*.8)*.6+.25*w-.8*ss(3,8,x); t=.30+.12*w; up=ss(-.05,.12,h-line); c=mixc(pal(.93+.07*w,P),pal(t,P),up); edge=np.abs(h-line-.05)<.11; c[edge]=CU*.9
        # saddles, and lightning forks running down from the back
        ph=(x*.62+.55*np.abs(y)+.3*np.sin(z*3))%1; bar=(np.abs(ph-.5)<.13*np.clip((h+.6)/1.4,0,1)+.01)&(h>line+.25); c[bar]=pal(np.full(len(p),.05),P)[bar]; c[(np.abs(ph-.5)<.17*np.clip((h+.6)/1.4,0,1))&~bar&(h>line+.25)]*=.6
        d,_,_=cells(p,.55,3); c[(d<.17)&(h>line+.3)&(x>1)]=hx('#8fc4a4'); g=np.zeros(len(p)); m=(np.abs(z+.98)<.33)&(x>5.9)&(x<8.1)&(np.abs(y)<1.05)&(np.abs(n[:,2])>.35); c[m]=hx('#4a2a22'); return c,g
    skin(M,C,5200,col)
    for s in (1,-1): eye(M,(6.5,s*1.42,.42),(.25,s,.15),.52,'#e9c763',hide='#22403a',open_=.95,pupil='round',gaze=(.2*s,0))
    for i in range(14): a=(i-6.5)/6.5; tooth(M,(6.75+1.0*math.cos(a*1.35),1.0*math.sin(a*1.35),-.72),(.15*math.cos(a),0,-1),.40,.09); tooth(M,(6.45+.98*math.cos(a*1.3),.88*math.sin(a*1.3),-1.25),(.15,0,1),.30,.08)
    f=finp('#1c2b29','#2f6b5c','#c0703a',.84)
    def tail(u,v,r,p):
        # the blade carries stacked cells like an electric ray: they light from root to tip before the whip
        c=mixc(hx('#1f3a35'),hx('#3c7f6b'),ss(0,1,v+.2*np.sin(p[:,0]))); cell=(np.abs((v*22)%1-.5)<.27)&(u>.22)&(u<.62); c[cell]=mixc(CU,LE,ss(.25,.95,v))[cell]; c=np.where((u>.86)[:,None],hx('#d9a05c'),c); g=np.where(cell&(v>.2),.15+.75*v,0.); c=c*np.where((r<.14)&~cell,.6,1)[:,None]; return c,g
    A=[(-9.6,1.05,1.6),(-12.5,1.9,3.8),(-16,2.6,7.2),(-19.4,2.2,10.4),(-22.6,.4,12.6),(-25.6,-2.4,13.2)]; T=[(-9.7,1.05,.7),(-13.6,2.0,2.2),(-17.6,2.7,5.2),(-21,2.3,8.6),(-24,.4,11.4),(-26.6,-2.7,12.8)]
    tube(M,[(-7.8,.6,.75,.45)]+[(*a,r) for a,r in zip(A,(.62,.52,.42,.32,.2,.05))],solid('#22403a','#2f6b5c','#c0703a'),18,7); fin(M,A,T,tail,12,.10,(0,.3,0),6,.05,torn=3)
    fin(M,[(-9.6,1.1,.9),(-10.3,1.25,.85)],[(-10.8,1.2,-2.6),(-12.3,1.5,-1.8)],f,4,.05); fin(M,[(2.0,0,2.1),(-.2,0,2.25),(-1.4,0,1.95)],[(-.8,0,5.9),(-1.9,0,5.6),(-2.9,0,3.0)],f,7,.10,(0,0,0),torn=1); fin(M,[(-5.4,.25,1.35),(-6.3,.35,1.3)],[(-6.9,.4,2.3),(-7.6,.5,1.7)],f,4,.08)
    for s in (1,-1):
        fin(M,[(3.6,s*1.55,-1.1),(2.0,s*1.7,-1.25),(.8,s*1.5,-1.3)],[(-1.2,s*8.6,-3.6),(-2.4,s*7.6,-3.5),(-1.4,s*3.6,-2.2)],f,8,.10,(0,0,.7),8,torn=1); fin(M,[(-3.6,s*.9,-1.0),(-4.8,s*.8,-.75)],[(-5.6,s*2.6,-2.4),(-6.4,s*1.4,-1.5)],f,5,.08)
    diver(M,(-7,-8,-3.8),12,8)
if __name__=='__main__': run('thresher',build,[((14,-34,7),(-7.5,0,3.4),34,(1600,1000)),((22,-12,3),(5,0,0),50,(1000,800))])
