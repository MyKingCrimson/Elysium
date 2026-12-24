"""Shaqum, the White Silence: the ice waters of the north. She sleeps standing, blind, and hears a rope creak across a mile of ice. Her face is one
great listening dish; the mouth legs fold round it like the ribs of a fan. Drawn along z (head +z), she stands upright in the sea."""
from seakin import *
rng=np.random.default_rng(21); B=Body(cell=2.2); K=Kin(B,seed=6,hide=hx('#4f5e66'),olive=hx('#8d999a'),seam=hx('#c9d6d8'),bone=hx('#cfc7ae'),tan=hx('#a59c86')); Z0,Z1=-330.,190.
def rad(z): return np.interp(z,[-330,-290,-220,-120,0,90,150,190],[7,11,20,40,58,63,60,54])
zs=np.linspace(Z0,Z1,26); B.chain('spine',np.c_[zs*0,zs*0,zs],rad(zs)); pz=lambda z:int(np.argmin(np.abs(zs-z)))
ICEC,FROST,DEEP=hx('#cfe2ea'),hx('#eef4f4'),hx('#3d5661')
C=Clay((-150,-84,-352),(150,92,268),2.3); rows=[[0,0,z,rad(z)] for z in np.linspace(-330,190,24)]; C.chain(rows,14,sq=(1.,.94,1))
C.ball((0,-4,190),(66,64,46),18); C.ball((0,-4,262),(58,57,62),7,cut=True); C.ball((0,-4,206),(11,11,20),5,cut=True)                    # the dish and the throat behind it
for s in (-1,1): C.chain([[s*50,10,120,14],[s*46,14,40,13],[s*36,12,-60,9]],14,n=9); C.ball((s*52,-22,70),(18,16,40),14)
for i in range(7): C.cone((0,52-i*2.6,60-i*30),(0,58-i*3.6,44-i*30),7,3,8,sq=(.6,1,1))                                                       # knuckled spine
C.bake(); rib=lambda p: np.sin((np.abs(np.arctan2(p[:,0],-p[:,1])))*22)*1.6*sm(-.1,.25,-p[:,1]/60)*sm(-120,-60,p[:,2])*sm(165,130,p[:,2])
def dish(p): r=np.hypot(p[:,0],p[:,1]+4); a=np.arctan2(p[:,0],p[:,1]+4); return sm(170,185,p[:,2])*sm(66,56,r)*(1.8*np.sin(a*20)*sm(10,26,r)+1.3*np.sin(r*.55))
SC=[]                                                                                                                              # old wounds healed white: from keels, ice and harpoons
for a0,z0,a1,z1,w in ((1.9,120,1.2,-20,4.2),(1.55,60,1.75,-110,3.4),(2.3,40,1.5,-60,3.0),(1.1,-40,1.7,-170,3.2),(-1.9,110,-1.3,-30,4.),(-1.5,20,-1.9,-140,3.4),(1.35,140,1.9,70,3.),(1.45,133,2.0,60,2.6),(1.55,126,2.1,50,2.4),(.3,60,.8,-120,3.)):
    u=np.linspace(0,1,26); a_=a0+(a1-a0)*u+.05*np.sin(u*9+z0); z_=z0+(z1-z0)*u; SC.append((np.stack([np.sin(a_)*rad(z_),np.cos(a_)*rad(z_)*.94,z_],-1),w))
def scar(p):
    f=p.reshape(-1,3); o=np.zeros(len(f)); e=np.zeros(len(f))
    for S_,w in SC:
        m=(f[:,2]>S_[:,2].min()-14)&(f[:,2]<S_[:,2].max()+14); q=np.where(m)[0]
        if len(q)==0: continue
        d=np.min(np.stack([np.linalg.norm(f[q]-s_,axis=1) for s_ in curve(S_,60)]),0)+noise(f[q],.12,2,3)*1.6; o[q]=np.maximum(o[q],np.exp(-(d/w)**2)); e[q]=np.maximum(e[q],np.exp(-((d-w*1.9)/(w*.7))**2))
    return o.reshape(p.shape[:-1]),e.reshape(p.shape[:-1])
