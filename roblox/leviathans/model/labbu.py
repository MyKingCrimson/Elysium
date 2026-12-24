"""Labbu, the Ring of Stones: the Eastern Reefs. At low tide a circle of old standing stones on the dry reef; at high tide a mouth. Drawn mouth up,
the long body straight down into its hole."""
from seakin import *
rng=np.random.default_rng(41); B=Body(cell=2.0); K=Kin(B,seed=12,olive=hx('#454235'),tan=hx('#8a7a62'))
CORAL,ROSE,LIME,ROCK,WEED=[hx(c) for c in ('#a3826f','#7d5557','#b6ae97','#4f5250','#474f30')]
ys=np.linspace(-380,-30,16); Rm=112.
def rad(y): return np.interp(y,[-380,-260,-120,-50,0,14],[26,50,72,92,112,118])
B.chain('spine',np.c_[ys*0,ys,ys*0],rad(ys)*.9)
# ---- body: ringed column, each ring a plate that overlaps the next, light slits between ------------------------------------------------------------------
n=170; yy=np.linspace(-386,8,n); S=44; ph=np.linspace(0,2*np.pi,S,endpoint=False); seg=26.; saw=((yy%seg)/seg); r=rad(yy)*(1+.10*saw**2.2); r=r[:,None]*(1+.035*np.cos(ph*13)[None]*np.clip(saw[:,None]*1.4,0,1)); Q=np.stack([np.sin(ph)[None]*r,np.repeat(yy[:,None],S,1),np.cos(ph)[None]*r],-1)
def col(p,x,n_):
    s=(p[:,1]%seg)/seg; c=K.skin(p,np.zeros(len(p)),np.full(len(p),.35),2.2); c=lerp(c,K.seam*.62,(sm(.72,.95,s)*.5*sm(-.3,.4,noise(p,.05,2,9)))[:,None]); up=sm(-90,-10,p[:,1]+noise(p,.03,3,2)*40); rk=lerp(ROCK*.6,CORAL*.8,sm(-.3,.5,noise(p,.06,3,4))[:,None]); c=lerp(c,rk,(up*.9)[:,None]); g=np.exp(-((s-.06)/.05)**2)*(1-up)*.38*sm(-.35,.35,noise(p,.045,2,17)); c=lerp(c,DARK,(np.exp(-((s-.03)/.06)**2)*.8)[:,None]); return c,g
B.grid(Q,np.stack(np.meshgrid(yy,ph/(2*np.pi),indexing='ij'),-1),col,close=True,flip=False,bones=['spine'],hard=.5)
# ---- the reef lip ----------------------------------------------------------------------------------------------------------------------------------------------
C=Clay((-176,-70,-176),(176,44,176),2.2); 
for k in range(40): a=k/40*2*np.pi; b=(k+1)/40*2*np.pi; C.cone((math.sin(a)*122,-14,math.cos(a)*122),(math.sin(b)*122,-14,math.cos(b)*122),25,25,8,sq=(1,.8,1))
for k in range(34): a=rng.uniform(0,6.28); q=rng.uniform(104,146); C.ball((math.sin(a)*q,rng.uniform(-8,6),math.cos(a)*q),V(*rng.uniform(9,21,3))*V(1,.7,1),9)
C.bake(); C.push(lambda p:3.4*noise(p,.05,3,2)+2.4*(cells(p,.06)[:,1]-cells(p,.06)[:,0]-.3)+1.2*noise(p,.2,2,3))
def reef(p,n,sh):
    c=lerp(ROCK*.55,ROCK*1.1,sm(-.4,.5,noise(p,.07,3,3))[:,None]); q=noise(p,.045,3,8); c=lerp(c,CORAL*.75,(sm(.05,.35,q)*.8)[:,None]); c=lerp(c,ROSE*.7,(sm(.1,.4,noise(p,.06,3,14))*.8)[:,None]); c=lerp(c,WEED,(sm(.55,.85,n[:,1])*sm(-.2,.3,noise(p,.05,2,5))*.75)[:,None]); ba=cells(p,.22)[:,0]; c=lerp(c,LIME*.9,((ba<.26)&(noise(p,.04,2,9)>.2))[:,None]*.45); return c*(1-.65*sh)[:,None],0.
