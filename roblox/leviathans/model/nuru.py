"""Nuru, the Drowning Lantern: the southern deep. A walking lighthouse of shell; the harbour you see at night in the open sea is the tips of her arms."""
from seakin import *
rng=np.random.default_rng(31); B=Body(cell=2.3); K=Kin(B,seed=9,hide=hx('#191a22'),olive=hx('#33313a'),seam=hx('#8f93a6'),bone=hx('#b3a58a'),tan=hx('#5d4650'))
WINE,CREAM,INK=hx('#2e1a1c'),hx('#8d8370'),hx('#14131a'); B.chain('shell',[[0,150,-120],[0,110,-30]],[90,80]); B.chain('hood',[[0,34,20],[0,16,70],[0,0,112]],[58,50,40],1)
# ---- shell: a tight coil in the y-z plane, mouth forwards ------------------------------------------------------------------------------------------
n=230; S=40; th=np.linspace(0,2.62*2*np.pi,n); g=.182; R=np.exp(g*(th-th[-1])); cy,cz=150.,-46.; ph=np.linspace(0,2*np.pi,S,endpoint=False); A0=.36
Rc=138*R; r=84*R; ang=A0-(th[-1]-th); cen=np.stack([0*th,cy-Rc*np.cos(ang),cz+Rc*np.sin(ang)],-1)
def ringp(i): o=unit(cen[i]-V(0,cy,cz)); side=V(1,0,0); return o,side
kn=1+.055*np.abs(np.sin(th*7.5))+.018*np.sin(th*41); Q=np.array([[cen[i]+(ringp(i)[0]*math.cos(q)*1.02*(1+.10*max(math.cos(q),0)**6)+V(1,0,0)*math.sin(q)*.98)*r[i]*(kn[i]) for q in ph] for i in range(n)]); UV=np.stack(np.meshgrid(th,ph/(2*np.pi),indexing='ij'),-1)
gw=Q-np.array([cen[i] for i in range(n)])[:,None]; w_=noise(Q,.022,3,2)*.5; tq=UV[...,0]; back_=np.minimum(UV[...,1],1-UV[...,1])*2
step=lambda t,k,w=0.: ((t*k+w)%1)                                                                                                # one season's growth: rises slowly, ends in a worn step
crust=sm(.20,.40,noise(Q,.03,4,33)+.12*sm(.7,.1,back_)); lump=1-cells(Q+noise(Q,.2,2,51)[...,None]*4,.30)[...,0]*1.5
Q=Q+gw*(.055*step(tq,5.,w_*1.2)+.016*step(tq,17.,w_*4))[...,None]*(1-.6*crust)[...,None]+gw/np.maximum(np.linalg.norm(gw,axis=-1,keepdims=True),1)*(crust*(2.2+3.4*np.clip(lump,0,1)))[...,None]
def shell(p,x,n_):
    t,v=x[:,0],np.minimum(x[:,1]%1,1-x[:,1]%1)*2; w=noise(p,.022,3,2)*.5; g1=step(t,5.,w*1.2); g2=step(t,17.,w*4); g3=step(t,61.,w*14); age=noise(p,.05,2,3)
    c=lerp(hx('#6f6656'),hx('#9a9079'),sm(-.5,.5,age)[:,None]); c=lerp(c,WINE*1.35,(sm(.35,.95,g1)*.55*(.6+.4*sm(-.3,.3,noise(p*V(1,1,1),.09,2,17)))*(1-sm(.6,.95,v)))[:,None])
    c=c*(1-.55*sm(.88,.98,g1)-.30*sm(.80,.97,g2)-.16*sm(.6,.95,g3))[:,None]; c=lerp(c,CREAM*1.15,(sm(.14,.02,g1)*.45)[:,None])
    al=sm(.05,.5,noise(p,.045,3,5)+n_[:,1]*.45-.14); c=lerp(c,hx('#39422c')*.9,(al*.72)[:,None])
    k=sm(.20,.40,noise(p,.03,4,33)+.12*sm(.7,.1,v)); ce=cells(p+noise(p,.2,2,51)[:,None]*4,.30); lime=lerp(hx('#a7a290'),hx('#d2ccb8'),sm(.5,.1,ce[:,0])[:,None])*(1-.6*sm(.16,.04,ce[:,1]-ce[:,0]))[:,None]*(.75+.5*noise(p,.07,3,9))[:,None]; c=lerp(c,lime*.78,(k*.72)[:,None])
    return lerp(c,INK,(sm(.3,.65,noise(p,.02,2,21))*.35)[:,None]),0.
