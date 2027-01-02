"""Every piece of the Old War Wood: a function per piece, made three times (near, middle, far). Foot of each piece at 0,0,0, front toward +z."""
from kit import *
SH={};BIG=set();HUGE=set()
def piece(*names,big=False,huge=False):
    def w(f):
        for n in names:
            SH[n]=f
            if big:BIG.add(n)
            if huge:HUGE.add(n)
        return f
    return w
num=lambda n:int(n[-1])
# ---- arms -------------------------------------------------------------------------------------------------
def blade_(s,y0,y1,w=.20,t=.055,tip=True,v=(0,1)):      # a sword's blade, down from y0 to y1; near one with a fuller
    rows=[(y0,1),(y0+(y1-y0)*.8,.84),(y1,.06 if tip else .8)];sec=[(-1,0),(-.3,.8),(0,.45),(.3,.8),(1,0),(.3,-.8),(0,-.45),(-.3,-.8)] if s.L==0 else [(-1,0),(0,1),(1,0),(0,-1)]
    if s.L==2:sec=[(-1,0),(0,1),(1,0),(0,-1)];rows=[rows[0],rows[2]]
    m=len(sec)
    for (ya,ka),(yb,kb) in zip(rows,rows[1:]):
        for j in range(m):
            (a,b),(c,d)=sec[j],sec[(j+1)%m];q=[[a*w*ka,ya,b*t*ka],[c*w*ka,ya,d*t*ka],[c*w*kb,yb,d*t*kb],[a*w*kb,yb,b*t*kb]];n=unit(V3((b+d)*.25*np.sign(c-a or 1)*0+(a+c)*.35,0,(b+d)));e=lambda y:1-(v[0]+(v[1]-v[0])*(y-y0)/(y1-y0+1e-9));s.add(q,n,uv('s_iron',np.array([.05,.45,.45,.05])+.5*(j%2),np.array([e(ya),e(ya),e(yb),e(yb)])),[[0,1,2],[0,2,3]])
def hilt(s,y,bent=0):
    C=[[-.74,y-.05+bent,0],[-.4,y,0],[0,y+.05,0],[.4,y,0],[.74,y-.05,0]];pipe(s,C,[.065,.09,.115,.09,.065],'s_rust',(6,4,3),(.6,.3),tol=(0,.1,.2));pipe(s,[[0,y,0],[0,y+.5,0],[0,y+1.05,0]],[.095,.115,.085],'s_leather',(6,4,3),(.7,.3),tol=(0,.1,.2));turn(s.at(s.M[0],s.M[1]),[(0,y+1.0),(.13,y+1.06),(.17,y+1.17),(.11,y+1.3),(0,y+1.33)],'s_rust',(7,5,3),((0,2,4),(0,2,4)),vr=(.5,.3))
@piece('Sword1','Sword2','Sword3')
def sword(s):
    k=num(s.n)
    if k==1:blade_(s,2.2,-1.4,v=(1,.05));hilt(s,2.2)                 # driven in, point down
    if k==2:s.at(rot('x',.03),(0,0,0));blade_(s,1.55,-.9,w=.22,v=(.8,0));hilt(s,1.55,.16)  # sunk deeper, guard bent
    if k==3:                                              # lying, snapped; its point a little way off
        s.at(rot('y',.2)@rot('z',np.pi/2)@rot('y',1.45),(.9,.12,0));blade_(s,0,-1.9,tip=False,v=(.8,.4));hilt(s,0);s.at(rot('y',-.5)@rot('z',np.pi/2+.05)@rot('y',1.5),(-1.5,.09,.5));blade_(s,0,-1.5,w=.165,v=(.5,.1))
def head_(s,y):                                        # a leaf-shaped spear head
    turn(s,[(.105,y-.25),(.13,y-.05),(.09,y+.05)],'s_rust',(6,4,3),((0,2),(0,2)),vr=(.7,.4));sec=[(-1,0),(0,1),(1,0),(0,-1)];R_=[(y,.06,.05),(y+.38,.26,.07),(y+.75,.19,.05),(y+1.45,.01,.01)]
    if s.L:R_=[R_[0],R_[1],R_[3]]
    for (a,w,t),(b,w2,t2) in zip(R_,R_[1:]):
        for j in range(4):(i,k),(i2,k2)=sec[j],sec[(j+1)%4];s.add([[i*w,a,k*t],[i2*w,a,k2*t],[i2*w2,b,k2*t2],[i*w2,b,k*t2]],unit(V3((i+i2)*.3,.1,k+k2)),uv('s_iron',np.array([.3,.7,.7,.3]),1-np.array([a-y,a-y,b-y,b-y])*.5-.25),[[0,1,2],[0,2,3]])
@piece('Spear1','Spear2','SpearBroken1','SpearBroken2')
def spear(s):
    if s.n=='Spear1':pipe(s,[[0,-1,0],[.03,2.5,.02],[0,7,0]],[.105,.10,.085],'s_pole',(7,4,3),(.9,.1),tol=(0,.1,.2));head_(s,7)
    if s.n=='Spear2':pipe(s,[[0,-1,0],[.05,2,.03],[-.02,5.6,0]],[.11,.10,.09],'s_pole',(7,4,3),(.9,.1),tol=(0,.1,.2));head_(s,5.6);s.L<2 and [pipe(s,[[np.cos(t)*.13,5.1-.06*i,np.sin(t)*.13] for t in np.linspace(0,6.28,9)],.035,'s_cord',(4,3,3),(.4,.6),caps=False) for i in range(3 if s.L==0 else 0)]
    if s.n=='SpearBroken1':pipe(s,[[0,-1,0],[.02,1,0],[0,2.7,.02]],[.105,.10,.095],'s_pole',(7,4,3),(.9,.3),tol=(0,.1,.2));splint(s,[0,2.7,.02],[0,1,0],.10)
    if s.n=='SpearBroken2':s.at(rot('z',np.pi/2-.03)@rot('y',1.3),(1.9,.12,0));pipe(s,[[0,0,0],[.02,1.6,0],[0,3.1,0]],[.10,.10,.09],'s_pole',(7,4,3),(.6,.1),tol=(0,.1,.2));splint(s,[0,0,0],[0,-1,0],.10);head_(s,3.1)
@piece('SpearStack1')
def stack(s):                                          # three spears leaned together, as in a camp
    for i,(a,l) in enumerate(((.2,7.2),(2.35,6.8),(4.3,7.4))):
        d=unit(V3(-np.cos(a)*.30,1,-np.sin(a)*.30));k=unit(np.cross(d,[0,0,1]));s.at(np.stack([k,d,np.cross(k,d)],1),(np.cos(a)*1.75,-.1,np.sin(a)*1.75));pipe(s,[[0,-.3,0],[.02,3,0],[0,l,0]],[.105,.10,.085],'s_pole',(7,4,3),(.9,.1),tol=(0,.1,.2));head_(s,l)
    s.at(t=(0,5.75,0));[pipe(s,[[np.cos(t)*.24,.09*j,np.sin(t)*.24] for t in np.linspace(0,6.28,9)],.05,'s_cord',(4,3,3),(.4,.6),caps=False) for j in range((3,1,0)[s.L])];s.at()
def splint(s,p,d,r_,p_='wood'):                         # where wood has snapped: a few standing splinters, closed all round
    p,d=V3(*p),unit(V3(*d));g=np.random.default_rng(3);a=unit(np.cross(d,[.3,.1,1]));b=np.cross(d,a)
    for i in range((6,3,0)[s.L]):
        q=i*1.05+.3;o=a*np.cos(q)+b*np.sin(q);t=b*np.cos(q)-a*np.sin(q);c=p+o*r_*.55-d*.04;l=(.35+1.5*r_)*g.uniform(.35,1.);w=r_*.52;C=[c-t*w-o*w*.3,c+t*w-o*w*.3,c+o*w*.85];e=p+o*r_*.7+t*g.normal(0,.2)*r_+d*l
        for k in range(3):A_,B_=C[k],C[(k+1)%3];n=unit(np.cross(B_-A_,e-A_));n*=np.sign(n@((A_+B_)/2-sum(C)/3)) or 1;x=.02+.16*(i%6);s.add([A_,B_,e],n,uv(p_,np.array([x,x+.1,x+.05]),np.array([.5,.5,.5-min(.3,l/9)])),[[0,1,2]])
def fletch(s,a,d,l,dark=False):                         # an arrow: where it enters, its direction, its length
    a,d=V3(*a),unit(V3(*d));k=unit(np.cross(d,[.2,.3,1]));w=np.cross(d,k);pipe(s,[a-d*.25,a+d*l],.045 if s.L==0 else .055,'s_shaft',(5,3,3),(.9,.1),caps=s.L==0)
    for i in range((3,2,1)[s.L]):
        q=i*(2.094 if s.L==0 else 1.57)+.4;o=k*np.cos(q)+w*np.sin(q);n=np.cross(o,d);e=a+d*l;W=.24 if s.L==0 else .28;P=[e-d*.78,e-d*.66+o*W,e-d*.10+o*W*.9,e-d*.0]
        if s.L==2:P=[P[0]-o*W*.5,P[1],P[2],P[3]-o*W*.5]
        for g in(n,-n):s.add(np.array(P)+g*.006,g,uv('s_feather',np.array([.2,.8,.8,.2]),np.array([.9,.7,.2,.1])),[[0,1,2],[0,2,3]])
