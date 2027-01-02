"""The pieces the open sea is strewn with, in the look of the seventeen places: each stands on z = 0 round its own middle, 1 unit = 1 stud.
KIT[name] = (builder, how far round it nothing else stands). Every piece is used hundreds of times, so each must look good from all sides."""
import os,sys; sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'../sea-animals'))
_a=sys.argv; sys.argv=['r','1']
from places_c import *
from places_a import clump,table,fan,clam
import places,places_c,places_a,sea,drake_kit
sys.argv=_a
# a piece that stands in the sea a hundred times over is made of few faces: thin twigs have four sides, a bud is a small crystal
_tube,_rock=places_a.tube,places.rock
def tube4(M,P,paint,n,k,**K): return _tube(M,P,paint,max(2,round(n*.5)),4 if k<8 else max(5,k-3),**K)
def bud(M,c,r,P,cell=.6):
    if max(r)>1.5: return _rock(M,c,r,P,cell)
    a=np.linspace(0,2*np.pi,5,endpoint=False)+U_(0,1); Q=np.stack([np.stack([0*a,0*a,0*a-1],-1),np.stack([np.cos(a),np.sin(a),0*a+U_(-.3,.3,5)],-1),np.stack([0*a,0*a,0*a+1],-1)]); M.grid(V(*c)+Q*np.array(r)*1.05,np.zeros((3,5,2)),P,close=True,cell=cell)
places_a.tube=tube4; places_a.rock=bud
ROCK=ramp('#4c4f4a','#74786c','#a2a48f','#cfcdb2'); DARK=ramp('#25272f','#454955','#707580','#a6a9ad'); SWALL=ramp('#565040','#80775c','#aca07c','#d2c7a2'); IRON_=ramp('#241c18','#4a3a2e','#785e46','#a88a66'); BRONZE=ramp('#23413a','#3c6e60','#6ba48c','#b4d8bf'); BONE_=ramp('#8d8468','#beb592','#e4dcba','#f8f2da')
WEED_=[lf('#3c5220','#6f8a38','#b7c670'),lf('#4a5a24','#87994a','#ced28a'),lf('#3a4a1c','#6d7f34','#a8b25c')]
def rocks(n,s,R,flat=.8):
    def f(M):
        for i in range(n): a=i*2.4; r=0 if i==0 else s*(.75+.35*(i%2)); k=s*(1 if i==0 else U_(.35,.6)); rock(M,(r*math.cos(a),r*math.sin(a),k*.35),U_(.85,1.2,3)*V(1.1,1,flat)*k,pt(R,.3,.26,U_(-.08,.08)),.7)
        for _ in range(7): a=U_(0,6.28); r=U_(.6,1.05)*s; leaf(M,(r*math.cos(a),r*math.sin(a),-.3),V(U_(-.3,.3),U_(-.3,.3),1),V(1,.3,0),U_(2,4.5),.5,WEED_[1],bend=.3,cell=.6)
    return f
def outcrop(R,seed):
    """a broken shelf: beds of stone, one over the other, the upper ones drawn back"""
    def f(M):
        z=-4.
        for k in range(5):
            h=U_(4,6.5); w=17-k*2.1; n=5
            for i in range(n): a=i/n*6.283+k*.7+seed; r=w*(.52 if k<4 else .25); block(M,(r*math.cos(a)+k*.9,r*.8*math.sin(a),z+h/2),(w*U_(.8,1.1),w*U_(.75,1.),h*1.02),pt(R,.25,.28,U_(-.1,.08)),turn(math.degrees(a)+U_(-14,14),U_(-4,4),U_(-4,4)),1.1,cell=.9,taper=.93)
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
                k=U_(-.14,.14); P0=pt(DARK,.5,.30,k)
                def q(p,x_,n_,P0=P0,s=U_(0,9)): c,g=P0(p,x_,n_); m=(np.abs((p[:,2]/6.2+s)%1-.5)<.035)&(n_[:,2]<.5); c[m]*=.55; return c,g
                hexc(M,x,y,max(-5,h-20) if d<12 else -5,h,r*.99,q)
    return f
