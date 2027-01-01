"""python3 fbx.py OUT [WHO ...]   the five leviathans as files for Studio.
Lev_<Who>_<Piece>[Mid|Far].fbx, Lev_<Who>_<Piece>Glow.fbx (what shines is a small mesh of its own: light masks show nothing in our place), the pictures, Leviathans.json (sizes, places, bones).
Every mesh carries the empty bone Root at the model's own zero, so every piece is seated by that, however the importer turned it."""
import bpy,json,sys,os; from pathlib import Path; import numpy as np; from PIL import Image
OUT=Path(sys.argv[1]); OUT.mkdir(parents=True,exist_ok=True); SRC=Path(os.environ.get('SRC','/tmp/g/out')); TURN=np.array([[0,1,0],[-1,0,0],[0,0,1.]])      # x ahead, y left -> Blender as Studio reads it (ahead = -Y)
WHO=sys.argv[2:] or ['lotan','kishar','nuru','labbu','shaqum']; SHARE=dict(Mid=.34,Far=.09); LIFT=1.2; GLOWMIN=95
def welded(P,F,q=1e-2):
    _,first,i=np.unique(np.round(P/q),axis=0,return_index=True,return_inverse=True); i=i.ravel(); G=i[F]; ok=(G[:,0]!=G[:,1])&(G[:,1]!=G[:,2])&(G[:,0]!=G[:,2]); return first,G[ok],ok
def material(w,p):
    im=Image.open(SRC/w/f'{p}.png').convert('RGB'); im.save(OUT/f'Lev_{w.title()}_{p}_Color.png'); m=bpy.data.materials.new(f'Lev_{w.title()}_{p}'); m.use_nodes=True; n,k=m.node_tree.nodes,m.node_tree.links; x=n.new('ShaderNodeTexImage'); x.image=bpy.data.images.load(str(OUT/f'Lev_{w.title()}_{p}_Color.png')); k.new(x.outputs[0],n['Principled BSDF'].inputs['Base Color']); n['Principled BSDF'].inputs['Roughness'].default_value=.85; return m
