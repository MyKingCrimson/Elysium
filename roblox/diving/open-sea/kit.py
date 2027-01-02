"""The pieces the open sea is strewn with, in the look of the seventeen places: each stands on z = 0 round its own middle, 1 unit = 1 stud.
KIT[name] = (builder, how far round it nothing else stands). Every piece is used hundreds of times, so each must look good from all sides."""
import os,sys; sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'../sea-animals'))
_a=sys.argv; sys.argv=['r','1']
from places_c import *
from places_a import clump,table,fan,clam
import places,places_c,places_a,sea,drake_kit
sys.argv=_a
import surf; from surf import *; Mesh=surf.Mesh
# a piece that stands in the sea a hundred times over is made of few faces: thin twigs have four sides, a bud is a small crystal
_tube,_rock=places_a.tube,places.rock
def tube4(M,P,paint,n,k,**K): return _tube(M,P,paint,max(2,round(n*.5)),4 if k<8 else max(5,k-3),**K)
def bud(M,c,r,P,cell=.6):
    if max(r)>1.5: return _rock(M,c,r,P,cell)
    a=np.linspace(0,2*np.pi,5,endpoint=False)+U_(0,1); Q=np.stack([np.stack([0*a,0*a,0*a-1],-1),np.stack([np.cos(a),np.sin(a),0*a+U_(-.3,.3,5)],-1),np.stack([0*a,0*a,0*a+1],-1)]); M.grid(V(*c)+Q*np.array(r)*1.05,np.zeros((3,5,2)),P,close=True,cell=cell)
places_a.tube=tube4; places_a.rock=bud
ROCK=ramp('#4c4f4a','#74786c','#a2a48f','#cfcdb2'); DARK=ramp('#25272f','#454955','#707580','#a6a9ad'); SWALL=ramp('#565040','#80775c','#aca07c','#d2c7a2'); RUST=('#1b1614','#3b2b22','#70492f','#b0784c'); IRON_=ramp('#241c18','#4a3a2e','#785e46','#a88a66'); BRONZE=ramp('#23413a','#3c6e60','#6ba48c','#b4d8bf'); BONE_=ramp('#8d8468','#beb592','#e4dcba','#f8f2da')
def lf(a,b,c):
    a,b,c=hx(a),hx(b),hx(c)
    def f(u,v,p): k=mixc(a,mixc(b,c,ss(.6,1,u)),ss(0,.55,u)); r=np.abs(v); w=np.where(v>0,1.10,.80)*(1-.32*ss(.72,1.,r+.12*wob(p,3.)))*(1+.25*(r<.10))*(.86+.14*(np.sin(u*34+r*9)>0)); m=wob(p,1.6,2)>.70; k=k*w[:,None]; k[m]=k[m]*.55+hx('#8a7a4a')*.25; return k,np.zeros(len(u))
    return f
WEED_=[lf('#33481c','#647f34','#aebd68'),lf('#43531f','#7d8f44','#c6ca80'),lf('#32421a','#62742f','#a0aa54')]
STONE_=S('rock',moss=.55,foot=5); VESS='#c2aeb0'                                          # VESS: Vessina's warm dark stone (118,106,112 on king_stone), lighter under water
def crust(M,pts,C=None):
    """barnacles and small growth in the corners of an old thing: rings of pale cones"""
    for c,n_,r in pts:
        u=unit(np.cross(n_,V(.3,1,.2))); w=np.cross(n_,u)
        for i in range(7): a=i*2.4; q=.42*r*math.sqrt(i); o=V(*c)+u*q*math.cos(a)+w*q*math.sin(a); k=r*U_(.16,.30); tube(M,[(*(o-n_*.1),k*1.15),(*(o+n_*k*.9),k*.62),(*(o+n_*k),k*.25)],solid(*(C or ('#6e6553','#b9ad92','#efe6cc'))),3,6,cell=.5)
def boulder(M,c,r,P,seed=0):
    """broken, not round: a block whose planes each lean their own way"""
    c=V(*c); r=V(*r); th=np.linspace(0,np.pi,5); ph=np.linspace(0,2*np.pi,7,endpoint=False); Q=np.stack([np.sin(th)[:,None]*np.cos(ph+.3*seed),np.sin(th)[:,None]*np.sin(ph+.3*seed),np.cos(th)[:,None]*np.ones(7)],-1); Q=np.sign(Q)*np.abs(Q)**.72*(1+U_(-.16,.16,(5,7,1))); Q[0]=Q[0].mean(0); Q[-1]=Q[-1].mean(0); M.grid(c+Q*r,np.zeros((5,7,2)),P,close=True,cell=1.1)
def rocks(n,s,R=None,flat=.8):
    def f(M):
        for i in range(n): a=i*2.4; r=0 if i==0 else s*(.75+.35*(i%2)); k=s*(1 if i==0 else U_(.35,.6)); boulder(M,(r*math.cos(a),r*math.sin(a),k*.35),U_(.85,1.2,3)*V(1.1,1,flat)*k,S('rock',moss=.6,foot=s*.8,k=U_(-.12,.08)),i)
        for _ in range(9): a=U_(0,6.28); r=U_(.6,1.05)*s; leaf(M,(r*math.cos(a),r*math.sin(a),-.3),V(U_(-.3,.3),U_(-.3,.3),1),V(1,.3,0),U_(2,4.5),.5,WEED_[int(U_(0,3))],bend=.3,cell=.5)
        crust(M,[((s*.55*math.cos(a),-s*.72,s*.25+.2*i),unit(V(math.cos(a)*.5,-1,.4)),s*.16) for i,a in enumerate((1.2,2.2))])
    return f
def outcrop(R,seed):
    """a broken shelf: beds of stone, one over the other, the upper ones drawn back"""
    def f(M):
        z=-4.
        for k in range(5):
            h=U_(4,6.5); w=17-k*2.1; n=5
            for i in range(n): a=i/n*6.283+k*.7+seed; r=w*(.52 if k<4 else .25); block(M,(r*math.cos(a)+k*.9,r*.8*math.sin(a),z+h/2),(w*U_(.8,1.1),w*U_(.75,1.),h*1.02),S('rock',moss=.65,foot=6,k=U_(-.12,.10)),turn(math.degrees(a)+U_(-14,14),U_(-4,4),U_(-4,4)),1.1,cell=.9,taper=.93)
            z+=h*.86
        for _ in range(22): a=U_(0,6.28); r=U_(3,15); leaf(M,(r*math.cos(a)+1,r*.8*math.sin(a),z-4-r*.55),V(U_(-.4,.4),U_(-.4,.4),1),V(1,.3,0),U_(2.5,6),.6,WEED_[int(U_(0,3))],bend=.3,cell=.6)
    return f
def pillars(tall):
    def f(M):
        r=3.1
        for i in range(-4,5):
            for j in range(-4,5):
                x=i*r*1.52; y=j*r*1.76+(r*.88 if i%2 else 0); d=math.hypot(x,y)
                if d>17: continue
                h=(tall*(1-(d/19)**1.6)+U_(-3,3)) if tall>12 else U_(.6,4.2)*(1-.3*d/17)
                if h<.6: continue
                k=U_(-.14,.14); P0=S('rock',moss=.45,foot=7,k=k)
                def q(p,x_,n_,P0=P0,s=U_(0,9)): c,g=P0(p,x_,n_); m=(np.abs((p[:,2]/6.2+s)%1-.5)<.035)&(n_[:,2]<.5); c[m]*=.55; return c,g
                q.surf='rock'
                hexc(M,x,y,max(-5,h-20) if d<12 else -5,h,r*.99,q)
    return f
def mussel(M,o,d,l):
    MU=ramp('#0b111c','#1b2a40','#38526e','#a9bfcc'); d=unit(d); u=unit(np.cross(d,V(.3,1,.2))); n=np.cross(d,u); a=np.arange(5)/5*6.283; q0,q1=o-d*l*.5,o+d*l*.5; A=[o+d*l*.1+u*math.cos(t)*l*.30+n*math.sin(t)*l*.17 for t in a]; T=[]
    for i in range(5): j=(i+1)%5; T+=[[q0,A[j],A[i]],[A[i],A[j],q1]]
    def f(p,x,n_,k=U_(-.12,.12)): t=(p-o)@d/l; c=pal(np.clip(.30+k+.30*n_[:,2]+.12*wob(p,2.),0,1),MU); c[t>.36]=hx('#8fa6b4'); return c,np.zeros(len(p))
    M.add(np.array(T),f,cell=.6)
ROSE='#b9a09c'                                                                       # the rose brick of the wine terraces
VINE_=(lf('#3a1118','#7c2430','#b8473c'),lf('#4a2a14','#94602a','#cf9a4a'),lf('#26331c','#56693a','#8f9a58'),lf('#3a1118','#6e2634','#a34a48')) # the autumn leaves of the wine river's terraces
def coping(M,at,L,W,yaw=0,lost=0.):
    """the top course of the wine terraces' walls: bricks on edge, side by side, a few gone"""
    n=max(2,round(L/1.25)); u=turn(yaw)@V(1,0,0)
    for i in range(n):
        if U_(0,1)<lost: continue
        block(M,V(*at)+u*((i+.5)/n-.5)*L+V(0,0,.3+U_(-.05,.05)),(L/n*.93,W+U_(-.12,.12),.72),rich(('#54403f','#876b69','#b3958f','#d8c0b5'),.5,0,.05,.45,size=1.5,k=U_(-.12,.14)),turn(yaw+U_(-2.5,2.5),U_(-2,2)),.06,cell=.75)