def mussel(M,o,d,l):
    MU=ramp('#0b111c','#1b2a40','#38526e','#a9bfcc'); d=unit(d); u=unit(np.cross(d,V(.3,1,.2))); n=np.cross(d,u); a=np.arange(5)/5*6.283; q0,q1=o-d*l*.5,o+d*l*.5; A=[o+d*l*.1+u*math.cos(t)*l*.30+n*math.sin(t)*l*.17 for t in a]; T=[]
    for i in range(5): j=(i+1)%5; T+=[[q0,A[j],A[i]],[A[i],A[j],q1]]
    def f(p,x,n_,k=U_(-.12,.12)): t=(p-o)@d/l; c=pal(np.clip(.30+k+.30*n_[:,2]+.12*wob(p,2.),0,1),MU); c[t>.36]=hx('#8fa6b4'); return c,np.zeros(len(p))
    M.add(np.array(T),f,cell=.6)
def terrace(M):
    """a length of vineyard wall that went on down into the sea, its vines hung with mussels"""
    for r in range(4):
        x=-17.
        while x<17:
            w=U_(2.6,4.6)
            if r<3 or math.sin(x*.4)<.2: block(M,(x+w/2,U_(-.3,.3),-.6+r*1.75),(w*.97,2.7,1.68),pt(SWALL,.7,.16,U_(-.18,.18)),j=.16,cell=.9)
            x+=w
    px=None; B=pt(ramp('#33291c','#594731','#80694a','#a68f69'),.8,.2)
    for i in range(5):
        x=-15+i*7.5; h=U_(9.6,11); l=U_(-.6,.6); tube(M,[(x,3,-2,.36),(x+l*.5,3,h*.5,.33),(x+l,3,h,.27)],B,4,5,cell=.7); t=V(x+l,3,h-.7)
        if px is not None:
            m=(px+t)/2-V(0,0,.7); tube(M,[(*px,.11),(*m,.11),(*t,.11)],B,4,3,cell=1.2)
            for _ in range(6): q=U_(0,1); leaf(M,px+(t-px)*q-V(0,0,2.6*q*(1-q)),V(U_(-.5,.5)+.3,U_(-.3,.3),-.7),V(0,-1,.3),U_(1.8,3.2),1.,WEED_[int(U_(0,2))],bend=.2,cell=.6)
            o=px+(t-px)*U_(.3,.7)-V(0,0,1.)
            for r_,(n,w) in enumerate(((5,.9),(5,.95),(4,.7),(2,.3))):
                for k in range(n): a=k*6.283/n+r_*.8; mussel(M,o+V(math.cos(a)*w,math.sin(a)*w*.9,-.4-r_*.85),V(math.cos(a)*.75,math.sin(a)*.6,-1),U_(1.3,1.7))
        px=t
    for _ in range(5): rock(M,(U_(-15,15),-3-U_(0,3),.3),U_(.8,1.6,3)*V(1.3,1,.8),pt(SWALL,.7,.14),.8)
def steps(M):
    for i in range(7): block(M,(U_(-.3,.3),-6+i*2.1,-.9+i*1.15),(9+U_(-.6,.6),2.9,2.6),pt(SWALL,.6,.22,U_(-.06,.12)),turn(U_(-2,2)),.15,cell=.9)
    for s in (-1,1):
        for i in range(3): block(M,(s*6.2,-4+i*5,.6+i*2.6),(2.6,5.2,5.2+i*1.4),pt(SWALL,.6,.2,U_(-.1,.1)),turn(U_(-4,4)),.3,cell=.9)
def tree(M):
    L=places.lamp; places.lamp=lambda M,p,r,*a,**k: bud(M,p,(r,r,r*1.05),solid('#7a4a22','#a86e30','#cf9a50'),.5); places.apple.__globals__['lamp']=places.lamp
    try: places.apple(M,(0,0,-.6),24)
    finally: places.apple.__globals__['lamp']=L
def grass(M):
    for i in range(46): a=i*2.4; r=.9*math.sqrt(i); leaf(M,(r*math.cos(a),r*math.sin(a),-.4),V(U_(-.25,.45),U_(-.25,.25),1),V(1,.3,0),U_(3,7.5),.62,WEED_[i%2],bend=.3,cell=.7)