def make(w):
    J=json.load(open(SRC/w/'bones.json')); PAR={b['n']:b['p'] for b in J['bones']}; HEAD={b['n']:TURN@np.array(b['h'],float) for b in J['bones']}; ORDER=[b['n'] for b in J['bones']]; rows=[]; gl=[]
    def write(label,P,F,N,UV,names,j,wt,mat,share=1.,true=None,**more):
        """P points, F faces, N and UV per corner"""
        me=bpy.data.meshes.new(label); me.from_pydata(P.tolist(),[],F.tolist()); me.uv_layers.new(name='UVMap').data.foreach_set('uv',UV.ravel().astype('f')); me.polygons.foreach_set('use_smooth',np.ones(len(F),bool)); me.normals_split_custom_set((N/np.maximum(np.linalg.norm(N,axis=1,keepdims=True),1e-9)).tolist()); o=bpy.data.objects.new(label,me); bpy.context.scene.collection.objects.link(o)
        if mat: me.materials.append(mat)
        for i,n in enumerate(names):
            s=((j==i)*wt).sum(1); k=np.flatnonzero(s>.01)
            if len(k): g=o.vertex_groups.new(name=n); [g.add([int(a)],float(s[a]),'REPLACE') for a in k]
        bpy.context.view_layer.objects.active=o
        if share<1: d=o.modifiers.new('d','DECIMATE'); d.ratio=share; bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.ops.object.modifier_apply(modifier='d')
        if true is not None and share<.6:                                     # thinned so far that a point jumped out: keep more
            v=np.array([x.co for x in o.data.vertices])
            if (np.abs(np.ptp(v,axis=0)-true)>np.maximum(.035*true,12)).any(): bpy.data.objects.remove(o); return False
        for x in o.data.vertices:                                              # four bones a point, also where thinning put two points together
            W=sorted(((g.weight,g.group) for g in x.groups),reverse=True)
            if len(W)>4:
                t=sum(a for a,_ in W[:4]); [o.vertex_groups[g].add([x.index],a/t,'REPLACE') for a,g in W[:4]]; [o.vertex_groups[g].remove([x.index]) for _,g in W[4:]]
        used={g.name for g in o.vertex_groups}; keep=set()
        for q in used:
            while q and q in PAR: keep.add(q); q=PAR[q]
        a=bpy.data.armatures.new(label+'Rig'); r=bpy.data.objects.new(label+'Rig',a); bpy.context.scene.collection.objects.link(r); bpy.context.view_layer.objects.active=r; bpy.ops.object.mode_set(mode='EDIT'); root=a.edit_bones.new('Root'); root.head,root.tail=(0,0,0),(0,0,12.); made={}
        for q in ORDER:
            if q in keep: e=made[q]=a.edit_bones.new(q if q!='Root' else 'Root0'); e.head,e.tail=tuple(HEAD[q]),tuple(HEAD[q]+(0,0,12.)); e.parent=made.get(PAR[q],root)
        bpy.ops.object.mode_set(mode='OBJECT'); o.parent=r; o.modifiers.new('Skin','ARMATURE').object=r; bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); r.select_set(True); bpy.ops.export_scene.fbx(filepath=str(OUT/f'{label}.fbx'),use_selection=True,object_types={'MESH','ARMATURE'},mesh_smooth_type='FACE',bake_space_transform=True,add_leaf_bones=False,path_mode='COPY',embed_textures=True,bake_anim=False,global_scale=.01)
        v=np.array([x.co for x in o.data.vertices]); lo,hi=v.min(0),v.max(0); t=lambda p:[round(float(-p[0]),2),round(float(p[2]),2),round(float(p[1]),2)]; most=max(sum(g.weight>1e-3 for g in x.groups) for x in o.data.vertices); bare=sum(not any(g.weight>1e-3 for g in x.groups) for x in o.data.vertices); s=hi-lo; n=len(o.data.polygons); assert n<=20000 and max(s)<=2048 and bare==0,(label,n,s,bare)
        rows.append(dict(mesh=label,size=[round(float(s[i]),2) for i in (0,2,1)],centre=t((lo+hi)/2),triangles=n,points=len(v),bones=len(keep)+1,**more)); print(f'{label:26}{n:6} triangles {len(v):6} points {len(keep)+1:4} bones, most on a point {most}, size {np.round(s).astype(int)}',flush=True); bpy.data.objects.remove(o); bpy.data.objects.remove(r); return True
    for p in J['pieces']:
        z=np.load(SRC/w/f'{p}.npz'); P=z['P']@TURN.T; F=z['F']; N=(z['N']@TURN.T)[F.ravel()]; UV=np.c_[z['UV'][:,0],1-z['UV'][:,1]][F.ravel()]; first,G,ok=welded(P,F); ok3=np.repeat(ok,3); names=[str(a) for a in z['bones']]; m=material(w,p)
        for d in ('Near','Mid','Far'):
            q=SHARE.get(d,1.)
            while not write(f'Lev_{w.title()}_{p}'+(d if d!='Near' else ''),P[first],G,N[ok3],UV[ok3],names,z['j'][first],z['w'][first],m,q,true=np.ptp(P,axis=0),piece=p,detail=d): q*=1.35
        g=SRC/w/f'{p}_glow.png'
        if g.exists():
            b=np.load(SRC/w/f'{p}_lin.npy'); q=b[...,:3]/max(1,b[...,:3].max()); mk=np.where(q<=.0031308,q*12.92,1.055*q**(1/2.4)-.055)*255*(b[...,3:]>.37); side=len(mk); l=mk.max(-1); S=np.array([(1-(a+b)/4,a/4,b/4) for a in range(5) for b in range(5-a)]); uv=z['UV'][F]; x=np.clip(np.einsum('sc,tcd->tsd',S,uv)*side,0,side-1).astype(int); lit=l[x[...,1],x[...,0]]; hot=np.flatnonzero((lit>GLOWMIN).any(1))
            if len(hot): gl.append((p,z,hot,mk,l))
    c=None
    for g in gl: c=glow(w,[g],write)
    return dict(pieces=rows,spine=J['spine'],bones=[dict(n=n,p=PAR[n]) for n in ORDER])
