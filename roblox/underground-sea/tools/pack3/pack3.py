"""The core's hall for Studio. python3 pack3.py tex | files. Differs from the other packs: heads cut into parts under 2,000 studs, the heat with one picture from water to top, arms that glow where they lie near the core"""
import sys; which=sys.argv[1]; sys.argv=['x','none']; sys.path[:0]=['/tmp/pk2','/tmp/k']
import pack; from pack import *
from PIL import Image
pack.OUT='/tmp/pk3/import'; M_=M+'core-hall/'; PL=json.load(open(M_+'placement.json'))['pieces']; R0=1500.; H0,H1=-.30,1.5707
pack.PLAIN.update(oldeye=0,eyeglint=0); pack.NEON['eyeglint']=(255,100,28)                              # neither lies on the palette
if which=='tex':
    lum=lambda a:a[...,:3]@np.array([.45,.45,.10]); T=np.asarray(Image.open('/tmp/k/tex/heat.png').convert('RGB').resize((1024,1024)),float)/255
    # the heat, unrolled: 942 wide (a tenth of the round, repeats), 1,870 from the bottom edge to the top; two tiles across, four up
    s=np.asarray(Image.fromarray((T*255).astype('uint8')).resize((512,256),3),float)/255; A=np.tile(s,(4,2,1)); v=1-(np.arange(1024)+.5)/1024; z=np.sin(H0+(H1-H0)*v)*1380.
    f=lambda x,X,Y:np.stack([np.interp(x,X,[y[c] for y in Y]) for c in range(3)],-1)[:,None]
    add=f(z,(0,217,620),((1.,.55,.20),(.42,.15,.03),(0,0,0))); mu=f(z,(0,325,780,1300),((1,1,1),(.72,.66,.60),(.46,.40,.36),(.30,.25,.22))); C=np.clip((A+add*.8)*mu,0,1); C=C/np.maximum(C.max(-1,keepdims=True),1.)
    Image.fromarray((C*255).astype('uint8')).save('core_fire.png'); E=np.clip(lum(C)*1.5+.06,0,1); Image.fromarray(np.repeat((E*255).astype('uint8')[...,None],3,2)).save('core_fire_e.png')
    h=np.asarray(Image.open('/tmp/k/tex/holder.png').convert('RGB').resize((1024,1024)),float)/255; l=h.mean(-1); lo,hi=np.percentile(l,(4,96)); k=np.clip((l-lo)/(hi-lo),0,1)
    # near the heat: burnt on the ridges, glowing in the folds
    from scipy.ndimage import gaussian_filter as gf; glow=gf(np.clip(1-k*2.2,0,1),3,mode='wrap'); glow=.75*np.clip(glow/np.percentile(glow,99),0,1)**1.3; c=h*.34*(1-glow[...,None])+np.array([.62,.21,.06])*glow[...,None]+np.array([.02,.008,.004]); Image.fromarray((np.clip(c,0,1)*255).astype('uint8')).save('holder_hot.png'); Image.fromarray(np.repeat((np.clip(glow*.85+.012,0,1)*255).astype('uint8')[...,None],3,2)).save('holder_hot_e.png')
    r=np.random.default_rng(4); n=np.zeros((512,512))
    for o in(4,8,16,32,64): q=r.random((o,o)); n+=np.asarray(Image.fromarray((q*255).astype('uint8')).resize((512,512),3),float)/255*(4/o)**.7
    n=(n-n.min())/np.ptp(n); e=np.stack([np.interp(n,(.2,.55,.9),x) for x in((.12,.34,.52),(.10,.29,.47),(.075,.21,.37))],-1); Image.fromarray((e*255).astype('uint8')).save('oldeye.png'); Image.new('RGB',(64,64),(48,48,48)).save('wet.png')
    im=[Image.open(x+'.png').convert('RGB').resize((400,400)) for x in('core_fire','core_fire_e','holder_hot','holder_hot_e','oldeye')]; o=Image.new('RGB',(2000,400)); [o.paste(x,(400*i,0)) for i,x in enumerate(im)]; o.save('tex.jpg'); sys.exit()