def kelps(M):
    for i,h in enumerate((30,24,34,19,27)): a=i*2.3; kelp(M,(2.6*math.sqrt(i)*math.cos(a),2.6*math.sqrt(i)*math.sin(a),-.6),h,WEED_[2],9,1.25,3.0)
WARM=('#9a4a2a','#dc8450','#f6bd8c','#ffe4c4'); PALE=('#7b7660','#a9a287','#cfc8ab','#ece6cd'); SEAG=('#4c6f6a','#7ea59a','#b2ccba','#dce6d2'); PLUM=('#46344c','#7a5b76','#b28fa4','#ecd6d8'); GOLD=('#8a6a2c','#d8b45c','#f6dc8c','#fff3c4')
def corals(C1,C2):
    def f(M): clump(M,(0,0,.2),5.2,C1); clump(M,(5.6,2.2,0),3.0,C2); table(M,(-5.4,1.6,0),4.2,C2); rock(M,(1.5,-4.6,.4),(2.2,1.7,1.2),pt(ROCK,.6,.2),.7)
    return f
def fans(C):
    def f(M): fan(M,(0,0,0),13,C); fan(M,(5,3,0),8,C); rock(M,(1,.8,0),(3.4,2.6,1.3),pt(ROCK,.5,.2),.7)
    return f
ST=ramp('#4b5f5c','#758a80','#a3b2a0','#d2d8c0')
def reef(M):
    P=pt(ST,.35,.26); o=tower(M,0,0,46,10,P)
    for k in range(8): a=k*.9; f=(.42,.74)[k%2]; (table if k%3 else clump)(M,V(math.cos(a)*10.2,math.sin(a)*10.2,46*f+.3),U_(3.2,4.6),(WARM,PALE,SEAG)[k%3])
    clump(M,o+V(0,0,-2.4),5.,WARM); table(M,o+V(4,2,-3),4.5,PALE)
def arch(M):
    """a wall of old reef with a hole worn through it"""
    P=pt(ST,.35,.26); S_=lambda t:V(-24+48*t,2*math.sin(t*5),-6+36*math.sin(math.pi*t)**.62)
    tube(M,[(*S_(t),9.5-4.6*math.sin(math.pi*t)+U_(-.8,.8)) for t in np.linspace(0,1,12)],P,22,9,cell=.8)
    for t in np.linspace(.02,.98,24): w=1.25-.6*math.sin(math.pi*t); rock(M,S_(t)+V(U_(-3,3)*w,U_(-4,4)*w,U_(-2,4)),U_(4.6,8,3)*w*V(1,1,.8),P,.8)
    for t,c in ((.14,PALE),(.33,SEAG),(.66,PALE),(.84,SEAG)): table(M,S_(t)+V(0,-3.5,5.2-1.8*math.sin(math.pi*t)),4.6,c)
    for t,c in ((.24,WARM),(.5,WARM),(.76,SEAG)): clump(M,S_(t)+V(0,0,4.6),4.2,c)
def stars(M):
    P=solid('#6f4a2c','#c07a44','#f0c090')
    for k,(x,y,s) in enumerate(((0,0,2.1),(4.5,2,1.5),(-3.5,3.5,1.7),(1.5,-4.2,1.3))):
        o=V(x,y,.35); rock(M,o,(.5*s,.5*s,.3*s),P,.5)
        for i in range(5): a=k+i*1.257; m=o+V(math.cos(a),math.sin(a),.08)*s*.9; b=a+U_(-.4,.4); tube(M,[(*o,.3*s),(*m,.22*s),(*(m+V(math.cos(b),math.sin(b),-.1)*s*.9),.05)],P,4,4,cell=.6)
