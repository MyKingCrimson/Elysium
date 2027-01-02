import sys,json,math,numpy as np; sys.argv=['x','none']; sys.path[:0]=['/tmp/pk2','/tmp/k']
import pack; from pack import *
pack.OUT='/tmp/rp/import'
def grid(Q,closed=True):
    m,n=Q.shape[:2]; F=[]
    for i in range(m-1):
        for j in range(n if closed else n-1): b=(j+1)%n; F+=[[i*n+j,i*n+b,(i+1)*n+b],[i*n+j,(i+1)*n+b,(i+1)*n+j]]
    return Q.reshape(-1,3),F
def norms(v,F):
    F=np.array(F); fn=np.cross(v[F[:,1]]-v[F[:,0]],v[F[:,2]]-v[F[:,0]]); n=np.zeros_like(v); [np.add.at(n,F[:,k],fn) for k in range(3)]; return n/np.maximum(np.linalg.norm(n,axis=1),1e-9)[:,None]
def lid(k):
    """an opening like an almond, a heavy upper lid, a wet rim, a bag below, and folds that run out into the brow"""
    n=72; w=np.arange(n)/n*2*np.pi; c,s=np.cos(w),np.sin(w); up=np.clip(s,0,1); dn=np.clip(-s,0,1); r=np.random.default_rng(300+k); hu,hl,W=((40,44,186),(56,34,176),(34,50,170))[k]; sag=(-16,-10,-18)[k]
    ey=W*c; ez=sag+np.where(s>0,hu*up**.85,-hl*dn**.9)+(8,-10,5)[k]*c; oy=338*c; oz=np.where(s>0,332*up,-292*dn)
    S=np.array([0,.012,.03,.06,.10,.145,.17,.20,.25,.30,.335,.37,.43,.50,.56,.62,.72,.84,1.]); prof_u=np.array([4,34,62,84,92,80,50,62,86,82,54,64,78,66,44,50,40,0,-120.]); prof_d=np.array([4,24,40,48,46,30,14,30,52,56,40,34,44,38,24,28,20,-10,-120.])
    Q=[]; ph=r.uniform(0,6.28,5)
    for i,t in enumerate(S):
        y=ey+(oy-ey)*t; z=ez+(oz-ez)*t+ (6*np.sin(3*w+ph[0])+4*np.sin(7*w+ph[1]))*min(t*5,1); rho=np.hypot(y,z); sphere=np.sqrt(np.clip(262**2-rho**2,0,None)); far=214+30*np.exp(-((rho-330)/120)**2); base=np.where(rho<230,np.maximum(sphere,far*(rho>150)),far); base=np.maximum(sphere,far-60*np.clip((200-rho)/60,0,1))
        side=1-.55*np.abs(c)**3; x=base+(prof_u[i]*up**.7+prof_d[i]*dn**.7+8*(1-np.abs(s)))*side+up*26*math.exp(-(t/.12)**2)*np.minimum(t/.012,1)+min(t*8,1)*(5*np.sin(9*w+ph[2]+t*9)+3*np.sin(17*w+ph[3]-t*14)); Q.append(np.stack([x,y,z],1))
    v,F=grid(np.array(Q)); N=norms(v,F)
    if N[:,0].mean()<0: F=[f[::-1] for f in F]; N=-N
    uv=np.c_[v[:,1]/150,v[:,2]/150]; return v,F,uv,N
def inner(i):
    """what stands between the crust and the heat: a second, thinner crust full of holes, so that a gap has depth"""
    R=1428.; g=np.random.default_rng(77); ks=g.normal(size=(26,3)); ks=ks/np.linalg.norm(ks,axis=1)[:,None]*np.r_[np.full(8,4.),np.full(8,9.),np.full(10,19.)][:,None]; ph=g.uniform(0,6.28,26); am=np.r_[np.full(8,1.),np.full(8,.6),np.full(10,.3)]
    fn=lambda P:np.abs((np.sin(P@ks.T+ph)*am).sum(-1))-.62
    la=np.linspace(-.06,.95,30); lo=np.linspace(i,i+1,24)*2*np.pi/10; A,O=np.meshgrid(la,lo,indexing='ij'); D=np.stack([np.cos(A)*np.cos(O),np.cos(A)*np.sin(O),np.sin(A)],-1); d=-fn(D); rr=R+24*np.sin(D@ks[9]+1)+18*np.clip(d,-1,1); P=D*rr[...,None]; V=[];F=[]
    for u in range(29):
        for q in range(23):
            for t in(((0,0),(0,1),(1,1)),((0,0),(1,1),(1,0))):
                ix=[(u+x,q+y) for x,y in t]; pl=[]
                for a,b in zip(ix,ix[1:]+ix[:1]):
                    if d[a]>0: pl.append((P[a],O[a],A[a]))
                    if (d[a]>0)!=(d[b]>0): f=d[a]/(d[a]-d[b]); pl.append(tuple(np.array(x)*(1-f)+np.array(y)*f for x,y in zip((P[a],O[a],A[a]),(P[b],O[b],A[b]))))
                if len(pl)<3: continue
                o=len(V); V+=pl; F+=[[o,o+j,o+j+1] for j in range(1,len(pl)-1)]
    v=np.array([x[0] for x in V]); uv=np.array([(float(x[1])*R/190,float(x[2])*R/190) for x in V]); key=np.round(v,1); _,ix,inv=np.unique(key,axis=0,return_index=True,return_inverse=True); inv=inv.ravel(); v=v[ix]; uv=uv[ix]; F=[[int(inv[a]) for a in f] for f in F]; F=[f for f in F if len(set(f))==3]; N=v/np.linalg.norm(v,axis=1)[:,None]
    F=[f if np.dot(np.cross(v[f[1]]-v[f[0]],v[f[2]]-v[f[0]]),v[f[0]])>0 else f[::-1] for f in F]; return v,F,uv,N
