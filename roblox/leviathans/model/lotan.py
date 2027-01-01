"""Lotan, the Thunder's Coil: storm waters. A mile-long daughter of the goddess; her raised back limbs drink the lightning."""
from seakin import *
rng=np.random.default_rng(4); B=Body(cell=2.3); K=Kin(B,seed=1); Z0,Z1=-600.,420.
def rad(z): return np.interp((z-Z0)/(Z1-Z0),[0,.05,.2,.42,.62,.76,.84,.90,.95,1],[2,5,13,20,24.5,29,31,25,17.5,17])
def tall(z): return np.interp(z,[Z0,-480,-300,0,260,330,420],[2.4,1.6,1.1,1.06,1.12,1.16,1.0])
zs=np.linspace(Z0,Z1,60); B.chain('spine',np.c_[zs*0,zs*0,zs],rad(zs)); pz=lambda z:int(np.argmin(np.abs(zs-z)))
def surf(ang,z):
    ang=np.asarray(ang,float); aa=np.abs((ang+np.pi)%(2*np.pi)-np.pi); r=rad(z)*bodyring(ang); zz_=np.broadcast_to(np.asarray(z,float),r.shape)
    for q in (338,296,246,186,120,48): r=r*(1+.24*np.exp(-((aa-.62)/.26)**2-((zz_-q+6)/15)**2))                                   # muscle under each raised limb
    r=r*(1+.16*np.exp(-((aa-2.0)/.4)**2-((zz_-322)/20)**2)); rb=np.abs(((zz_/11+.3*np.sin(zz_*.05))%1)-.5)*2; r=r*(1+.045*sm(.2,.9,rb)*(np.exp(-((aa-1.02)/.2)**4)+np.exp(-((aa-2.12)/.22)**4))); r=r*(1+.05*noise(np.stack([np.cos(ang)*30,np.sin(ang)*30,zz_],-1),.035,3,9)); return np.stack([np.sin(ang)*r*.94,np.cos(ang)*r*tall(z),z+0*r],-1)
n=300; zz=np.linspace(Z0,Z1+8,n); S=40; a=np.linspace(0,2*np.pi,S,endpoint=False); Zg,A=np.meshgrid(zz,a,indexing='ij'); UV=np.stack([Zg,A/(2*np.pi)],-1)
def licht(p,s,w): q=p*V(1,1,.6)*s; q=q+np.stack([noise(q,1.1,2,1),noise(q,1.1,2,2),noise(q,1.1,2,3)],-1)*.6; return np.exp(-(noise(q,1.,2,7)/w)**2)
def paint(p,x,n_):
    v=np.minimum(x[:,1]%1,1-x[:,1]%1)*2; an=v*np.pi; hol=np.exp(-((an-1.57)/.30)**2); c=K.skin(p,hol*.55,v); g=np.zeros(len(p))
    for cen,w in ((1.02,.17),(2.12,.20)):
        wv=noise(p,.045,2,4)*.09; to=np.abs(((p[:,2]/6.2+noise(p,.05,2,5)*.8)%1)-.5)*2; dd=np.abs(an-cen-wv)/w; m=sm(1.15,.75,dd+.30*to*sm(.3,1,dd)+.25*noise(p,.25,2,6)); c=lerp(c,lerp(K.seam*.80,K.bone*.66,sm(.75,.2,dd+noise(p,.08,2,8)*.5)[:,None])*(.72+.28*to)[:,None]*(1-.4*sm(.15,.45,noise(p,.5,2,3)))[:,None],(m*sm(-560,-420,p[:,2])*lerp(.35,.92,sm(-.45,.15,noise(p*V(1,1,.4),.07,3,12))))[:,None]*1.); 
    b=sm(2.45,2.62,an); c=lerp(c,lerp(K.tan*.62,K.tan*.28,sm(.7,.95,np.abs(((p[:,2]/8.5)%1)-.5)*2)[:,None]),(b*.9)[:,None])
    br=licht(p,.030,.045)*(1-sm(.95,1.25,an))*sm(-420,-200,p[:,2])*.4; d=np.abs(an-1.0-noise(p,.012,2,31)*.16); L=(np.exp(-(d/.030)**2)*.62+np.exp(-(d/.11)**2)*.22)*(.72+.28*noise(p,.02,2,33))*sm(-520,-300,p[:,2])+br*.10; c=lerp(c,hx('#b9c8d6')*.7,(np.clip(L,0,1)*.5)[:,None]); return c,L*.55
