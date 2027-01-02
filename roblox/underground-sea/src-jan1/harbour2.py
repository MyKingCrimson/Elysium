"""The Rope Harbour with a cliff that never repeats: every pillar is its own stone from a sheet of seven faces, bundled into buttresses, broken off in tiers,
hanging again above, leaning apart into fissures. python3 harbour2.py VIEW SCALE | export. Same ledges, same ways, same pieces as harbour.py."""
import sys; sys.path[:0]=['/tmp/k']
import harbour as H; from harbour import *; import geo
geo.TILE['basalt_col']=64.; NICHE=(-294,-198,352.,408.)                       # where the winch hall hangs out of the cliff
ORG=(-246.,-88.)
def bundles(seed,a,b):
    r=np.random.default_rng(seed); o=[]; x=a; last=0
    while x<b:
        w=float(r.choice([22,34,48,66,92],p=[.18,.27,.25,.18,.12])*r.uniform(.85,1.2)); d=r.uniform(-15,8)
        if abs(d-last)<6: d=last+math.copysign(r.uniform(7,13),-last+.01)
        d=float(np.clip(d,-19,9)); last=d; o.append(dict(a=x,b=x+w,d=d,fan=r.uniform(-1,1)*30,t1=r.uniform(170,300),s1=-r.uniform(7,15),t2=r.uniform(305,392),s2=r.uniform(10,22),tone=r.uniform(-1.6,1.6),big=r.random()<.42,rag=r.uniform(6,24))); x+=w
    return o
BU=bundles(11,-490,490); BS=bundles(12,-490,490)
def find(B,s): return next((q for q in B if q['a']<=s<q['b']),B[-1])
ss_=lambda a,b,x:float(np.clip((x-a)/(b-a),0,1))**2*(3-2*float(np.clip((x-a)/(b-a),0,1)))
def spec():
    """the pillars of harbour.terraces(), same places and heights"""
    S={k:[] for k in 'ABCD'}; add=lambda x,*q:S['A' if x<-160 else 'B' if x<20 else 'C' if x<190 else 'D'].append((x,)+q); r=np.random.default_rng(3); inn=lambda k,x:RNG[k][0]<=x<=RNG[k][1]
    for x in np.arange(-470,472,8.6):
        a=-90+yaw_(x); out=lambda k:fl(k,x)
        if not inn(1,x):
            if ARCH[0]<x<ARCH[1]: u=(x-285)/25.; add(x,out(1),a,27+19*math.sqrt(max(1-u*u,0))+r.uniform(-2,3),HIGH,1)
            else: add(x,out(1),a,-16,HIGH,1)
            continue
        add(x,out(1),a,-16,Z[1]-.2+r.uniform(-.7,.1),0)
        for k in range(2,7):
            if RAIL[0]<x<RAIL[1] and k<6: continue
            if k<6 and inn(k,x): add(x,out(k),a,Z[k-1]-3,Z[k]-.2+r.uniform(-.7,.1),0)
            else:
                if k==6 and 58<x<108: add(x,out(k)+24,a,Z[5]-2,HIGH,1); add(x,out(k),a,Z[5]+27+r.uniform(-2,4),HIGH,1)
                else: add(x,out(k),a,Z[min(k-1,5)]-3,HIGH,1)
                break
    sd=lambda x,a,k0,k1,z0,z1=HIGH:[add(x,y+float(cx(x)),a,z0,z1,0) for y in np.arange(F[k0]-3,F[k1]+5,8.0)]
    sd(-334,0,1,2,5); sd(-209,0,2,3,33); sd(-139,0,3,4,61); sd(-79,0,4,5,89); sd(1,0,5,6,117); sd(256,180,1,2,5); sd(225,180,2,6,5)
    for i in range(15):
        for s in(-1,1): add(285+s*(27+r.uniform(-1,1.5)),fl(1,285)-1+8.4*i,180 if s>0 else 0,-16,60,0)
    return S