def terrace(M):
    """a length of vineyard wall that went on down into the sea, its vines hung with mussels: the same rose brick as the terraces above, broken open where the sea got in"""
    W=S('king_stone',ROSE,moss=.3,foot=3.5,vary=.16); F=S('fieldwall_a1','#e6d2c6',moss=.5,foot=3.5)
    h=[6.1,6.1,5.2,2.8,4.4,6.0,6.0]
    for i,z in enumerate(h):
        x=-17+i*34/7+2.43; block(M,(x,0,z/2-1),(4.9,2.5,z+.6),W,j=.02,cell=1.2)
        if z>5: coping(M,(x,0,z-.72),4.86,3.1,0,.06)
    for x,y,a in ((-2.2,-3.4,34),(2.8,-2.9,-20),(-5,3.6,70)): block(M,(x,y,.25),(U_(2.4,4.0),2.3,1.3),W,turn(a,U_(-14,14),U_(-12,12)),.06,cell=.9)
    for i in range(9): boulder(M,(U_(-6,5),-2.2-U_(0,2.6),.25),U_(.5,1.1,3)*V(1.3,1,.8),F,i)
    px=None; B=S('boards','#8b7d72',moss=.25,foot=5)
    for i in range(5):
        x=-15+i*7.5; z=U_(9.6,11); l=U_(-.6,.6); tube(M,[(x,3,-2,.42),(x+l*.5,3,z*.5,.38),(x+l,3,z,.33)],B,4,6,cell=1.); t=V(x+l,3,z-.7)
        if px is not None:
            m=(px+t)/2-V(0,0,.7); tube(M,[(*px,.12),(*m,.12),(*t,.12)],rich(('#33291c','#594731','#80694a','#a68f69'),.8),4,4,cell=.8)
            for _ in range(7): q=U_(0,1); leaf(M,px+(t-px)*q-V(0,0,2.6*q*(1-q)),V(U_(-.5,.5)+.3,U_(-.3,.3),-.7),V(0,-1,.3),U_(1.8,3.2),1.1,WEED_[int(U_(0,2))],bend=.2,cell=.4)
            for _ in range(20): q=U_(0,1); leaf(M,px+(t-px)*q-V(0,0,2.6*q*(1-q)-U_(-.5,.4)),V(U_(-.8,.8),U_(-.7,.7),U_(-.9,.5)),V(U_(-.4,.4),-1,.3),U_(1.0,1.8),1.2,VINE_[int(U_(0,3.99))],bend=.3,cell=.5)
            o=px+(t-px)*U_(.3,.7)-V(0,0,1.)
            for r_,(n,w) in enumerate(((5,.9),(5,.95),(4,.7),(2,.3))):
                for k in range(n): a=k*6.283/n+r_*.8; mussel(M,o+V(math.cos(a)*w,math.sin(a)*w*.9,-.4-r_*.85),V(math.cos(a)*.75,math.sin(a)*.6,-1),U_(1.3,1.7))
        px=t
    crust(M,[((-12,-1.5,2.4),V(0,-1,0),1.2),((9,-1.5,1.6),V(0,-1,0),1.5),((15,-1.5,3.1),V(0,-1,0),.9)])
def steps(M):
    """real steps, going down: a worn tread over a riser of the terraces' brick, each lower than the last"""
    W=S('king_stone',ROSE,moss=.35,foot=2); T=rich(('#5d4a48','#8d7471','#b79d97','#ddc8bd'),.5,.12,.06,.45,size=1.6)
    for i in range(6): z=-.2+i*1.35; y=-6.3+i*2.5; block(M,(U_(-.1,.1),y+.3,z-1.0),(9.2,2.7,3.2),W,turn(U_(-1,1)),.05,cell=1.); block(M,(U_(-.15,.15),y-.15,z+.85),(9.9+U_(-.3,.3),3.0,.55),T,turn(U_(-1.5,1.5),U_(-1,1),U_(-1.5,1.5)),.1,cell=.6)
    for s in (-1,1):
        for i in range(3): h=3.6+i*2.7; block(M,(s*6.1,-4.6+i*5,h/2-1.4),(2.3,5.1,h+1.4),W,turn(U_(-1.5,1.5)),.06,cell=1.); coping(M,(s*6.1,-4.6+i*5,h-.55),5.1,2.9,90)
def tree(M,leafy=True,tools=False):
    """an apple tree the sea took, as the Orchard grows them: a short stout trunk, low boughs, a wide round crown. tools: as its pickers left it, ladder in the boughs, baskets under it"""
    B=S('apple_bark','#c9c0ae' if leafy else '#8f8a90',moss=.5,foot=7); L=WEED_[0] if leafy else lf('#1f2422','#39423e','#6a746c')
    def br(a,d,l,w,k):
        out=unit(V(a[0],a[1],0)+V(.01,0,0)); e=a+d*l; e=V(0,0,11.5)+(e-V(0,0,11.5))*min(1,11.5/np.linalg.norm((e-V(0,0,11.5))*V(1,1,1.35))); m=(a+e)/2+V(0,0,.10*l)+U_(-.10,.10,3)*l
        tube(M,[(*(a-d*w*.5),w),(*m,w*.78),(*e,w*.55 if k else w*.2)],B,5,7 if k>1 else 5 if k else 4,cell=1.)
        if k:
            for q in range(3 if k>1 else 2): side=unit(np.cross(d,V(0,0,1))+V(1e-3,0,0))*((q-(k>1))+.5*(k==1))*(1.0 if k>1 else 1.3); br(e,unit(d*.7+out*.25+side*.75+V(0,0,U_(-.1,.6))),l*.66,w*.56,k-1)
        if leafy and k<2:
            for _ in range(3): leaf(M,e+U_(-.9,.9,3),V(U_(-1,1),U_(-1,1),U_(-.5,.5)),V(.3,.2,1),U_(1.6,2.9),1.0,L,bend=.2,cell=.8)
            if U_(0,1)<.3: bud(M,e-V(0,0,1.0),(.85,.85,.9),solid('#7c2f20','#b4452c','#e0825a'),.3)
        elif k==0 and U_(0,1)<.16: leaf(M,e,V(U_(-.3,.3)+.3,U_(-.3,.3),-1),V(1,.3,0),U_(1.5,3),.5,L,bend=.2,cell=.5)
    top=V(.9,.3,6.0); tube(M,[(0,0,-1,2.0),(.35,.1,2.4,1.5),(*top,1.35),(*(top+V(0,0,1.6)),.5)],B,7,9,cell=1.)
    for i in range(5): a=i*1.257+.3; br(top-V(0,0,.4),unit(V(math.cos(a),math.sin(a),.62+.3*(i%2))),6.4,1.0,2)
    br(top-V(0,0,.3),unit(V(-.1,.15,1)),5.6,.95,2)
    for i in range(6): a=i*1.05+.4; tube(M,[(0,0,1.7,1.1),(2.2*math.cos(a),2.2*math.sin(a),.6,.75),(4.6*math.cos(a+.2),4.6*math.sin(a+.2),-.8,.3)],B,4,5,cell=1.)
    if tools:
        D=S('boards','#b9a894',moss=.25,foot=2); f,t=V(5.2,-8.2,-.5),V(3.6,-3.0,14.6); w=V(1.25,.38,0)
        for sd in (1,-1): tube(M,[(*(f+w*sd*1.15),.3),(*(t+w*sd*.8),.25)],D,2,5,cell=1.)
        for i in range(8):
            if i!=5: c=f+(t-f)*(i+1)/9; tube(M,[(*(c-w*1.15),.19),(*(c+w*1.15),.19)],D,2,4,cell=1.)
        basket(M,(-4.6,-7.6,.9),0,True); basket(M,(-9.6,-4.8,2.2),74,False)
def basket(M,at,tip,full):
    """a picking basket: woven, a thick rim, a bow over it"""
    R=turn(25,0,tip); o=V(*at); C=ramp('#3d2a18','#7a5630','#b48a52','#ddbb80')
    def P(p,x,n): k=((np.floor(x[:,0]*7)+np.floor(x[:,1]*16/6.283))%2); return pal(np.clip(.36+.26*k+.12*wob(p,.8),0,1),C),np.zeros(len(p))
    t=np.array([0,.02,.5,.9,.94,1.,1.]); r=np.array([.02,1.35,1.8,2.05,2.3,2.3,1.95]); z=t*2.3-.1; ph=np.linspace(0,6.283,13)[:-1]; G=np.stack([r[:,None]*np.cos(ph),r[:,None]*np.sin(ph),z[:,None]*np.ones(12)],-1); M.grid(o+G@R.T,np.stack(np.meshgrid(t,ph,indexing='ij'),-1),P,close=True,both=True,cell=.3)
    tube(M,[(*(o+R@V(2.1*math.cos(a),0,2.1+2.0*math.sin(a))),.17) for a in np.linspace(0,3.1416,8)],solid('#3d2a18','#7a5630','#b48a52'),7,4,cell=.6)
    for i in range(9):
        a=i*2.4; q=.58*math.sqrt(i); c=o+(V(q*math.cos(a),q*math.sin(a),1.75) if full else R@V(0,0,3.2+.9*i**.7)*V(1,1,0)+V(q*.8*math.cos(a),q*math.sin(a),-.5)); bud(M,c,(.52,.52,.5),solid('#3a1f1c','#6e3a30','#a06a50'),.4)