def jars(M):
    JR=ramp('#4a2f1a','#87582f','#b98450','#e3bb84')
    for o,s,y_,p_ in (((0,0,1.2),3.1,20,78),((5.5,2.2,2.4),2.7,-50,18),((-5,3,1.1),2.3,120,86),((2.5,-5,1.0),2.0,60,95)):
        R=turn(y_,p_); t=np.array([0,.08,.3,.55,.75,.86,.93,1.]); r=np.array([.12,.25,.5,.58,.42,.2,.18,.26]); ph=np.arange(10)/10*6.283; Q=np.stack([r[:,None]*np.cos(ph),r[:,None]*np.sin(ph),(t*2-1)[:,None]*np.ones(10)],-1)*s; M.grid(V(*o)+Q@R.T,np.stack(np.meshgrid(t,ph,indexing='ij'),-1),lambda p,x,n:((lambda c:np.where((np.abs(x[:,0]-.55)<.05)[:,None],hx('#2f6f7c'),c))(pal(.5+.2*wob(p,.8)+.2*n[:,2],JR)),np.zeros(len(p))),both=True,close=True,cell=.4)
    for x,y in ((-1.5,4.5),(3.6,-1.6)): bud(M,(x,y,.35),(.6,.5,.5),solid('#8a5a2c','#b9803c','#e2b468'),.5)
def anchor(C):
    def f(M):
        s=1.75; R=turn(0,13,6); q=lambda x,y,z:V(0,0,1.2)+R@(V(x,y,z)*s); P=pt(C,.5,.2); tube(M,[(*q(0,0,0),.60*s),(*q(0,0,6),.50*s),(*q(0,0,12),.40*s)],P,8,7,cell=.6)
        for e in (1,-1):
            tube(M,[(*q(0,0,-.1),.66*s),(*q(e*2.0,0,.4),.62*s),(*q(e*3.9,0,1.8),.5*s),(*q(e*5.0,0,4.0),.24*s)],P,9,7,cell=.6); a=[q(e*5.4,0,5.0),q(e*4.6,1.5,2.6),q(e*4.6,-1.5,2.6),q(e*3.6,0,3.0)]; T=[[a[0],a[1],a[3]],[a[0],a[3],a[2]],[a[0],a[2],a[1]],[a[1],a[2],a[3]]]; M.add(np.array([t[::d] for t in T for d in (1,-1)]),P,cell=.8)
        tube(M,[(*q(0,-4.6,10.4),.34*s),(*q(0,0,10.6),.52*s),(*q(0,4.6,10.4),.34*s)],pt(WOOD,.6,.2),6,6,cell=.6); th=np.linspace(0,6.283,11); K_=[q(1.1*math.cos(t),0,13.0+1.1*math.sin(t)) for t in th]; [tube(M,[(*K_[i],.2*s),(*K_[i+1],.2*s)],P,2,5,cell=.8) for i in range(10)]
        for _ in range(9): z=U_(2,11); leaf(M,q(U_(-.4,.4),-.5,z),V(.35,U_(-.2,.2),-1),V(1,.2,0),U_(2,5),.6,lf('#3a3c22','#66683a','#a09c62'),bend=.2,cell=.5)
        p=[q(0,0,14)]; 
        for i in range(1,15): p.append(V(p[0][0]+i*1.1+(1.5*math.sin(i)),-i*1.0+1.4*math.cos(i*1.3),max(.5,p[0][2]-i*i*.45-i*2.2)))
        for i in range(14):
            d=unit(p[i+1]-p[i]); u=unit(np.cross(d,V(.2,1,.3))); w=np.cross(d,u); u=u if i%2 else w; c=(p[i]+p[i+1])/2; l=np.linalg.norm(p[i+1]-p[i])*.62; C_=[c+d*l*math.cos(t)+u*.8*math.sin(t) for t in np.linspace(0,6.283,8)]; [tube(M,[(*C_[j],.27),(*C_[j+1],.27)],P,2,4,cell=1.) for j in range(7)]
    return f