def mat(n,maps):
    m=bpy.data.materials.new(n); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']; b.inputs['Roughness'].default_value=.85; b.inputs['Metallic'].default_value=0
    def tex(f,data): t=nt.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(f,check_existing=True); (setattr(t.image.colorspace_settings,'name','Non-Color') if data else None); return t.outputs[0]
    L=nt.links.new; L(tex(maps['Color'],False),b.inputs['Base Color'])
    if 'Normal' in maps: q=nt.nodes.new('ShaderNodeNormalMap'); L(tex(maps['Normal'],True),q.inputs[1]); L(q.outputs[0],b.inputs['Normal'])
    if 'Roughness' in maps: L(tex(maps['Roughness'],True),b.inputs['Roughness'])
    if 'Emit' in maps: L(tex(maps['Emit'],False),b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value=1.
    return m
clean(); t='/tmp/k/tex/'; W='/tmp/pk3/'
SURF=[('core_fire',dict(Color=W+'core_fire.png',Emit=W+'core_fire_e.png')),('holder',dict(Color=t+'holder.png',Normal=t+'holder_n.png')),('holder_hot',dict(Color=W+'holder_hot.png',Normal=t+'holder_n.png',Emit=W+'holder_hot_e.png')),('oldeye',dict(Color=W+'oldeye.png',Roughness=W+'wet.png'))]
for j,(k,mp) in enumerate(SURF): p=np.array([(-3,-3,0),(3,-3,0),(3,3,0),(-3,3,0),(0,0,-1)],float)+(j*8,0,0); obj(f'Surf__{k}',p,[[0,1,2],[0,2,3],[1,0,4],[0,3,4],[3,2,4],[2,1,4]],[(0,0),(1,0),(1,1),(0,1),(.5,.5)],None,mat('Surf_'+k,mp))
print('Below_SurfacesC1',round(write('Below_SurfacesC1',True),1),'MB'); json.dump({k:'Below_SurfacesC1' for k,_ in SURF},open('surf.json','w'))
HAVE2=set(HAVE)|{v['piece'] for i in(0,1) for v in json.load(open(f'/tmp/pk2/res_files_{i}.json')).values()}
big={}
for p in PL: big[p['piece']]=max(big.get(p['piece'],0),p['scale'])
def cut(vs,F,uv,ns_,lim):
    """cut along planes so that every part keeps under lim; both sides of a cut get the same new points"""
    A=np.c_[vs,uv,ns_]; st=[[A[f] for f in F]]; out=[]
    while st:
        T=st.pop(); P=np.concatenate(T)[:,:3]; e=np.ptp(P,axis=0)
        if e.max()<=lim:
            V={};L=[];G=[]
            for t in T:
                ix=[]
                for q in t:
                    k=tuple(np.round(q,3)); 
                    if k not in V: V[k]=len(L); L.append(q)
                    ix.append(V[k])
                G+=[[ix[0],ix[a],ix[a+1]] for a in range(1,len(ix)-1) if np.linalg.norm(np.cross(L[ix[a]][:3]-L[ix[0]][:3],L[ix[a+1]][:3]-L[ix[0]][:3]))>1e-3]
            L=np.array(L); u=np.unique(G); mp=np.full(len(L),-1); mp[u]=np.arange(len(u)); L=L[u]; n=L[:,5:]; out.append((L[:,:3],mp[np.array(G)].tolist(),L[:,3:5],n/np.linalg.norm(n,axis=1)[:,None])); continue
        a=int(e.argmax()); n=math.ceil(e[a]/lim); c=P[:,a].min()+e[a]*(n//2)/n; lo=[];hi=[]
        for t in T:
            for sg,o in((1,lo),(-1,hi)):
                r=[]
                for x,y in zip(t,np.roll(t,-1,0)):
                    dx,dy=sg*(c-x[a]),sg*(c-y[a])
                    if dx>=0: r.append(x)
                    if dx*dy<0: r.append(x+(y-x)*dx/(dx-dy))
                if len(r)>2: o.append(np.array(r))
        st+=[lo,hi]
    return out
own=sorted(glob.glob(M_+'*.glb')); lib=sorted({p['piece'] for p in PL if not os.path.exists(f"{M_}{p['piece']}.glb")}-HAVE2); print('new shared',lib)
ITEMS=[('core-hall/'+os.path.basename(f)[:-4],f) for f in own]+[(k,f'{M}pieces/{k}.glb') for k in lib]; meshes=[]; split_={}
for k,f in ITEMS:
    b=k.split('/')[-1]; S=split(k.replace('/','.'),load(f))
    for nm,g,vs,F,uv,ns_ in S:
        if g=='heat': r=np.linalg.norm(vs,axis=1); la=np.arcsin(vs[:,2]/r); lo=np.arctan2(vs[:,1],vs[:,0])%(2*np.pi)/(2*np.pi)*10-int(b[4:]); lo=np.where(lo<-.5,lo+10,np.where(lo>5,lo-10,lo)); uv=np.c_[lo,(la-H0)/(H1-H0)]; g='core_fire'; nm=nm.replace('__heat','__core_fire'); assert -.01<lo.min() and lo.max()<1.01,(b,lo.min(),lo.max())
        if g=='oldeye': uv=vs[:,1:]/520.+.5
        if b.startswith('Brow'):
            C=cut(vs,F,uv,ns_,1900/big[b]); split_[b]=len(C)
            for i,(v,f_,u,n) in enumerate(C): meshes.append((f'{b}p{i}',f'{b}p{i}__{g}',g,v,f_,u,n))
            continue
        if b.startswith('Arm') and g=='holder':
            A=np.c_[vs,uv,ns_]; d=np.linalg.norm(vs,axis=1)-1850+34*np.sin(vs[:,0]*.011+vs[:,1]*.017)*np.cos(vs[:,2]*.013); B=np.c_[A,d]
            for sg,s in((1,'holder'),(-1,'holder_hot')):                       # cut along a line of equal distance, not along the triangles
                V={};L=[];G=[]
                for f in F:
                    t=B[f]; r=[]
                    for x,y in zip(t,np.roll(t,-1,0)):
                        if sg*x[-1]>=0: r.append(x)
                        if x[-1]*y[-1]<0: r.append(x+(y-x)*x[-1]/(x[-1]-y[-1]))
                    ix=[]
                    for q in r:
                        k_=tuple(np.round(q[:8],3))
                        if k_ not in V: V[k_]=len(L); L.append(q[:8])
                        ix.append(V[k_])
                    G+=[[ix[0],ix[a],ix[a+1]] for a in range(1,len(ix)-1) if np.linalg.norm(np.cross(L[ix[a]][:3]-L[ix[0]][:3],L[ix[a+1]][:3]-L[ix[0]][:3]))>1e-2]
                if not G: continue
                L=np.array(L); u=np.unique(G); mp=np.full(len(L),-1); mp[u]=np.arange(len(u)); L=L[u]; n=L[:,5:]; meshes.append((k,nm.replace('__holder','__'+s),s,L[:,:3],mp[np.array(G)].tolist(),L[:,3:5],n/np.linalg.norm(n,axis=1)[:,None]))
            continue
        meshes.append((k,nm,g,vs,F,uv,ns_))
res={}; half=(len(meshes)+1)//2
for q in(0,1):
    n=f'Below_Core{q+1}'
    for k,nm,g,vs,F,uv,ns_ in meshes[q*half:(q+1)*half]:
        assert len(F)<20000; obj(nm,vs,F,uv,ns_); lo,hi=vs.min(0),vs.max(0); c=(lo+hi)/2; s=hi-lo; res[nm]=dict(file=n,piece=k,surface=g,tris=len(F),centre=[round(float(x),3) for x in(c[0],c[2],-c[1])],size=[round(float(x),3) for x in(s[0],s[2],s[1])])
        z=big.get(k.split('/')[-1].split('p')[0] if k.startswith('Brow') else k.split('/')[-1],1.); assert max(s)*z<2048,(nm,s,z)
    marks(n); print(n,round(write(n),1),'MB',flush=True)
json.dump(res,open('res.json','w')); json.dump(split_,open('split.json','w')); print(len(res),'meshes',sum(v['tris'] for v in res.values()),'triangles',split_)