def press(M):
    """the Orchard's cider press: two oak posts, a beam, the screw, the slatted tub; its barrel has rolled away"""
    O=S('beams','#a59a8e',moss=.3,foot=3); D=S('boards','#a89888',moss=.3,foot=2); I=rich(RUST,.7,.3,.1,size=.6)
    for x in (-4.6,4.6): block(M,(x,0,4.6),(1.5,1.7,12.4),O,np.eye(3),.05,cell=1.2); block(M,(x,0,.2),(2.1,7.5,1.3),O,np.eye(3),.08,cell=1.2)
    block(M,(0,0,10.1),(12.6,2.0,1.9),O,turn(0,2.5),.06,cell=1.2); block(M,(0,0,.9),(9.4,5.6,.9),D,np.eye(3),.05,cell=1.)
    tube(M,[(0,0,5.0,.55),(0,0,12.4,.5)],I,8,8,cell=.5); tube(M,[(-3.6,-.8,11.6,.24),(3.6,.8,11.6,.24)],O,2,5,cell=1.)
    for i in range(16):
        if i in (3,4,11): continue
        a=i/16*6.283; block(M,(2.55*math.cos(a),2.55*math.sin(a),3.2),(.28,.86,3.9),D,turn(math.degrees(a),U_(-2,2)),.03,cell=.8)
    for z in (2.1,4.3): tube(M,[(2.78*math.cos(a),2.78*math.sin(a),z,.17) for a in np.linspace(0,6.283,15)],I,14,4,cell=.6)
    block(M,(0,0,4.8),(4.3,4.3,.6),D,turn(20,2),.5,cell=.8); cask(M,(-8.5,-4.5,1.5),1.75,35,False)
    for _ in range(12): a=U_(0,6.28); leaf(M,(5.5*math.cos(a),3.8*math.sin(a),0),V(U_(-.3,.3),U_(-.3,.3),1),V(1,.3,0),U_(1.5,3.6),.5,WEED_[2],bend=.3,cell=.5)
def grass(M):
    for i in range(46): a=i*2.4; r=.9*math.sqrt(i); leaf(M,(r*math.cos(a),r*math.sin(a),-.4),V(U_(-.25,.45),U_(-.25,.25),1),V(1,.3,0),U_(3,7.5),.62,WEED_[i%2],bend=.3,cell=.7)
def kelps(M):
    for i,h in enumerate((30,24,34,19,27)): a=i*2.3; kelp(M,(2.6*math.sqrt(i)*math.cos(a),2.6*math.sqrt(i)*math.sin(a),-.6),h,WEED_[2],11,.92,3.0)
WARM=('#9a4a2a','#dc8450','#f6bd8c','#ffe4c4'); PALE=('#7b7660','#a9a287','#cfc8ab','#ece6cd'); SEAG=('#4c6f6a','#7ea59a','#b2ccba','#dce6d2'); PLUM=('#46344c','#7a5b76','#b28fa4','#ecd6d8'); GOLD=('#8a6a2c','#d8b45c','#f6dc8c','#fff3c4')
def polyps(C,s=1.,k=0.):
    """living coral: small cups close together, dark between, pale where it grows"""
    R=ramp(*C)
    def f(p,x,n): d1,d2,q=cells(p,.62*s); t=.40+k+.12*wob(p,.6)+.22*n[:,2]+.16*(q-.5)+.28*ss(.55,1.,x[:,0]); c=pal(np.clip(t,0,1),R); c=c*(.58+.42*ss(.0,.22,d2-d1))[:,None]; m=d1<.20; c[m]=c[m]*.55+R[-1]*.35; return c,np.zeros(len(p))
    return f
CLOSE=[True]                                                                          # False: seen from further off, fewer faces
def horn(M,b,d,h,w,P,k=2):
    """one branch with a round end, and its side shoots"""
    m=b+d*h*.55+U_(-.08,.08,3)*h; e=b+d*h; tube(M,[(*b,w*1.15),(*m,w*.95),(*(b+d*h*.9),w*.78),(*e,w*.16)],P,*((7,7) if CLOSE[0] else (4,5)),cell=.36)
    for _ in range(k): q=unit(d*.7+V(U_(-1,1),U_(-1,1),.35)); horn(M,b+d*h*U_(.35,.65),q,h*U_(.38,.6),w*.72,P,0)
def head(M,o,s,C):
    """a thick head of branching coral on its own rock"""
    O=V(*o); boulder(M,O+V(0,0,.05*s),(1.0*s,.8*s,.36*s),S('rock',moss=.3,foot=1.5))
    for i in range(int(6+s)): a=i*2.4; q=.28*s*math.sqrt(i)*.9; horn(M,O+V(math.cos(a)*q,math.sin(a)*q*.8,.22*s),unit(V(math.cos(a)*.16*i**.6,math.sin(a)*.16*i**.6,1)),U_(.55,1.)*s*(1-.03*i),U_(.10,.15)*s,polyps(C),2 if s>3.5 and CLOSE[0] else 1)
def plates(M,o,s,C):
    """table coral: thin round leaves one over the other, ribs out to a pale rim"""
    R=ramp(*C); O=V(*o)
    for k in range(3):
        r=s*(1-.22*k); c=O+V(*(U_(-.2,.2,2)*s),s*.30*k+.35); t=np.linspace(0,1,6 if CLOSE[0] else 4); m_=14 if CLOSE[0] else 10; ph=np.arange(m_)/m_*2*np.pi; w=1+.11*np.sin(ph*3+k*2)+U_(-.06,.06,m_); ti=U_(-.10,.10,2)
        tube(M,[(*(c-V(0,0,s*.34)),s*.20),(*(c-V(0,0,s*.05)),s*.34)],rich(C,.6,.3,.1),3,7,cell=.5)
        def sheet(z0,dz): X=t[:,None]*w*np.cos(ph)*r; Y=t[:,None]*w*np.sin(ph)*r*.88; return np.stack([c[0]+X,c[1]+Y,c[2]+z0+dz*t[:,None]**1.5+X*ti[0]+Y*ti[1]+.05*s*np.cos(ph*7)*t[:,None]**2],-1)
        UV=np.stack(np.meshgrid(t,ph,indexing='ij'),-1)
        def f(p,x,n): d1,d2,q=cells(p,.55); u=x[:,0]; l=.5+.5*np.sin(x[:,1]*22+2*wob(p,.8)); c_=pal(np.clip(.30+.12*wob(p,.5)+.14*l*u+.42*ss(.78,1.,u)+.10*(q-.5)+.14*n[:,2],0,1),R); return c_*(.68+.32*ss(0,.2,d2-d1))[:,None],np.zeros(len(p))
        M.grid(sheet(.10*s,.10*s),UV,f,close=True,soft=True,cell=.38,both=True); M.grid(sheet(-.02*s,.18*s)[::-1],UV[::-1],rich(C,.5,.3,k=-.2),close=True,cell=.9)
def brain(M,o,s,C):
    """a round coral with winding furrows"""
    O=V(*o); th=np.linspace(0,1.75,8); ph=np.linspace(0,2*np.pi,13)[:-1]; Q=np.stack([np.sin(th)[:,None]*np.cos(ph),np.sin(th)[:,None]*np.sin(ph)*.9,(np.cos(th)*.78)[:,None]*np.ones(12)],-1)*s*(1+U_(-.05,.05,(8,12,1))); R=ramp(*C)
    def f(p,x,n): q=p-O; v=np.sin(q[:,0]*3.1/s*3+3.2*wob(q,1.1)+2.5*wob(q,2.3,2)); g=np.abs(v); return pal(np.clip(.20+.55*ss(.12,.45,g)+.20*n[:,2],0,1),R),np.zeros(len(p))
    M.grid(O+Q,np.stack(np.meshgrid(th,ph,indexing='ij'),-1),f,close=True,soft=True,cell=.26)
places_a.clump=head; places_a.table=plates; clump=head; table=plates
def corals(C1,C2):
    def f(M): clump(M,(0,0,0),5.0,C1); clump(M,(6.0,2.4,-.2),3.0,C2); table(M,(-5.6,1.8,-.3),4.2,C2); brain(M,(2.6,-5.0,-.2),2.3,C2); brain(M,(-3.2,-4.2,-.2),1.3,C1)
    return f
def fans(C):
    R=ramp(*C)
    def f(M):
        def br(a,d,l,w,k,Y):
            e=a+d*l; P=rich(C,.9,.45,.25,size=.5,k=.06*(3-k)); tube(M,[(*a,w),(*((a+e)/2+U_(-.06,.06,3)*l),w*.82),(*e,w*.66 if k else w*.2)],P,5,5,cell=.38)
            if k:
                for q in (-.42,.08,.46) if k%2 else (-.5,.36): t=math.atan2(d[2],d@Y)+q*U_(.8,1.2); br(e,Y*math.cos(t)+V(0,0,1)*math.sin(t)+np.cross(Y,V(0,0,1))*U_(-.12,.12),l*.74,w*.70,k-1,Y)
        for o,s,a in ((V(0,0,-.3),13,.3),(V(5,3,-.3),8,-.5)): Y=V(math.cos(a),math.sin(a),0); br(o,unit(V(.05,0,1)),s*.27,s*.038,4,Y)
        boulder(M,(1,.8,0),(3.4,2.6,1.3),S('rock',moss=.4,foot=1.5)); brain(M,(3.8,-2.4,-.2),1.2,C)
    return f