def traps(M):
    for o,s,y_ in (((0,0,2.4),2.4,20),((6.5,2.5,2.0),2.0,-50),((1,0,6.6),2.0,75)):
        R=turn(y_,90); W_=pt(ramp('#4a3820','#7c6038','#ab8a58','#d6b985'),.8,.2); prof=lambda t:(.9 if t<.55 else .9-1.15*(t-.55))*(.8+.2*min(1,t*5))
        for k in range(10): a=k*.628; tube(M,[(*(V(*o)+R@V(prof(t)*math.cos(a),prof(t)*math.sin(a),t*3.4-1.7)*s),.09*s) for t in (0,.3,.55,.8,1)],W_,5,3,cell=.9)
        for t in np.linspace(0,1,7): C_=[V(*o)+R@V(prof(t)*math.cos(a),prof(t)*math.sin(a),t*3.4-1.7)*s for a in np.linspace(0,6.283,11)]; [tube(M,[(*C_[i],.085*s),(*C_[i+1],.085*s)],W_,2,3,cell=1.) for i in range(10)]
def net(M):
    """stakes with a net between them, its floats still up"""
    N_=pt(ramp('#6a5e44','#978867','#c2b48e','#e4d9b6'),.5,.1); B=pt(ramp('#3a3020','#5f4e36','#87714f','#ab9671'),.7,.15); P_=[(-15,0,22),(0,3.5,24),(15,-1,21)]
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
    S_=solid('#6a5a34','#b09a5c','#e8d79a')
    for x,y,h,s in ((0,0,24,1.3),(5.5,2.5,17,1.05),(-4.5,3.5,20,1.15),(1.5,-5,11,.8)):
        o=V(x,y,-.5); bx,by=U_(.10,.2),U_(-.06,.06); a=U_(0,6); P_=[o+V(bx*h*t*t*1.4,by*h*t,h*t) for t in np.linspace(0,1,6)]
        tube4(M,[(*p,.26*s*(1.1-.4*i/5)) for i,p in enumerate(P_)],lambda p,x,n:((lambda c:np.where((np.abs((p[:,2]*1.1)%1-.5)<.12)[:,None],c*.6,c))(S_(p,x,n)[0]),np.full(len(p),.10)),10,5,cell=.5); c=P_[-1]; rock(M,c,(.7*s,.7*s,.8*s),S_,.5)
        for i in range(7):
            t=a+i*.898; e=V(math.cos(t),math.sin(t),0); k=s; Q_=[c+V(0,0,.4*s),c+(e*1.5+V(.2,0,1.5))*k,c+(e*2.35+V(.5,0,3.6))*k,c+(e*2.1+V(.8,0,5.6))*k,c+(e*1.2+V(1.0,0,6.9))*k]
            tube4(M,[(*q,.25*s*(1-.2*j)) for j,q in enumerate(Q_)],lambda p,x,n:(pal(.55+.45*x[:,0],ramp('#8a6a2c','#d8b45c','#fff0b8')),np.full(len(p),.16)),7,4,cell=.5)
            for j in range(3):
                u=1.0+j*.9; m=min(int(u),3); q=Q_[m]+(Q_[m+1]-Q_[m])*(u-m); w_=np.cross(e,V(0,0,1))
                for z_ in (1,-1): leaf(M,q,unit(w_*z_+V(0,0,.7)+e*.3),e,1.4*s*(1.1-.12*j),.2*s,lf('#8a6a2c','#d8b45c','#fff0b8'),bend=.1,cell=.7,shape=(.6,1.,0))
def wreck(M):
    """a small trader that never came home: bow up on the ground she struck, stern under it, her mast still standing"""
    Rm=turn(4,-13,24); q=hull(M,Rm,(0,0,5.2),48,17,17,ramp('#33261e','#5e4636','#8c6c50','#bfa07c'),7,.34,((-.3,-.5,4.2),(.35,.35,4.4)),True,cell=.8)
    mast(M,q,2,30,4.0,('#5a5542','#99946f','#cbc39c','#efe7c6'),.72,4,7); W=WEED_[1]
    for _ in range(40): x=U_(-20,20); sd=1 if U_(0,1)<.5 else -1; leaf(M,q(x,sd*7.7*(1-(abs(x)/24)**2.6)**.7,8.6+4.6*(abs(x)/24)**2),V(.25,U_(-.3,.3),-1),V(1,.2,0),U_(2.5,6),.7,W,bend=.2,cell=.6)
    caskat(M,(9,-13,1.1),1.7,30); caskat(M,(14,-11,1.0),1.5,-40); caskat(M,(4,-15,1.0),1.5,70)