B.grid(surf(A,Zg),UV,paint,close=True,flip=True,hard=.42,bones=['spine'],smooth=True)
# plates in the hollow between the seams, big in the chest, small down the tail
for sg in (-1,1):
    z=404.; P=[];N=[];AL=[]; Ls=[]
    while z>-430: r=rad(z); P.append(surf(sg*1.56,z)*V(.985,1,1)); N.append(V(sg,0,0)); AL.append(V(0,rng.uniform(.25,.5),1)); Ls.append(r); z-=r*.50+1.5
    for p,nn,al,r in zip(P,N,AL,Ls): K.plates([p],[nn],[al],r*.66*rng.uniform(.8,1.1),r*.30,['spine'],glow=.7)
z=300.
while z>-520:                                                                                                                  # a row of hooks down the back
    r=rad(z); K.claw(surf(0,z)-V(0,2,0),(0,0,-1),(0,1,0),r*lerp(1.5,.95,sm(300,-400,z)),r*.26,['spine']); z-=r*1.05+7
# raised back limbs: her lightning rods; two clawed arms under the chest
for i,(z,L) in enumerate(((338,190),(296,168),(246,205),(186,150),(120,128),(48,104))):
    for sg,nm in ((1,'L'),(-1,'R')):
        b=surf(sg*.62,z)*V(.8,.86,1); o=unit(V(sg*.62,1,-.10)); P=[b,b+o*L*.34,b+o*L*.60+V(sg*L*.06,L*.05,-L*.16),b+o*L*.74+V(sg*L*.02,L*.10,-L*.46),b+o*L*.70+V(-sg*L*.02,L*.05,-L*.86)]; K.limb(f'rod{i}{nm}',P,np.array([8.5,6.2,4.6,2.9,.2])*L/190,pz(z),1.,tip=.30)
for sg,nm in ((1,'L'),(-1,'R')):
    b=surf(sg*2.0,322)*V(.8,.9,1); P=[b,b+V(sg*34,-26,-18),b+V(sg*44,-66,20),b+V(sg*36,-96,34)]; K.limb('arm'+nm,P,[8,5.2,3.6,3.2],pz(322)); w=B.chains['arm'+nm][0]+3
    for k,(dx,dy,dz,l) in enumerate(((.5,-.55,.9,44),(.05,-.75,.95,50),(-.4,-.55,.95,42),(.3,-.5,-.75,28))):
        d=V(sg*dx,dy,dz); d=unit(d); q=P[3]; K.limb(f'fing{nm}{k}',[q,q+d*l*.45,q+d*l*.78+V(0,-l*.10,0),q+d*l*.92+V(-sg*l*.05,-l*.34,-l*.06)],[2.6,2.0,1.4,.1],w,.6,spur=False,sides=6)
# tail: a ragged oar above and below
def oar(sg,L):
    r=B.chains['spine'][0]; m=26; zt=np.linspace(-600,-400,m); h=np.sin(np.linspace(0,1,m)**.65*np.pi)**.8*L; G=np.stack([np.stack([0*zt,sg*(rad(zt)*tall(zt)*.7+h*t),zt-26*t*t*(h/L)],-1) for t in np.linspace(0,1,8)],1)
    def q(p,x,n_): u,v=x[:,0],x[:,1]; ve=np.exp(-((np.abs(((u*13)%1)-.5)*2)/.22)**2); c=lerp(K.hide*1.3,K.seam*.62,sm(.1,1,v)[:,None]); c=lerp(c,K.bone*.6,(ve*.5)[:,None]); return c,np.where(v>.78+.2*ve+noise(p,.2,2)*.08,-1.,ve*.25*v)
    B.grid(G,np.stack(np.meshgrid(np.linspace(0,1,m),np.linspace(0,1,8),indexing='ij'),-1),q,both=True,bones=['spine'],hard=.5,cell=1.8)
oar(1,46); oar(-1,38)
K.head((0,0,428),1.0,59,legs=5,leglen=1.15,crest=1.15,whips=2,whiplen=250)
B.save('/tmp/L/out/lotan')