def tower_(M,x,y,h,r):
    """a stack of old reef: ledges with a hollow under each, a wide head"""
    t=np.array([-.1,0,.10,.24,.34,.38,.45,.60,.66,.70,.80,.92,.98,1.]); w=np.array([1.5,1.38,1.05,.86,.84,1.16,1.10,.80,.84,1.34,1.30,1.12,.86,.12]); n=11; ph=np.arange(n)/n*6.283; k=1+U_(-.17,.17,(14,n)); k[1:]=.5*k[1:]+.5*k[:-1]; a0=U_(-.08,.08,2)*h*.4
    Q=np.stack([x+a0[0]*t[:,None]+r*w[:,None]*k*np.cos(ph),y+a0[1]*t[:,None]+r*w[:,None]*k*np.sin(ph),(t*h)[:,None]*np.ones(n)+U_(-1.1,1.1,(14,n))],-1); M.grid(Q,np.zeros((14,n,2)),S('rock',moss=.4,foot=9,vary=.2),close=True,cell=1.3); return V(x+a0[0],y+a0[1],h)
def reef(M):
    o=tower_(M,0,0,46,10); CLOSE[0]=False
    for k in range(15): a=k*.9; f=(.385,.705,.06)[k%3]; C=(WARM,PALE,SEAG,PLUM)[k%4]; (table if k%4 else clump)(M,V(math.cos(a)*(9.8,11.2,13.)[k%3],math.sin(a)*(9.8,11.2,13.)[k%3],46*f-.6),U_(3.2,5.2),C)
    clump(M,o+V(0,0,-1.8),5.,WARM); table(M,o+V(4,2,-2.2),4.5,PALE); brain(M,o+V(-4,-1,-2.),2.6,GOLD)
    for k in range(5): a=k*1.3+.5; brain(M,(math.cos(a)*12.5,math.sin(a)*12.5,.3),U_(1.6,3.),(SEAG,WARM,PALE)[k%3])
    for k in range(26): a=U_(0,6.28); z=U_(4,40); leaf(M,(9.2*math.cos(a),9.2*math.sin(a),z),V(.3*math.cos(a)+.3,.3*math.sin(a),-1),V(1,.2,0),U_(2,5),.7,WEED_[1],bend=.2,cell=.5)
    CLOSE[0]=True
def arch(M):
    """a wall of old reef with a hole worn through it"""
    S_=lambda t:V(-24+48*t,2*math.sin(t*5),-6+36*math.sin(math.pi*t)**.62)
    T_=np.linspace(0,1,13); n=10; ph=np.arange(n)/n*6.283; Q=[]
    for t in T_: d=unit(S_(min(1,t+.01))-S_(max(0,t-.01))); u=unit(np.cross(d,V(0,1,0))); v=np.cross(d,u); r=9.5-4.8*math.sin(math.pi*t); Q.append([S_(t)+(u*math.cos(a)*1.05+v*math.sin(a)*1.15)*r*U_(.84,1.18) for a in ph])
    M.grid(np.array(Q)[:,::-1],np.zeros((13,n,2)),S('rock',moss=.45,foot=9,vary=.2),close=True,cell=1.3)
    for t in np.linspace(.04,.96,15): w=1.2-.6*math.sin(math.pi*t); boulder(M,S_(t)+V(U_(-3,3)*w,U_(-5,5)*w,U_(-1,4)),U_(4.,6.5,3)*w*V(1,1,.8),S('rock',moss=.45,foot=9,k=U_(-.1,.1)),t*9)
    CLOSE[0]=False
    for t,c in ((.14,PALE),(.33,SEAG),(.66,PALE),(.84,SEAG)): table(M,S_(t)+V(0,-3.5,5.6-1.8*math.sin(math.pi*t)),4.6,c)
    for t,c in ((.24,WARM),(.5,WARM),(.76,PLUM)): clump(M,S_(t)+V(0,0,4.8),4.2,c)
    for t,c in ((.08,GOLD),(.42,SEAG),(.92,WARM)): brain(M,S_(t)+V(1,-5.5,2.),2.4,c)
    CLOSE[0]=True
def stars(M):
    P=rich(('#6b3326','#a8553a','#d78a5c','#f4c79a'),.9,.45,.5,size=.42)
    for k,(x,y,s) in enumerate(((0,0,2.1),(4.5,2,1.5),(-3.5,3.5,1.7),(1.5,-4.2,1.3))):
        o=V(x,y,.35); rock(M,o,(.5*s,.5*s,.3*s),P,.5)
        for i in range(5): a=k+i*1.257; m=o+V(math.cos(a),math.sin(a),.08)*s*.9; b=a+U_(-.4,.4); tube(M,[(*o,.3*s),(*m,.22*s),(*(m+V(math.cos(b),math.sin(b),-.1)*s*.9),.05)],P,4,4,cell=.6)
def jars(M):
    JR=ramp('#4a2f1a','#87582f','#b98450','#e3bb84')
    J0=rich(('#4a2f1a','#87582f','#b98450','#e3bb84'),.7,.35,.12,.75,size=.9)
    def JP(p,x,n): c,g=J0(p,x,n); b=(np.abs(x[:,0]-.55)<.045)|(np.abs(x[:,0]-.68)<.012); k=(np.abs(x[:,0]-.55)<.018)&(((x[:,1]*2.2)%1)<.5); c[b]=hx('#4a2436')*(.7+.5*np.clip(n[b,2:3]*.5+.5,0,1)); c[k]=hx('#c9a878'); return c,g
    for o,s,y_,p_ in (((0,0,1.2),3.1,20,78),((5.5,2.2,2.4),2.7,-50,18),((-5,3,1.1),2.3,120,86),((2.5,-5,1.0),2.0,60,95)):
        R=turn(y_,p_); t=np.array([0,.08,.3,.55,.75,.86,.93,1.]); r=np.array([.12,.25,.5,.58,.42,.2,.18,.26]); ph=np.arange(10)/10*6.283; Q=np.stack([r[:,None]*np.cos(ph),r[:,None]*np.sin(ph),(t*2-1)[:,None]*np.ones(10)],-1)*s; M.grid(V(*o)+Q@R.T,np.stack(np.meshgrid(t,ph,indexing='ij'),-1),JP,both=True,close=True,cell=.4)
    for x,y in ((-1.5,4.5),(3.6,-1.6)): bud(M,(x,y,.35),(.6,.5,.5),solid('#8a5a2c','#b9803c','#e2b468'),.5)
def anchor(C):
    def f(M):
        s=1.75; R=turn(0,8,58); q=lambda x,y,z:V(0,0,2.6)+R@(V(x,y,z)*s); P=rich(C,.7,.45,.16,.5,size=.8); tube(M,[(*q(0,0,0),.60*s),(*q(0,0,6),.50*s),(*q(0,0,12),.40*s)],P,8,7,cell=.6)
        for e in (1,-1):
            tube(M,[(*q(0,0,-.1),.66*s),(*q(e*2.0,0,.4),.62*s),(*q(e*3.9,0,1.8),.5*s),(*q(e*5.0,0,4.0),.24*s)],P,9,7,cell=.6); a=[q(e*5.4,0,5.0),q(e*4.6,1.5,2.6),q(e*4.6,-1.5,2.6),q(e*3.6,0,3.0)]; T=[[a[0],a[1],a[3]],[a[0],a[3],a[2]],[a[0],a[2],a[1]],[a[1],a[2],a[3]]]; M.add(np.array([t[::d] for t in T for d in (1,-1)]),P,cell=.8)
        tube(M,[(*q(0,-4.6,10.4),.34*s),(*q(0,0,10.6),.52*s),(*q(0,4.6,10.4),.34*s)],S('beams','#a89a90',moss=.4,foot=1),6,6,cell=.8); th=np.linspace(0,6.283,11); K_=[q(1.1*math.cos(t),0,13.0+1.1*math.sin(t)) for t in th]; [tube(M,[(*K_[i],.2*s),(*K_[i+1],.2*s)],P,2,5,cell=.8) for i in range(10)]
        for _ in range(9): z=U_(2,11); leaf(M,q(U_(-.4,.4),-.5,z),V(.35,U_(-.2,.2),-1),V(1,.2,0),U_(2,5),.6,lf('#3a3c22','#66683a','#a09c62'),bend=.2,cell=.5)
        p=[q(0,0,14)]; 
        for i in range(1,17): t=i/16; g=V(p[0][0]+i*1.35,p[0][1]-i*.55+2.2*math.sin(i*.62),.35+.18*math.sin(i*2.1)); f=ss(0,.30,np.array([t]))[0]; p.append(V(*(p[0]+(g-p[0])*V(1,1,0)+V(0,0,(g[2]-p[0][2])*f))))
        for i in range(16):
            d=unit(p[i+1]-p[i]); u=unit(np.cross(d,V(.2,1,.3))); w=np.cross(d,u); u=u if i%2 else w; c=(p[i]+p[i+1])/2; l=np.linalg.norm(p[i+1]-p[i])*.62; C_=[c+d*l*math.cos(t)+u*.8*math.sin(t) for t in np.linspace(0,6.283,8)]; [tube(M,[(*C_[j],.27),(*C_[j+1],.27)],P,2,4,cell=1.) for j in range(7)]
    return f
def traps(M):
    for o,s,y_ in (((0,0,2.4),2.4,20),((6.5,2.5,2.0),2.0,-50),((1,0,6.6),2.0,75)):
        R=turn(y_,90); W_=rich(('#3f3322','#6f5a3a','#a08759','#cdb78a'),.8,0,0,.7); prof=lambda t:(.9 if t<.55 else .9-1.15*(t-.55))*(.8+.2*min(1,t*5))
        for k in range(10): a=k*.628; tube(M,[(*(V(*o)+R@V(prof(t)*math.cos(a),prof(t)*math.sin(a),t*3.4-1.7)*s),.09*s) for t in (0,.3,.55,.8,1)],W_,5,3,cell=.9)
        for t in np.linspace(0,1,7): C_=[V(*o)+R@V(prof(t)*math.cos(a),prof(t)*math.sin(a),t*3.4-1.7)*s for a in np.linspace(0,6.283,11)]; [tube(M,[(*C_[i],.085*s),(*C_[i+1],.085*s)],W_,2,3,cell=1.) for i in range(10)]