def ribs(M):
    """iron ribs of a ship the storm took apart"""
    IR=pt(ramp('#1c1a1a','#3a3430','#6a5444','#a07e5e'),.5,.28)
    tube(M,[(x,0,-1.6+4*(abs(x)/20)**3,.95) for x in np.linspace(-20,20,11)],IR,18,6,cell=.7)
    for i,x in enumerate(np.linspace(-17,17,10)):
        k=(1-(abs(x)/20)**2.6)**.6
        for sd in (1,-1):
            n=6 if (i*3+(sd>0))%4 else 3; tube(M,[(x+.3*j*(.2 if sd>0 else -.1),sd*8.5*k*math.sin(t*1.45),-1.5+4*(abs(x)/20)**3+13*(1-math.cos(t*1.5))) for j,t in enumerate(np.linspace(0,1,7)[:n+1])] and [(*V(x+.3*j*(.2 if sd>0 else -.1),sd*8.5*k*math.sin(t*1.45),-1.5+4*(abs(x)/20)**3+13*(1-math.cos(t*1.5))),.62-.05*j) for j,t in enumerate(np.linspace(0,1,7)[:n+1])],IR,10,5,cell=.7)
    for a,b,sd,z in ((-16,4,1,6),(-4,16,-1,6.5)): tube(M,[(x,sd*8.6*(1-(abs(x)/20)**2.6)**.6,z+2*(abs(x)/20)**2,.42) for x in np.linspace(a,b,6)],IR,10,5,cell=.7)
def bones(M):
    """a whale that came to rest: the sea has eaten it clean. Ribs a diver swims through"""
    P=pt(BONE_,.5,.22); tube(M,[(x,1.6*math.sin(x*.08),2.4+.6*math.sin(x*.2),1.7*(1-.65*max(0,-x)/30)) for x in np.linspace(-30,15,13)],P,22,6,cell=.9)
    for x in np.linspace(-28,14,13): block(M,(x,1.6*math.sin(x*.08),4.0),(1.6,1.1,3.0*(1-.5*max(0,-x)/30)),P,turn(0,-15),.1,cell=.9)
    for i,x in enumerate(np.linspace(-12,12,8)):
        h=17*math.sin(math.pi*(i+1.6)/10)
        for sd in (1,-1): tube(M,[(*V(x-.45*t*h*.5,sd*(10.5*math.sin(t*2.55)*h/17),2.4+h*t*1.02),1.05*(1.1-.65*t)) for t in np.linspace(0,1 if (i+sd)%5 else .5,8)],P,10,5,cell=.8)
    for sd in (1,-1): tube(M,[(16,sd*4.0,2.0,1.7),(23,sd*6.4,2.2,1.6),(32,sd*5.0,2.5,1.2),(39,sd*1.0,2.4,.8)],P,12,6,cell=.8)
    rock(M,(19.5,0,4.8),(6.2,5.2,4.4),P,.7); rock(M,(28,0,3.8),(7.5,2.4,1.9),P,.7); rock(M,(-8,7,0),(5,3,1.6),pt(ROCK,.5,.2),.8)
    for _ in range(14): x=U_(-20,14); leaf(M,(x,U_(-6,6),0),V(U_(-.3,.3),U_(-.3,.3),1),V(1,.3,0),U_(2.5,5.5),.5,WEED_[1],bend=.3,cell=.6)
def tubes(C,glow):
    """tube sponges of the dark: they keep a little light of their own"""
    def f(M):
        R=ramp(*C)
        for i in range(13):
            a=i*2.4; r=1.15*math.sqrt(i); h=U_(3.2,14)*(1-.045*i); b=V(r*math.cos(a),r*math.sin(a),-.4); d=V(math.cos(a)*.16*r/2+U_(-.14,.14),math.sin(a)*.16*r/2+U_(-.14,.14),1); w=U_(.45,1.1)
            tube(M,[(*b,w*.7),(*(b+d*h*.5),w),(*(b+d*h),w*1.15)],lambda p,x,n:(pal(np.clip(.15+.7*x[:,0]+.12*wob(p,.7),0,1),R),np.full(len(p),.10)+glow*ss(.72,1.,x[:,0])),9,7,cell=.5)
            rock(M,b+d*h,(w*.9,w*.9,.25),lambda p,x,n:(np.tile(hx(C[-1]),(len(p),1)),np.full(len(p),min(1,glow*1.3))),.4)
        rock(M,(0,0,-.4),(4.5,4,1.4),pt(ROCK,.5,.2),.7)
    return f