B.grid(Q,UV,shell,close=True,flip=True,hard=.55,joint=0)
li=Q[-1]; ln=np.array([li,li+(li-cen[-1])*.07+V(0,2,9),(cen[-1]+(li-cen[-1])*.80)+V(0,1,2),(cen[-1]+(li-cen[-1])*.55)+V(0,-8,-40)]); B.grid(ln,np.stack(np.meshgrid(np.arange(4)/3.,ph/(2*np.pi),indexing='ij'),-1),lambda p,x,n_:(lerp(CREAM*.9,INK,sm(.3,.9,x[:,0])[:,None]),0.),close=True,flip=True,joint=1)
# spires along the coil: what sank and stuck. Broken masts, a chapel, chains of lamps nobody lit
def st(p,x,n): return lerp(lerp(hx('#55524c'),hx('#8f897a'),sm(-.5,.5,noise(p,.2,3,3))[:,None]),hx('#39422c'),(sm(.1,.5,noise(p,.1,2,5))*.7)[:,None]),0.
for i,sc in ((n-66,1.0),(n-92,.7),(n-47,.62),(n-117,.55)):
    o=unit(cen[i]-V(0,cy,cz)); b=cen[i]+o*r[i]*1.05; t=unit(np.cross(V(1,0,0),o)); Rm=np.stack([V(1,0,0),o,np.cross(V(1,0,0),o)],-1); 
    for k,(w,h) in enumerate(((26,16),(20,22),(13,22))): slab(B,b+o*sum((8,26,46)[:k+1][-1:])*sc,V(w,h,w)*sc,st,Rm,taper=.93,jit=.05,rng=rng,joint=0)
    slab(B,b+o*72*sc,V(13,32,13)*sc,st,Rm,taper=.06,joint=0)
    for a in (-1,1):
        for c_ in (-1,1): slab(B,b+o*40*sc+V(a*12,0,0)*sc+t*c_*12*sc,V(5,34,5)*sc,st,Rm,taper=.1,joint=0)
for i in range(12):
    j=int(rng.uniform(n-137,n-23)); q=rng.uniform(-1.1,1.1); o=ringp(j)[0]*math.cos(q)+V(1,0,0)*math.sin(q); b=cen[j]+o*r[j]; L=rng.uniform(26,64); d=unit(o+V(*rng.uniform(-.4,.4,3))); tube(B,[[*(b-d*3),2.0],[*(b+d*L*.6),1.5],[*(b+d*L),.5]],lambda u,v,p,n_:(np.tile(hx('#3a2e26'),(len(p),1)),0.),n=4,sides=5,joint=0)
# ---- hood and head ---------------------------------------------------------------------------------------------------------------------------------
C=Clay((-120,-76,-70),(120,140,196),2.0); C.ball((0,34,-6),(70,64,56),14); C.ball((0,22,52),(66,54,58),20); C.ball((0,2,104),(50,42,40),18); C.chain([[0,82,-20,18],[0,78,40,17],[0,52,92,12],[0,28,122,7]],16,n=10,sq=(1.7,1,1))
for s in (-1,1): C.ball((s*58,20,78),(22,24,25),14); C.ball((s*78,20,80),(12,14.5,17),4,cut=True); C.chain([[s*36,64,30,11],[s*60,46,76,8],[s*56,28,108,5]],10,n=8); C.chain([[s*40,86,-20,9],[s*64,104,-46,6],[s*82,112,-66,2.4]],8,n=8,sq=(1,.7,1))
C.ball((0,-12,150),(24,22,30),8,cut=True); C.bake(); C.push(lambda p:3.2*noise(p,.045,3,2)+2.0*np.sin(p[:,2]*.30+noise(p,.03,2,6)*5)*sm(-.2,.3,noise(p,.02,2,16))+1.9*(cells(p,.075)[:,1]-cells(p,.075)[:,0]-.35))
def hood(p,n_,sh):
    v=np.clip(.55-(p[:,1]-20)/130,0,1); c=K.skin(p,sh*0,v,2.); w=noise(p,.03,3,5); c=lerp(c,WINE*.8,(sm(.0,.6,w)*sm(20,60,p[:,1])*.7)[:,None]); c=lerp(c,K.seam*.8,(np.exp(-(noise(p*V(1,1,.5),.045,2,8)/.05)**2)*.13)[:,None]); d=np.hypot(np.hypot(p[:,1]-20,p[:,2]-80),(np.abs(p[:,0])-66)*.8); c=lerp(c,CREAM*.7,(np.exp(-((d-23)/3.)**2)*.6)[:,None]); return c*(1-.6*sh)[:,None],0.
B.clay(C,8000,hood,bones=['hood'],hard=.55,cell=2.)
for s in (-1,1):                                                                                                                                  # great eye: a bent slit in a drowned lamp
    e=V(s*67,20,80); t=np.linspace(0,np.pi,9); q=np.linspace(0,2*np.pi,20,endpoint=False); Tm,Pm=np.meshgrid(t,q,indexing='ij'); G=e+np.stack([np.cos(Tm)*11*s,np.sin(Tm)*np.cos(Pm)*14,np.sin(Tm)*np.sin(Pm)*16.5],-1)
    def eye(p,x,n_,e=e): d=p-e; y=d[:,1]/14; z=d[:,2]/16.5; sl=np.exp(-((y+.42*np.cos(z*4.2)-.12)/.17)**2)*(np.abs(z)<.78); r=np.hypot(y,z); c=lerp(hx('#e9d9a0'),hx('#6d6338'),sm(.2,.95,r+.2*noise(p,.5,2))[:,None]); return lerp(c,V(.005,.005,.01),np.clip(sl*1.4,0,1)[:,None]),np.where(sl>.35,0,.75*(1-sm(.5,1,r)))
    B.grid(G,np.stack([Tm,Pm],-1),eye,close=True,flip=s<0,joint=B.chains['hood'][0]+1,cell=1.2)