def net(M):
    """stakes with a net between them, its floats still up"""
    N_=pt(ramp('#6a5e44','#978867','#c2b48e','#e4d9b6'),.5,.1); B=S('boards','#8f8276',moss=.3,foot=6); P_=[(-15,0,22),(0,3.5,24),(15,-1,21)]
    for x,y,h in P_: tube(M,[(x,y,-2,.6),(x+.4,y,h*.5,.54),(x+1,y,h,.44)],B,7,6,cell=.7); [leaf(M,(x+.4,y-.4,z),V(.4,U_(-.4,.4),-1),V(1,.2,0),U_(1.6,3.6),.6,WEED_[2],bend=.2,cell=.5) for z in U_(3,h,6)]
    for (x0,y0,h0),(x1,y1,h1) in zip(P_[:-1],P_[1:]):
        n,m=9,9; p=lambda i,j:V(x0+(x1-x0)*i/n+.6,y0+(y1-y0)*i/n-2.6*math.sin(math.pi*j/m)*math.sin(math.pi*i/n),(h0-1)*(1-j/m)+2*j/m-2*math.sin(math.pi*i/n)*(1-j/m))
        for i in range(n+1):
            for j in range(m):
                for e in (0,1):
                    a,b=(i,j),(i+(1 if e else -1),j+1)
                    if not 0<=b[0]<=n or U_(0,1)<.10: continue
                    tube(M,[(*p(*a),.10),(*p(*b),.10)],N_,2,3,cell=9)
        for i in range(n): tube(M,[(*p(i,0),.18),(*p(i+1,0),.18)],N_,2,4,cell=2)
        for i,c in zip((2,5,7),('#e0a040','#5fa58a','#d8d2a8')): rock(M,p(i,0)+V(0,0,.9),(.95,.95,.95),lambda q,x,n,c=c:((lambda k:np.where((n[:,2]>.55)[:,None],k*.5+.5,k))(np.tile(hx(c),(len(q),1))),np.full(len(q),.16)),.4)
def lilies(M):
    S_=rich(('#4a3b2a','#86704a','#c0a874','#ead9ae'),.7,.2,.3,size=.5); AR=rich(('#5b3f2c','#a0703f','#d6a865','#f6dfae'),.8,.35,.35,size=.5); SP=lf('#6b4a30','#c0935a','#f4dca8')
    for x,y,h,s in ((0,0,24,1.3),(5.5,2.5,17,1.05),(-4.5,3.5,20,1.15),(1.5,-5,11,.8)):
        o=V(x,y,-.5); bx,by=U_(.10,.2),U_(-.06,.06); a=U_(0,6); P_=[o+V(bx*h*t*t*1.4,by*h*t,h*t) for t in np.linspace(0,1,6)]
        tube4(M,[(*p,.26*s*(1.1-.4*i/5)) for i,p in enumerate(P_)],lambda p,x,n:((lambda c:np.where((np.abs((p[:,2]*1.1)%1-.5)<.12)[:,None],c*.6,c))(S_(p,x,n)[0]),np.full(len(p),.10)),10,5,cell=.5); c=P_[-1]; rock(M,c,(.7*s,.7*s,.8*s),S_,.5); TIPS.append((*(c+V(0,0,1.1*s)),.55*s))
        for i in range(7):
            t=a+i*.898; e=V(math.cos(t),math.sin(t),0); k=s; Q_=[c+V(0,0,.4*s),c+(e*1.5+V(.2,0,1.5))*k,c+(e*2.35+V(.5,0,3.6))*k,c+(e*2.1+V(.8,0,5.6))*k,c+(e*1.2+V(1.0,0,6.9))*k]
            tube4(M,[(*q,.25*s*(1-.2*j)) for j,q in enumerate(Q_)],lambda p,x,n:((lambda c:(c[0]*(.7+.55*x[:,0:1]),.05+.16*x[:,0]))(AR(p,x,n))),7,4,cell=.5)
            for j in range(3):
                u=1.0+j*.9; m=min(int(u),3); q=Q_[m]+(Q_[m+1]-Q_[m])*(u-m); w_=np.cross(e,V(0,0,1))
                for z_ in (1,-1): leaf(M,q,unit(w_*z_+V(0,0,.7)+e*.3),e,1.4*s*(1.1-.12*j),.2*s,SP,bend=.1,cell=.7,shape=(.6,1.,0))
def worn(M,name,light,f):
    """what f adds wears that picture; its own colours, made light, become the tint (plank from plank, seams, rot)"""
    real_add=M.add
    def add(T,paint,X=None,soft=None,cell=.13,both=False):
        if getattr(paint,'surf',None): return real_add(T,paint,X,soft,cell,both)
        def q(p,x,n): c,g=paint(p,x,n); return np.clip(c*light,0,1.1),g
        q.surf=name; real_add(T,q,X,soft,cell,both)
    M.add=add
    try: return f()
    finally: M.add=real_add
def shell(M,Rm,at,L,B,D,tone,holes=(),deck=True,name='planks',**k):
    """a hull in the land's planks: the grain runs along the ship. tone = its tint from dark to light"""
    M.frame=(Rm,V(*at)); q=worn(M,name,1.,lambda:hull(M,Rm,at,L,B,D,ramp(*tone),7,k.pop('sheer',.34),holes,deck,ramp(*tone),cell=.55,**k)); M.frame=None; return q
TARRED=('#4a4340','#7c706a','#a89a90','#cfc2b6'); OAK=('#8b8a80','#bdb9aa','#e0dbc8','#fffbe8'); BLACK=('#2b2829','#4d4849','#746d6c','#9a928e')
def strip(M,o,d,side,L,W,cols,n=6,tear=.35):
    """torn cloth in broad stripes, as Vessina's ships furl it"""
    R=[hx(c) for c in cols]; U,Vv=np.meshgrid(np.linspace(0,1,8),np.linspace(0,1,n*2+1),indexing='ij'); hh=L*(1-tear*np.abs(np.sin(np.arange(n*2+1)*1.9))); nr=np.cross(unit(d),unit(side)); Q=V(*o)+side*((Vv-.5)*W)[...,None]+unit(d)*(U*hh)[...,None]+nr*(.09*W*np.sin(np.pi*U)*np.sin(np.pi*Vv*1.5))[...,None]
    def f(p,x,n_): k=np.floor(x[:,1]*n).astype(int)%len(R); c=np.array(R)[k]*(.72+.28*wob(p,.5))[:,None]*(1-.35*x[:,0])[:,None]; return c,np.where((wob(p,.62)>.80)&(x[:,0]>.3),-1.,0.)
    f.surf='canvas'; M.grid(Q,np.stack([U,Vv],-1),f,both=True,cell=.5,soft=True)
def cask(M,o,s,yaw,mark=True):
    """a wine cask of the River of Wine: red brown staves, black hoops, the grapes burnt into its head"""
    worn(M,'planks',1.,lambda:caskat(M,o,s,yaw,90,ramp('#6e3a30','#a35a46','#cf8a6c','#eab894')))
    if mark:
        R=turn(yaw,90); O=V(*o)
        for e in (-1,1):
            for a,b in ((-.16,.10),(0,.10),(.16,.10),(-.08,-.04),(.08,-.04),(0,-.18)): c=O+R@V(b*s*1.3,a*s*1.3,e*.955*s); M.grid(np.array([[c+R@V(r*math.cos(t),r*math.sin(t),e*.01)*s*.095 for t in (np.linspace(0,6.283,7)[:-1]*e)] for r in (.02,1.)])[::-1],np.zeros((2,6,2)),solid('#e2b58e'),close=True,both=True,cell=.5)
def wreck(M):
    """a wine trader that never came home: bow up on the ground she struck, her casks rolled out, her striped sail still on the yard"""
    Rm=turn(4,-13,24); q=shell(M,Rm,(0,0,5.2),48,17,17,TARRED,((-.3,-.5,4.2),(.35,.35,4.4)))
    worn(M,'boards',1.6,lambda:mast(M,q,2,30,4.0,None,.72,4,7)); t=q(2+4*.72,0,4+30*.72); e=unit(q(0,1,0)-q(0,0,0)); u=unit(q(4,0,30)-q(0,0,0)); fwd=np.cross(e,u); e=unit(e*.5+fwd*.85); strip(M,t-u*.5,-u,e,11,13,('#b5343c','#efe3cc'))
    W=WEED_[1]
    for _ in range(46): x=U_(-20,20); sd=1 if U_(0,1)<.5 else -1; leaf(M,q(x,sd*7.7*(1-(abs(x)/24)**2.6)**.7,8.6+4.6*(abs(x)/24)**2),V(.25,U_(-.3,.3),-1),V(1,.2,0),U_(2.5,6),.8,W,bend=.2,cell=.45)
    for o,s,y in (((9,-13,1.3),1.9,30),((14,-11,1.2),1.8,-40),((4,-15,1.1),1.7,70),((11.5,-16,1.1),1.7,10)): cask(M,o,s,y)
    for a in (-14,-4,6,15): c=q(a,-8.0*(1-(abs(a)/24)**2.6)**.7,3.2); crust(M,[(c,unit(Rm@V(0,-1,.1)),1.6)])