# the skin of the ground: shapes only, they take the colour of the ground they lie on (Ground.Tinted). -> triangles
def _tris(Q,close=False):
    a,b,c,d=Q[:-1,:-1],Q[:-1,1:],Q[1:,1:],Q[1:,:-1]; return np.concatenate([np.stack([a,b,c],2).reshape(-1,3,3),np.stack([a,c,d],2).reshape(-1,3,3)])
def drift_():
    r=np.random.default_rng(4); a=np.linspace(0,2*np.pi,13)[:-1]; w=1+r.uniform(-.14,.14,12); Q=[]
    for f,h in ((1,-.35),(.78,.45),(.5,1.45),(.22,2.1)): Q.append(np.stack([10*f*w*np.cos(a),10*f*w*np.sin(a),h+r.uniform(-.12,.12,12)*(f<1)],-1))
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
def skin(f):
    def g(M): T=f(); M.add(T,pt(ramp('#b8b8b8','#d4d4d4','#ececec','#ffffff'),.5,.1),soft=rounded(T) if f in (drift_,ripples_,mounds_) else None,cell=2)
    return g
def pebbles(M):
    for i in range(7): a=i*2.4; r=.95*math.sqrt(i); k=U_(.22,.62); bud(M,(r*math.cos(a),r*math.sin(a),k*.25),(k*1.3,k,k*.7),pt((ROCK,DARK,BONE_)[i%3],.55,.2),.6)
def shells(M):
    for i in range(6):
        a=i*2.4+.5; r=.95*math.sqrt(i); R=turn(U_(0,360),U_(-20,30)); s=U_(.35,.75); o=V(r*math.cos(a),r*math.sin(a),.12); t=np.linspace(-1.25,1.25,7); C=ramp(*((('#b98c74','#e0bba0','#f4dcc6','#fff6ea'),('#8c8478','#c4baa4','#e8e0cc','#fffaf0'))[i%2])); P=pt(C,.6,.2)
        Q=np.stack([np.stack([0*t-.5,0*t,0*t+.02],-1),np.stack([.3*np.cos(t)-.1,.5*np.sin(t),.28+.05*(np.arange(7)%2)],-1),np.stack([np.cos(t)*.75,np.sin(t)*.85,.05+.05*(np.arange(7)%2)],-1)])*s; M.add((_tris(Q)@R.T+o),P,cell=.6)
def tuft(M):
    for i in range(11): a=i*2.4; r=.45*math.sqrt(i); leaf(M,(r*math.cos(a),r*math.sin(a),-.15),V(U_(-.2,.6),U_(-.3,.3),1),V(1,.3,0),U_(1.3,2.9),.34,WEED_[i%3],bend=.35,cell=.8,shape=(.7,1.,.0))
def crab(M):
    C=ramp('#5a2c1c','#96502e','#c67c4c','#e8b184'); P=pt(C,.6,.2); rock(M,(0,0,1.0),(1.15,1.6,.55),P,.6)
    for sd in (1,-1):
        for i in range(4): x=-.75+.45*i; k=V(x*1.4,sd*2.3,1.5); tube4(M,[(x,sd*1.2,1.0,.16),(*k,.13),(x*1.9,sd*3.1,0,.05)],P,4,4)
        tube4(M,[(.9,sd*1.0,1.0,.2),(1.7,sd*1.7,1.1,.2),(2.2,sd*1.2,1.0,.24)],P,4,5); bud(M,(2.7,sd*.85,1.0),(.75,.38,.36),P,.6); tube4(M,[(.95,sd*.35,1.3,.08),(1.1,sd*.4,1.75,.07)],P,2,4); bud(M,(1.1,sd*.4,1.82),(.13,)*3,solid('#101010','#202020','#606060'),.6)