def folds(p): w=noise(p,.03,2,41)*5; z=p[:,2]+w+p[:,1]*.25; q=(z/19.)%1; return (np.abs(q-.5)*2)**3*sm(-300,-230,p[:,2])*sm(150,110,p[:,2])*(.35+.65*sm(-.3,.3,noise(p,.018,2,43)))   # thick folds of skin across the body
C.push(lambda p:-5.0*folds(p)-3.4*scar(p)[0]+2.0*scar(p)[1]+3.0*noise(p,.03,3,2)+2.2*(cells(p*V(1,1,.45),.05)[:,1]-cells(p*V(1,1,.45),.05)[:,0]-.3)*sm(165,120,p[:,2])+rib(p)*1.5+dish(p)*.9)
def hide(p,n,sh):
    r=np.hypot(p[:,0],p[:,1]+4); a=np.arctan2(p[:,0],p[:,1]+4); v=np.clip(.5-p[:,1]/120,0,1); c=K.skin(p,sh*0,v,2.4); tr=sm(.2,.7,noise(p,.018,3,4)); c=lerp(c,DEEP*1.2,(tr*.45)[:,None])
    for i,(sd,w) in enumerate(((11,.030),(12,.022),(13,.03))): L=np.exp(-(noise(p*V(1,1,.35)+i*31,.022,2,sd)/w)**2); c=lerp(c,FROST*.8 if i!=1 else DEEP,(L*.15)[:,None])          # long old scars
    t=np.exp(-((np.abs(((p[:,2]/7.)%1)-.5)*2)/.22)**2)*(np.abs(p[:,1]-20)<9)*(np.abs(p[:,2]-40)<62)*(p[:,0]>0); c=lerp(c,DEEP*.6,(t*.7)[:,None])                                 # tally strokes, one per ship
    D=sm(172,184,p[:,2])*sm(68,60,r); ray=np.abs(((a*20/(2*np.pi))%1)-.5)*2; f=lerp(K.bone*1.05,hx('#8fa5a8'),sm(.35,.95,ray)[:,None]); f=lerp(f,DEEP*.9,(sm(26,8,r)*.9)[:,None]); f=lerp(f,hx('#7d6f66'),(np.exp(-((r-34)/5)**2)*.35)[:,None]); c=lerp(c,f,D[:,None]); g=D*np.exp(-((r-15)/7)**2)*.55+D*sm(.8,1,1-ray)*sm(12,30,r)*.16
    bl=np.exp(-((a-np.round(a/.7)*.7)/.12)**2)*0; c=lerp(c,DEEP*.5,(np.clip(sm(20,9,r)*D,0,1))[:,None]); s0,s1=scar(p); c=c*(1-.62*folds(p)*(1-D))[:,None]; c=lerp(c,hx('#d9cfc6')*.8,(s0*.8*(1-D))[:,None]); c=lerp(c,DEEP*.55,(s1*.45*(1-D))[:,None]); rm=sm(.05,.35,noise(p,.026,3,61)+.35*n[:,2])*(1-D)*sm(-290,-200,p[:,2]); c=lerp(c,FROST*(.62+.2*noise(p,.4,2,7))[:,None],(rm*.55)[:,None]); return c*(1-.5*sh)[:,None],g
B.clay(C,13000,hide,bones=['spine'],hard=.5,cell=2.0)
# rows of plates down both flanks and a second row under them, faint light at the foot
for s in (-1,1):
    for z in np.arange(140,-270,-17.): r=rad(z); a=1.35; b=C.hit((0,0,z),unit(V(s*math.sin(a),math.cos(a),0)),120); K.plates([b],[unit(V(s,.2,0))],[V(0,.12,1)],r*.46,8.5,['spine'],1.4,glow=.5)