def longship(M):
    """one of Dalbry's longships, white oak: low, long, both ends swept up, red carved boards, round shields still on the rail"""
    Rm=turn(-6,7,-19); at=(0,0,1.7); q=shell(M,Rm,at,56,12,8,OAK,((.25,.5,3.0),),sheer=.55)
    K=lambda p,x,n:(np.ones((len(p),3))*(.75+.25*wob(p,.6))[:,None],np.zeros(len(p))); K.surf='carved_band'; M.frame=(Rm,V(*at))
    for e in (1,-1):
        P_=[q(e*26.5,0,5),q(e*30,0,10.5),q(e*31.0,0,15.5),q(e*28.8,0,18.6),q(e*26.4,0,17.6)]; worn(M,'planks',1.,lambda:tube(M,[(*P_[0],1.0),(*P_[1],.95),(*P_[2],.8),(*P_[3],.72),(*P_[4],.35)],rich(('#7d2f26','#a8473a','#c9705a','#e0a088'),.7,.3),12,6,cell=.7))
    for sd in (1,-1):
        for i in range(9):
            if (i*3+sd)%5==0: continue
            x=-16+i*4; y=sd*6.2*(1-(abs(x)/28)**2.6)**.75; c=q(x,y,4.9+5.*(abs(x)/28)**2.2); n_=unit(Rm@V(0,sd,.15)); u=unit(Rm@V(1,0,0)); w=np.cross(n_,u); C=(('#a33a30','#e6d8b8'),('#3d5a63','#d8cba6'))[i%2]; ph=np.linspace(0,6.283,13)[:-1]; G=np.array([[c+n_*(.25+h)+(u*math.cos(a)+w*math.sin(a))*r for a in ph] for r,h in ((1.75,-.1),(1.7,.12),(.5,.25),(.42,.5),(.02,.6))])
            M.grid(G[:,::-1] if sd>0 else G,np.stack(np.meshgrid([1.,.95,.3,.2,0.],ph,indexing='ij'),-1),lambda p,x_,n,C=C:((lambda c:np.where((x_[:,0]<.28)[:,None],hx('#6b6158')*(.8+.4*n[:,2:3]),c))(np.array([hx(C[0]),hx(C[1])])[(np.floor(x_[:,1]/1.571).astype(int)%2)]*(.62+.3*wob(p,1.1)[:,None]*.5+.2)),np.zeros(len(p))),close=True,both=True,cell=.35)
    M.frame=None; worn(M,'boards',1.9,lambda:tube(M,[(*q(0,0,1.5),.6),(*q(3,1,11),.5),(*q(7,2.5,17),.36)],rich(TARRED,.6,.3),6,7,cell=.7)); strip(M,q(-9,-7.4,4),V(.15,-.5,-1),unit(V(1,.1,.1)),9,11,('#9c3a30','#e2d6ba'),5)
    for _ in range(30): x=U_(-22,22); sd=1 if U_(0,1)<.5 else -1; leaf(M,q(x,sd*6*(1-(abs(x)/28)**2.6)**.7,4.2+4.*(abs(x)/28)**2),V(.25,U_(-.3,.3),-1),V(1,.2,0),U_(2,5),.7,WEED_[2],bend=.2,cell=.45)
def logs(M):
    """a raft of Axholm's pines that broke up on its way to the yards: the axe marks are still on their ends"""
    B=S('logwall','#b39a80',moss=.55,foot=3)
    for i,(x,y,z,l,r,a,p_) in enumerate(((0,-3.6,1.3,19,1.7,6,0),(1.5,0,1.3,20,1.75,-4,1),(-1,3.6,1.3,18,1.6,3,-1),(.5,-1.8,4.2,19,1.6,-9,1),(-.5,1.9,4.1,17,1.55,8,-1),(0,.2,6.9,18,1.5,-22,3),(12,-9,1.2,15,1.5,52,0),(-12,8,1.2,14,1.45,-38,0),(9,8.5,1.8,16,1.4,80,11))):
        R=turn(a,p_); M.frame=(R,V(x,y,z)); d=R@V(1,0,0); A,E=V(x,y,z)-d*l/2,V(x,y,z)+d*l/2; tube(M,[(*A,r*1.05),(*((A+E)/2+U_(-.2,.2,3)),r),(*E,r*.88)],B,5,9,cell=1.1); M.frame=None
        for o,s_,k in ((A,-1,1.05),(E,1,.88)):
            u,w=R@V(0,1,0),R@V(0,0,1); ph=np.linspace(0,6.283,10)[:-1]; G=np.array([[o+d*s_*.03+(u*math.cos(t)+w*math.sin(t))*r*k*f for t in ph] for f in (1.,.02)]); M.grid(G if s_>0 else G[:,::-1],np.stack(np.meshgrid([1.,0.],ph,indexing='ij'),-1),lambda p,x_,n,r=r,o=o:(np.where((np.abs((x_[:,0]*r*3.2+.12*wob(p,1.5))%1-.5)<.20)[:,None],hx('#b08a58'),hx('#f0d49c'))*(.9+.12*wob(p,.9))[:,None],np.zeros(len(p))),close=True,both=True,cell=.16)
    for x in (-8,7): C_=[V(x+.3*math.sin(t*2),6.0*math.cos(t),1.6+6.2*math.sin(t)) for t in np.linspace(.0,1.5,9)]; tube(M,[(*c,.30) for c in C_],rich(RUST,.8,.4,.1,size=.6),14,5,cell=.4)
    for _ in range(16): leaf(M,(U_(-12,12),U_(-5,5),U_(1.5,4)),V(U_(-.3,.5),U_(-.3,.3),.6),V(1,.3,0),U_(2,4.5),.6,WEED_[int(U_(0,3))],bend=.3,cell=.45)
def cottage(M):
    """a farmhouse of the East Orchard, a hundred years under the Sunless Sea: field stone walls, its door, two roof beams"""
    W=S('fieldwall_a1','#a9a6ae',moss=.25,foot=5,vary=.18); K=S('king_stone','#8f8d98',moss=.25,foot=2); B=S('beams','#7d7672',moss=.3,foot=1)
    def wall(a,b,hs,th=1.6):
        a,b=V(*a,0),V(*b,0); d=(b-a)/len(hs); L=np.linalg.norm(d); R=turn(math.degrees(math.atan2(d[1],d[0]))); M.frame=(R,V(0,0,0))
        for i,h in enumerate(hs):
            if h: block(M,a+d*(i+.5)+V(0,0,h/2-1),(L*1.01,th,h+2),W,R@turn(0,0,0),.16,cell=1.3)
        M.frame=None
    wall((-11,-7.5),(-11,7.5),(9,13,15.5,12,8)); wall((11,-7.5),(11,7.5),(8,11,6,3.2,2.2)); wall((-11,-7.5),(11,-7.5),(8.5,8,0,0,7.5,8,5)); wall((-11,7.5),(11,7.5),(8,6.5,3,4.2,6,2.4,1.8))
    block(M,(-1.6,-7.5,8.1),(8.2,2.1,1.1),K,turn(0,-3),.08,cell=1.); block(M,(-1.6,-9.3,-.1),(5.4,2.6,.8),K,turn(3),.1,cell=1.)
    for x,y,z,l,a,p_ in ((-2,0,9.2,23,4,17),(2,3.2,5.6,20,-9,26),(5,-2.,1.1,15,38,3)): R=turn(a,p_); M.frame=(R,V(x,y,z)); block(M,(x,y,z),(l,1.15,1.15),B,R,.06,cell=1.); M.frame=None
    for i in range(15): a=U_(0,6.28); r=U_(7,15); boulder(M,(r*math.cos(a),r*.8*math.sin(a),.2),U_(.6,1.7,3)*V(1.2,1,.8),W,i)
    for _ in range(18): a=U_(0,6.28); leaf(M,(U_(-11,11),U_(-7,7),0),V(U_(-.3,.3),U_(-.3,.3),1),V(1,.3,0),U_(1.5,4),.5,lf('#252b2b','#43504c','#7f8d80'),bend=.3,cell=.5)
