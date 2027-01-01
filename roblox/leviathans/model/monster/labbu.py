"""Labbu, the Ring of Stones. She buries herself in the reef until only her teeth stand out, and grows stone and shell round them. People
climb them at low tide. When the water is back she breaks the crust, spreads her reef-coloured frill and drinks the sea down, ship and all."""
from lk import *
from lotan import ray
ST=ramp('#1c1b1a #38362f #5b574a #837c69 #aca38b #cfc6ad #e9e2cd'); FL=ramp('#121e20 #1f3638 #345453 #567672 #87988b #bdbfa8 #e4dcc4'); CO=ramp('#33191f #6a3134 #a1534a #c98570 #e6b99c #f6e2c8'); IV=ramp('#5d5145 #978670 #c9b897 #e9dcbf #faf4e2'); INK=hx('#0c1112'); LIT=hx('#ffcbb4'); MOSS=ramp('#20261c #3a4229 #5d6239 #868657'); HORN=ramp('#142a2c #24474a #46706f #cf7f66 #f3cdb0')
RR=17.; NS=8
def ang(i): return 2*math.pi*(i+.18*math.sin(i*2.3))/NS+.42
def stone(M,i,open_=1.):
    """a hooked tooth in a coat of rock, broken off where she has bitten before"""
    a=ang(i); o=V(math.cos(a),math.sin(a),0); sd=V(-math.sin(a),math.cos(a),0); H=(25,20,27,21,24,20,23,22)[i]; bz=9.2; w=(4.0,3.5,4.2,3.6,3.9,3.4,4.1,3.7)[i]; X=Xf(o*RR+V(0,0,-2.),np.stack([-o,sd,V(0,0,1)],1))      # local x points inward
    tw=.9*math.sin(i*1.7); pt=lambda u:V((-3.6*math.sin(math.pi*min(u*1.05,1)**.8)+.40*H*u**2.6)*open_,tw*u*2,H*u*(1-.06*u*u)); rad=lambda u:w*(1-u**2.0)**.75*(1+.12*math.sin(u*9+i))+.05; us=np.linspace(0,1,16); G=dict(lo=(-9,-6,-4),hi=(H*.42+3,6,H+2))
    C=Clay(G['lo'],G['hi'],.28)
    for u,v in zip(us[:-1],us[1:]): C.cone(pt(u),pt(v),rad(u)*.86,rad(v)*.86,.5,sq=(1,.86,1))
    if i==6: brk=C.X[...,2]-bz-1.5*np.sin(C.X[...,0]*1.5+.6)-1.3*np.sin(C.X[...,1]*2.0+1.1)-.55*C.X[...,1]-.7*np.abs(np.sin(C.X[...,0]*2.9+C.X[...,1]*1.7)); C.F=np.maximum(C.F,brk*.7).astype('f')
    def ivory(q,n,sh):
        u=q[:,2]/H; w1=wob(q,.5,i); w2=wob(q,1.4,2); t=.74+.08*w1-.30*ss(.55,.1,u)-.16*(tri(u*7+.35*w1)>.86)-.14*(np.abs(np.sin(q[:,1]*1.6+.6*w1))<.07); c=tone(IV,t)
        if i==6: m_=pt(bz/H); r_=np.hypot(q[:,0]-m_[0],q[:,1]-m_[1])/rad(bz/H); bk=(n[:,2]>.12)&(q[:,2]>bz-4.2)&(r_<.80); c[bk]=IV[4]*.97; ring_=bk&(np.abs(r_-.60)<.045); c[ring_]=IV[1]; co=bk&(r_<.30+.05*w2); c[co]=CO[4]*.95; crk=(np.abs(np.sin(q[:,1]*1.2+.7*w1+1))<.05)&(q[:,2]>3); c[crk&~bk]=IV[0]
        return c*(1-.6*sh)[:,None],np.zeros(len(q))
    put(M,C,900,X,ivory,.15)
    rng=np.random.default_rng(31+i); D=Clay(G['lo'],G['hi'],.28); mid=np.array([pt(u) for u in us]); z=D.X[...,2]; cx=np.interp(z,mid[:,2],mid[:,0]).astype('f'); cy=np.interp(z,mid[:,2],mid[:,1]).astype('f'); rr=np.interp(z,mid[:,2],[rad(u) for u in us]).astype('f'); qx,qy=(D.X[...,0]-cx),(D.X[...,1]-cy)/.88; F=np.full(z.shape,-9.,'f')
    for k in range(6): a_=2*math.pi*(k+rng.uniform(-.28,.28))/6; F=np.maximum(F,qx*math.cos(a_)+qy*math.sin(a_)-rr*rng.uniform(1.0,1.20))                                  # hewn faces, like a standing stone
    top=H*(.60+.10*math.sin(i*2.1)) if i!=6 else 3.0; jag=(1. if i!=6 else .45)*(1.6*np.sin(qy*1.7+i)+1.1*np.sin(qx*2.3+qy*1.1)); F=np.maximum(F,z-top-jag-.55*(-qx)); F=np.maximum(F,-.6-z)
    for k in range(3+i%2):                                                                 # flakes broken away
        u=rng.uniform(.22,.62); a_=rng.uniform(-2.0,2.0); c=np.array(pt(u)); d=np.maximum(np.abs((qx*math.cos(a_)+qy*math.sin(a_))-rr*1.35)-rr*.62,np.maximum(np.abs(-qx*math.sin(a_)+qy*math.cos(a_)+.5*(z-c[2]))-w*.55,np.abs(z-c[2]+.3*qy)-w*rng.uniform(.5,.95))); F=np.maximum(F,-d)
    D.F=F.astype('f')
    def cr(q,n,sh):
        w_=wob(q,.35,i); w2=wob(q,1.0,2); up=n[:,2]; t=.46+.12*w_+.07*w2+.16*up; t[(np.abs(np.sin(.7*q[:,2]+.6*q[:,1]+1.6*w_))<.05)]-=.2; c=tone(ST,t); m=(w_+.4*w2+.9*up>.62)&(q[:,2]>4); c[m]=tone(MOSS,.50+.3*w2)[m]; dr=(tri(q[:,1]*.5+.3*w_)>.78)&(q[:,2]<top*.9)&(w2>-.3); c[dr]*=.72; wt=q[:,2]<4.0+.7*w2; c[wt]=tone(ST,.18+.08*w2)[wt]; b=(np.abs(q[:,2]-4.7-.7*w2)<.9)&(wob(q,3.4,3)>.05); c[b]=IV[2]*.95; return c*(1-.62*sh)[:,None],np.zeros(len(q))
    put(M,D,1100,X,cr,.15)
    for k in range(16):                                                                    # shells and coral stubs people come to pick
        u=rng.uniform(.10,.45); p,n=hitc(D,pt(u),unit(V(-1,rng.uniform(-1.6,1.6),0))); l=rng.uniform(.25,.62); cc=CO if k%3==0 else IV; limb(M,[(*X(p-n*.2),l*.62),(*X(p+n*l*.5),l*.48),(*X(p+n*l*(1.7 if k%3==0 else .9)),l*.2)],lambda p_,u_,h_,n_,cc=cc:(tone(cc,.30+.55*u_-.1*(tri(h_*3)>.7)),np.zeros(len(p_))),4,6,.12)
