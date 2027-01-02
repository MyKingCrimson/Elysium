"""cliffglow.py: colonies in the cracks and under the ledges of Rope Harbour's cliff. -> shapes Vault_Cliff1..6 (six rhythms) in /tmp/f/vault.pkl, places for a few true lights in BelowCliffGlow.lua. Studs from the harbour's origin, z up"""
import bpy,math,numpy as np,pickle,os,mathutils; from mathutils.bvhtree import BVHTree
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath='/tmp/r2/import/Below_Winch1.glb'); T=[]
for o in bpy.data.objects:
    if o.type!='MESH' or not o.name.startswith('NewBasalt') or 'Back' in o.name: continue
    m=o.data; m.calc_loop_triangles(); v=np.array([o.matrix_world@x.co for x in m.vertices]); T.append(v[np.array([x.vertices[:] for x in m.loop_triangles])])
T=np.concatenate(T); n=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); a=np.linalg.norm(n,axis=1)/2; n/=np.maximum(a*2,1e-9)[:,None]; r=np.random.default_rng(4); V=mathutils.Vector
B=BVHTree.FromPolygons([tuple(q) for q in T.reshape(-1,3)],[(3*i,3*i+1,3*i+2) for i in range(len(T))])
k=r.choice(len(T),60000,p=a/a.sum()); u=r.random((len(k),2)); f=u.sum(1)>1; u[f]=1-u[f]; P=T[k,0]+(T[k,1]-T[k,0])*u[:,:1]+(T[k,2]-T[k,0])*u[:,1:]; N=n[k]
eye=np.array([0,-330,40.]); turn=(N*(eye-P)).sum(1)<0; N[turn]*=-1; P=P+N*.35; E=[V((0,-330,10)),V((-120,-130,8)),V((150,-190,8))]
ok=(P[:,2]>70)&(P[:,2]<520); P=P[ok]; N=N[ok]; crack=np.zeros(len(P)); see=np.zeros(len(P),bool); D=r.normal(size=(9,3)); D/=np.linalg.norm(D,axis=1)[:,None]
for i in range(len(P)):
    p=V(P[i]); q=V(N[i]); h=0
    for d in D:
        d=V(d); d=d if d.dot(q)>0 else -d; h+=B.ray_cast(p,(d+q*.25).normalized(),11)[0] is not None
    up=B.ray_cast(p,V((0,0,1)),9)[0] is not None; crack[i]=h/9+.45*up; see[i]=any(B.ray_cast(p,(e-p).normalized(),(e-p).length)[0] is None for e in E)
w=np.where(see,np.clip(crack-.30,0,1)**2.6,0); cl=[]; band=.35+.65*np.sin(P[:,0]/150+P[:,2]/120+.8*np.sin(P[:,2]/60))**2; wc=w*band*np.clip((P[:,2]-60)/120,.15,1)
while len(cl)<26:
    i=r.choice(len(P),p=wc/wc.sum())
    if all(np.linalg.norm(P[i]-P[j])>62 for j in cl): cl.append(i)
ROCK=np.array([20,23,27])/255; S={g:[[],[],[]] for g in range(6)}; L=[]; tot=0
for c,i in enumerate(cl):
    d=np.abs(P-P[i])*np.array([1.25,1.25,.5]); d=np.linalg.norm(d,axis=1); rad=r.uniform(13,30); p=w*np.exp(-(d/rad)**2*1.9); nn=(p>1e-4).sum()
    if nn<6: continue
    m=min(int(rad*5),nn); pick=r.choice(len(P),m,p=p/p.sum(),replace=False); L.append([*(P[pick].mean(0)+N[pick].mean(0)*13),m*rad/2.4])
    for q,j in enumerate(pick):
        g=S[(c*2+q%3)%6]; big=(r.random()<.03); R=(r.uniform(.28,.6) if not big else r.uniform(1,1.7))*(1.5 if q<m*.15 else 1); t=np.cross(N[j],[0,0,1.]) if abs(N[j][2])<.9 else np.array([1.,0,0]); t/=np.linalg.norm(t); b=np.cross(N[j],t); o=len(g[0]); tot+=1
        g[0].append(P[j]+N[j]*R*.55); g[2].append(np.minimum(np.array([.70,1,.98])*(1 if big else r.uniform(.5,.9)),1)); 
        for s in range(6): an=s*math.pi/3; g[0].append(P[j]+N[j]*.12+(t*math.cos(an)+b*math.sin(an))*R); g[2].append(ROCK*1.6+np.array([.05,.16,.16]))
        g[1].extend((o,o+1+s,o+1+(s+1)%6) for s in range(6))
L.sort(key=lambda l:-l[3]); A=pickle.load(open('/tmp/f/vault.pkl','rb')); A.update({f'Vault_Cliff{g+1}':(np.array(s[0]),s[1],np.array(s[2])) for g,s in S.items()}); pickle.dump(A,open('/tmp/f/vault.pkl','wb')); pickle.dump(L,open('/tmp/f/cliff_lights.pkl','wb'))
W=os.path.dirname(os.path.abspath(__file__))+'/../BelowCliffGlow.lua'
open(W,'w').write('--!strict\n-- Purpose: where true lights hang in front of the colonies on Rope Harbour\'s cliff, strongest first. Numbers only, made by src-jan1/cliffglow.py, don\'t edit.\n-- Dependencies: none. Public: { origin = { x, y, z }, lights = { x, up, z from it, strength 0 to 1 } }.\nreturn { origin = { -12400, -3000, -2400 }, lights = { '+', '.join(f'{{ {l[0]:.0f}, {l[2]:.0f}, {-l[1]:.0f}, {min(l[3]/900,1):.2f} }}' for l in L[:24])+' } }\n')
print('colonies',len(L),'lights',tot,'heights',sorted(int(l[2]) for l in L)[::6])