def great_stones(M):
    """the foot of a stair too large for people: great cut blocks from the people before the ash, half under the sand"""
    K=S('rock','#d8d0c8',moss=.25,foot=5,vary=.2)
    for k,(w,h) in enumerate(((30,5.2),(23.5,5.0),(17,4.8))):
        z=sum((5.2,5.0,4.8)[:k])-1.5
        for i in range(int(w//7.5)):
            for j in range(2): 
                if (i*5+j*3+k*7)%9==0: continue
                sz=w/int(w//7.5); block(M,(-w/2+sz*(i+.5)+k*3.2,j*8.4+k*3.4-6,z+h/2),(sz*.985,8.3,h),K,turn(U_(-1.5,1.5),U_(-1.5,1.5),U_(-1,1)),.12,cell=1.4,taper=.985)
    for x,y,z,a,b in ((-14,-16,1.2,28,16),(9,-15,.8,-22,-9)): block(M,(x,y,z),(7.4,6.5,4.6),K,turn(a,b,7),.15,cell=1.4,taper=.98)
    G=rich(('#3a3733','#5f5a52','#8f887a','#b8b09c'),.5,.3)                                # a band of steps cut into the front of the first course, worn
    for i in range(9): x=-13.4+i*3.35; block(M,(x,-10.35,2.0+.5*(i%2)),(1.6,.5,1.4),K,np.eye(3),.05,cell=.8)
    for _ in range(14): leaf(M,(U_(-14,14),-11-U_(0,3),-.3),V(U_(-.3,.3),U_(-.3,.3),1),V(1,.3,0),U_(2,4.5),.5,WEED_[2],bend=.3,cell=.5)
def gondola(M):
    """one of Vessina's veiled boats, gone down with its red roof"""
    Rm=turn(0,8,42); at=(0,0,2.6); q=shell(M,Rm,at,27,5.4,4.2,BLACK,sheer=.7)
    for x in (-4,3.2):
        for y in (-1.9,1.9): worn(M,'boards',1.3,lambda:tube(M,[(*q(x,y,1.2),.17),(*q(x,y,6.2),.14)],rich(TARRED,.8),3,5,cell=.6))
    for sd in (1,-1): strip(M,(q(-.4,0,7.3)+q(-.4,0,7.3))/2,unit(q(0,sd*2.7,5.7)-q(0,0,7.3)),unit(q(1,0,0)-q(0,0,0)),3.5,9,('#a82c38','#8f2430'),5,.12)
    strip(M,q(-.4,-2.6,5.9),V(.1,-.15,-1),unit(q(1,0,0)-q(0,0,0)),4.4,6,('#a82c38','#e8dcc4'),5)
    for _ in range(12): x=U_(-10,10); leaf(M,q(x,U_(-2,2),1.5),V(U_(-.3,.4),U_(-.3,.3),.8),V(1,.2,0),U_(1.5,4),.5,WEED_[1],bend=.3,cell=.45)
    P=S('boards','#9a4a46',moss=.3,foot=3); T_=turn(0,-13,11); g_=lambda x,y,z:V(10.5,-6.5,0)+T_@V(x,y,z); tube(M,[(*g_(0,0,-3),.95),(*g_(0,0,8),.9),(*g_(0,0,14.5),.85)],P,5,8,cell=1.); M.grid(np.array([[g_(r*math.cos(a),r*math.sin(a),14.5+z) for a in np.linspace(0,6.283,9)[:-1]] for r,z in ((1.15,-.3),(1.15,.4),(.02,3.0))]),np.zeros((3,8,2)),rich(('#5a1c22','#8f2f34','#bd5a50','#dd9a80'),.6,.3),close=True,cell=.5)
def ribs(M):
    """iron ribs of a ship the storm took apart"""
    IR=rich(RUST,.5,.45,.14,.5,size=.9,foot=3)
    tube(M,[(x,0,-1.6+4*(abs(x)/20)**3,.95) for x in np.linspace(-20,20,11)],IR,18,6,cell=.7)
    for i,x in enumerate(np.linspace(-17,17,10)):
        k=(1-(abs(x)/20)**2.6)**.6
        for sd in (1,-1):
            n=6 if (i*3+(sd>0))%4 else 3; tube(M,[(x+.3*j*(.2 if sd>0 else -.1),sd*8.5*k*math.sin(t*1.45),-1.5+4*(abs(x)/20)**3+13*(1-math.cos(t*1.5))) for j,t in enumerate(np.linspace(0,1,7)[:n+1])] and [(*V(x+.3*j*(.2 if sd>0 else -.1),sd*8.5*k*math.sin(t*1.45),-1.5+4*(abs(x)/20)**3+13*(1-math.cos(t*1.5))),.62-.05*j) for j,t in enumerate(np.linspace(0,1,7)[:n+1])],IR,10,5,cell=.7)
    for a,b,sd,z in ((-16,4,1,6),(-4,16,-1,6.5)): tube(M,[(x,sd*8.6*(1-(abs(x)/20)**2.6)**.6,z+2*(abs(x)/20)**2,.42) for x in np.linspace(a,b,6)],IR,10,5,cell=.7)
def bones(M):
    """a whale that came to rest: the sea has eaten it clean. Ribs a diver swims through"""
    P=S('pass_a','#cfc8cc',moss=.35,foot=6,vary=.16); tube(M,[(x,1.6*math.sin(x*.08),2.4+.6*math.sin(x*.2),1.7*(1-.65*max(0,-x)/30)) for x in np.linspace(-30,15,13)],P,22,6,cell=.9)
    for x in np.linspace(-28,14,13): block(M,(x,1.6*math.sin(x*.08),4.0),(2.0,1.2,4.2*(1-.5*max(0,-x)/30)),P,turn(0,-22),.12,cell=.6,taper=.35)
    for i,x in enumerate(np.linspace(-12,12,8)):
        h=17*math.sin(math.pi*(i+1.6)/10)
        for sd in (1,-1): tube(M,[(*V(x-.45*t*h*.5,sd*(10.5*math.sin(t*2.55)*h/17),2.4+h*t*1.02),1.05*(1.1-.65*t) if t<(.99 if (i+sd)%5 else .49) else .05) for t in np.linspace(0,1 if (i+sd)%5 else .5,8)],P,10,5,cell=.8)
    for sd in (1,-1): tube(M,[(16,sd*4.0,2.0,1.7),(23,sd*6.4,2.2,1.6),(32,sd*5.0,2.5,1.2),(39,sd*1.0,2.4,.8)],P,12,6,cell=.8)
    rock(M,(19.5,0,4.8),(6.2,5.2,4.4),P,.7); rock(M,(28,0,3.8),(7.5,2.4,1.9),P,.7); boulder(M,(-8,7,0),(5,3,1.6),S('rock'))
    for _ in range(34): x=U_(-22,14); leaf(M,(x,U_(-8,8),.4),V(U_(-.3,.3),U_(-.3,.3),1),V(1,.3,0),U_(2.5,5.5),.5,WEED_[1],bend=.3,cell=.6)
TIPS=[]                                                                               # where a piece of the dark carries its small lights: x, y, z, width (glints.py writes them for the game)
def tubes(C,glow):
    """tube sponges of the dark: ribbed, open at the top, and they keep a little light of their own inside"""
    def f(M):
        R=ramp(*C); OUT=rich(C,.7,.3,.25,size=.7,k=-.12)
        def wall(p,x,n): c,g=OUT(p,x,n); rib=.5+.5*np.sin(x[:,1]*6.283*7); c=c*(.72+.28*rib)[:,None]; t=ss(.75,1.,x[:,0]); return c*(1-.5*t[:,None])+R[-1]*.5*t[:,None],.05+glow*.55*t**2
        for i in range(12):
            a=i*2.4; r=1.2*math.sqrt(i); h=U_(3.2,13)*(1-.05*i); b=V(r*math.cos(a),r*math.sin(a),-.5); d=V(math.cos(a)*.13*r/2+U_(-.1,.1),math.sin(a)*.13*r/2+U_(-.1,.1),1); w=U_(.5,1.05); m=b+d*h*.5+V(*U_(-.35,.35,2),0); e=b+d*h
            tube(M,[(*b,w*.62),(*((b+m)/2),w*.80),(*m,w),(*((m+e)/2+V(*U_(-.15,.15,2),0)),w*.92),(*e,w*1.12)],wall,8,9,cell=.34); u=unit(np.cross(d,V(.3,1,.2))); q=np.cross(unit(d),u); ph=np.linspace(0,6.283,10)[:-1]; TIPS.append((*(e-d*.12),w*.95))
            M.grid(np.array([[e+d*z+(u*math.cos(t)+q*math.sin(t))*w*k for t in ph] for k,z in ((1.12,0),(.98,.16),(.74,.05),(.60,-1.3),(.02,-1.5))]),np.stack(np.meshgrid([0.,.2,.5,.9,1.],ph,indexing='ij'),-1),lambda p,x,n:(pal(np.clip(.95-.5*x[:,0],0,1),R),np.clip(glow*(.5+.6*ss(.15,.6,x[:,0])),0,1)),close=True,both=True,cell=.35)
        boulder(M,(0,0,-.5),(4.5,4,1.4),S('rock',moss=.2)); brain(M,(4.6,1.5,-.2),1.1,C)
    return f
# the skin of the ground: shapes only, they take the colour of the ground they lie on (Ground.Tinted). -> triangles
def _tris(Q,close=False):
    a,b,c,d=Q[:-1,:-1],Q[:-1,1:],Q[1:,1:],Q[1:,:-1]; return np.concatenate([np.stack([a,b,c],2).reshape(-1,3,3),np.stack([a,c,d],2).reshape(-1,3,3)])
def drift_():
    r=np.random.default_rng(4); a=np.linspace(0,2*np.pi,13)[:-1]; w=1+r.uniform(-.14,.14,12); Q=[]
    for f,h in ((1.16,-1.5),(1,-.30),(.78,.45),(.5,1.45),(.22,2.1)): Q.append(np.stack([10*f*w*np.cos(a),10*f*w*np.sin(a),h+r.uniform(-.12,.12,12)*(f<1)],-1))
    Q.append(np.tile([[0,0,2.25]],(12,1))); Q=np.array(Q); return _tris(np.concatenate([Q,Q[:,:1]],1))
def ripples_():
    x=np.linspace(-12,12,11); k=8; out=[]
    for i in range(k):
        y0=(i-k/2+.5)*2.5; w=1-abs(i-k/2+.5)/(k/2+.9)*.6; X=x*w; yb=y0+.8*np.sin(x*.33+i*1.9); h=.34*(1-(x/12)**2)**.6*(.7+.3*np.sin(x*.5+i*2.3))
        out.append(_tris(np.stack([np.stack([X,yb-1.1,0*x-.1],-1),np.stack([X,yb+.35,h],-1),np.stack([X,yb+.9,0*x-.1],-1)])))
    return np.concatenate(out)
def mounds_():
    r=np.random.default_rng(7); out=[]
    for i in range(8):
        a=i*2.4; R=2.1*math.sqrt(i); s=r.uniform(.9,1.9); t=np.linspace(0,2*np.pi,8); o=np.array([R*math.cos(a),R*math.sin(a),0]); out.append(_tris(np.stack([o+np.stack([s*f*np.cos(t),s*f*np.sin(t),0*t+h*s],-1) for f,h in ((1,-.1),(.45,.5),(.18,.55),(.05,.32))])))
    return np.concatenate(out)
def gravel_():
    r=np.random.default_rng(9); out=[]
    for i in range(15):
        a=i*2.4; R=2.0*math.sqrt(i); s=r.uniform(.8,2.1); n=6; t=np.linspace(0,2*np.pi,n+1)+r.uniform(0,1); w=np.r_[r.uniform(.75,1.15,n)]; w=np.r_[w,w[0]]; o=np.array([R*math.cos(a),R*math.sin(a),0]); k=r.uniform(-.12,.12,2); top=lambda f,h:o+np.stack([s*f*w*np.cos(t),s*f*w*np.sin(t),h+s*f*w*(k[0]*np.cos(t)+k[1]*np.sin(t))],-1); hh=r.uniform(.25,.6)
        out.append(_tris(np.stack([top(1.08,-.3),top(.95,hh),top(.02,hh+.05)])))
    return np.concatenate(out)
def rounded(T):
    """one soft skin: every corner gets the mean of the faces that meet there"""
    k=np.round(T.reshape(-1,3),3); _,i=np.unique(k,axis=0,return_inverse=True); i=i.ravel(); n=np.repeat(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]),3,0); S_=np.zeros((i.max()+1,3)); np.add.at(S_,i,n); return unit(S_[i]).reshape(-1,3,3)
SKIN={'drift':drift_,'ripples':ripples_,'mounds':mounds_,'gravel':gravel_}
def pebbles(M):
    for i in range(7): a=i*2.4; r=.95*math.sqrt(i); k=U_(.22,.62); bud(M,(r*math.cos(a),r*math.sin(a),k*.25),(k*1.3,k,k*.7),S('rock',(1.25,1.2,1.15),moss=.2,foot=.5,k=U_(-.2,.2)),.6)
def shells(M):
    for i in range(6):
        a=i*2.4+.5; r=.95*math.sqrt(i); R=turn(U_(0,360),U_(-20,30)); s=U_(.35,.75); o=V(r*math.cos(a),r*math.sin(a),.12); t=np.linspace(-1.25,1.25,7); C=ramp(*((('#b98c74','#e0bba0','#f4dcc6','#fff6ea'),('#8c8478','#c4baa4','#e8e0cc','#fffaf0'))[i%2])); P=pt(C,.6,.2)
        Q=np.stack([np.stack([0*t-.5,0*t,0*t+.02],-1),np.stack([.3*np.cos(t)-.1,.5*np.sin(t),.28+.05*(np.arange(7)%2)],-1),np.stack([np.cos(t)*.75,np.sin(t)*.85,.05+.05*(np.arange(7)%2)],-1)])*s; M.add((_tris(Q)@R.T+o),P,cell=.6)
def tuft(M):
    for i in range(11): a=i*2.4; r=.45*math.sqrt(i); leaf(M,(r*math.cos(a),r*math.sin(a),-.15),V(U_(-.2,.6),U_(-.3,.3),1),V(1,.3,0),U_(1.3,2.9),.34,WEED_[i%3],bend=.35,cell=.8,shape=(.7,1.,.0))
def crab(M):
    P=rich(('#4a2018','#8a4228','#bd6f42','#e6ab7c'),.7,.25,.35,size=.5); rock(M,(0,0,1.0),(1.15,1.6,.55),P,.6)
    for sd in (1,-1):
        for i in range(4): x=-.75+.45*i; k=V(x*1.4,sd*2.3,1.5); tube4(M,[(x,sd*1.2,1.0,.16),(*k,.13),(x*1.9,sd*3.1,0,.05)],P,4,4)
        tube4(M,[(.9,sd*1.0,1.0,.2),(1.7,sd*1.7,1.1,.2),(2.2,sd*1.2,1.0,.24)],P,4,5); bud(M,(2.7,sd*.85,1.0),(.75,.38,.36),P,.6); tube4(M,[(.95,sd*.35,1.3,.08),(1.1,sd*.4,1.75,.07)],P,2,4); bud(M,(1.1,sd*.4,1.82),(.13,)*3,solid('#101010','#202020','#606060'),.6)
def flatfish(M):
    C=ramp('#5f5436','#857752','#aa9c70','#cdbf94'); P=rich(('#564b30','#82734c','#aa9c70','#d6c99c'),.5,.15,.45,size=.7); t=np.linspace(0,1,9); w=np.array([.05,.55,1.15,1.5,1.45,1.05,.45,.28,.75]); x=2.6-5.6*t; h=np.maximum(.34*np.sin(np.pi*np.clip(t*1.15,0,1)),.04); Q=np.stack([np.stack([x,-w,0*x+.06],-1),np.stack([x,-w*.5,h+.06],-1),np.stack([x,0*x,h*1.2+.1],-1),np.stack([x,w*.5,h+.06],-1),np.stack([x,w,0*x+.06],-1)]); T=_tris(Q); M.add(np.concatenate([T,T[:,::-1]]),P,cell=.5)
    for y in (.25,-.3): bud(M,(1.75,y,.5),(.2,.17,.17),solid('#15130c','#2a2616','#e8dca0'),.5)
def clam(M):
    """ribbed shell lying on its hinge, a hand open; its soft edge shows colour"""
    P=rich(('#5d5048','#93806c','#c6b499','#f2e7cf'),.5,.35,.15,.5,size=.7); a=np.linspace(-.25,np.pi+.25,17); z=np.abs(np.sin(a*4.5)); t=np.array([0,.3,.62,.88,1.])
    for up in (1,-1):
        R=turn(0,0,(30 if up>0 else -8)); q=np.stack([np.stack([2.0*f*np.cos(a),.15+2.1*f*np.sin(a)*(1+.06*z*f),0*a+up*(.62*math.sin(math.pi*min(1,f**.8+.08))+.16*z*f*(f>.2))],-1) for f in t]); q=q@R.T+V(0,-1.0,.42); UV=np.stack(np.meshgrid(t,a,indexing='ij'),-1); M.grid(q if up<0 else q[::-1],UV,P,both=True,cell=.3)
    MA=ramp('#173f46','#2a7f80','#6fcabb','#d8fff0')
    for R_z,l in ((25,.30),(-2,-.02)): C_=[V(0,-1.0,.42)+turn(0,0,R_z)@V(1.72*math.cos(t),.1+1.85*math.sin(t),.12*math.sin(t*9)+l*.2) for t in np.linspace(.05,3.09,13)]; tube(M,[(*c,.17+.05*(i%2)) for i,c in enumerate(C_)],lambda p,x,n:(pal(np.clip(.4+.35*np.sin(p[:,0]*9)+.2*n[:,2],0,1),MA),np.full(len(p),.22)),13,5,cell=.3)
KIT={'pebbles':(pebbles,3),'shells':(shells,2),'tuft':(tuft,2),'crab':(crab,3),'flatfish':(flatfish,3),'clam':(clam,3),'rocks_a':(rocks(5,4.2,ROCK),8),'rocks_b':(rocks(4,7.5,ROCK,.7),13),'rocks_dark':(rocks(5,5.5,DARK),10),'outcrop_a':(outcrop(ROCK,0),20),'outcrop_b':(outcrop(None,2),20),
'pillars_tall':(pillars(38),19),'pillars_low':(pillars(5),18),'terrace':(terrace,19),'steps':(steps,11),'tree':(tree,12),'grass':(grass,6),'kelp':(kelps,8),'coral_warm':(corals(WARM,PALE),9),'coral_plum':(corals(PLUM,SEAG),9),'fan_warm':(fans(WARM),8),'fan_gold':(fans(GOLD),8),
'reef_tower':(reef,15),'reef_arch':(arch,30),'stars':(stars,6),'jars':(jars,8),'anchor':(anchor(RUST),13),'anchor_bronze':(anchor(BRONZE),13),'traps':(traps,8),'net':(net,18),'lilies':(lilies,10),'wreck':(wreck,28),'longship':(longship,30),'logs':(logs,16),'cottage':(cottage,18),'great_stones':(great_stones,22),'gondola':(gondola,15),'tree_dead':(lambda M:tree(M,False),12),'tree_picked':(lambda M:tree(M,False,True),14),'press':(press,12),'ribs':(ribs,22),'bones':(bones,40),'tubes_amber':(tubes(('#3a2a1c','#8a5a2c','#e09a48','#ffe0a0'),.55),6),'tubes_sea':(tubes(('#16303a','#2c6a70','#62b8a8','#d4fff0'),.55),6)}
def make(name):
    """-> the drawing object of one piece"""
    import zlib; r=np.random.default_rng(zlib.crc32(name.encode()))
    for m in (places,places_c,places_a,sys.modules[__name__]): m.R_=r
    places.U_.__defaults__; places.R_=r
    M=Mesh(); KIT[name][0](M); M.build(name); return bpy.data.objects[name],M.tris
if __name__=='__main__':                                                              # contact sheet
    want=sys.argv[2:] or list(KIT); studio(.9,3.); n=len(want); c=6; total=0
    for i,k in enumerate(want):
        o,t=make(k); total+=t; w=max(o.dimensions[:]); s=22/w; o.scale=(s,)*3; o.location=((i%c)*27,-(i//c)*30,0); print(k,'triangles',t,'size',[round(q,1) for q in o.dimensions],flush=True)
    r=(n-1)//c+1; bpy.context.scene.render.film_transparent=False; shoot(sys.argv[1],(13.5*(min(n,c)-1),-15*r-150,90),(13.5*(min(n,c)-1),-15*(r-1)-2,7),62 if n>3 else 90,(1500,int(330*r)),8)