def hitc(C,o,d):
    t=np.arange(0,12,.08); f=C.at(o+d*t[:,None]); i=int(np.argmax(f>0)); p=o+d*t[i]; e=np.eye(3)*.4; return p,unit(np.array([C.at(p+q)-C.at(p-q) for q in e]))
def body(M,gaze):
    C=Clay((-25,-25,-16),(25,25,3.5),.40); r=np.hypot(C.X[...,0],C.X[...,1]); z=C.X[...,2]; th=np.arctan2(C.X[...,1],C.X[...,0])
    C.mix((np.hypot(r-(RR+.4)-.5*np.sin(th*NS*.5),(z+2.4)*1.05)-4.4).astype('f'),.5); C.cone((0,0,-6),(0,0,-17),16.5,13.4,2.)
    C.F=np.maximum(C.F,-(np.sqrt((r/12.6)**2+(np.minimum(z+.5,0)/14.5)**2)-1)*11).astype('f')
    C.shade=lambda p,n:np.clip(sum(np.clip((d-C.at(p+n*d))/d,0,1.4)*w for d,w in ((1.0,.30),(2.6,.36),(5.5,.34))),0,1)
    def f(q,n,sh):
        x,y,z=q.T; r=np.hypot(x,y); th=np.arctan2(y,x); w=wob(q,.3); w2=wob(q,.9,2); ins=(r<12.9)&((n[:,0]*x+n[:,1]*y)/np.maximum(r,1)<.25)&True; t=.42+.12*w+.06*w2-.16*ss(-8,-24,z); st=tri(z/3.0+.35*w+.5*np.sin(th*6)*.3)>.74; t[st]-=.15; c=tone(FL,t); to=(z>-3.5+.8*w2)&~ins; c[to]=tone(CO,.16+.10*w+.06*w2+.22*(tri(th*NS*2.5/math.pi+.4*w2)>.7))[to]; mo=to&(wob(q,1.2,3)>.35); c[mo]=tone(FL,.30+.2*w2)[mo]; 
        g=np.zeros(len(q)); u=ss(0,-13,z); rib=tri(th*NS*1.5/math.pi+.12*w2)>.66; ci=mixc(np.tile(CO[2],(len(q),1)),np.tile(CO[0]*.6,(len(q),1)),u); ci[rib]=mixc(np.tile(CO[3],(len(q),1)),np.tile(CO[1]*.6,(len(q),1)),u)[rib]; rg=tri(z/2.4+.15*w2)>.80; ci[rg]*=.6; c=np.where(ins[:,None],ci,c); lt=ins&(tri(th*NS/math.pi*.5+.5)>.955-.03*u)&(z<-1.5); c[lt]=LIT; g[lt]=.85; dp=ins&(z<-12.0); c[dp]=LIT*.8; g[dp]=.7
        return c*np.where(g>0,1,1-.70*sh**1.1)[:,None],g
    put(M,C,9000,Xf(),f,.24)
    for i in range(NS):                                                                    # between the stones: eyes, frill, mouth legs, whips
        a=(ang(i)+(ang(i+1) if i<NS-1 else ang(0)+2*math.pi))/2; o=V(math.cos(a),math.sin(a),0); sd=V(-math.sin(a),math.cos(a),0); X=Xf(o*RR+V(0,0,.6),np.stack([-o,sd,V(0,0,1)],1))
        if i%2==0: eye(M,X((-.6,0,1.4)),X.d((-.35,0,1.)),sd,1.75,hx('#8c866c'),gaze,FL[2],INK,.16,1.7,'round')
        for s in (1,-1):
            if (i,s) in globals().get('SKIP',()): continue
            b=X((2.2,s*(1.7 if i%2==0 else .9),.6)); el=b+X.d((.6,s*.5,1.0))*2.7; kn=el+X.d((1.,0,.05))*3.2; tp=kn+X.d((.55,-s*.3,-.85))*3.; limb(M,[(*b,.90),(*((b+el)/2),.55),(*el,.76),(*((el+kn)/2),.44),(*kn,.58),(*((kn+tp)/2+X.d((.3,0,.1))),.38),(*tp,.02)],lambda p,u,h,n:(tone(HORN,np.where(tri(u*4)>.8,.06,.26+.12*(h<.4))+.6*ss(.72,.92,u)),np.zeros(len(p))),20,8,.15)
    for q,(z,m,L) in enumerate(((-1.2,30,4.6),(-3.8,27,4.4),(-6.4,24,4.0),(-9.0,20,3.4))):
        rq=12.4*math.sqrt(max(.1,1-(max(-z-.5,0)/14.5)**2))
        for i in range(m): a=2*math.pi*(i+.5*(q%2)+.2*math.sin(i*3.3))/m; o=V(math.cos(a),math.sin(a),0); tooth(M,o*rq+V(0,0,z),unit(-o*.85+V(0,0,.42)),L*(.75+.4*abs(math.sin(i*2.1+q))),.52,IV[3],CO[1],V(0,0,-.45),.16)
    rs=[]; nf=15 if not globals().get('BARE') else 0                                                                            # the frill: broad torn lobes that lie on the water like weed
    for k in range(nf):
        a=2*math.pi*(k+.22*math.sin(k*2.9))/nf; o=V(math.cos(a),math.sin(a),0); L=13.5+3.4*math.sin(k*2.4)+1.6*(k%2); c=ray(o*(RR+1.6)+V(0,0,2.5),unit(o+V(0,0,.02+.05*math.sin(k*1.9))),V(0,0,1),L,.62,-.16-.07*math.sin(k*1.3)); limb(M,c,lambda p,u,h,n:(tone(CO,.10+.75*ss(.3,1,u)-.12*(tri(u*7)>.8)),np.zeros(len(p))),13,7,.16); rs.append(curve(c,24)[:,:3])
    for k in range(nf):
        A,B=rs[k],rs[(k+1)%nf]; mid=(A+B)/2; ot=unit(np.r_[mid[-1][:2]-mid[0][:2],0]); mid=mid+ot*(np.linspace(0,1,24)*(2.2+1.5*math.sin(k*3.3)))[:,None]+V(0,0,1)*(np.sin(np.linspace(0,1,24)*5+k)*.55)[:,None]      # the lobe bulges between two ribs
        def fp(p,u,v,uu,k=k): w=wob(p,.5,k*.1); t=.10+.62*uu+.12*w-.10*(tri(v*2.5+.3*w)>.84); c=tone(CO,t); sp_=(wob(p,1.1,4)>.55)&(uu<.85); c[sp_]=tone(FL,.55+.2*w)[sp_]; e=u>.93; c[e]=CO[4]; ln=(np.abs(v-.5-.07*np.sin(uu*14))<.022)&(uu>.15)&(uu<.8); c[ln]=LIT; return c,np.where(ln,.65,0)
        for P_,Q_,q in ((A,mid,0),(mid,B,1)): web(M,P_[:24],Q_[:24],fp,14,6,.05,.35*math.sin(k*2.1+q*2),.16,torn=lambda p,u,v,k=k,q=q:(u>.955-.30*np.clip(wob(p,.75,k*3.1+q),0,1)**1.0)|((wob(p,.62,k*1.7+9)>.93)&(u>.45)))
    T=Trunk([(0,0,-3.2),(0,0,-9),(0,0,-14),(0,0,-20),(-2.5,1,-30),(-9,3,-39),(-20,6,-45),(-33,7,-46),(-45,3,-43),(-56,-4,-41),(-66,-10,-43),(-74,-13,-47)],145,30,lambda s:np.interp(s,[0,3.6,7.2,10.8,15,20,33,54,77,95,107],[21.6,21.3,20.0,18.2,16.2,14.8,13.2,11.8,8.8,3.6,.05]),lambda a,s:(np.sin(a)*(1-.075*((s/3.6)%1)+.02*np.cos(5*a)),np.cos(a)*(1-.075*((s/3.6)%1)+.02*np.cos(5*a))),up=V(1,0,0))
    def ring(p,x,n):
        s_,v=x.T; ab=np.minimum(v,1-v)*2; w=wob(p,.22); w2=wob(p,.7,2); st=(s_/3.6)%1; t=.40+.14*w+.05*w2+.10*(1-st)+.18*ss(.62,.9,ab)-.10*ss(.35,0,ab); z=tri(s_/7.2+.25*w+.5*ab)>.70; t=t-.15*z*(ab<.75); c=tone(FL,t); c[st<.07]=FL[0]; k=np.floor(s_/7.2); q=np.hypot((s_/7.2-k-.5)*7.2,(ab-.52)*34); g=np.zeros(len(p)); c[(q<1.5)]=CO[1]; c[q<1.05]=CO[3]; i_=q<.5; c[i_]=LIT; g[i_]=.7; return c,g
    T.draw(M,ring,.24)
    for i,s in enumerate(np.arange(11,101,6.4)):                                              # anchors: short thick hooks that hold her in the burrow
        P,t,N,S,r=T.at(s); k=np.interp(s,[9,59,105],[1.15,1.,.34])
        for sd in (1,-1):
            b=P+S*sd*r*.86-N*r*.2; d=unit(S*sd+t*.35-N*.25); el=b+d*4.6*k; tp=el+unit(d*.55-N*.8+t*.5)*5.2*k; limb(M,[(*b,3.0*k),(*((b+el)/2),2.5*k),(*el,2.35*k),(*(el*.55+tp*.45+d*.7*k),1.55*k),(*(el*.15+tp*.85+d*.4*k),.7*k),(*tp,.03)],lambda p,u,h,n:(np.where((u<.55)[:,None],tone(FL,.36+.1*wob(p,.6)-.15*(tri(u*6)>.75)),tone(HORN,.30+.62*ss(.55,.95,u))),np.zeros(len(p))),15,10,.2)
        for a in (0,.55,-.55): o=N*math.cos(a)+S*math.sin(a); plate(M,T.skin(s,a)-o*.5,t+o*.30,o,7.2*k,5.4*k,1.2*k,lambda u,v,p:(tone(ST,np.where(u>.68+.2*np.abs(v),.86,.26+.25*u+.10*wob(p,.6))),np.zeros(len(u))),cell=.22)
