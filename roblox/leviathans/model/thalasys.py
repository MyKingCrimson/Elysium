"""One form of the goddess, traced from the owner's official drawing: bowed head under one flat webbed crest, two wide looping feelers, arched chest over
a narrow waist, two long arms with great claws, four long smooth limbs hanging from the back, rib hooks, the opened flank with its rows of plates, heavy coils.
Drawing pixels (1500 tall) become studs by .48. Only ever seen far off, against the light."""
from seakin import *
rng=np.random.default_rng(8); B=Body(cell=2.6); K=Kin(B,seed=20,olive=hx('#3c4331')); Z0,Z1=-900.,330.; U=.48
def rad(z): return np.interp(z,[-900,-760,-560,-300,-140,-67,5,60,105,140,167,190,215,245,272,300,330],[4,24,50,62,64,57,55,53,45,33,28,32,40,43,38,24,17])
def tall(z): return np.interp(z,[-900,-300,60,167,235,330],[1,1.02,1.12,1.0,1.18,1.05])
zs=np.linspace(Z0,Z1,56); B.chain('spine',np.c_[zs*0,zs*0,zs],rad(zs)); pz=lambda z:int(np.argmin(np.abs(zs-z)))
def surf(ang,z): r=rad(z)*bodyring(np.asarray(ang,float),keel=.08); return np.stack([np.sin(ang)*r*.92,np.cos(ang)*r*tall(z),z+0*r],-1)
n=170; zz=np.linspace(Z0,Z1+8,n); S=28; a=np.linspace(0,2*np.pi,S,endpoint=False); Zg,A=np.meshgrid(zz,a,indexing='ij')
def paint(p,x,n_):
    an=np.minimum(x[:,1]%1,1-x[:,1]%1)*2*np.pi; hol=np.exp(-((an-1.57)/.30)**2); c=K.skin(p,hol*.6,an/np.pi,2.)
    for cen,w in ((1.02,.19),(2.12,.24)): m=np.exp(-(np.abs(an-cen-noise(p,.03,2,4)*.22)/w)**4)*sm(175,110,p[:,2]); ns=noise(p,.045,3,int(cen*9)); c=lerp(c,lerp(K.seam*.95,K.bone*.72,sm(-.2,.35,noise(p,.03,3,5))[:,None])*(.72+.28*sm(.1,.6,np.abs(((p[:,2]/11+ns*.6)%1)-.5)*2))[:,None],(m*sm(-.50,.10,ns+.12)*.62)[:,None])
    m=np.exp(-((np.abs(an-1.9-.3*np.sin(p[:,2]*.03)))/.045)**2)*sm(170,200,p[:,2])*sm(300,270,p[:,2]); c=lerp(c,K.seam*.9,(m*.7)[:,None]); return c,0.
B.grid(surf(A,Zg),np.stack([Zg,A/(2*np.pi)],-1),paint,close=True,flip=True,hard=.42,bones=['spine'])
for sg in (-1,1):
    z=95.
    while z>-700: r=rad(z); K.plates([surf(sg*1.56,z)*V(.985,1,1)],[V(sg,0,0)],[V(0,.3,1)],r*.70,r*.26,['spine'],1.6,glow=.8); z-=r*.36+2
for i,z in enumerate((272,259,246,233,220)):                                                                       # the rib hooks on the back
    b=surf(0,z)-V(0,3,0); L=[34,38,38,34,26][i]; tube(B,[[*b,6.5],[*(b+V(0,L*.5,-2)),5.6],[*(b+V(0,L*.95,4)),3.6],[*(b+V(0,L*1.12,13)),.2]],lambda u,v,p,n_:(lerp(K.hide,K.bone*.55,sm(.4,1,u)[:,None]),0.),n=12,sides=6,bones=['spine'],cell=2)
def arc(name,P,R,par):                                                                                                 # one long smooth limb, no branches
    P=curve(np.c_[np.asarray(P,float),R],9); B.chain(name,P[:,:3],P[:,3]*.8,par); q=curve(P,34); f=K.limbp(1.8,0.,1)
    tube(B,q,lambda u,v,p,n_:(f(u*.94,v,p,n_)[0]*(.8+.2*np.sin(v*25))[:,None],0.),n=34,sides=8,bones=[name],hard=.35,cell=2.4)
def at(px,py,th,sx): c,s_=math.cos(th),math.sin(th); return V(sx,(c*px-s_*py)*U,-(s_*px+c*py)*U)                                                                       # from a root: right of the drawing is the back, down is the tail
for nm,sg,k in (('L',1,1.),('R',-1,.92)):
    b=surf(sg*.55,276)*V(.8,.86,1); arc('back0'+nm,[b,b+at(70,0,-.12,sg*10)*k,b+at(150,30,-.12,sg*20)*k,b+at(215,82,-.12,sg*22)*k],[13,9.5,6.5,.4],pz(276))
