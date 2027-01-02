"""Where TravelService.stand() sets a player down, worked out offline (needs scenes.pkl from the wood scene; used for arrive-in-the-wood.lua)."""
import sys,pickle,numpy as np
sys.path.insert(0,'/home/user/Elysium/roblox/tools/stuck');import collide,spots
b,e,c=pickle.load(open('scenes.pkl','rb'));collide.cache.update(c);d=e
P,S,R=d['P'],d['size'],d['R'];ext=np.einsum('nij,nj->ni',abs(R),S/2)
A=dict(Golden=((-3136,249,3148),(-3096,252,3098)),Working=((-2655,203,-1590),(-2594,222,-1532)),OldWar=((-7692,86,-1478),(-7760,98,-1425)),Elven=((1772,169,2243),(1826,189,2184)),Hollow=((-993,185,-5540),(-912,200,-5568)),Vine=((-8172,144,3678),(-8141,162,3621)))
GR={}
def isground(i):
    return '.Ground.' in spots.label(d,i) or '.Roads.' in spots.label(d,i)
def local(x,z,r):
    m=np.nonzero(d['col']&(abs(P[:,0]-x)<ext[:,0]+r)&(abs(P[:,2]-z)<ext[:,2]+r))[0];H=[];T=[]
    for i in m:
        hs,tr=collide.pieces(d,int(i))[:2]
        for h in hs:
            N,o=h[0],h[1]; W=N@R[i].T; H.append((i,W,o+W@P[i]))
        if tr is not None and len(tr):
            T.append((i,np.asarray(tr)))
    return H,T
def ray(H,a,v,skipg=False,only=None):
    best=(1.0,None,None)
    for i,N,o in H:
        if only is not None and only!=GR.setdefault(i,isground(i)): continue
        s=o-N@a; t=N@v
        if (s[abs(t)<1e-9]<0).any(): continue
        en=t<-1e-9; ex=t>1e-9
        q=s/np.where(abs(t)<1e-9,1,t)
        lo=q[en].max() if en.any() else -9; hi=q[ex].min() if ex.any() else 9
        if lo<=hi and lo>=0 and lo<best[0]: best=(lo,i,N[np.nonzero(en)[0][np.argmax(q[en])]])
    return None if best[1] is None else (a+v*best[0],best[1],best[2])
def stand(H,x,z):
    h=ray(H,np.array([x,2060.,z]),np.array([0,-3000.,0]))
    if h is None: return None,'nothing'
    g,i,n=h
    if n[1]<.85: return None,'steep %s %.2f'%(spots.label(d,i),n[1])
    if not GR.setdefault(i,isground(i)):
        e_=ray(H,g+[0,3,0],np.array([0,-4.6,0]),only=True); u=ray(H,g-[0,.1,0],np.array([0,-40.,0]))
        if e_ is None or (u and u[0][1]<e_[0][1]-4): return None,'under/on %s at %.1f'%(spots.label(d,i),g[1])
    for k in range(8):
        v=np.array([np.cos(k*np.pi/4),0,np.sin(k*np.pi/4)]); q=ray(H,g+[0,3,0],v*4)
        if q: return None,'within 4: '+spots.label(d,q[1])
        q=ray(H,g+v*3+[0,4,0],np.array([0,-8.,0]))
        if q is None or abs(q[0][1]-g[1])>1.6: return None,'uneven'
    for dx in(-2,0,2):
        for dz in(-2,0,2):
            q=ray(H,g+[dx,15.5,dz],np.array([0,-14.5,0]))
            if q: return None,'overhead '+spots.label(d,q[1])
    return g,'ok'
for w,(at,l) in A.items():
    H,T=local(at[0],at[2],70); print('##',w,len(H),'hulls',len(T),'triangle parts')
    r=0; done=None; why=[]
    while r<=60 and done is None:
        for i in range(1 if r<1 else 16):
            a=i/16*2*np.pi; x,z=at[0]+np.cos(a)*r,at[2]+np.sin(a)*r; g,y=stand(H,x,z)
            if g is not None:
                eye=g+[0,5,0]; q=ray(H,eye,(np.array(l)-eye)*.98); ok=q is None or np.linalg.norm(q[0]-l)<60
                if ok: done=(r,g,q and spots.label(d,q[1])); break
                y='view shut '+spots.label(d,q[1])
            why.append((r,y))
        r+=5 if r<20 else 14
    print('  lands',None if done is None else (done[0],done[1].round(1).tolist(),done[2])); print('  refused:',why[:8])
    if done:
        g=done[1]; ok=sum(stand(H,g[0]+np.cos(k*np.pi/4)*q,g[2]+np.sin(k*np.pi/4)*q)[0] is not None for q in(6,12) for k in range(8)); print('  more free spots round it, 6 and 12 studs:',ok,'of 16')
        c0=ext; m=np.nonzero(~d['col']&(abs(P[:,0]-g[0])<ext[:,0]+2)&(abs(P[:,2]-g[2])<ext[:,2]+2)&(P[:,1]-ext[:,1]<g[1]+6)&(P[:,1]+ext[:,1]>g[1]+.5)&(np.linalg.norm(S,axis=1)<60))[0]
        for i in m: print('    drawn, not solid:',spots.label(d,i),S[i].round(1),'middle off',(P[i]-g).round(1))
print('--- golden trunks'); g=np.array([-3139.5,248,3151.5])
FX=__import__('fbx').read('/mnt/project-files/world-surfaces/trees-v3/upload/trunks-v3.fbx')
i=np.nonzero(d['col']&(abs(P[:,0]-g[0])<ext[:,0]+7)&(abs(P[:,2]-g[2])<ext[:,2]+7)&(P[:,1]+ext[:,1]>g[1]+1))[0]
for j in i:
    if not isground(j): print(spots.label(d,j),S[j].round(1),(P[j]-g).round(1))
nm=np.array([d['name'].get(int(r),'') for r in d['ref']])
for j in np.nonzero((nm=='Trunk')&(np.hypot(P[:,0]-g[0],P[:,2]-g[2])<45))[0]:
    l=spots.label(d,j); s=l.split('.')[-2]; s=__import__('re').sub(r'T[0-9a-f]{6}$','',s)
    v,_,_=FX[f'N3_{s}_L1_Trunk']; v=np.stack([-v[:,0],v[:,2],v[:,1]],1); m=(v.max(0)+v.min(0))/2; k=S[j][1]/np.ptp(v[:,1]); w=P[j]+(v-m)*k@R[j].T
    q=(w[:,1]>g[1]-1)&(w[:,1]<g[1]+7); print(l,'solid' if d['col'][j] else 'air','nearest drawn bark, feet to head:',np.hypot(w[q,0]-g[0],w[q,2]-g[2]).min().round(1) if q.any() else None)