def build(M,gaze,open_=1.):
    body(M,gaze); [stone(M,i,open_) for i in range(NS)]
if __name__=='__main__':
    import time; t0=time.time(); what=sys.argv[1]; k=float(sys.argv[2]); lo='#e8dcc6'; M=Mesh()
    if what in('hero','face'):
        heaven(lo,'#8fb0b0',(46,-24),3.7,(1,.94,.82),.92,'#cfcfbd'); E,T_=((27,-76,27),(0,0,6.5)) if what=='hero' else ((20,-44,40),(1.5,-3,2.5)); build(M,(4,-30,8) if what=='hero' else (12,-50,30)); print('triangles',M.tris,M.build('labbu')); bpy.data.objects['labbu'].location.z=-1.9
        if what=='hero': sea('#1d3c40 #295157 #3d6c70 #61908d #eff0e2',lo,E,T_,.5,foam=[(0,0,34,34)],hole=(0,0,6.0,8.5,5.0),px=.0038); ship((0,1.5,-1.6),16,heel=12)
        view(f'/tmp/m/labbu_{what}.png',E,T_,38 if what=='hero' else 39,(1500*k,1000*k),24)
    else:
        heaven('#e3e4e6','#c4c9d6',(42,30),3.4,amb=1.0); build(M,(0,-90,6)); print('triangles',M.tris,M.build('labbu')); ship((38,-10,-40.),0); view('/tmp/m/labbu_side.png',(-14,-200,-4),(-14,0,-18.5),44,(1500*k,760*k),24)
    print(round(time.time()-t0))