B.clay(C,9000,reef,joint=15,hard=.72,cell=1.9)
# ---- throat: rows of plates spiralling down, light behind the last ring -----------------------------------------------------------------------------------------
m=26; t=np.linspace(0,1,m); rr=np.interp(t,[0,.15,.6,1],[104,92,52,20]); yt=np.interp(t,[0,.1,1],[4,-10,-210]); G=np.stack([np.sin(ph)[None]*rr[:,None],np.repeat(yt[:,None],S,1),np.cos(ph)[None]*rr[:,None]],-1)
B.grid(G,np.stack(np.meshgrid(t,ph/(2*np.pi),indexing='ij'),-1),lambda p,x,n_:(lerp(hx('#3d3036')*.8,DARK*.6,sm(.0,.7,x[:,0])[:,None])*(.7+.5*noise(p*V(1,.4,1),.12,2,3))[:,None],sm(.80,1,x[:,0])*.35),close=True,flip=False,bones=['spine'],cell=2.6)
for row in range(9):
    u=.06+row*.082; R=np.interp(u,t,rr); y=np.interp(u,t,yt); N=int(34-row*2)
    for k in range(N):
        a=(k+row*.5)/N*2*np.pi; o=V(math.sin(a),0,math.cos(a)); L=lerp(26,12,row/8)*rng.uniform(.85,1.15); b=V(0,y,0)+o*R; tube(B,[[*b,3.9-.22*row],[*(b-o*L*.6+V(0,L*.12,0)),2.7-.15*row],[*(b-o*L*.95+V(0,-L*.35,0)),.1]],lambda u_,v,p,n_:(lerp(K.tan*.35,K.bone*.62,sm(0,.6,u_)[:,None]),0.),n=5,sides=5,bones=['spine'],cell=2.4)
# ---- the standing stones: thirteen mouth legs, crusted with a thousand years of reef ----------------------------------------------------------------------------
for k in range(13):
    a=k/13*2*np.pi+.12; o=V(math.sin(a),0,math.cos(a)); H=rng.uniform(128,196)*(1.12 if k%3==0 else 1); b=o*118+V(0,-16,0); sd=V(math.cos(a),0,-math.sin(a)); tw=rng.uniform(-.09,.09); P=np.array([b,b+o*H*.10+V(0,H*.42,0)+sd*tw*H,b+o*H*.02+V(0,H*.80,0)+sd*tw*H*1.5,b-o*H*.26+V(0,H*1.02,0)+sd*tw*H*1.2]); w=rng.uniform(15,20); R=np.array([w,w*.88,w*.55,.5]); nm=f'stone{k}'; B.chain(nm,P,R*.9,15); 
    def stone(u,v,p,n_,k=k):
        c=lerp(ROCK*.6,ROCK*1.2,sm(-.4,.5,noise(p*V(1,.35,1),.08,3,3+k))[:,None]); c=lerp(c,CORAL*.62,(sm(.05,.4,noise(p,.06,3,20+k))*(1-sm(.35,.75,u))*.85)[:,None]); c=lerp(c,WEED,(sm(-.1,.4,noise(p,.05,2,40+k))*(1-sm(.2,.55,u))*.7)[:,None]); ba=cells(p,.26)[:,0]; c=lerp(c,LIME*.95,((ba<.30)&(noise(p,.05,2,30+k)>.22)&(u<.72))[:,None]*.42); tip=sm(.62,.86,u+noise(p,.1,2,5)*.08); c=lerp(c,lerp(K.hide*1.4,K.bone*.9,sm(.75,1,u)[:,None]),tip[:,None]); jn=np.exp(-((u-.42)/.018)**2)+np.exp(-((u-.79)/.014)**2); c=lerp(c,DARK,(np.clip(jn,0,1)*.7)[:,None]); return c,0.
    ks=1+rng.uniform(-.13,.13,(40,9)); tube(B,np.c_[P,R],stone,n=60,sides=16,up=o,bones=[nm],hard=.6,sq=.78,rf=lambda u,v,k=k:(1+.13*noise(np.stack([np.cos(v*6.283)*2.2,np.sin(v*6.283)*2.2,u*9],-1),1.,3,60+k)+.05*np.sin(v*6.283*5+u*3)*(1-u))*(1+.10*np.exp(-((u-.42)/.04)**2)),cell=1.7)
    for q in range(5): u=rng.uniform(.06,.62); c0=curve(P,30)[int(u*29)]; d=unit(o*rng.uniform(-1,1)+sd*rng.uniform(-1,1)+V(0,.3,0)); s0=w*.62; blade(B,c0+d*s0*.8,unit(d+V(0,.35,0)),sd+V(0,.2,0),rng.uniform(12,26),rng.uniform(12,24),lambda u,v,p:(lerp(ROSE*.6,CORAL*.95,sm(.1,1,u)[:,None]),np.where(np.abs(np.sin(v*9+u*14))*u>.93,-1.,0.)),shape=(.3,.8,1.,.9,.5),bones=[nm],cell=1.6)
for k in range(5):
    a=(k+.35)/5*2*np.pi; o=V(math.sin(a),0,math.cos(a)); sd=V(math.cos(a),0,-math.sin(a)); u=np.linspace(0,1,13); P=o*(128+330*u)[:,None]+sd*(38*np.sin(u*6+k))[:,None]+V(0,1,0)*(10+26*np.sin(u*9+k)*(1-u)-10*u)[:,None]; K.whip(f'whip{k}',P,3.4,15,2.,n=26)
B.save('/tmp/L/out/labbu')