def glow(w,gl,write,cuts=4):
    """what the light mask marks, cut out along its own edge and lifted off the skin"""
    A=[]; names=[]; small=[((i,j),(i+1,j),(i,j+1)) for i in range(cuts) for j in range(cuts-i)]+[((i+1,j),(i+1,j+1),(i,j+1)) for i in range(cuts) for j in range(cuts-i-1)]; S=np.array([[(1-(a+b)/cuts,a/cuts,b/cuts) for a,b in s] for s in small]); col=[]
    for p,z,hot,mk,l in gl:
        side=len(l); nm=[str(a) for a in z['bones']]; [names.append(n) for n in nm if n not in names]; to=np.array([names.index(n) for n in nm]); W=lambda i:(z['j'][i],z['w'][i])
        for t in hot:
            f=z['F'][t]; u=S.reshape(-1,3)@z['UV'][f]*side-.5; u=np.clip(u,0,side-1.001); a=u.astype(int); q=u-a; L=((l[a[:,1],a[:,0]]*(1-q[:,0])+l[a[:,1],a[:,0]+1]*q[:,0])*(1-q[:,1])+(l[a[:,1]+1,a[:,0]]*(1-q[:,0])+l[a[:,1]+1,a[:,0]+1]*q[:,0])*q[:,1]).reshape(-1,3)-GLOWMIN; full=np.zeros((3,len(names))); [np.add.at(full[c],to[z['j'][f[c]]],z['w'][f[c]]) for c in range(3)]
            for s,k in zip(S,L):
                if (k<=0).all(): continue
                ring=[]
                for c in range(3):
                    d=(c+1)%3
                    if k[c]>0: ring.append(s[c])
                    if (k[c]>0)!=(k[d]>0): ring.append(s[c]+(s[d]-s[c])*k[c]/(k[c]-k[d]))
                for i in range(1,len(ring)-1): B=np.array([ring[0],ring[i],ring[i+1]]); n=B@z['N'][f]; n/=np.linalg.norm(n,axis=1,keepdims=True); A.append((B@z['P'][f]+n*LIFT,n,B@full))
            col.append(mk[a[:,1],a[:,0]][l[a[:,1],a[:,0]]>GLOWMIN].reshape(-1,3))
    c=np.concatenate(col).mean(0); c=c/c.max(); P=np.concatenate([a[0] for a in A])@TURN.T; N=np.concatenate([a[1] for a in A])@TURN.T; M=np.zeros((len(P),len(names))); i=0
    for a in A: M[i:i+3,:a[2].shape[1]]=a[2]; i+=3
    k=np.argsort(-M,1)[:,:4]; v=np.take_along_axis(M,k,1); v=np.where(v<.02,0,v); v/=v.sum(1,keepdims=True); F=np.arange(len(P)).reshape(-1,3); first,G,ok=welded(P,F,.05); o3=np.repeat(ok,3); n=len(G); share=min(1.,5000/n); write(f'Lev_{w.title()}_{gl[0][0]}Glow',P[first],G,N[o3],np.zeros((3*n,2)),names,k[first],v[first],None,share,piece=gl[0][0],detail='Glow',colour=[round(float(x),3) for x in c])
if __name__=='__main__':
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.context.scene.unit_settings.scale_length=1; f=OUT/'Leviathans.json'; D=json.load(open(f)) if f.exists() else {}
    for w in WHO: D[w]=make(w); json.dump(D,open(f,'w'),indent=1)