def basin(k,R,D):
    """the film of water on a pool's lip and front, and the threads that run over it; same shape as Basin1 to 4"""
    seed=k+2; r=np.random.default_rng(seed); m=26; a=np.arange(m)/m*2*np.pi; j=r.uniform(-.02,.02,m); per=lambda f,A:np.interp(A,np.r_[a,2*np.pi],np.r_[f,f[0]])
    n=78; A=np.arange(n)/n*2*np.pi; lob=per(1+.085*np.sin(5*a+seed)+.05*np.sin(9*a+2*seed)+j,A); fr=per(np.clip(-np.sin(a)*.62+.52,0,1),A); fl=per(.5+.5*np.sin(13*a+seed),A)
    def ring(kk,z): return np.stack([R*lob*kk*np.cos(A)*1.12,R*lob*kk*np.sin(A)*.86,z+0*A],1)
    def down(t,off): kk=1.02+(.04+(.04+.13*t)*fl+.12*t*t+.035*math.sin(t*19))*fr+off/R; return np.stack([R*lob*kk*np.cos(A)*1.12,R*lob*kk*np.sin(A)*.86,-D*t*(1+.22*fl)*np.maximum(fr,.25)],1)
    wet=np.array([ring(.86,-.38),ring(.96,.47),ring(1.028,.2)]+[down(t,.16) for t in(.08,.2,.36,.54,.74,.97)]); v,F=grid(wet); N=norms(v,F); 
    if (N*np.c_[v[:,:2],v[:,2]*0]).sum()<0: F=[f[::-1] for f in F]; N=-N
    out=[('Wet',v,F,np.c_[np.arctan2(v[:,1],v[:,0])*3,v[:,2]/8],N)]; V=[];G=[]
    lev=[ring(.97,.55),ring(1.03,.42)]+[down(t,.42) for t in(.08,.2,.36,.54,.74,1.02)]; ran=np.random.default_rng(60+k); best=[i for i in np.argsort(-(fr*(1.2-fl)))[:34]]; used=[]
    for i in best:
        if any(min(abs(i-u),n-abs(i-u))<6 for u in used) or len(used)>4: continue
        used.append(i); wd=ran.uniform(.7,1.7)
        rows=[]
        for q,L in enumerate(lev): c=L[i]; t_=L[(i+1)%n]-L[i-1]; t_/=np.linalg.norm(t_); ww=wd*(1-.45*q/7)*(1+.25*math.sin(q*2.1+i)); rows.append([c-t_*ww,c+t_*ww])
        Q=np.array(rows); vv,ff=grid(Q,False); nn=norms(vv,ff); c=vv.mean(0)*[1,1,0]
        if (nn@c).sum()<0: ff=[f[::-1] for f in ff]; nn=-nn
        o=sum(len(x) for x in V); V.append(vv); G+=[[a_+o for a_ in f] for f in ff]
    v=np.concatenate(V); N=norms(v,G); out.append(('Run',v,G,np.c_[v[:,0],v[:,2]]/6,N)); return out
if __name__=='__main__':
    clean(); [bpy.data.meshes.remove(m) for m in list(bpy.data.meshes)]; M=[]
    for k in range(3): M.append((f'Lid{k}',f'Lid{k}__hide_big','hide_big',*lid(k)))
    for i in range(10): M.append((f'Inner{i}',f'Inner{i}__flow','flow',*inner(i)))
    for k,(R,D) in enumerate(((22,17),(17,15),(13,14),(27,19)),1):
        for kind,*g in basin(k,R,D): M.append((f'Basin{k}',f'Basin{k}__{kind.lower()}',kind.lower(),*g))
    def mat(n):
        m=bpy.data.materials.new(n); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']; b.inputs['Roughness'].default_value=.85; t=nt.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(f'/tmp/rp/{n}.png'); nt.links.new(t.outputs[0],b.inputs['Base Color']); t=nt.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(f'/tmp/rp/{n}_n.png'); t.image.colorspace_settings.name='Non-Color'; q=nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(t.outputs[0],q.inputs[1]); nt.links.new(q.outputs[0],b.inputs['Normal']); return m
    res={}
    for pc,nm,g,v,F,uv,N in M: obj(nm,v,F,uv,N); lo,hi=v.min(0),v.max(0); c=(lo+hi)/2; s=hi-lo; res[nm]=dict(piece=pc,surface=g,tris=len(F),centre=[round(float(x),3) for x in(c[0],c[2],-c[1])],size=[round(float(x),3) for x in(s[0],s[2],s[1])])
    marks('Below_Repairs1'); print(round(write('Below_Repairs1'),2),'MB'); json.dump(res,open('res.json','w'))
    for j,k in enumerate(('cliff_big','hide_big','tower_big')): p=np.array([(-3,-3,0),(3,-3,0),(3,3,0),(-3,3,0),(0,0,-1)],float)+(j*8,0,0); obj(f'Surf__{k}',p,[[0,1,2],[0,2,3],[1,0,4],[0,3,4],[3,2,4],[2,1,4]],[(0,0),(1,0),(1,1),(0,1),(.5,.5)],None,mat(k))
    print(round(write('Below_SurfacesD1',True),2),'MB'); print({k:v['tris'] for k,v in res.items()}, sum(v['tris'] for v in res.values()))