@piece('Arrow1','Arrow2','ArrowGroup1','ArrowGroup2')
def arrows(s):
    r=s.r
    if s.n=='Arrow1':fletch(s,[0,0,0],[-.28,1,.1],2.3)
    if s.n=='Arrow2':a=V3(.0,0,0);d=unit(V3(.35,1,-.1));pipe(s,[a-d*.25,a+d*1.15],.05,'s_shaft',(5,3,3),(.9,.4));splint(s,a+d*1.15,d,.05);s.at(t=(.75,.07,.3));fletch(s,[0,0,0],[.9,.0,.45],1.1)
    if s.n=='ArrowGroup1':[fletch(s,[r.normal(0,1.1),0,r.normal(0,1.1)],[-.35+r.normal(0,.10),1,.12+r.normal(0,.10)],r.uniform(1.8,2.4)) for _ in range(6)]
    if s.n=='ArrowGroup2':[fletch(s,[r.normal(0,2.2),0,r.normal(0,1.8)],[.5+r.normal(0,.12),1,r.normal(0,.12)],r.uniform(1.5,2.3)) for _ in range(9)]
@piece('ArrowInTrunk1')
def arrowt(s):fletch(s,[0,0,0],[.12,.22,1],2.2)                     # foot = the bark, pointing out to +z
@piece('Helmet1','Helmet2','Helmet3')
def helmet(s):
    k=num(s.n);s.at(*{1:(rot('z',.16),(0,.10,0)),2:(rot('y',.6)@rot('x',1.25),(0,.62,-.3)),3:(rot('y',2)@rot('z',-.35),(0,-.12,0))}[k]);pr=[(.94,-.12),(.92,-.06),(.71,.02),(.70,.35),(.61,.70),(.36,.97),(0,1.07)];k_=((0,2,3,4,6),(0,2,4,6));pr=pr if s.L==0 else [pr[i] for i in k_[s.L-1]]
    turn(s,pr,'s_rust',(18,10,6),vr=(.9,.25));turn(s,[(a*.94,b-.02) for a,b in pr],'s_dark',(18,10,6),vr=(.7,.2),inner=True) if k==2 or s.L==0 else None
    a=np.linspace(-.05,3.19,9);pipe(s,[[np.cos(t)*.72,.02+np.sin(t)*1.09,0] for t in a],.06,'s_iron',(5,3,3),(.9,.5),caps=False,tol=(0,.08,.3))
    if s.L==0:
        for t in np.arange(8)*.785+.39:s.at(*s.M);c=V3(np.cos(t)*.71,.13,np.sin(t)*.71);n=unit(V3(np.cos(t),0,np.sin(t)));u_=np.cross([0,1,0],n)*.05;v_=V3(0,.05,0);s.add([c+n*.05,c-u_-v_,c+u_-v_,c+u_+v_,c-u_+v_],[n]*5,uv('s_iron',.5,.5),[[0,1,2],[0,2,3],[0,3,4],[0,4,1]])
    if k==1 and s.L<2:                                    # a strip before the nose
        for g in(1,-1):s.add([[-.09,.12,.715],[.09,.12,.715],[.07,-.52,.76],[-.07,-.52,.76]],[0,0,g],uv('s_rust',np.array([.2,.8,.8,.2]),np.array([.3,.3,.8,.8])),[[0,1,2],[0,2,3]])
    if k==3:s.at();hump(s,(.75,-.02,.45),1.7,.32,1.3,3,n=(1,0,0))
# ---- shields: three signs, four states ----------------------------------------------------------------------------------------
SIGN=('Sun','Tree','Ochre')
def disc(s,sign,keep,rim=None,R_=1.5):            # a round shield of boards, face up; keep(r,a) says what is left of it
    n=(24,14,8)[s.L];rr=(0,.34,.62,.84,1) if s.L==0 else (0,.6,1) if s.L==1 else (0,1);H=lambda r_:.30*R_*(1-r_**1.7);A=np.arange(n+1)/n*6.28318;g=1/np.cos(np.pi/n)**.5;P=lambda r_,a,d=0:V3(np.cos(a)*r_*R_*g,H(r_)-d,np.sin(a)*r_*R_*g);N=lambda r_,a:unit(V3(np.cos(a)*r_*.45,1,np.sin(a)*r_*.45));E=lambda r_,a:uv('e_'+sign,.5+.475*r_*np.cos(a),.5+.475*r_*np.sin(a));W=lambda r_,a:uv('wood',.5+.33*r_*np.cos(a),.4+.25*r_*np.sin(a));ok={(i,j):keep((rr[i]+rr[i+1])/2,(A[j]+A[j+1])/2) for i in range(len(rr)-1) for j in range(n)};T=.10
    for (i,j),k in ok.items():
        if not k:continue
        c=[(rr[i],A[j]),(rr[i],A[j+1]),(rr[i+1],A[j+1]),(rr[i+1],A[j])];F=[[0,2,3]]+([[0,1,2]] if i else []);s.add([P(*q) for q in c],[N(*q) for q in c],np.array([E(*q) for q in c]),F);s.L<2 and s.add([P(*q,T) for q in c],[-N(*q) for q in c],np.array([W(*q) for q in c]),F)
        if s.L<2:
            m=sum(P(*q) for q in c)/4
            for nb,(a,b) in((((i,(j+1)%n)),(1,2)),((i,(j-1)%n),(0,3)),((i+1,j),(2,3)),((i-1,j),(0,1))):
                if nb in ok and not ok[nb] and not(i==0 and nb==(i-1,j)):p,q=P(*c[a]),P(*c[b]);nn=unit(np.cross(q-p,[0,1,0]));nn*=np.sign(nn@((p+q)/2-m)) or 1;s.add([p,q,q-[0,T,0],p-[0,T,0]],nn,uv('wood',np.array([.1,.5,.5,.1]),np.array([.1,.1,.06,.06])),[[0,1,2],[0,2,3]])
    run=[];rim=rim or keep
    for j in range(n+1):                                   # iron rim wherever the edge still stands
        k=j<n and rim(.97,(A[j]+A[j+1])/2)
        if k:run=run or [P(1,A[j])];run.append(P(1,A[j+1]))
        if (not k or j==n-1) and len(run)>1:pipe(s,[q+[0,-.03,0] for q in run],.085,'s_rust',(6,4,3),(.75,.35),caps=True,tol=(0,0,0));run=[]
        elif not k:run=[]
    if keep(.1,0) or keep(.1,3):turn(s,[(.40,H(.25)-.02),(.38,H(.25)+.03),(.29,H(.2)+.06),(.25,H(.15)+.15),(.14,H(0)+.22),(0,H(0)+.24)],'s_rust',(12,7,5),((0,2,3,5),(0,3,5)),vr=(.9,.15))
@piece(*[f'Shield{g}{k}' for g in SIGN for k in(1,2,3,4)])
def shield(s):
    k=num(s.n);g=s.n[6:-1];o=dict(Sun=.4,Tree=2.3,Ochre=4.1)[g];d=lambda a,b:abs((a-b+np.pi)%6.28318-np.pi)
    if k==1:s.at(t=(0,.13,0));disc(s,g,lambda r,a:True)
    if k==2:s.at(rot('z',.05),(0,.14,0));disc(s,g,lambda r,a:not(d(a,o)<.55 and r>.66) and not(d(a,o)<.2 and r>.4) and not(d(a,o+2.6)<.2 and r>.8),lambda r,a:d(a,o)>.75)
    if k==3:                                                  # split in two along its boards
        q=lambda r,a,e:np.cos(a-o)*r+.10*np.sin(r*9+e)
        s.at(rot('x',.06),(0,.12,0));disc(s,g,lambda r,a:q(r,a,1)>-.16);s.at(rot('y',.35)@rot('z',-.08),(-.55*np.cos(o)-.1,.10,-.55*np.sin(o)+.3));disc(s,g,lambda r,a:q(r,a,1)<=-.30 and not (r>.8 and d(a,o+2.4)<.3))
    if k==4:                                                  # sunk in and grown over
        s.at(rot('z',.17)@rot('x',.10),(0,-.10,0));disc(s,g,lambda r,a:not(d(a,o)<.4 and r>.55),lambda r,a:d(a,o+.2)>1.2);s.at();hump(s,(-.75*np.cos(o),.10,-.75*np.sin(o)),1.7,.42,1.3,5);hump(s,(.55*np.cos(o+1.9),.15,.55*np.sin(o+1.9)),1.0,.38,.8,6,n=(1,0,0))