b=surf(-.5,226)*V(.8,.86,1); arc('back1R',[b,b+at(80,40,.24,-8),b+at(142,70,.24,-14),b+at(240,215,.24,-20),b+at(300,350,.24,-20),b+at(322,470,.24,-16)],[15,12.5,11,7.5,5,.4],pz(226))
b=surf(1.25,205)*V(.8,.86,1); arc('back1L',[b,b+at(24,70,.24,34),b+at(48,160,.24,46),b+at(100,320,.24,48),b+at(150,400,.24,44),b+at(222,436,.24,38)],[13,11,9.5,7,4.6,.4],pz(205))
for sg,nm,P in ((1,'L',[(0,0),(-95,165),(-112,232),(-108,262)]),(-1,'R',[(0,0),(-40,28),(-92,-6),(-118,-28)])):          # the two arms: one hangs, one is raised
    b=surf(sg*2.35,170)*V(.85,.9,1); q=[b+at(x,y,.40,sg*(8+i*9)) for i,(x,y) in enumerate(P)]; K.limb('arm'+nm,q,[13,8.5,6.4,6.2],pz(170),1.6); w=B.chains['arm'+nm][0]+3
    F=[(-22,70,72,20),(4,82,86,34),(34,62,74,34),(44,-18,66,-30)] if sg>0 else [(-46,-46,62,-22),(-22,-66,66,-34),(10,-58,56,-26),(40,-14,58,-4)]
    for k,(x,y,l,h) in enumerate(F): d=unit(at(x,y,.40,0)/U/np.hypot(x,y)+V(sg*(k-1.5)*.20,0,0)); c=q[3]; L=l*U*1.75; side=unit(np.cross(d,V(1,0,0)))*(1 if sg>0 else -1); K.limb(f'fing{nm}{k}',[c,c+d*L*.42+side*L*.10,c+d*L*.78+side*L*.02,c+d*L*.98-side*L*.26],[4.8,3.7,2.7,.2],w,1.,spur=False,sides=6)
f=.76; O=V(0,0,336); sk=K.head(O,f,55,legs=5,leglen=1.15,crest=0,whips=0)
# crest and feelers, traced in the head's own plane: o is the nape, d points down the snout
def hd(px,py,x=0.): o=np.array([388.,196.]); d=np.array([-.928,.371]); u=np.array([-.371,-.928]); q=np.array([px,py])-o; return O+V(x,q@u/1.5*f+3*f,q@d/1.5*f)
edge=[(352,150),(385,122),(420,88),(466,64),(515,47),(470,76),(440,92),(430,113),(462,103),(494,97),(521,104),(496,110),(503,132),(530,155),(562,166),(610,158),(660,152),(700,160),(738,182),(690,176),(640,180),(590,196),(548,208),(520,228),(488,236),(452,208),(440,212)]
E_=np.array(edge,float); m=len(edge); tt=np.linspace(0,1,m); base=np.stack([np.interp(tt,[0,.35,.7,1],[338,372,398,410]),np.interp(tt,[0,.35,.7,1],[172,162,178,226])],1); V_=np.linspace(0,1,9)
def fin(p,x,n_):
    u,v=x[:,0],x[:,1]; c=lerp(K.hide*1.05,K.olive*.55,sm(-.2,.5,noise(p,.05,3,9))[:,None]); ray=np.exp(-((np.abs(((u*9+noise(p,.03,2,3)*.35)%1)-.5)*2-0)/.16)**2); c=lerp(c,K.hide*1.9,(ray*.5*(1-v))[:,None]); c=lerp(c,K.bone*.3,(sm(.9,1,v)*.35)[:,None]); return c,0.
for sg in (-1,1):
    G=np.array([[hd(*(base[i]*(1-v)+E_[i]*v),sg*((1-v)**.8*13*math.sin(math.pi*min(1,max(.12,i/(m-1))))**.5+.25)*f) for v in V_] for i in range(m)]); B.grid(G,np.stack(np.meshgrid(tt,V_,indexing='ij'),-1),fin,flip=sg<0,joint=sk+1,hard=.6,cell=2.2)
    for i in range(9): p=hd(432+i*10,176-abs(i-5)*1.5+(i>5)*2-i*.4,sg*(10-i*.75)*f); tube(B,[[*(p-V(0,1.1,0)),.2],[*p,.95*(1-.06*i)],[*(p+V(0,1.1,0)),.2]],lambda u,v,P,n_:(np.tile(V(.16,.20,.20),(len(P),1)),.10),n=5,sides=6,joint=sk+1)
W0=[(232,206),(214,196),(180,191),(142,203),(112,232),(107,268),(130,300),(170,310),(222,298),(270,284),(316,270)]; W1=[(322,262),(296,306),(262,356),(232,404),(200,438),(150,460),(104,447),(74,412),(76,378),(98,344),(138,322)]
for sg,nm in ((1,'L'),(-1,'R')):
    for k,W in enumerate((W0,W1)): i=np.linspace(0,1,11); K.whip(f'whip{nm}{k}',[hd(x,y,sg*(6+(30 if sg<0 else 14)*math.sin(j/10*math.pi))*f) for j,(x,y) in enumerate(W)] if sg>0 else [hd(x+18*(j/10),y+(26 if k else -14)*(j/10),sg*(6+34*math.sin(j/10*math.pi))*f) for j,(x,y) in enumerate(W)],1.5*f,sk+2,f)
B.save('/tmp/L/out/thalasys')
