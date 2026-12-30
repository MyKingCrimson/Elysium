"""OFFERING VIPER. Real: Sloane's viperfish and the black dragonfish: fangs too long for the mouth, a jaw that drops on a hinge, a light on a chin thread.
Creatures of Sonaria: rows of lights that draw the outline in the dark. Barotrauma: the Tiger Thresher's eel body, spotted in front and barred behind."""
from sea import *
P=ramp('#060807','#121a18','#22302a','#3f5344','#8c8a5a','#e6cf92'); AM=hx('#f0a23a'); AL=hx('#ffe7a0')
S=[(8.6,0,1.2),(6.5,0,1.15),(4,0,.9),(0,-.5,.2),(-4,-.2,-.6),(-8,1.4,-.7),(-12,3.0,.2),(-16,2.6,1.4),(-20,.4,2.0),(-24,-1.8,1.6),(-28,-2.2,.6)]
R=[(8.9,.35),(8,.95),(6.5,1.45),(4.4,1.55),(2,1.55),(-4,1.45),(-10,1.15),(-16,.85),(-22,.5),(-26.5,.25),(-28,.1)]
xs=np.array([s[0] for s in S][::-1]); cy=PC(xs,[s[1] for s in S][::-1]); cz=PC(xs,[s[2] for s in S][::-1]); rr=PC([r[0] for r in R][::-1],[r[1] for r in R][::-1])
J=turn(0,-46); JP=V(6.1,0,.1); jaw=lambda x,y,z:J@V(x,y,z)+JP
def build(M):
    prop(M,[(9.2,1.06,1.06,1.06,0,1.2),(6,1.04,1.04,1.04,0,1.1),(3.4,1,.92,.90,0,.8),(0,1,.82,.80,-.5,.2),(-8,1.1,.80,.80,1.4,-.7),(-16,1.15,.9,.9,2.6,1.4),(-28,1.1,1,1,-2.2,.6)])
    C=Clay2((-28.6,-4.4,-6.2),(9.6,5.4,4.4),.14); X=np.linspace(-28,7.2,60); r=rr(X); C.loft([(x,float(cy(x)),float(cz(x)),q*.74,q*1.12,q*1.12) for x,q in zip(X,r)],.3,2.); C.loft([(5.2,0,1.3,1.0,1.15,.7),(7.2,0,1.5,1.05,.85,.42),(8.8,0,1.55,.62,.45,.28),(9.2,0,1.5,.2,.2,.15)],.35,2.3)
    q=[(-.5,1.0,-.2),(1.2,.92,-.3),(3.0,.70,-.30),(4.5,.25,-.12)]
    for s in (1,-1): C.chain([(*jaw(a,s*b,c),k) for (a,b,c),k in zip(q,(.45,.42,.38,.34))],.25); C.ball((6.0,s*.95,.6),(.8,.35,.9),.35)
    sk=[jaw(.2,0,-.45),jaw(2.0,0,-.5),jaw(3.6,0,-.42)]; C.chain([(*b,k) for b,k in zip(sk,(.62,.46,.34))],.4); C.cone((7.6,0,.6),(5.2,0,-.2),.35,.8,.2,cut=True); C.cone(jaw(3,0,.45),jaw(.2,0,.55),.35,.75,.2,cut=True)
    def loc(p): x=np.clip(p[:,0],-28,8.9); return x,(p[:,1]-cy(x))/(rr(x)*.8),(p[:,2]-cz(x))/(rr(x)*1.15)
    def col(p,n):
        x,b,h=loc(p); w=wob(p,.7); t=.30+.12*w+.10*n[:,2]; c=pal(t,P); ang=np.arctan2(np.abs(b),h); u=x/.95; v=ang/.42; hexd=np.minimum(np.abs((u+v)%1-.5),np.abs((u-v)%1-.5)); body=x<4.8; c[body&(hexd>.44)]=P[0]; fr=x>-9+2*w; d,_,k=cells(p,1.25,3); c[body&fr&(h>-.35)&(d<.17+.14*k)]=P[4]; c[body&fr&(h>-.35)&(d<.08+.10*k)]=P[1]; ph=(x*.55+.35*np.abs(h))%1; bar=body&~fr&(np.abs(ph-.5)<.17); c[bar]=P[4]
        g=np.zeros(len(p)); 
        for hh,sz,sp in ((-.62,.17,.9),(-.88,.12,.62)):                              # two rows of lights along the belly
            q=np.hypot(((x/sp)%1-.5)*sp,(h-hh)*rr(x)*1.1); m=(q<sz)&(x>-25)&(x<4.6)&(np.abs(b)>.05); c[(q<sz*1.55)&(x>-25)&(x<4.6)]=P[0]; c[m]=AL; g[m]=1
        q=(p-JP)@J; inn=(x>5.0)&((((p[:,2]<1.35)&(n[:,2]<-.45))|((q[:,2]>-.25)&(n@(J@V(0,0,1))>.35)&(q[:,0]>-.2)))|((np.abs(p[:,1])<.72)&(p[:,2]<1.1)&(n[:,0]>.3))); c[inn]=hx('#6b4a34')*.8; m=(np.hypot(p[:,0]-6.4,(p[:,2]-.75)*1.6)<.34)&(np.abs(p[:,1])>.8); c[m]=AL; g[m]=1; return c,g
    skin(M,C,6800,col)
    for s in (1,-1): eye(M,(7.25,s*.98,1.82),(.3,s,.12),.46,'#f0c060',hide='#121a18',open_=1.,pupil='round',glow=.7)
    gl=solid('#b8ab84','#efe6c4','#ffffff')
    for s in (1,-1):
        for x,L,rad,bk in ((9.0,1.5,.13,-.2),(8.4,3.0,.17,-.35),(7.6,1.5,.13,-.2),(7.0,2.0,.13,-.2),(6.5,.9,.1,0)): tooth(M,(x,s*np.interp(x,[6,8,9.1],[.9,.72,.28]),1.25),(.12,s*.10,-1),L,rad,(bk,0,0),gl)
        dz=J@V(0,0,1)
        for x,L,rad in ((4.5,3.6,.18),(3.8,2.0,.14),(3.0,2.5,.14),(2.2,1.2,.11),(1.4,1.5,.11)): tooth(M,jaw(x,s*np.interp(x,[1,3,4.5],[.92,.70,.26]),.12),dz+V(.10,s*.10,0),L,rad,(-.30,0,.1),gl)
    a=jaw(3.7,0,-.7); q=[(*a,.13),(*(a+V(1.2,-.3,-1.8)),.11),(*(a+V(3.4,-.2,-2.6)),.09),(*(a+V(5.6,.4,-1.3)),.07)]; tube(M,q,solid('#22302a','#8c8a5a','#f0a23a'),16,5); e=V(*q[-1][:3]); lamp(M,e,.42)
    for k in range(5): d=unit(V(.9*math.cos(k*1.26)+.4,math.sin(k*1.26),-.5+.3*math.sin(k*2))); tube(M,[(*e,.09),(*(e+d*.9),.06),(*(e+d*1.6-V(0,0,.3)),.02)],solid('#f0a23a','#e6cf92'),5,4); lamp(M,e+d*1.6-V(0,0,.3),.10)
    f=finp('#121a18','#2f3f34','#f0a23a',.84); top=lambda x,k=1:(x,float(cy(x)),float(cz(x))+k*float(rr(x))*1.0)
    b=V(*top(2.6)); q=[(*b,.14),(*(b+V(-.6,0,2.6)),.10),(*(b+V(1.4,.2,5.0)),.07),(*(b+V(4.0,.4,5.6)),.05)]; tube(M,q,solid('#22302a','#8c8a5a','#f0a23a'),14,5); lamp(M,q[-1][:3],.26)     # the first ray of the back fin is a lure
    fin(M,[top(1.8),top(.4),top(-1.2)],[(1.0,-.3,4.6),(-1.4,-.4,4.9),(-3.2,-.3,3.0)],f,6,.18)
    X=np.linspace(-13,-27,8); fin(M,[top(x) for x in X],[(x-1.3,float(cy(x-1.3 if x>-26.7 else -28)),float(cz(x))+float(rr(x))+1.7*math.sin(math.pi*(.18+.75*i/7))) for i,x in enumerate(X)],f,20,.16); X=np.linspace(-10,-27,8); fin(M,[top(x,-1) for x in X],[(x-1.3,float(cy(x-1.3 if x>-26.7 else -28)),float(cz(x))-float(rr(x))-1.9*math.sin(math.pi*(.18+.75*i/7))) for i,x in enumerate(X)],f,22,.16)
    fin(M,[(-27.2,-2.1,1.0),(-27.9,-2.2,.6),(-27.2,-2.1,.3)],[(-30.4,-2.6,3.2),(-29.4,-2.4,.7),(-30.4,-2.6,-1.6)],f,9,.10)
    for s in (1,-1): fin(M,[(3.6,s*1.05,-.2),(2.8,s*1.05,-.4)],[(1.8,s*4.4,-2.6),(-.2,s*3.9,-3.2)],f,6,.20); fin(M,[(-3.6,-.2+s*.7,-1.8),(-4.4,-.2+s*.6,-1.8)],[(-6.6,-.2+s*2.6,-4.6),(-7.8,-.2+s*1.8,-4.2)],f,5,.20)
    diver(M,(-4,-8,-5.4),12,8)
VIEWS=[((13,-36,5),(-5.9,0,-.8),32,(1600,1000)),((26,-13,.5),(6,0,-.4),44,(1000,800))]
if __name__=='__main__': run('viper',build,VIEWS)