# ---- banners: three signs; standing and lying in several states, caught in branches ----------------------------------------------------
NC=((12,10),(6,5),(3,3))
@piece(*[f'BannerStanding{g}{k}' for g in SIGN for k in(1,2,3,4)],big=True)
def standing(s):
    k=num(s.n);g=s.n[14:-1];ph=dict(Sun=.5,Tree=2.2,Ochre=4.)[g]+k;h,w=((17,4.3),(16,4.3),(14.5,4.3),(8.5,3.9))[k-1];le=((.02,.02),(.09,.03),(-.13,-.05),(.20,-.08))[k-1];b=V3(le[0]*h,h,le[1]*h);P=lambda t:b*t+V3(.10*np.sin(t*5+ph),0,.06*np.sin(t*4))*(0<t<1);pipe(s,[V3(0,0,0)-b*1.2/h]+[P(t) for t in(0,.35,.7,1)],[.25,.24,.21,.18,.16],'s_pole',(8,5,3),(.95,.1),tol=(0,.05,.3));nu,nv=NC[s.L];c=P(.94);d=V3(1,0,0);o=V3(0,0,1)
    s.box(b/2,(.5,h,.5),np.stack([unit(np.cross(b,o)),unit(b),unit(np.cross(unit(np.cross(b,o)),unit(b)))],1))
    if k<3:turn(s.at(t=b-V3(0,.1,0)),[(.16,0),(.30,.12),(.28,.34),(.1,.62),(0,.95)],'s_rust',(7,5,3),((0,1,4),(1,4)),vr=(.6,.2));s.at()
    else:splint(s,b,b,.17)
    pic=f'c_{g}{1 if k==1 else 2}';vm=1 if k==1 else .70;L_=w*1.95
    def free(f):                                              # the cloth lies before the pole, never through it
        def g_(u,v):
            p=f(u,v);t=p[1]/h;a=P(min(max(t,0),.999));d_=abs(p[0]-a[0]);p[2]=max(p[2],a[2]+.30-.32*max(0,d_-(.45,.8,1.3)[s.L]));return p
        return g_
    if k<=2:
        t=(.03,-.11)[k-1];q0,q1=c-d*w*.56-V3(0,w*t,0),c+d*w*.56+V3(0,w*t,0);pipe(s,[q0,q1],.11,'s_pole',(6,4,3),(.5,.2));f=lambda u,v:q0*(1-u)+q1*u+(q0-q1)*.05*(1-2*u)-V3(0,L_*v,0)+o*(.14+(.16+.45*v)*np.sin(u*6.5+ph+v*2.2)+.8*v*v*np.sin(ph))+d*.25*v*np.sin(v*5+ph);sheet(s,free(f),nu,nv,pic,v=(0,vm))
        s.L==0 and [pipe(s,[q0+(q1-q0)*u+V3(0,.13*np.cos(t),0)+o*.13*np.sin(t) for t in np.linspace(0,6.28,7)],.035,'s_cord',(4,3,3),(.4,.6),caps=False) for u in(.06,.3,.55,.78,.94)]
    if k==3:                                                  # the bar has snapped, the cloth hangs from one side
        q0=c-d*w*.55+V3(0,.25,0);pipe(s,[q0,c+d*.25-V3(0,.1,0)],.11,'s_pole',(6,4,3),(.5,.2));splint(s,c+d*.25-V3(0,.1,0),d,.1);e=c+d*.1;f2=lambda u,v:q0*(1-min(u/.55,1))+e*min(u/.55,1)+(d*.32-V3(0,1.9,0))*max(0,u-.55)*2.2*1-V3(0,L_*v*(1-.1*u),0)+o*((.18+.5*v)*np.sin(u*8+ph+v*2.5)+.10)+d*.3*v*np.sin(v*4+ph);sheet(s,free(f2),nu,nv,pic,v=(0,vm))
    if k==4:                                                  # a stump with a rag round it
        f=lambda u,v:b*.93+d*((u-.1)*2.6-.5)*(1-.25*v)-V3(0,(u*1.1+v)*4.6,0)+o*(.3+.25*np.sin(u*6+v*4+ph));sheet(s,free(f),(6,4,2)[s.L],(7,4,2)[s.L],pic,(.02,.62),(0,vm));hump(s,(.3,0,.2),2.2,.5,1.8,8,n=(1,0,0))
@piece(*[f'BannerCaught{g}{k}' for g in SIGN for k in(1,2)],big=True)
def caught(s):                                                # its upper corner at 0,0,0; hangs from a branch
    k=num(s.n);g=s.n[12:-1];ph=dict(Sun=1.,Tree=3.,Ochre=5.)[g]+k*.7;w=4.6;L_=8.6;nu,nv=NC[s.L];b=V3(w*.92,-w*(.5,.95)[k-1],0);o=V3(0,0,1);f=lambda u,v:b*u-V3(0,.85*w*u*(1-u)+L_*v*(1-.2*u),0)+o*((.22+.7*v)*np.sin(u*7+ph+v*2.5))+V3(.5*v*np.sin(v*4+ph),0,0);sheet(s,f,nu,nv,f'c_{g}{k}',v=(0,(1,.70)[k-1]))
    for q,l in((V3(0,0,0),3.5),(b,5.)):pipe(s,[q-V3(0,.15,0),q+V3(.1,l*.5,.12),q+V3(-.05,l,0)],.055,'s_cord',(4,3,3),(.7,.3),tol=(0,.2,.5))
@piece(*[f'BannerFallen{g}{k}' for g in SIGN for k in(1,2,3)],big=True)
def fallen(s):                                                # lies on the ground, a hand's breadth of folds
    k=num(s.n);g=s.n[12:-1];ph=dict(Sun=.2,Tree=1.9,Ochre=3.7)[g]+k;w=4.5;L_=8.6;nu,nv=((12,16),(6,7),(3,4))[s.L];vm=(1,.70,.70)[k-1]
    def f(u,v):
        cr=(0,.35,.8)[k-1];e=min(1,8*min(u,1-u)+.25)*min(1,6*v+.3);y=.05+e*((.17+.1*cr)*abs(np.sin(u*6+v*5+ph))**1.3+(.20+.25*cr)*abs(np.sin(v*8+ph+u*2.5))**1.4)
        return V3((u-.5)*w*(1-.07*cr+.06*np.sin(v*6+ph))+.5*cr*np.sin(v*5+ph),y,v*L_*(1-.18*cr)+.3*np.sin(u*5+ph))
    sheet(s,f,nu,nv,f'c_{g}{1 if k==1 else 2}',v=(0,vm),both=False);a,b=V3(-w*.78,.17,-.2),V3(w*.95,.22,-.05)
    if k<3:pipe(s,[a,(a+b)/2+[0,.04,.05],b],[.17,.16,.14],'s_pole',(8,4,3),(.8,.2),tol=(0,.1,.2))
    if k==2:pipe(s,[[.3,.16,-.6],[.5,.18,-5],[.45,.16,-8]],[.16,.18,.22],'s_pole',(8,4,3),(.8,.2),tol=(0,.1,.2));splint(s,[.3,.16,-.6],[0,0,1],.16)
    if k==3:hump(s,(-1.1,.05,1.5),2.6,.55,2.,4);hump(s,(1.3,.05,3.9),1.9,.5,2.4,9,n=(1,0,0));pipe(s,[[-1.9,.05,-.1],[.2,.2,-.05]],[.15,.15],'s_pole',(8,4,3),(.8,.2));splint(s,[.2,.2,-.05],[1,0,0],.15)