# ---- ten arms: rows of cups become rows of lamps towards the tip; two long ones carry a caged lantern -------------------------------------------------
def armp(u,v,p,n_):
    t=np.minimum(v,1-v)*2; c=K.skin(p,np.zeros(len(u)),1-t,1.6); c=lerp(c,WINE*.75,(sm(-.1,.5,noise(p,.05,2,4))*(1-sm(.4,.7,t))*.7)[:,None]); c=lerp(c,CREAM*.55,(sm(.62,.78,t)*.8)[:,None]); return c,0.
heads=[]
for k in range(12):
    lamp=k>=10; a=((k+.5)/10*2*np.pi) if not lamp else (1.25 if k==10 else -1.25); o=V(math.sin(a),math.cos(a),0); L=430 if lamp else rng.uniform(300,345); r0=9.5 if lamp else 17.; b=V(0,-10,122)+o*V(27,24,0); m=17; u=np.linspace(0,1,m); P=b+V(0,0,1)*(L*.80*np.sin(u*1.5)/1.0)[:,None]*.95+o*(L*(.36*u+.22*u*u))[:,None]; rr=r0*np.interp(u,[0,.12,.5,.85,1],[1.1,1,.62,.28,.10 if not lamp else .30]); nm=f'arm{k}'; B.chain(nm,P,rr*.9,B.chains['hood'][0]+2)
    tube(B,np.c_[P,rr],armp,n=46,sides=10,up=o,bones=[nm],hard=.5,cell=2.); t_,N,Sd=carry(curve(P,140),o); Pc=curve(P,140); rc=np.interp(np.linspace(0,1,140),u,rr)
    if not lamp:
        i=7
        while i<136:
            rad_=max(rc[i]*.40,1.0); near=sm(40,120,i)*(rng.uniform(.25,1.) if rng.random()>.38 else .0)
            for s in (-1,1):
                c0=Pc[i]-N[i]*rc[i]*.86+Sd[i]*s*rc[i]*.40; ph_=np.linspace(0,2*np.pi,8,endpoint=False); G=np.stack([c0+(t_[i]*np.cos(ph_)[:,None]+Sd[i]*np.sin(ph_)[:,None])*rad_*q-N[i]*h*rad_ for q,h in ((1.0,-.2),(1.05,.55),(.62,.60),(.0,.15))]); B.grid(G,np.stack(np.meshgrid(np.arange(4)/3.,ph_/(2*np.pi),indexing='ij'),-1),lambda p,x,n_,near=near:(lerp(CREAM*.85,V(.55,.85,.9),(sm(.55,1,x[:,0])*near)[:,None]),sm(.5,1,x[:,0])*near*.95),close=True,flip=True,bones=[nm],cell=2.4)
            i+=max(2,int(rad_*1.05))
        for q in range(2,5): K.claw(Pc[q*20]+N[q*20]*rc[q*20]*.7,t_[q*20],N[q*20],16,4,[nm],1.5)
    else:
        e=P[-1]; d=unit(P[-1]-P[-2]); K_=B.chains[nm][0]+m-1; C2=np.linspace(0,1,9); pr=np.array([.3,.75,1,1.05,1,.9,.7,.4,.02])*15; f1=unit(np.cross(d,V(0,1,0))); f2=np.cross(d,f1); ph_=np.linspace(0,2*np.pi,12,endpoint=False); G=np.array([[e+d*(4+C2[i]*46)+(f1*math.cos(q)+f2*math.sin(q))*pr[i] for q in ph_] for i in range(9)]); B.grid(G,np.stack(np.meshgrid(C2,ph_/(2*np.pi),indexing='ij'),-1),lambda p,x,n_:(np.tile(V(.75,.95,.92),(len(p),1)),.75+.25*np.sin(x[:,0]*9)),close=True,joint=K_,flip=True)
        for q in range(6): h=(f1*math.cos(q*1.047)+f2*math.sin(q*1.047)); tube(B,[[*(e+d*-3),4.4],[*(e+h*17+d*10),3.0],[*(e+h*21+d*32),2.2],[*(e+h*8+d*62),.1]],lambda u,v,p,n_:(lerp(INK*1.4,K.bone*.8,sm(.3,1,u)[:,None]),0.),n=9,sides=5,joint=K_)
# webs between the arm roots
# mouth: the family's jointed legs, hidden in the ring of arms
for k in range(6):
    a=k/6*2*np.pi+.5; o=V(math.sin(a),math.cos(a),0); b=V(0,-12,128)+o*13; K.limb(f'mouth{k}',[b,b+o*17+V(0,0,26),b+o*13+V(0,0,56),b-o*2+V(0,0,78)],[5,3.8,2.7,.2],B.chains['hood'][0]+2,1.2,sides=6)
B.save('/tmp/L/out/nuru')