# the fan of mouth legs, folded round the dish
for k in range(14):
    a=(k+.5)/14*2*np.pi; o=V(math.sin(a),math.cos(a),0); b=V(0,-4,0)+o*62+V(0,0,178); L=1.0+.14*math.cos(a*2)+(k%2)*-.14; P=[b-V(0,0,8),b+o*20*L+V(0,0,36)*L,b+o*12*L+V(0,0,84)*L,b-o*14*L+V(0,0,118)*L]; K.limb(f'mouth{k}',P,[8.6,6.6,4.6,.4],pz(178),1.6,spur=True,sides=7)
# ice on the brow and shoulders: slabs grown into the hide, icicles hanging tail-wards (she stands, so down)
def ice(p,x,n): c=lerp(ICEC*.34,FROST*.66,sm(-.4,.7,noise(p,.09,3,3)+n[:,2]*.3)[:,None]); return lerp(c,hx('#7fb0c2')*.8,(sm(.2,.6,noise(p,.05,2,9))*.6)[:,None]),0.
for i in range(120):
    a=rng.uniform(-2.0,2.0)*rng.uniform(.3,1); z=rng.uniform(60,176); d=V(math.sin(a),math.cos(a),0); b=C.hit((0,0,z),d,130); q=rng.uniform(9,26)*(1-abs(a)*.22); slab(B,b+d*q*.02,(q*1.25,q*.26,q*rng.uniform(.9,1.7)),ice,rot((0,0,1),-a)@rot((0,1,0),rng.uniform(0,3)),taper=.62,jit=.42,rng=rng,bones=['spine'],cell=2)
for i in range(60):                                                                                                                # flat sheets of ice frozen into the hide further down, half sunk, in fields
    z=rng.uniform(-240,70); a=rng.uniform(-2.6,2.6); d=V(math.sin(a),math.cos(a),0)
    if noise((d*60+V(0,0,z))[None],.016,2,77)[0]<-.06: continue
    b=C.hit((0,0,z),d,130); q=rng.uniform(8,24)*np.interp(z,[-240,70],[.45,1]); slab(B,b-d*q*.13,(q*1.2,q*.30,q*rng.uniform(1.,2.)),lambda p,x,n:(ice(p,x,n)[0]*.42+K.skin(p,np.zeros(len(p)),np.full(len(p),.4),2)*.35,0.),rot((0,0,1),-a)@rot((0,1,0),rng.uniform(0,3)),taper=.7,jit=.45,rng=rng,bones=['spine'],cell=2)
for i in range(70):
    a=rng.uniform(-2.5,2.5); z=rng.uniform(20,160); d=V(math.sin(a),math.cos(a),0); b=C.hit((0,0,z),d,130); L=rng.uniform(12,46); tube(B,[[*(b-d*2),rng.uniform(2.4,4.4)],[*(b+d*3+V(0,0,-L*.5)),1.8],[*(b+d*2+V(0,0,-L)),.1]],lambda u,v,p,n:(lerp(ICEC*.7,FROST,u[:,None]),0.),n=5,sides=5,bones=['spine'],cell=2.)
