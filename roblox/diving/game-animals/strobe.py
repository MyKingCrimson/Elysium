"""Stills of a living animal. python3 strobe.py LUAU OUT.jpg KIND follow|top T0 T1 N [scale] [seed] : N moments between T0 and T1, seen from beside it (follow) or all of them in one picture from above (top)"""
import sys,os; A=sys.argv[:]
import view; from view import *; from motion import Animal,rot
import living
from PIL import ImageDraw
Q=np.array([[1,0,0],[0,0,-1],[0,1,0]],float)                                        # the game's axes -> the drawing's
def place(a,turns,where_p,where_r):
    """points and normals of the animal a at one moment, in the drawing's space"""
    n=len(a.names); R=np.zeros((n,3,3)); O=np.zeros((n,3)); one=lambda k,d:rot(k,np.array(d)); R[0]=Q@where_r@Q.T; O[0]=Q@where_p
    for i in range(1,n): p=a.par[i]; x=a.ax[i]; t=turns[i]; R[i]=R[p]@one(x[2],t[2])@one(x[1],t[1])@one(x[0],t[0]); O[i]=O[p]+R[p]@(a.J[i]-a.J[p])
    q=np.einsum('nbij,nbj->nbi',R[a.b],a.P[:,None]-a.J[a.b])+O[a.b]; P=(q*a.w[...,None]).sum(1); N=(np.einsum('nbij,nj->nbi',R[a.b],a.N)*a.w[...,None]).sum(1); return P,N/np.maximum(np.linalg.norm(N,axis=1,keepdims=True),1e-9)
def living_yaw(n): return n in ('cobbleshark','thresher','saltdrake','viper')
def double(both,P,N): b=np.repeat(both,3); r=lambda X:X[b].reshape(-1,3,3)[:,::-1].reshape(-1,3); return np.r_[P,r(P)-.012*r(N)],np.r_[N,-r(N)]
def put(o,a,d,t,p,r):
    P,N=place(a,t,p,r); P2,N2=double(d['both'],P,N); o.data.vertices.foreach_set('co',P2.astype('f').ravel()); o.data.normals_split_custom_set_from_vertices(N2.astype('f')); o.data.update(); return P
if __name__=='__main__':
    luau,out,name,mode,t0,t1,n=A[1],A[2],A[3],A[4],float(A[5]),float(A[6]),int(A[7]); sc=float(A[8]) if len(A)>8 else .5; seed=float(A[9]) if len(A)>9 else 3; l=living.LONG[name]
    rec=living.record(luau,[dict(kind=name,road=living.ring(l*.9),seconds=t1+.1,fps=60,seed=seed)])[0]; ts=[int((t0+(t1-t0)*i/max(1,n-1))*60) for i in range(n)]
    a=Animal(name); d=np.load(f'/tmp/ga/{name}.npz'); studio(); bpy.context.scene.render.film_transparent=False; bpy.context.scene.render.use_persistent_data=True; load(name); o=bpy.data.objects[name]
    if mode=='top':
        every=[]
        for i,f in enumerate(ts):
            q=o if i==0 else o.copy()
            if i: q.data=o.data.copy(); bpy.context.collection.objects.link(q)
            every.append(put(q,a,d,rec['turns'][f],rec['at'][f],rec['rot'][f]))
        B=np.concatenate(every); lo,hi=B.min(0),B.max(0); c=(lo+hi)/2; D=max(hi[0]-lo[0],(hi[1]-lo[1])*1.6)*1.75; shoot(out.replace('.jpg','.png'),tuple(c+V(.02,-.45,1)*D),tuple(c),38,(int(1600*sc*1.3),int(1000*sc*1.3)),6); Image.open(out.replace('.jpg','.png')).convert('RGB').save(out,quality=92); sys.exit()
    W,H=int(800*sc),int(500*sc); cols=min(4,n); S=Image.new('RGB',(W*cols,H*-(-n//cols)))
    for i,f in enumerate(ts):
        PP=put(o,a,d,rec['turns'][f],rec['at'][f],rec['rot'][f]); h=Q@rec['rot'][f]@V(1,0,0); h=unit(V(h[0],h[1],0)); s=V(-h[1],h[0],0); c=(PP.min(0)+PP.max(0))/2; dr=unit(h*.5-s*1+V(0,0,1.0 if living_yaw(name) else .5)); shoot('/tmp/ga/_s%d.png'%os.getpid(),tuple(c+dr*l*1.45),tuple(c),50,(W,H),5); im=Image.open('/tmp/ga/_s%d.png'%os.getpid()).convert('RGB'); ImageDraw.Draw(im).text((6,5),f"{f/60:.2f}s push {rec['drive'][f]:.2f} {rec['speed'][f]:.1f}/s",fill=(20,30,40)); S.paste(im,(W*(i%cols),H*(i//cols)))
    S.save(out,quality=92)