# ---- wheels, wagon, stone-thrower ------------------------------------------------------------------------------------------
def wheel(s,R_=2.2,gone=(),arc=(0,1)):                       # axle along z, middle at 0,0,0
    n=(20,12,8)[s.L];A=np.linspace(arc[0],arc[1],int(round(n*(arc[1]-arc[0])))+1)*6.28318;ro,ri,t=R_*1.02,R_*.86,.17;full=arc==(0,1)
    for i,(a,b) in enumerate(zip(A,A[1:])):
        e=.012 if s.L==0 and i%2 else 0;c=lambda q,r_,z:[np.cos(q)*r_,np.sin(q)*r_,z];m=(a+b)/2;out=V3(np.cos(m),np.sin(m),0);g=np.array([.2,.8,.8,.2]);W=np.array([.35+.25*(i//2%2)]*2+[.5+.25*(i//2%2)]*2)
        for q,N in(([c(a,ro,-t),c(b,ro,-t),c(b,ro,t),c(a,ro,t)],out),([c(a,ri,-t),c(b,ri,-t),c(b,ri,t),c(a,ri,t)],-out),([c(a,ro,t),c(b,ro,t),c(b,ri,t),c(a,ri,t)],V3(0,0,1)),([c(a,ro,-t),c(b,ro,-t),c(b,ri,-t),c(a,ri,-t)],V3(0,0,-1))):
            if s.L==2 and N is not None and abs(N@out+1)<1e-6:continue
            s.add(q,N,uv('s_felloe',g,W),[[0,1,2],[0,2,3]])
    for i in range(10):
        q=(i+.5)*.62832
        if i in gone or not(arc[0]<=q/6.28318<=arc[1]) or (s.L==2 and i%2):continue
        pipe(s,[[np.cos(q)*.3,np.sin(q)*.3,0],[np.cos(q)*ri,np.sin(q)*ri,0]],[.17,.12],'s_felloe',(5,4,3),(.7,.2),caps=False)
    for i in gone:
        q=(i+.5)*.62832
        if arc[0]<=q/6.28318<=arc[1] and s.L==0:d=V3(np.cos(q),np.sin(q),0);pipe(s,[d*.3,d*R_*.42],[.17,.13],'s_felloe',(5,4,3),(.7,.2));splint(s,d*R_*.42,d,.11)
    M=s.M;s.at(M[0]@rot('x',np.pi/2),M[1]);turn(s,[(0,-.62),(.26,-.62),(.30,-.5),(.50,-.28),(.50,.28),(.30,.5),(.26,.62),(0,.62)],'s_felloe',(10,7,5),((0,2,3,4,5,7),(0,3,4,7)),vr=(.9,.1));s.at(*M)
@piece('Wheel1','Wheel2','Wheel3')
def wheels(s):
    k=num(s.n)
    if k==1:s.at(rot('x',-.16),(0,2.15,0));wheel(s);s.box((0,0,0),(4.2,4.2,.5))          # leaning, whole
    if k==2:s.at(rot('x',np.pi/2-.07),(0,.35,0));wheel(s,gone=(1,2,6))                     # lying
    if k==3:s.at(rot('z',.5)@rot('x',-.1),(0,.15,0));wheel(s,gone=(1,),arc=(.02,.5));s.at();hump(s,(.9,0,.1),2.1,.5,1.5,7,n=(1,0,0))
@piece('Wagon1','Wagon2','Wagon3','Wagon4',big=True)
def wagon(s):
    k=num(s.n);r=s.r;W='wood';P=r.random(40)
    def bed(x0,x1,sides=(1,1),miss=.15,snap=(0,0),axles=(3.1,),posts=(-4.8,0,4.3)):
        for i,c in enumerate(np.linspace(-2.25,2.25,6)):beam(s,(x0+P[i]*.35,0,c),(x1-P[i+6]*(1.7 if snap[1] else .4),0,c),.82,W,.26,snap if s.L==0 else (0,0))
        for a in(x0+.9,(x0+x1)/2,x1-1.1):beam(s,(a,-.32,-2.5),(a,-.32,2.5),.5,W,.4)
        for g,on in zip((-2.72,2.72),sides):
            if not on:continue
            for j,y in enumerate((.45,1.12,1.79)):
                if P[12+j+(3 if g>0 else 0)]>miss:beam(s,(x0,y,g),(x1-P[18+j]*(2.4 if miss else .2),y,g),.58,W,.17,(0,1 if miss else 0) if s.L==0 else (0,0))
            for a in posts:x0-.1<=a<=x1+.1 and beam(s,(a,-.45,g*.955),(a,2.25,g*.955),.34,W)
        for a in axles:beam(s,(a,-.72,-3.3),(a,-.72,3.3),.42,W)
    if k==1:                                                 # as in the picture's drawing, whole but for its team: it rests on its shaft
        s.at(rot('z',.13),(0,2.75,0));bed(-5,5,(1,1),0,axles=(1.6,));beam(s,(-4.9,.4,-2.3),(-4.9,.4,2.3),.2,W,.9);[beam(s,(5,-.3,g*1.1),(10.2,-.75,g*.8),.3,W) for g in(1,-1)] if False else [beam(s,(-4.9,-.25,g*1.2),(-10.4,-1.15,g*.9),.34,W) for g in(1,-1)]
        for g in(1,-1):s.at(rot('z',.13*0),(1.68,2.22,g*3.2));wheel(s)
        s.at(rot('z',.13),(0,2.75,0));s.box((0,.9,0),(10,2.4,5.6));s.at()
    if k==2:                                                 # one wheel gone, down on that corner
        M=rot('y',.0)@rot('x',.24)@rot('z',.10);s.at(M,(0,2.0,0));bed(-5,5,(1,1),.22,axles=(1.6,));s.at(M@rot('z',.3),tuple(M@V3(1.6,-.72,-3.25)+[0,2.0,0]));wheel(s,gone=(4,));s.at(rot('y',.5)@rot('x',np.pi/2-.05),(2.6,.35,5.2));wheel(s,gone=(7,8));s.at(M,(0,2.0,0));s.box((0,.8,0),(10,2.2,5.6));s.at()
    if k==3:                                                 # broken in the middle
        s.at(rot('z',.30),(-2.7,1.15,0));bed(-3,2.4,(1,1),.3,(0,1),axles=(-1.6,));s.box((-.2,.5,0),(5.4,1.7,5.6));s.at(rot('y',.14)@rot('z',-.24),(2.9,1.05,.2));bed(-2.2,2.9,(0,1),.3,(1,0),axles=(1.5,));s.box((.3,.3,0),(5,1.3,5.4));s.at(rot('y',-.4)@rot('x',-.28),(-4.1,2.05,3.75));wheel(s,gone=(1,2));s.at(rot('y',.2)@rot('x',np.pi/2-.10),(5.6,.5,-3.8));wheel(s,gone=(5,));s.at();hump(s,(0,0,-.6),3.4,.9,3.6,3)
    if k==4:                                                 # what the wood has left of it
        s.at(rot('y',.1)@rot('z',.05),(0,.28,0));bed(-4.2,2.6,(0,0),0,(0,1),axles=())
        for a,h,t in((-3.9,1.9,.1),(-.4,2.5,-.18),(2.2,1.2,.3)):beam(s,(a,-.2,2.6),(a+t,h,2.7+t),.34,W,snap=(0,1) if s.L==0 else (0,0))
        beam(s,(-4.1,.9,2.72),(-.3,1.15,2.72),.55,W,.17,(0,1) if s.L==0 else (0,0));s.at(rot('y',.3)@rot('z',.4)@rot('x',-.12),(4.1,.1,-1.2));wheel(s,gone=(2,),arc=(.0,.55));s.at();hump(s,(-1.6,.15,-.9),3.8,.8,2.8,11);hump(s,(1.7,.1,1.1),2.6,.7,2.4,12);s.box((-.8,.25,0),(7,.6,5.2))
def rope(s,a,b,sag,r_=.09):a,b=V3(*a),V3(*b);pipe(s,[a*(1-t)+b*t-V3(0,sag*4*t*(1-t),0) for t in np.linspace(0,1,9)],r_,'s_cord',(5,3,3),(.7,.3),tol=(0,.15,.5))
@piece('StoneThrower1','StoneThrower2',big=True)
def thrower(s):
    k=num(s.n);Z_=s.L==0
    if k==1:
        for c in(-3.4,3.4):
            beam(s,(-9.4,1.0,c),(9,1.9,c),1.15,h=1.0);beam(s,(-5.2,1.3,c),(-.4,12.9,c*.72),.95);beam(s,(4.7,1.9,c),(-.2,12.9,c*.72),.95);beam(s,(-2.95,6.2,c*.86),(2.15,6.4,c*.86),.65);s.box((-.2,1.45,c),(18.4,1.2,1.3),rot('z',.049));s.box((-2.8,7.1,c*.86),(1.,12.6,1.),rot('z',-.392));s.box((2.25,7.4,c*.86),(1.,12.1,1.),rot('z',.418))
        beam(s,(-9,1.1,-4),(-9,1.1,4),1.05);beam(s,(8,1.95,-4),(8,1.95,4),1.05);beam(s,(-.3,12.6,-3.9),(-.3,12.6,3.9),.85);beam(s,(-1,1.55,-3.4),(-1,1.55,3.4),.8)
        beam(s,(-6.6,4.0,.8),(6,21,-1.2),1.0,snap=(0,1) if Z_ else (0,0));beam(s,(5.6,20.6,-1.1),(9.1,19.7,-2.2),.6,snap=(0,1) if Z_ else (0,0))  # the arm, its tip broken over
        s.at(rot('z',.9),(-6.9,3.5,.85));beam(s,(-1.1,-.9,0),(1.1,-.9,0),2.,h=1.7);s.at()                                              # its weight, a box of boards
        for p,g in(((-7,2.3,-5),(2,3)),((6.5,2.6,-5.),())):s.at(t=p);wheel(s,2.6,g)
        s.at(rot('y',.6)@rot('x',-.9),(-10.5,1.6,6.2));wheel(s,2.6,(5,));s.at();s.box((-7,2.3,-5),(5,5,.6));s.box((6.5,2.6,-5),(5,5,.6))
        rope(s,(-.4,12.7,-2.2),(-8.9,1.7,-2.8),1.2);rope(s,(8.9,19.7,-2.2),(8.3,12.5,-2.4),.0,.07);rope(s,(-.2,12.9,2.5),(7.9,2.3,3.2),1.6)
    if k==2:                                                 # the wreck: one frame down, one leaning
        beam(s,(-9,.7,-2.6),(8.5,1.0,-3.2),1.15,h=1.);s.at(rot('x',-.16),(0,0,-3));beam(s,(-5,1.2,0),(-.4,11.6,0),.95);beam(s,(4.6,1.3,0),(.9,8.4,0),.95,snap=(0,1) if Z_ else (0,0));beam(s,(-2.9,6,0),(1.9,6.1,0),.65);s.box((-2.7,6.4,0),(1,11.6,1),rot('z',-.415));s.at();s.box((0,.85,-2.9),(17.6,1.2,1.3))
        s.at(rot('y',-.25),(1,0,3.4));beam(s,(-8.5,.45,0),(7.5,.55,.4),1.15,h=1.);beam(s,(-5,.5,.9),(4.2,.9,6.8),.95);beam(s,(5.2,.5,.9),(2.6,.55,8.2),.95,snap=(0,1) if Z_ else (0,0));beam(s,(-6.5,.9,5.2),(9,1.5,2.6),1.,snap=(0,1) if Z_ else (0,0));s.box((-.5,.45,.2),(16,.9,1.2));s.at();s.at(rot('y',.4)@rot('x',np.pi/2-.1),(8.6,.5,1.6));wheel(s,2.6,(0,1,2));s.at(rot('y',-.5)@rot('x',-.24),(-7.4,2.3,.2));wheel(s,2.6,(7,));s.at();hump(s,(-2.2,0,1.2),4.5,1.1,3.6,5);hump(s,(4.2,0,-2.4),3.6,1.3,2.8,6)
@piece('ThrowerRoots1',big=True)
def troots(s):                                               # holds StoneThrower1, same foot
    rootline(s,[(9.5,-.8,-7.6),(6.2,2.7,-4.5),(1.,3.7,-4.5),(-3.4,7.4,-3.5),(-6.4,3.0,-4.6),(-9.6,-.6,-7.4)],.75,.3,18,1);rootline(s,[(10.6,-.8,1.2),(8.1,2.9,1.2),(4.4,5.2,2.9),(.3,13.3,2.9),(-3.9,5.3,3.7),(-7.4,-.7,5.4)],.7,.25,18,2);rootline(s,[(3,-.8,-7.4),(3.2,3.6,-4.5),(1.5,7.6,-3.5),(3.4,14.2,-.9),(5.,19.3,-1.4)],.6,.18,15,3)
# ---- cut stone: lanterns, stacked stones ----------------------------------------------------------------------------------------
LA=[(1.5,-.5),(1.5,.5),(1.1,.8),(.55,1.0),(.48,3.0),(.6,3.2),(1.25,3.6),(1.25,3.95),(0,3.95)];LC=[(0,4.93),(.9,4.95),(1.78,5.03),(1.92,5.35),(.92,5.92),(.36,6.2),(.40,6.5),(.05,7.05)]
def lan_base(s,top=True):turn(s,LA,'stone',(6,6,5),((0,1,3,4,6,7,8),(0,1,3,4,7,8)),flat=True,ph=.5,moss=.75);top and [pipe(s,[[np.cos(a)*.84,3.9,np.sin(a)*.84],[np.cos(a)*.84,5,np.sin(a)*.84]],.17,'stone',(4,4,3),(.5,.4),.12,caps=False) for a in np.arange(6)[::(1,1,2)[s.L]]*1.0472+.5]
def lan_cap(s,moss=.55):turn(s,LC,'stone',(6,6,5),((0,2,3,4,5,7),(0,3,4,7)),flat=True,ph=.5,moss=moss)
@piece('StoneLantern1','StoneLantern2','StoneLantern3')
def lantern(s):
    k=num(s.n)
    if k==1:lan_base(s);lan_cap(s);s.box((0,3.4,0),(2,7,2))
    if k==2:s.at(rot('z',.20)@rot('x',-.06),(0,-.1,0));lan_base(s);s.at(rot('z',.20)@rot('x',.10),(.25,-.25,0));lan_cap(s);s.at();hump(s,(.9,0,.5),2.4,.7,2.,3,n=(1,0,0));s.at(rot('z',.2));s.box((0,3.4,0),(2,6.8,2));s.at()
    if k==3:lan_base(s,False);s.at(rot('y',.4)@rot('z',2.75)@rot('x',.2),(2.6,6.0*.0+5.35*.0+.95+4.95*.92,.9));lan_cap(s,None);s.at();stone(s,(-1.6,.15,1.1),(1.3,.8,.9),rot('y',.6),3);hump(s,(-.6,.2,.9),2.,.6,1.6,4,n=(1,0,0));s.box((0,2,0),(2.1,4,2.1))
MO=[(1.9,-.5),(1.9,.8),(1.4,.9),(1.5,1.3),(1.75,2.2),(1.3,3.3),(.5,3.8),(1.35,4.0),(1.3,4.3),(.45,4.5),(1.05,4.75),(1.0,5.0),(.35,5.2),(.75,5.45),(.7,5.7),(.25,5.9),(.35,6.4),(.02,7.2)]
@piece('StackedStone1','StackedStone2')
def stacked(s):
    k=num(s.n)
    if k==1:turn(s,MO,'stone',(14,9,6),((0,1,2,4,5,6,7,9,10,12,13,15,17),(0,1,3,4,5,6,7,9,14,17)),moss=.8);s.box((0,1.9,0),(3.2,3.8,3.2));s.box((0,5.4,0),(1.8,3.4,1.8))
    if k==2:turn(s,MO[:7]+[(.0,3.82)],'stone',(14,9,6),((0,1,2,4,5,7),(0,1,4,7)),moss=.8);s.at(rot('y',.7)@rot('z',1.75),(2.2,.95,1.2));turn(s,[(0,-.05)]+[(a,b-3.8) for a,b in MO[6:]],'stone',(12,8,5),((0,2,4,5,7,8,10,12),(0,2,5,12)),moss=.8);s.at();hump(s,(-1.2,.2,.9),2.1,.7,1.8,5,n=(1,0,0));s.box((0,1.9,0),(3.3,3.8,3.3))
# ---- ramparts -----------------------------------------------------------------------------------------------------------------
def rampart(s,l,h,ragged,phase,seed,d=2.5,base=-.8,steps=None,mossy=.5):   # field stone, broken down along its top
    r=np.random.default_rng(seed);top=lambda t:h*(1-ragged*abs(np.sin(t*.31+phase)))*(1 if steps is None else np.interp(t/l+.5,*steps))
    if s.L<2:
        y=base;big=(1,1.9)[s.L];tops=[]
        while y<h:
            a=r.uniform(.6,1.15)*big;t=-l/2+r.uniform(-.2,.5)
            while t<l/2-.6:
                w=min(r.uniform(1.4,3.9)*(1,1.5)[s.L],l/2-t+.3);m=t+w/2;e=r.integers(1<<30);dx=r.normal(0,.13)
                if y+a*.45<min(top(m-w*.36),top(m+w*.36)):last=y+a*1.5>=min(top(m),top(m-w*.8),top(m+w*.8));stone(s,(m,y+a/2,dx),(w*1.0,a*1.05,d*r.uniform(.9,1.08)),rot('y',r.normal(0,.025)),e,'fb'+('u' if last else '')+('lr' if last or m-w/2<-l/2+1 or m+w/2>l/2-1 else ''),.9 if s.L==0 else .5,mossy if last else .12);last and tops.append((m,y+a,dx))
                t+=w
            y+=a
        xs=np.linspace(-l/2+.5,l/2-.5,int(l/2.5)+1)
        for a,b in zip(xs,xs[1:]):q=min(top(a),top((a+b)/2),top(b))-.9;q>base+.4 and [face(s,[(a,base,g*d*.28),(b,base,g*d*.28),(b,q,g*d*.28),(a,q,g*d*.28)],'stone',30,V3(0,0,g)) for g in(1,-1)]
        for i,(x,y,z) in enumerate(tops):i%2==0 and hump(s,(x,y-.12,z),2.1,.38,1.8,i,n=(0,0,0))
    else:
        xs=np.linspace(-l/2,l/2,max(3,int(l/4)+1))
        for a,b in zip(xs,xs[1:]):
            q=max(.5,top((a+b)/2));H=q-base;y=base
            for j in range(max(1,round(H/4))):y1=base+H*(j+1)/max(1,round(H/4));[face(s,[(a,y,g*d*.47),(b,y,g*d*.47),(b,y1,g*d*.47),(a,y1,g*d*.47)],'stone',60,V3(0,0,g)) for g in(1,-1)];y=y1
            face(s,[(a,q,d*.47),(b,q,d*.47),(b,q,-d*.47),(a,q,-d*.47)],'moss',51,V3(0,1,0));[face(s,[(x,base,d*.47),(x,base,-d*.47),(x,q,-d*.47),(x,q,d*.47)],'stone',51,V3(g,0,0)) for x,g in((a,-1),(b,1))]
    xs=np.linspace(-l/2,l/2,int(l/4.4)+1)
    for a,b in zip(xs,xs[1:]):q=(top(a)+2*top((a+b)/2)+top(b))/4;s.box(((a+b)/2,q/2-.4,0),(b-a,q+.8,d))
def rubble(s,L):                                              # (x,z,width,height,seed)
    for i,(x,z,w,h,e) in enumerate(L):
        if s.L==2 and w<1.9:continue
        stone(s,(x,h*.28,z),(w,h,w*.8),rot('y',e*1.7)@rot('z',.1*np.sin(e)),e,'lrufb',1.,.45)
@piece('Rampart1','Rampart2','Rampart3','Rampart4',big=True)
def ramparts(s):
    k=num(s.n);r=s.r
    if k==1:rampart(s,22,11,.58,.9,11);rubble(s,[(r.uniform(-11,11),g*r.uniform(1.8,4.6),r.uniform(1.,2.7),r.uniform(.8,1.7),i+5) for i,g in enumerate([1,-1]*7)])
    if k==2:rampart(s,15,6.5,.45,2.1,23,steps=([0,.25,.6,1],[1,1,.75,.25]));rubble(s,[(r.uniform(-4,9),g*r.uniform(1.6,4),r.uniform(.9,2.5),r.uniform(.7,1.5),i+25) for i,g in enumerate([1,-1]*5)])
    if k==3:rampart(s,14,2.7,.5,.4,31,d=2.9,mossy=.9);hump(s,(-3,.1,1.3),5,1.2,2.6,5);hump(s,(4,.0,-1.3),4.6,1.,2.4,6);rubble(s,[(5.9,1.9,1.5,.9,41),(-6,-2.,1.9,1.,42)])
    if k==4:                                                  # at the wood's edge only a mossy line is left
        hump(s,(-3.6,-.1,0),8,1.15,3.4,7,n=(2,1,0));hump(s,(3.1,-.1,.3),7.5,.9,3.,8,n=(2,1,0));[stone(s,(x,.45,z),(w,1.3,1.9),rot('y',a),e,'lrufb',1,.8) for x,z,w,a,e in((-4.6,.2,2.6,.1,51),(-1.9,-.2,2.2,-.1,52),(.9,.3,2.9,.15,53),(4.9,.1,2.,-.2,54))];s.box((-.3,.3,.1),(14,1.,2.6))
# ---- gate ------------------------------------------------------------------------------------------------------------------------
def post(s,a,b,r0,r1,p='red',foot=True,snap=False):
    a,b=V3(*a),V3(*b);pipe(s,[a,(a+b)/2,b],[r0,(r0+r1)/2,r1],p,(12,7,5),(1,0),1,tol=(0,.1,.3));snap and splint(s,b,b-a,r1)
    if foot:M=s.M;s.at(M[0],M[0]@V3(a[0],0,a[2])+M[1]);turn(s,[(r0*1.62,-1),(r0*1.58,.55),(r0*1.3,1.05),(r0*.9,1.1)],'stone',(12,7,5),((0,1,3),(0,1,3)),moss=.9);s.at(*M)
@piece('Gate1',huge=True)
def gate(s):
    post(s,(-5.2,-1,0),(-4.8,13,0),.88,.74);post(s,(5.2,-1,0),(6.5,12.6,.9),.88,.74);beam(s,(-6.8,10.7,0),(8.3,9.4,.6),.85,'red',1.0);beam(s,(-6.4,12.75,0),(7.7,11.9,.8),.85,'red',1.0)
    M=rot('z',-.055);roof(s,(.5,12.95,.4),8.8,3.6,2.5,1.5,.6,lambda a,c:(a*1.2+c*.35-.62),7,.42,M,n0=12)
    for a in(-4.8,5.6):
        for c in(-1.5,1.5):beam(s,(a,11.0-.07*a,.3),(a,13.2-.06*a,c*1.3+.3),.45,'red')
    for c in(-1.5,0,1.5):beam(s,(c*1.1,10.1,.25),(c*1.1,12.5,.35),.38,'red')
    s.box((-5,6,0),(1.5,13,1.5),rot('z',-.03));s.box((5.8,6,.4),(1.5,13,1.5),rot('z',-.1))
@piece('GateBroken1','GateBroken2',huge=True)
def gateb(s):
    k=num(s.n)
    if k==1:                                                  # one post stands, the lintel slants down to the ground, a piece of roof rides on it
        post(s,(-5.2,-1,0),(-4.5,12.6,.3),.88,.74);post(s,(5.2,-1,0),(5.6,3.1,-.1),.88,.84,snap=True);beam(s,(-6.6,11.2,.1),(7.2,1.0,1.7),.85,'red',1.0,(0,1) if s.L==0 else (0,0));beam(s,(-5.4,12.2,.3),(-1.4,11.0,.7),.8,'red',.9,(0,1) if s.L==0 else (0,0));roof(s,(-3.6,12.55,.3),5.2,3.3,2.2,1.4,.5,lambda a,c:(a*1.3+c*.3-.15),3,.42,rot('z',-.22),n0=12);s.box((-4.85,5.8,.1),(1.5,12.6,1.5),rot('z',-.05));s.box((5.3,1.4,0),(1.6,3.6,1.6));s.box((.3,6.1,.9),(17,1,1),rot('y',-.11)@rot('z',-.637))
        for x,z,e in((4.5,3.4,1),(7.,-1.8,2),(2.2,3.9,3)):stone(s,(x,.15,z),(1.5,.45,1.1),rot('y',e),e+60,'lrufb',1,.3)
    if k==2:                                                  # only the two stumps and the roof, lying in the grass
        post(s,(-5.2,-1,0),(-5.0,5.4,.1),.88,.80,snap=True);post(s,(5.2,-1,0),(5.5,2.2,0),.88,.84,snap=True);roof(s,(.6,.35,3.3),7.2,3.5,2.3,1.2,.58,lambda a,c:(a*.9-c*.5-.55),9,.42,rot('y',.16)@rot('x',.13)@rot('z',.06),n0=12);beam(s,(-4.6,.45,-.6),(4.2,.6,-2.3),.85,'red',1.,(1,1) if s.L==0 else (0,0));s.box((-5.1,2.4,0),(1.6,5.6,1.6));s.box((5.3,1,0),(1.6,2.8,1.6));s.at(rot('y',.16),(.6,0,3.3));s.box((-.6,.9,0),(11,2.0,5.4));s.at();hump(s,(-3.5,.3,4.6),3.6,.9,2.6,4)
# ---- temple: all its parts share one foot (the ground before the stair, middle of the building at 0,0,0) ------------------------------------
T=1.35;FL=13.5                                            # floor, in studs above the ground
def Q(a,b,c):return V3(a*T,(b-4)*T+FL,c*T)                # the drawing's own numbers
RING=((34,29,-4.4),(33.6,28.6,-3.1),(33.2,28.2,-1.8),(32.8,27.8,-.5),(31,26,1.4),(27.5,22.5,2.7),(24.5,19.5,4.0))
@piece('TempleTerrace1',huge=True)
def terrace(s):
    r=np.random.default_rng(5);low=(FL-T*8.4)                 # the lowest course reaches into the ground
    for k,(w,d,h) in enumerate(((34.4,29.4,-5.7),)+RING):
        y=Q(0,h,0)[1];hh=1.6*T
        if k==0:hh=y+1.4
        elif k>1:hh=max(hh,y-Q(0,RING[k-2][2],0)[1]+.5)
        W,D=w*T,d*T;step=2.6*T*(1,2,4)[s.L];nx=(RING+((0,0,0),))[k][0]*T if k<8 and k>0 else W
        up=k==7;inner=(RING[k] if k<7 else (18,13,0))
        for ax,LL,off in((0,W,D/2),(1,D-4.4*T,W/2)):
            n=max(2,round(LL/step))
            for g in(-1,1):
                for i in range(n):
                    m=(i+.5)/n*LL-LL/2;e=int(r.integers(1<<30));c=(m,y-hh/2+r.normal(0,.05),g*(off-1.1*T)) if ax==0 else (g*(off-1.1*T),y-hh/2+r.normal(0,.05),m);sz=(LL/n,hh,2.2*T) if ax==0 else (2.2*T,hh,LL/n)
                    if ax==0 and g==1 and abs(m)<5.2*T and k<7 and abs(m)+LL/n/2<6.2*T:continue     # the stair stands before it
                    see='u'+(('f' if g>0 else 'b')+('l' if i==0 else '')+('r' if i==n-1 else '') if ax==0 else ('r' if g>0 else 'l'));stone(s,c,sz,I3,e,see,(.42,.25,.0)[s.L],.62 if k<7 else .35)
    w,d=(24.5-4)*T,(19.5-4)*T;n,m=((8,6),(4,3),(2,2))[s.L];[stone(s,((i+.5)/n*w-w/2,FL-.6+r.normal(0,.03),(j+.5)/m*d-d/2),(w/n,1.2,d/m),I3,int(r.integers(1<<30)),'u',.14 if s.L==0 else .0,.3) for i in range(n) for j in range(m)]   # the floor, flags
    lo=-1.4
    for k,(w,d,h) in enumerate(RING):y=Q(0,h,0)[1];s.box((0,(y+lo)/2,0),(w*T,y-lo,d*T));lo=y-.02
@piece('TempleStair1',huge=True)
def stair(s):
    r=np.random.default_rng(6);n=14;y1=FL;z1=13.4*T;run=1.55;w=10.4*T;rise=y1/n          # fourteen even steps; the drawing's had a gap at the top
    stone(s,(0,y1-.7,(9.6*T+z1)/2),(w,1.4,z1-9.6*T+.3),I3,1,'uflr',.1,.4)
    for i in range(1,n):
        y=y1-i*rise;z=z1+(i-.5)*run;m=(4,2,1)[s.L]
        for j in range(m):dx=r.normal(0,.10) if s.L==0 else 0;stone(s,((j+.5)/m*w-w/2+dx,y-.75+r.normal(0,.03),z-.35),(w/m+.05,1.5,run+.75),I3,int(r.integers(1<<30)),'uf'+('l' if j==0 else '')+('r' if j==m-1 else ''),.34 if s.L==0 else .1,.45)
    for g in(-1,1):                                            # cheeks at both sides, mossy
        for i in range((5,3,1)[s.L]):q=(5,3,1)[s.L];a,b=i/q,(i+1)/q;ya,yb=y1*(1-a),y1*(1-b);za,zb=z1+a*(n-1)*run,z1+b*(n-1)*run;X=g*(w/2+.75);s.add([(X-.75,ya+.5,za),(X+.75,ya+.5,za),(X+.75,yb+.5,zb),(X-.75,yb+.5,zb)],unit(V3(0,run,rise)),uv('moss',np.array([.1,.35,.35,.1])+.1*i,np.array([.1,.1,.7,.7])),[[0,1,2],[0,2,3]]);[s.add([(X+e*.75,-1,za),(X+e*.75,-1,zb),(X+e*.75,yb+.5,zb),(X+e*.75,ya+.5,za)],V3(e,0,0),uv('stone',np.array([.05,.55,.55,.05]),np.array([.95,.95,.95-(yb+1.5)/18,.95-(ya+1.5)/18])),[[0,1,2],[0,2,3]]) for e in(-1,1)]
        stone(s,(g*(w/2+.75),.5,z1+(n-1)*run+.5),(2.2,2.6,2.2),I3,77+g,'uflrb',.3,.9)
    L_=np.hypot((n-1)*run,y1-rise*.0);a=np.arctan2(y1,(n-1)*run+run*.5);ln=np.hypot(y1,(n-.5)*run);s.box((0,y1/2-.5*np.cos(a),z1+(n-.5)*run/2-.5*np.sin(a)),(w,1.,ln),rot('x',a));s.box((0,y1-.7,(9.6*T+z1)/2),(w,1.4,z1-9.6*T));[s.box((g*(w/2+.75),y1/2+.1-.5,z1+(n-1)*run/2),(1.5,1.6,ln),rot('x',a)) for g in(1,-1)]
COLS=[(a,c) for a in(-9.5,-3.6,3.6,9.5) for c in(-7.2,0,7.2) if (a,c) not in((3.6,0),(-3.6,0))]
@piece('TempleColumns1',huge=True)
def columns(s):
    r=np.random.default_rng(8)
    for a,c in COLS:
        b=(a,c)==(9.5,7.2);h=4.5 if b else 10.5;e=(1.2,.8) if b else (0,0);P=[Q(a,4,c),Q(a+e[0]*.5,4+h*.5,c+e[1]*.5),Q(a+e[0],4+h,c+e[1])];pipe(s,P,[.75*T,.71*T,.66*T],'red',(12,7,5),(1,0),1,tol=(0,.1,.3));b and splint(s,P[2],P[2]-P[0],.66*T);q=Q(a,4,c);s.at(t=q);turn(s,[(1.2*T,-.1),(1.16*T,.5),(.95*T,.9),(.7*T,1.)],'stone',(12,7,5),((0,1,3),(0,1,3)),moss=2);s.at();s.box((P[0]+P[2])/2,(1.5*T,h*T,1.5*T))
    R_=lambda a,b,w,sn=(0,0):beam(s,Q(*a),Q(*b),w*T,'red',None,sn if s.L==0 else (0,0))
    for c in(-7.2,7.2):R_((-11,14,c),(11 if c<0 else 4.4,14,c),1.,(0,int(c>0)));R_((-11,12.5,c),(10.5 if c<0 else 4.4,12.5,c),.7,(0,int(c>0)))
    for a in(-9.5,-3.6,3.6,9.5):R_((a,14.8,-8.6),(a,14.8,8.6 if a<9 else 1),.9,(0,int(a>9)))
    R_((4,13.6,7.2),(13.8,3.4,10.5),.95,(0,1))
    for a in np.arange(-9.2,9.6,1.25):                         # the back wall: slats with gaps
        g,h=r.random(),r.random()
        if g<.74:R_((a,4,-7.2),(a,12.3-4*(h<.2),-7.2),.42,(0,int(h<.2)))
    s.box(Q(0,8.3,-7.2),(19*T,8.6*T,.6))
BR=lambda a,c:(a*1.3+c*.55-.52)
@piece('TempleLowerRoof1',huge=True)
def lowroof(s):roof(s,Q(0,15,0),15.5*T,13.2*T,4.2*T,2.6*T,.62,BR,1,.5*T);s.box(Q(-3,15.3,-2),(21*T,1,18*T))
@piece('TempleUpperRoof1',huge=True)
def uproof(s):
    for a in(-5.2,5.2):
        for c in(-3.8,3.8):pipe(s,[Q(a,15,c),Q(a,21.8,c)],[.6*T,.55*T],'red',(10,6,4),(.6,0),1)
    for c in(-3.8,3.8):beam(s,Q(-6,21.3,c),Q(6,21.3,c),.8*T,'red')
    r=np.random.default_rng(4);[beam(s,Q(a,17.5,3.7),Q(a,21.2,3.7),.26*T,'red') for a in np.arange(-4.6,5,.95) if r.random()<.72 and s.L<2];roof(s,Q(0,21.9,0),9.8*T,8.2*T,4.6*T,2.1*T,.42,lambda a,c:(a*1.2+c*.6-.95),2,.5*T)
    s.at(t=Q(0,26.2,0));turn(s,[(.5,0),(.5,1),(1.2,1.1),(1.15,1.6),(.45,1.7),(1.,2.2),(.95,2.7),(.4,2.8),(.75,3.3),(.7,3.7),(.3,3.8),(.16,4.6),(.03,6.4)],'s_finial',(10,7,5),((0,2,3,4,5,7,8,12),(0,2,7,12)),vr=(.9,.2))
@piece('TempleBell1',big=True)
def bell(s):
    s.at(t=Q(-.2,7.2,1.5));pr=[(1.75,0),(1.9,.1),(1.86,.3),(1.66,.55),(1.6,.95),(1.66,1.08),(1.6,1.2),(1.52,1.95),(1.58,2.08),(1.5,2.2),(1.35,3.1),(.9,3.7),(.05,3.95)];pr=[(a*1.5,b*1.5) for a,b in pr];turn(s,pr,'s_bell',(20,12,7),((0,1,3,6,9,10,11,12),(0,1,4,10,12)),vr=(.95,.1));turn(s,[(a*.93,b) for a,b in((2.6,.02),(2.4,1.5),(2.,4.6),(0,5.6))],'s_dark',(20,12,7),vr=(.8,.3),inner=True);pipe(s,[(0,5.7,0),(.0,8.1*T*.0+Q(0,14.6,0)[1]-Q(0,7.2,0)[1],0)],.2,'s_rust',(6,4,3),(.6,.4))
    if s.L==0:
        for a in np.arange(4)*1.5708:M=(I3,Q(-.2,7.2,1.5));s.at(rot('y',a),M[1]);beam(s,(0,1.9,2.36),(0,3.0,2.26),.16,'wood') if False else None
@piece('TempleWreck1',huge=True)
def wreck(s):                                                # the corner that has come down, rafters and tiles; same foot
    r=np.random.default_rng(12);G=lambda a,c:0 if (abs(a)>17 or abs(c)>14.5) else max([Q(0,h,0)[1] for w,d,h in RING if abs(a)<w/2 and abs(c)<d/2] or [0])
    for a,c in((9,8.5),(11.5,6),(13,10),(8.,10.5),(14.5,7),(10.5,12)):
        l=r.uniform(4,6.5);q=r.uniform(-.6,.9);d=V3(np.cos(q),0,np.sin(q))*l/2;p0,p1=V3(a,0,c)-d,V3(a,0,c)+d;beam(s,(p0[0]*T,G(p0[0],p0[2])+.6+r.random(),p0[2]*T),(p1[0]*T,G(p1[0],p1[2])+.45+r.random()*.8,p1[2]*T),.6*T,'red',None,(1,1) if s.L==0 else (0,0))
    for i in range((60,24,0)[s.L]):
        a,c=r.normal(11.5,2.6),r.normal(9.5,2.6);M=rot('y',r.uniform(0,6))@rot('z',r.normal(0,.3));w,y,d=(1.2,.16,.85) if s.L==0 else (1.7,.2,1.3);p=V3(a*T,G(a,c)+.12+r.random()*.25,c*T);q=[p+M@V3(x,y,z) for x,z in((-w/2,-d/2),(w/2,-d/2),(w/2,d/2),(-w/2,d/2))];s.add(q,M@V3(0,1,0),uv('tile',np.array([0,.12,.12,0])+.125*(i%8),np.array([.3,.3,.42,.42])),[[0,1,2],[0,2,3]]);s.L==0 and [s.add([q[i_],q[j_],q[j_]-[0,y,0],q[i_]-[0,y,0]],unit((q[i_]+q[j_])/2-p-M@V3(0,y,0)),uv('tile',np.array([0,.1,.1,0]),np.array([.02,.02,.05,.05])),[[0,1,2],[0,2,3]]) for i_,j_ in((0,1),(1,2),(2,3),(3,0))]
@piece('TempleRoots1',huge=True)
def temroots(s):
    n=14;z1=13.4*T;run=1.55
    def up(z):return FL if z<z1 else max(0,FL-np.floor((z-z1)/run+1)*FL/n)
    for k,(a,c_) in enumerate(((-6.9,.5),(-2.2,-1.2),(3.2,1.0),(6.9,-.5))):
        P=[];
        for t in np.linspace(0,1,13):z=5.5*T+t*(36.5-5.5*T);x=a*T+c_*np.sin(t*5+k)*1.4;e=abs(x)>5.2*T;P.append((x,(max([Q(0,h,0)[1] for w,d,h in RING if z<d/2*T] or [0]) if e else up(z))+.35-.9*(t>.97),z))
        rootline(s,P,1.05-.1*k,.34,26,k+3)
# ---- smaller ruins from the temple's parts --------------------------------------------------------------------------------------------
@piece('Shrine1','Shrine2',huge=True)
def shrine(s):
    k=num(s.n);r=np.random.default_rng(20+k);m=(4,2,1)[s.L]
    for w,y,h in((11,1.1,2.2),(8.8,2.1,1.1)):
        for g in(-1,1):
            for i in range(m):
                for ax in(0,1):L_=w if ax==0 else w-3;u_=(i+.5)/m*L_-L_/2;c=(u_,y-h/2,g*(w/2-.8)) if ax==0 else (g*(w/2-.8),y-h/2,u_);stone(s,c,(L_/m,h,1.6) if ax==0 else (1.6,h,L_/m),I3,int(r.integers(1<<30)),'u'+('f' if g>0 else 'b')+('lr' if s.L else ('l' if i==0 else '')+('r' if i==m-1 else '')) if ax==0 else 'u'+('r' if g>0 else 'l'),.3 if s.L==0 else .1,.6)
        s.box((0,y/2-.3,0),(w,y+.6,w))
    stone(s,(0,1.95,0),(6.,.3,6.),I3,9,'u',.0,.3);stone(s,(0,.45,6.1),(4.2,1.1,1.5),I3,12,'uflr',.3,.5);s.box((0,.75,5.9),(4.2,1.2,3.2),rot('x',.42))
    for a in(-3.2,3.2):
        for c in(-3.2,3.2):
            b=k==2 and (a,c)==(3.2,3.2);s.at(t=(0,2.1,0));post(s,(a,-.1,c),(a+(.5 if b else 0),2.3 if b else 6.3,c),.46,.4,snap=b);s.at();s.box((a,5.1 if not b else 3.,c),(.9,6.2 if not b else 2.,.9))
    s.at(t=(0,2.1,0));[beam(s,(-4,6.1,c),(4 if not(k==2 and c>0) else .6,6.1,c),.55,'red',None,(0,int(k==2 and c>0)) if s.L==0 else (0,0)) for c in(-3.2,3.2)];[beam(s,(a,6.5,-3.9),(a,6.5,3.9 if not(k==2 and a>0) else -.4),.5,'red') for a in(-3.2,3.2)]
    roof(s,(0,6.75,0),6.1,6.1,2.9,1.35,.34,(lambda a,c:(a*.7+c*.25-.86)) if k==1 else (lambda a,c:(a*.95+c*.75-.42)),30+k,.34,n0=12)
    if k==1:turn(s.at(t=(0,11.9,0)),[(.3,0),(.62,.5),(.5,.9),(.2,1.),(.42,1.3),(.1,1.8),(.02,2.6)],'s_finial',(8,6,4),((0,1,3,6),(0,1,6)),vr=(.9,.2))
    s.at(t=(0,2.1,-.3));turn(s,[(a*.52,b*.52+.2) for a,b in MO],'stone',(12,8,5),((0,1,2,4,5,6,7,9,10,12,13,15,17),(0,1,4,5,6,7,17)),moss=.8);s.at()
    if k==2:beam(s,(1.,6.4,3.4),(5.6,.5,6.2),.55,'red',None,(1,0) if s.L==0 else (0,0));hump(s,(-4.4,1.0,4.3),3,.7,2.6,5,n=(1,0,0));rubble(s,[(5.9,4.,1.3,.6,61),(4.3,6.9,1.,.5,62),(6.8,2.1,.9,.5,63)])
@piece('WallLantern1','WallLantern2',huge=True)
def wallan(s):
    k=num(s.n)
    if k==1:rampart(s,14,5,.16,1.5,71,d=2.4,steps=([0,.55,.8,1],[1,1,.55,.3]),mossy=.7);s.at(rot('y',.2),(-9.1,-.1,.3));lan_base(s);lan_cap(s);s.box((0,3.4,0),(2,7,2));s.at();rubble(s,[(8,1.4,1.7,1.,72),(6,-2.1,1.4,.9,73),(3.4,2.4,1.2,.7,74),(-3.8,-2.,1.,.6,75)])
    if k==2:                                                  # an opening with a post left and right, two lanterns, one without its cap
        s.at(t=(-8.4,0,0));rampart(s,8,4.6,.2,.6,81,d=2.4,steps=([0,1],[.5,1]),mossy=.7);s.at(t=(8.6,0,0));rampart(s,8,4.2,.3,2.6,82,d=2.4,steps=([0,.4,1],[1,.8,.3]),mossy=.7);s.at();post(s,(-3.7,-1,0),(-3.5,8.6,.1),.7,.6);post(s,(3.7,-1,0),(4.,4.4,0),.7,.64,snap=True);beam(s,(-3.5,8.1,.1),(.9,6.9,.1),.65,'red',.8,(0,1) if s.L==0 else (0,0));beam(s,(-3.5,6.5,.1),(-.9,6.1,.1),.5,'red',.6,(0,1) if s.L==0 else (0,0));s.box((-3.6,4,0),(1.3,9,1.3));s.box((3.8,2,0),(1.3,5,1.3));s.at(t=(-4.6,-.2,3.6));lan_base(s);lan_cap(s);s.box((0,3.4,0),(2,7,2));s.at(rot('z',-.14),(5.1,-.3,3.7));lan_base(s,False);s.box((0,2,0),(2,4,2));s.at(rot('y',1.)@rot('z',2.8),(7.6,5.4,4.9));lan_cap(s,None);s.at()
@piece('TempleCorner1',huge=True)
def corner(s):                                               # a corner of a smaller hall: two courses of the terrace, two columns, a beam
    r=np.random.default_rng(91);m=(1,2,3)[s.L]
    for k,(w,d,y,h) in enumerate(((17,13,1.6,2.9),(13.6,9.6,3.2,1.9))):
        for ax,LL,off in((0,w,-d/2+1.3),(1,d,-w/2+1.3)):
            n=max(2,round(LL/3.2/m))
            for i in range(n):
                u_=(i+.5)/n*LL-LL/2;hh=h*(1 if (i+.5)/n<.72 else .55);e=int(r.integers(1<<30));c=(u_,y-h+hh/2,off) if ax==0 else (off,y-h+hh/2,u_);stone(s,c,(LL/n,hh,2.8) if ax==0 else (2.8,hh,LL/n),I3,e,'lrufb',.4 if s.L==0 else .15,.65)
        s.box((0,y/2-.3,-d/2+1.3),(w*.95,y+.5,2.8));s.box((-w/2+1.3,y/2-.3,0),(2.8,y+.5,d*.95))
    hump(s,(1.5,.2,1.6),11,2.2,8,4,n=(2,1,0));s.at(t=(0,3.1,0));post(s,(-5.4,-.4,-3.4),(-5.3,8.4,-3.3),.95,.86);post(s,(1.2,-.4,-3.5),(1.4,3.6,-3.3),.95,.9,snap=True);beam(s,(-5.3,7.9,-3.3),(-.9,7.1,-3.2),.95,'red',None,(0,1) if s.L==0 else (0,0));beam(s,(-5.3,8.0,-3.3),(-5.2,7.2,1.6),.95,'red',None,(0,1) if s.L==0 else (0,0));s.at();s.box((-5.35,7.2,-3.35),(1.8,9,1.8));s.box((1.3,4.8,-3.4),(1.8,4,1.8));beam(s,(2.4,3.,-1.2),(7.8,.5,4.4),.95,'red',None,(1,1) if s.L==0 else (0,0));rubble(s,[(7.9,-2.2,1.9,1.1,92),(6.4,2.,1.5,.8,93),(-6.9,6.9,1.6,.9,94),(-2.,5.9,1.3,.7,95)]);s.box((1.5,.6,1.6),(8,1.6,5.6))
# ---- roots ------------------------------------------------------------------------------------------------------------------------------
@piece('Root1','Root2','Root3',big=True)
def roots(s):
    k=num(s.n)
    if k==1:
        for i in range(5):a=i*1.257+.3;rootline(s,[(np.cos(a+t*.7)*t*13,.55*(1-t)+.1+.4*abs(np.sin(t*7+i))-1.0*(t>.96),np.sin(a+t*.7)*t*13) for t in np.linspace(0,1,9)],.95,.2,16,i)
    if k==2:[rootline(s,P,a,b,16,i+7) for i,(P,a,b) in enumerate((([(-7,-.7,.5),(-4.4,1.2,.3),(-1,3.3,0),(2.4,2.9,-.3),(5.2,.8,-.1),(8,-.7,.6)],.95,.45),([(-5.6,-.6,-2.2),(-2.6,.8,-1.2),(.6,2.9,-.3),(3.9,.9,1.6),(6.4,-.6,3.2)],.6,.25)))]
    if k==3:[rootline(s,P,a,b,14,i+17) for i,(P,a,b) in enumerate((([(-9,-.6,0),(-5,.5,.9),(-.5,.35,-.5),(4,.6,.7),(8.6,-.6,-.4)],.75,.25),([(-3.4,.25,.3),(-.6,.5,1.9),(2.6,.3,3.3),(5.6,-.5,3.9)],.45,.16)))]
# ---- flowers ------------------------------------------------------------------------------------------------------------------------------
def patch(s,pet,heart,n,h,spread,r,k=5,cup=.5,leaves=10,lh=.8,wid=.62):    # one tuft; the same make as the Elven Wood's flowers
    g=np.random.default_rng(zlib.crc32(s.n.encode()));b=s.b['Paint'];c=lambda p,v:np.array([uv('s_'+p,.5,x) for x in v]);U0,F0=ICO[0];ring=lambda C,rr:[C+V3(np.cos(q)*rr,0,np.sin(q)*rr) for q in np.arange(5)*1.5708]
    for i in range(n):
        a=g.uniform(0,6.3);q=spread*np.sqrt(g.random());p=V3(np.cos(a)*q,0,np.sin(a)*q);hh=h*g.uniform(.6,1.2);o=V3(g.normal(0,.25),0,g.normal(0,.25));tip=p+o*hh+V3(0,hh,0);C=[p-V3(0,.1,0),p+o*hh*.3+V3(0,hh*.6,0),tip];V=[v for x,rr in zip(C,(.05,.045,.035)) for v in ring(x,rr)];N=[v for x in C for v in ring(V3(0,0,0),1)];b.add(V,N,c('stem',[.9]*5+[.5]*5+[.1]*5),[f for i_ in range(2) for j in range(4) for f in([i_*5+j,i_*5+j+1,i_*5+j+6],[i_*5+j,i_*5+j+6,i_*5+j+5])])
        nn=unit(V3(g.normal(0,.45),1,g.normal(0,.45)));R_=r*g.uniform(.75,1.2);ph=g.uniform(0,6);a_=unit(np.cross(nn,[.3,1,.21]));c_=np.cross(nn,a_)
        for j in range(k):q=ph+j/k*6.2832;e=a_*np.cos(q)+c_*np.sin(q);w=np.cross(nn,e)*R_*wid/2*(5/k)**.5;m=tip+e*R_*.58+nn*cup*R_*.42;z=tip+e*R_+nn*cup*R_*.5;y=tip+e*R_*.9+nn*cup*R_*.52;NN=unit(nn+e*.25);b.add([tip,m-w,m+w,y-w*.55,y+w*.55,z],NN,c(pet,[.96,.5,.5,.15,.15,.04]),[[0,1,2],[1,3,4],[1,4,2],[3,5,4]]);b.add([tip,m-w,m+w,y-w*.55,y+w*.55,z],-NN,c(pet,[.98,.7,.7,.4,.4,.3]),[[0,1,2],[1,3,4],[1,4,2],[3,5,4]]) if False else None
        b.add(tip+nn*R_*.14+U0*R_*.17,U0,c(heart,[.5]*12),F0)
    for i in range(leaves):
        a=g.uniform(0,6.3);q=spread*1.05*np.sqrt(g.random());o=V3(np.cos(a),0,np.sin(a));p=V3(np.cos(a)*q,-.1,np.sin(a)*q);H=lh*g.uniform(.7,1.3);be=g.uniform(.3,.9);w=V3(-o[2],0,o[0])*.14;q=[p,p+V3(0,H*.5,0)+o*be*H*.2,p+V3(0,H*.85,0)+o*be*H*.65,p+V3(0,H*.95,0)+o*be*H];b.add([q[0]-w*.5,q[0]+w*.5,q[1]-w,q[1]+w,q[2]-w*.7,q[2]+w*.7,q[3]],unit(V3(0,1,0)+o*.4),c('leaf',[.95,.95,.6,.6,.3,.3,.03]),[[0,1,3],[0,3,2],[2,3,5],[2,5,4],[4,5,6]])
FLOW={**{f'RedFlower{i}':('red','redh',dict(n=9,h=1.5,spread=1.5,r=.42,cup=.9,leaves=9)) for i in(1,2,3)},**{f'RustFlower{i}':('rosso','redh',dict(n=6,h=1.9,spread=1.2,r=.36,cup=1.1,leaves=7)) for i in(1,2)},'RedFlowerSingle1':('red','redh',dict(n=2,h=1.4,spread=.5,r=.42,cup=.9,leaves=3)),**{f'WhiteFlower{i}':('white','whiteh',dict(n=11,h=1.,spread=1.5,r=.28)) for i in(1,2)},'WhiteFlowerSingle1':('white','whiteh',dict(n=3,h=1.,spread=.6,r=.28,leaves=3))}