# the horn: one spiral tusk from the brow, tip broken on some founder's keel
hb=C.hit((0,0,150),(0,1,0),130)-V(0,8,0); Pn=[hb,hb+V(0,17,58),hb+V(0,34,122),hb+V(0,52,190)]; B.chain('horn',Pn,[12,10,8,5],pz(150))
tube(B,np.c_[Pn,[15,11.5,8.4,4.6]],lambda u,v,p,n:(lerp(K.bone*.62,K.bone*1.1,sm(.15,.75,np.abs(((u*15+v)%1)-.5)*2)[:,None])*(1-.4*sm(.12,0,u))[:,None],0.),n=48,sides=12,rf=lambda u,v:.90+.16*np.abs(((u*15+v)%1)-.5)*2,joint=None,bones=['horn'],cell=1.6)
slab(B,Pn[3]+V(0,.5,2),(8.6,8,10),lambda p,x,n:(np.tile(K.bone*.9,(len(p),1)),0.),rot((1,0,0),.5),taper=.3,jit=.4,rng=rng,joint=B.chains['horn'][0]+3)
# long knobbled flippers, small rear pair, flukes
for s,nm in ((1,'L'),(-1,'R')):
    for tag,z,L,W in (('arm',70,168,40),('hip',-150,60,22)):
        r=rad(z); b=V(s*r*.86,-r*.36,z); o=unit(V(s*.62,-.30,-.95)); B.chain(tag+nm,[b,b+o*L*.36,b+o*L*.70,b+o*L],[W*.4,W*.36,W*.28,4],pz(z)); m=14; u=np.linspace(0,1,m); w=W*np.interp(u,[0,.15,.5,.85,1],[.62,1,.92,.6,.12]); t=np.cross(o,V(0,1,0)); t=unit(t)*-s; up=np.cross(t,o); G=[]
        for i in range(m):
            c=b+o*L*u[i]+V(0,-L*.10*u[i]**2,-L*.10*u[i]**2); kn=1+.13*math.sin(u[i]*26); ph=np.linspace(0,2*np.pi,10,endpoint=False); G.append([c+t*math.cos(q)*w[i]*.5*(kn if math.cos(q)>0 else 1)+up*math.sin(q)*w[i]*.15 for q in ph])
        B.grid(np.array(G),np.stack(np.meshgrid(u,np.arange(10)/10.,indexing='ij'),-1),lambda p,x,n:(lerp(K.skin(p,np.zeros(len(p)),np.full(len(p),.4),2),K.seam*.8,(np.exp(-((np.abs(x[:,1]%1-.5)-.5)/.05)**2)*.5)[:,None]),0.),close=True,bones=[tag+nm],flip=s<0,hard=.55,cell=2)
    b=V(0,0,-322); B.chain('fluke'+nm,[b,b+V(s*46,0,-18),b+V(s*96,0,-46)],[7,6,3],0); m=12; u=np.linspace(0,1,m); G=[]
    for i in range(m): c=b+V(s*104*u[i],0,-8-52*u[i]**1.5); w=46*(1-u[i])**.7+3; G.append([c+V(0,0,w*.45),c+V(0,3.4*(1-u[i]),w*.1),c+V(0,0,-w*.55),c+V(0,-3.4*(1-u[i]),w*.1)])
    B.grid(np.array(G),np.stack(np.meshgrid(u,np.arange(4)/4.,indexing='ij'),-1),lambda p,x,n:(K.skin(p,np.zeros(len(p)),np.full(len(p),.4),2),0.),close=True,bones=['fluke'+nm],flip=s<0,hard=.55,cell=2)
# hearing hairs trailing from the rim, and the lances of those who came before, still in her
for k in range(8): a=(k+.5)/8*2*np.pi; o=V(math.sin(a),math.cos(a),0); u=np.linspace(0,1,9); L=210; K.whip(f'whip{k}',V(0,-4,170)+o*62+o*(L*.40*np.sin(u*2.0))[:,None]+V(0,0,-1)*(L*u**1.3)[:,None],1.9,pz(160),1.6)
for i in range(7):
    a=rng.uniform(-1.9,1.9); z=rng.uniform(-90,130); d=V(math.sin(a),math.cos(a),0); b=C.hit((0,0,z),d,130); q=unit(d+V(*rng.uniform(-.5,.5,3))); L=rng.uniform(24,44); tube(B,[[*(b-q*5),1.0],[*(b+q*L),.8]],lambda u,v,p,n:(np.tile(hx('#3a2e26'),(len(p),1)),0.),n=3,sides=5,bones=['spine'],cell=2.)
B.save('/tmp/L/out/shaqum')