def column(g,p,seed):
    x,y,a,z0,z1,le=p; r=np.random.default_rng(seed); side=abs(a%180)<1; high=z1>=HIGH; s=y*1.7+x if side else x; B=find(BS if side else BU,s); amp=.35 if side else 1.
    u=(s-B['a'])/(B['b']-B['a'])*2-1; d=V(math.cos(math.radians(a)),math.sin(math.radians(a)),0); t=V(-d[1],d[0],0); idx=int((s-B['a'])//8.6); big=B['big'] and high
    zb=max(z0,-16)+(66 if z0<0 else 44)+r.uniform(-9,16); c1=B['t1']+r.uniform(-1,1)*B['rag']+12*math.sin(s*.05); c2=B['t2']+r.uniform(-1,1)*B['rag']*.8+9*math.sin(s*.07+2); c1=max(c1,zb+22); c2=max(c2,c1+26)
    R0=8.6*.70*r.uniform(.92,1.16); a0=math.radians(a+r.uniform(-14,14)); o0=r.uniform(-2.2,2.2); nic=not side and NICHE[0]<x<NICHE[1]
    K_=0. if side else 1-ss_(10,44,min(abs(x-q) for q in(-334,-209,-139,-79,1,225,256)))      # at a corner the wall stands upright and meets its neighbour
    def off(z):
        o=le*max(0,(z-190)/200.)**2*62
        if high and z>zb: o+=amp*(B['d']+6*(1-u*u)-3)
        if high and z>c1: o+=amp*B['s1']
        if high and z>c2: o+=amp*B['s2']
        if high and not side and abs(x-ORG[0])<60 and z<NICHE[3]-1: o=min(o,38)                  # the ropes of the cargo floor hang free
        return o*(1-K_)+(3 if z>zb else 0)*K_
    lean=lambda z:(1-K_)*(B['fan']*amp*(max(0,z-c1)/170.)**2*(.6+.4*abs(u)) if high else 0.)
    cut=[z0]+([zb,c1,c2] if high else [])+[z1]; zs=[z0]
    for q in cut[1:]:
        if q<=zs[-1]+1: continue
        while q-zs[-1]>(40 if high else 34): zs.append(zs[-1]+r.uniform(20,38)) if z0>=0 or zs[-1]>18 else zs.append(18.1)
        if z0<0 and zs[-1]<18 and q>18.1 and len(zs)==1: zs.append(18.1)
        zs.append(q)
    zs=sorted(set([round(z,2) for z in zs if z<=z1]))
    if nic: zs=[z for z in zs if not NICHE[2]-8<z<NICHE[3]+8]+[NICHE[2]+r.uniform(-5,2),NICHE[3]+r.uniform(-3,8)]; zs.sort()
    j=0.; n=6
    for i,(p_,q_) in enumerate(zip(zs[:-1],zs[1:])):
        if q_-p_<.5 or nic and p_>NICHE[2]-6 and q_<NICHE[3]+9: continue
        m=(p_+q_)/2; fat=big and m>zb
        if fat and idx%2: continue                                                        # wide pillars stand two places apart
        R=R0*(1.82 if fat else 1.)*(1.+.10*math.sin(seed*1.3+i)); j=r.uniform(-1.9,1.9)*(2.3 if nic and p_>70 else 1.) if i else 0.; c=lambda z:V(x,y,0)+d*(o0*(1 if z<zb else .8)+j+off(min(max(z,p_+.01),q_-.01)) -(R-R0)*.75)+t*(lean(z)+(4.3 if fat else 0))
        lo=q_<=18.3 and z0<0; damp=math.sin(s*.021+1.)*1.3+math.sin(s*.057+m*.011)*1.1+math.sin(m*.019+s*.008)*1.2; st=int(np.clip(round(3+B['tone']+damp+r.normal()*.8-1.2*(off(m)<-10)+.9*(off(m)>12)),0,6)) ; v0=r.random(); K=28.
        ks=range(-1,4) if high else range(0,3); ang=[a0+(k-1.5)*math.pi/3 for k in range(-1,5)]
        for k in ks:
            A,C=[V(R*math.cos(a0+(k+e-1.5)*math.pi/3),R*math.sin(a0+(k+e-1.5)*math.pi/3),0) for e in(0,1)]; P=[c(p_)+A+V(0,0,p_),c(p_)+C+V(0,0,p_),c(q_)+C+V(0,0,q_),c(q_)+A+V(0,0,q_)]; sk=(st if k in(0,1,2) else max(st-1,0)); sk=int(np.clip(sk+(seed+k*7+i*3)%3-1,0,6))
            if lo: U=(x+y)*.036+k*R/K; uv=[(U+e*R/K,1-(.40+(7.-z)/K)) for e,z in((0,p_),(1,p_),(1,q_),(0,q_))]; mt='shore'
            else: uv=[((sk+.03+.94*e)/8.,v0+z/64.+k*.37) for e,z in((0,p_),(1,p_),(1,q_),(0,q_))]; mt='basalt_col'
            g.add(P,[[0,1,2,3]],[np.array(uv)],mt); g.fc.append(unit(A+C))
        hexa=[V(math.cos(a0+k*math.pi/3),math.sin(a0+k*math.pi/3),0) for k in np.arange(6)-1.5]; cu=np.array([(.9375+.055*h_[0],v0+.055*1.*h_[1]*128/1024*8/1.) for h_ in hexa]); 
        g.add([c(q_)+h_*R+V(0,0,q_+(r.uniform(-1.6,1.1) if high and q_<HIGH-1 else 0)*(k_%3==0)) for k_,h_ in enumerate(hexa)],[[0,1,2,3,4,5]],[cu],'shore' if False else 'basalt_col'); g.fc.append(V(0,0,1))
        if high and i and off(p_+1)>off(p_-1)+1.5 or nic and p_>NICHE[3]-4 and p_<NICHE[3]+9: g.add([c(p_)+h_*R+V(0,0,p_) for h_ in hexa],[[0,1,2,3,4,5]],[cu],'basalt_col'); g.fc.append(V(0,0,-1))
    return off
def basalt(name,q,seed):
    g=Geo(name); g.fc=[]; o=[(p,column(g,p,seed*1000+i)) for i,p in enumerate(q)]
    def turn(bm,g=g):
        bm.faces.ensure_lookup_table()
        for f,d in zip(list(bm.faces),g.fc):
            f.normal_update()
            if np.array(f.normal)@d<0: f.normal_flip()
    g.turn=turn; I.G.append(g); return o
def terraces():
    S=spec(); al=[]
    for i,(k,q) in enumerate(S.items()): al+=basalt('Basalt'+k,q,40+i)
    g=Geo('BasaltBack'); g.both=True; al=sorted([p for p in al if p[0][4]>=HIGH],key=lambda p:(p[0][2] in(0,180),p[0][2] if p[0][2] in(0,180) else 0,p[0][0],p[0][1])); D=lambda p:V(math.cos(math.radians(p[2])),math.sin(math.radians(p[2])),0); LV=[0,60,110,160,205,245,285,320,355,390,HIGH]
    def back(i,z): p=al[i][0]; n=[al[j] for j in range(max(0,i-2),min(len(al),i+3)) if math.hypot(al[j][0][0]-p[0],al[j][0][1]-p[1])<30 and al[j][0][2]==p[2] or j==i]; return V(p[0],p[1],z)+D(p)*(min(o(w) for _,o in n for w in(max(z-38,0),z,min(z+38,HIGH-1)))-5.)
    for i in range(len(al)):                                                           # where a wall ends, its back turns into the rock: a black fissure, never a slit of light
        p=al[i][0]; far=lambda j:not 0<=j<len(al) or math.hypot(p[0]-al[j][0][0],p[1]-al[j][0][1])>40 or (p[2] in(0,180))!=(al[j][0][2] in(0,180))
        if p[2] in(0,180) or not(far(i-1) or far(i+1)): continue
        zs=[p[3]]+[z for z in LV if z>p[3]+6]; side=V(-D(p)[1],D(p)[0],0)
        for a,b in zip(zs[:-1],zs[1:]):
            A,B_=back(i,a),back(i,b); 
            for j,w in((i-1,-1),(i+1,1)):
                if not far(j) or not 0<=j<len(al) or al[j][0][2] in(0,180): continue
                if al[j][0][1]<p[1]: e=V(w*46,0,0); g.add([A,A+e,B_+e,B_],[[0,1,2,3]],[np.zeros((4,2))+.5],'dark')      # the deeper wall runs on behind the corner
                else: g.add([A-D(p)*62,A+D(p)*3,B_+D(p)*3,B_-D(p)*62],[[0,1,2,3]],[np.zeros((4,2))+.5],'dark')
    for i in range(len(al)-1):
        p,q=al[i][0],al[i+1][0]
        if math.hypot(p[0]-q[0],p[1]-q[1])>40 or (p[2] in(0,180))!=(q[2] in(0,180)): continue
        b0=max(p[3],q[3]); zs=[b0]+[z for z in LV if z>b0+6]
        for a,b in zip(zs[:-1],zs[1:]):
            if NICHE[0]-4<p[0]<NICHE[1]+4 and a>=350 and b<=400 or NICHE[0]<p[0]<NICHE[1] and abs(a-355)<2: continue                          # the hall's own walls stand here
            g.add([back(i,a),back(i+1,a),back(i+1,b),back(i,b)],[[0,1,2,3]],[np.zeros((4,2))+.5],'dark')
    sq=np.array([(0,0),(1,0),(1,1),(0,1)]); g.add([V(326,34,0),V(326,222,0),V(326,222,HIGH),V(326,34,HIGH)],[[0,1,2,3]],[sq],'dark'); g.add([V(-210,226,0),V(330,226,0),V(330,226,HIGH),V(-210,226,HIGH)],[[0,1,2,3]],[sq],'dark'); I.G.append(g)
    n=len(I.G); old(); keep=[x for x in I.G[n:] if x.name=='NeedleRoof']; I.G[n:]=keep
old=H.terraces; H.terraces=terraces
VIEWS.update(far=((-4,-62,6.5),(-3,0,15),22),wall=((-9,-16,18),(-3,5,26),20),niche=((-36,-30,22),(-24,-5,33),22),tall=((10,-42,2.2),(2,0,22),15))
if __name__=='__main__': go(I,H.build)
def clear():
    """the winch hall's way in runs through the rock behind this cliff: no pillar may stand in its room or in its throat"""
    e=np.linspace(0,1,7); U,W_=[q.ravel()[:,None] for q in np.meshgrid(e,e)]
    for g in I.G:
        if not g.name.startswith('Basalt'): continue
        P=np.array(g.p); ok=[]
        for i,f in enumerate(g.f):
            q=P[list(f)]; S=np.vstack([q,q.mean(0)[None]]) if len(f)!=4 else q[0]*(1-U)*(1-W_)+q[1]*U*(1-W_)+q[2]*U*W_+q[3]*(1-U)*W_
            a=(np.hypot(S[:,0]+236,S[:,1]-36.986)<25)&(S[:,2]>357)&(S[:,2]<381)|(abs(S[:,0]+236)<9.5)&(S[:,1]>-24)&(S[:,1]<20)&(S[:,2]>357)&(S[:,2]<376)
            if not a.any(): ok.append(i)
        for k in('f','uv','m','sm','fc'):
            if getattr(g,k,None): setattr(g,k,[getattr(g,k)[i] for i in ok])
_all=terraces
def terraces(): _all(); clear()
H.terraces=terraces
