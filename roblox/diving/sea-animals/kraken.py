"""LESSER KRAKEN (sourcebook). Real: the colossal squid (hooks instead of suckers, the biggest eyes there are) and the vampire squid (arms joined by a cloak).
Creatures of Sonaria: pale markings that lead the eye along each limb. Barotrauma: the Charybdis' spear-tipped arms round one great mouth."""
from sea import *
P=ramp('#1f100e','#4a2418','#874426','#bd7238','#e0ab66','#f5deb0'); IN=ramp('#5a3c3a','#a88474','#e2c9ac','#f7ead0'); INK=hx('#1c1220')
F=unit(V(.90,.12,-.42)); S=unit(np.cross(V(0,0,1),F)); U=np.cross(F,S); O=V(2.4,.25,-.9)
def build(M):
    C=Clay2((-15,-5,-3.6),(5.2,5,8),.14); C.chain([(-.6,0,.15,1.75),(-3.2,0,1.35,2.55),(-6.6,0,2.9,2.55),(-10,0,4.45,1.55),(-13.6,0,6.1,.18)],.6); k=C.F.copy(); C.cone((-.1,0,-.05),(-.75,0,.25),1.95,1.95,.35,cut=True); C.cone((-.1,0,.0),(-3,0,1.2),1.62,1.62,.3)
    C.cone((.6,.05,-.2),(2.6,.3,-1.0),1.55,1.30,.6); C.cone((.7,0,-1.6),(1.9,.1,-2.3),.55,.62,.35); C.ball((2.4,.1,-2.5),(.6,.45,.45),.1,cut=True)
    for s in (1,-1): C.ball((1.0,s*1.25,-.15),(1.05,.75,.95),.4)
    def col(p,n):
        ax=unit(V(-13,0,5.95)); u=(p-V(-.6,0,.15))@ax; w=wob(p,.7); h=n[:,2]; t=.42-.26*ss(-.3,.8,h+.3*w)+.05*w; c=pal(t,P); d,d2,k=cells(p,.62,1); m=d<.22+.18*k; c[m&(h>-.5)]=(P[0]*1.3); m=(d>.34)&(d<.40)&(k>.55); c[m]=P[4]
        q=np.abs((u/1.7+.25*np.sin(p[:,1]*1.6))%1-.5)<.10; c[q&(u>1)&(np.abs(p[:,1])<1.6)&(h>0)]=P[4]; c=np.where((h<-.55)[:,None],mixc(c,IN[2],.6),c); return c,np.zeros(len(p))
    skin(M,C,4600,col)
    for s in (1,-1): eye(M,(1.05,s*1.62,.0),(.15,s,.12),.80,'#e6b94c',hide='#4a2418',open_=.95,pupil='bar',gaze=(.15*s,-.05),glow=.45)
    f=finp('#4a2418','#a85c30','#f5deb0',.80,'#2a1512',.3)
    for s in (1,-1): fin(M,[(-7.6,s*1.6,3.5),(-10.4,s*1.15,4.7),(-13.4,s*.15,6.0)],[(-7.6,s*4.9,3.0),(-11.4,s*5.6,4.6),(-14.6,s*2.4,6.4)],f,13,.08,(0,0,.7),8,torn=2)
    paths=[]
    for i in range(8):
        a=2*math.pi*(i+.5)/8; r=U*math.cos(a)+S*math.sin(a); t=S*math.cos(a)-U*math.sin(a); L=[1.0,1.12,.92,1.05,1.1,.95,1.15,.9][i]; sg=1 if i%2 else -1; low=r[2]<0
        q=[O-F*.4+r*.75,O+F*2.4*L+r*1.7,O+F*5.2*L+r*3.4,O+F*7.6*L+r*5.6+t*.5*sg,O+F*8.6*L+r*8.0+t*1.6*sg,O+F*7.4*L+r*9.6+t*3.0*sg,O+F*5.9*L+r*9.3+t*4.0*sg]; R=(.80,.72,.62,.48,.34,.19,.05); ctl=[(*b,k) for b,k in zip(q,R)]
        def armp(p,x,n,ctl=ctl,o_=r):
            u,v=x.T; ins=n@(-o_)+.25*(n@F); m=ins>.42; L_=u*20; c=pal(.34+.16*np.sin(L_*.5+i)+.05*wob(p,1),P); c[np.abs((L_/1.5)%1-.5)<.17]=P[0]*1.4; c[(np.abs((L_/1.5+.5)%1-.5)<.035)]=P[4]; c=np.where(m[:,None],pal(.7+.2*np.cos(L_*3),IN),c); c=mixc(c,P[0],ss(.93,1,u)); return c*(.78+.28*np.clip(n[:,2:3]*.5+.5,0,1)),np.zeros(len(p))
        Pt,tt,Nn,Ss=tube(M,ctl,armp,26,8,cell=.10); paths.append(curve([b for b in q],40))
        for j in range(5,24,1):
            b=Pt[j]; inn=unit(-(r-tt[j]*(r@tt[j]))); rr=np.interp(j/25,np.linspace(0,1,7),R); sd=np.cross(tt[j],inn); s=1 if j%2 else -1; tooth(M,b+inn*rr*.9+sd*s*rr*.35,inn+sd*s*.3,.30+.5*rr,.10+.08*rr,-tt[j],HOOK)
    for i in range(8):                                                              # the cloak between the arms
        a,b=paths[i],paths[(i+1)%8]; n=25; u=np.linspace(0,1,n); Vv=np.linspace(0,1,9); Q=[]; mid=unit((a[12]+b[12])/2-(O+F*4))
        for j in range(n):
            lim=.50; s=u[j]*lim*39; g=lambda P_,s_:P_[int(s_)]+(P_[min(int(s_)+1,39)]-P_[int(s_)])*(s_%1); row=[]
            for v in Vv: sv=s*(1-.42*math.sin(math.pi*v)); row.append(g(a,sv)*(1-v)+g(b,sv)*v-mid*(.55*math.sin(math.pi*v)*u[j])+unit(np.cross(F,mid))*0)
            Q.append(row)
        Q=np.array(Q); UU=np.stack(np.meshgrid(u,Vv,indexing='ij'),-1)
        def web(p,x,n):
            u_,v=x.T; out=(n@mid)>0; c=np.where(out[:,None],mixc(P[1],P[2],ss(.2,1,u_+.1*wob(p,1))),pal(.35+.45*u_+.08*wob(p,1.4),IN)); vein=np.abs((v*5+.3*np.sin(u_*9))%1-.5)<.06; c[vein]*=.62; c[u_>.95]=P[4]; c[(np.abs(((u_*9)%1)-.5)<.12)&(np.abs(((v*4)%1)-.5)<.14)&~out]=hx('#c0703a'); return c,np.zeros(len(p))
        M.grid(Q,UU,web,both=True,cell=.13,soft=True)
    tube(M,[(*(O-F*.3),1.0),(*(O+F*1.0),.75),(*(O+F*1.9-U*.25),.32),(*(O+F*2.2-U*.6),.04)],solid('#0c0808','#241614','#5a3c2c'),8,8)
    for s,e in ((1,(17.5,3.6,-2.2)),(-1,(15.0,-5.4,-7.6))):                          # two long tentacles, each with a hooked club
        e=V(*e); a=O+S*s*.5; q=[(*a,.30),(*(a+F*5+S*s*1.6),.26),(*(a*.35+e*.65+V(0,0,1.7)),.24),(*(e-F*1.0),.34),(*e,.62),(*(e+F*2.0+V(0,0,.4)),.46),(*(e+F*3.8+V(0,0,1.3)),.04)]
        Pt,tt,Nn,Ss=tube(M,q,solid('#874426','#bd7238','#e0ab66','#f5deb0'),24,7)
        for j in range(16,23): 
            for k in (-1,0,1): tooth(M,Pt[j]-Nn[j]*.4+Ss[j]*k*.3,-Nn[j]+Ss[j]*k*.7,.8,.13,-tt[j],HOOK)
    diver(M,(-8,-7.0,-2.6),12,8)
HOOK=solid('#e0ab66','#efe0b8','#1c1220')
VIEWS=[((12,-35,8),(2.6,0,-1.0),33,(1600,1000)),((25,-13,-1),(3,0,-1.2),42,(1000,800))]
if __name__=='__main__': run('kraken',build,VIEWS)