def flatfish(M):
    C=ramp('#5f5436','#857752','#aa9c70','#cdbf94'); P=pt(C,.5,.5); t=np.linspace(0,1,9); w=np.array([.05,.55,1.15,1.5,1.45,1.05,.45,.28,.75]); x=2.6-5.6*t; h=.34*np.sin(np.pi*np.clip(t*1.15,0,1)); Q=np.stack([np.stack([x,-w,0*x+.06],-1),np.stack([x,-w*.5,h+.06],-1),np.stack([x,0*x,h*1.2+.1],-1),np.stack([x,w*.5,h+.06],-1),np.stack([x,w,0*x+.06],-1)]); T=_tris(Q); M.add(np.concatenate([T,T[:,::-1]]),P,cell=.5)
    for y in (.25,-.3): bud(M,(1.75,y,.5),(.2,.17,.17),solid('#15130c','#2a2616','#e8dca0'),.5)
def clam(M):
    C=ramp('#6a5a52','#9c8874','#c9b79c','#efe3cb'); P=pt(C,.5,.25); a=np.linspace(0,np.pi,13); z=.34*(np.arange(13)%2)
    for up in (1,-1):
        R=turn(0,0,-26*up-8); q=lambda f,h:np.stack([1.9*f*np.cos(a),1.5*f*np.sin(a),0*a+h+z*f*.55],-1); Q=np.stack([q(.06,.95),q(.55,.85),q(.9,.5),q(1,.1)]); Q[...,2]*=up; T=_tris(Q); M.add(np.concatenate([T,T[:,::-1]])@R.T+V(0,-.7,.95),P,cell=.5)
    tube4(M,[(1.5*math.cos(t),.9*math.sin(t)-.5,1.0+.14*math.sin(t*9),.26) for t in np.linspace(.15,3,9)],lambda p,x,n:(pal(.3+.5*(.5+.5*np.sin(p[:,0]*6)),ramp('#1d5a5c','#3aa39a','#86e0d0','#d8fff4')),np.full(len(p),.25)),12,5)
KIT={'drift':(skin(drift_),10),'ripples':(skin(ripples_),11),'mounds':(skin(mounds_),7),'gravel':(skin(gravel_),8),'pebbles':(pebbles,3),'shells':(shells,2),'tuft':(tuft,2),'crab':(crab,3),'flatfish':(flatfish,3),'clam':(clam,3),'rocks_a':(rocks(5,4.2,ROCK),8),'rocks_b':(rocks(4,7.5,ROCK,.7),13),'rocks_dark':(rocks(5,5.5,DARK),10),'outcrop_a':(outcrop(ROCK,0),20),'outcrop_b':(outcrop(ramp('#5a5040','#8a7c5e','#b8a882','#e0d2aa'),2),20),
'pillars_tall':(pillars(38),19),'pillars_low':(pillars(5),18),'terrace':(terrace,19),'steps':(steps,11),'tree':(tree,12),'grass':(grass,6),'kelp':(kelps,8),'coral_warm':(corals(WARM,PALE),9),'coral_plum':(corals(PLUM,SEAG),9),'fan_warm':(fans(WARM),8),'fan_gold':(fans(GOLD),8),
'reef_tower':(reef,15),'reef_arch':(arch,30),'stars':(stars,6),'jars':(jars,8),'anchor':(anchor(IRON_),13),'anchor_bronze':(anchor(BRONZE),13),'traps':(traps,8),'net':(net,18),'lilies':(lilies,10),'wreck':(wreck,28),'ribs':(ribs,22),'bones':(bones,40),'tubes_amber':(tubes(('#3a2a1c','#8a5a2c','#e09a48','#ffe0a0'),.55),6),'tubes_sea':(tubes(('#16303a','#2c6a70','#62b8a8','#d4fff0'),.55),6)}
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
    r=(n-1)//c+1; bpy.context.scene.render.film_transparent=False; shoot(sys.argv[1],(67.5,-15*r-150,130),(67.5,-15*(r-1)-2,4),38,(1500,int(330*r)),8)
