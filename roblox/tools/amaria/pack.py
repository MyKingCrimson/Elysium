"""python3 pack.py OUT KIND_STAGE...   The corrupted people as files for Studio: one mesh per file, its picture inside where it has one of its own.
Bones stand upright, as the creature base wants them (a pose is a bone's Transform as it is). Parts that go on their own are own meshes (Shape).
Hair takes its colours from a strip in the person's own picture, so nothing hangs on vertex colours. Writes OUT/Amaria_*.fbx and OUT/KIND_STAGE.json (build_body.py)."""
import bpy,sys,json,os,numpy as np
from PIL import Image
OUT=sys.argv[1]; GAME=os.environ.get('AMARIA_GAME','game')+'/'; os.makedirs(OUT,exist_ok=True)
WHO={1:('f1','f2','m1','m2'),2:('f1','f2','m1','m2'),3:('f1','f2','m1','m2'),4:('f1','f2','f3','m1','m2','m3')}; SEEDS={1:'abc',2:'abc',3:'ab',4:'ab'}
LIGHT=.40       # the lighter mesh for farther away
srgb=lambda c: np.where(c<=.0031308,c*12.92,1.055*np.maximum(c,1e-9)**(1/2.4)-.055)
def read(k,s,w):
    bpy.ops.wm.open_mainfile(filepath=f'{GAME}{k}_{s}_{w}.blend'); A=[o for o in bpy.data.objects if o.type=='ARMATURE'][0]; B={b.name:(b.parent.name if b.parent else None,np.array(b.head_local)) for b in A.data.bones}; R={}
    for o in bpy.data.objects:
        col=dye=None
        if o.type!='MESH' or o.name.split('.')[0].endswith(('_mid','_far')): continue
        m=o.data; m.calc_loop_triangles(); T=np.array([t.vertices for t in m.loop_triangles]); L=np.array([t.loops for t in m.loop_triangles]); P=np.array([v.co for v in m.vertices]); cn=np.array([n.vector for n in m.corner_normals]); uv=np.array([u.uv for u in m.uv_layers[0].data]) if m.uv_layers else np.zeros((len(m.loops),2))
        G={g.index:g.name for g in o.vertex_groups}; ws=[{G[g.group]:g.weight for g in v.groups if g.weight>1e-3} for v in m.vertices]
        if m.color_attributes:
            vi=np.array([l.vertex_index for l in m.loops]); g=lambda c: (lambda d: d if c.domain=='CORNER' else d[vi])(np.array([q.color[:3] for q in c.data])); C={c.name:c for c in m.color_attributes}; col=g(C.get('Col') or m.color_attributes[0]); dye=g(C['dye']) if 'dye' in C else np.ones_like(col)
        R['hair' if '_Hair_' in o.name else 'skin' if '_Skin_' in o.name else 'body']=dict(P=P[T].reshape(-1,3),N=cn[L].reshape(-1,3),UV=uv[L].reshape(-1,2),w=[ws[i] for i in T.ravel()],col=None if col is None else col[L].reshape(-1,3),dye=None if col is None else dye[L].reshape(-1,3),clear=o.get('clear'),vi=T.ravel())
    return B,R
def strip(im,H):
    """puts the hair's colours into empty places of the picture, one strip from dark to light for each dye; gives the hair its places there"""
    a=np.asarray(im).astype(int).copy(); W_,H_=im.size; H['UV']=np.zeros((len(H['col']),2)); d,di=np.unique(np.round(H['dye'],3),axis=0,return_inverse=True); di=di.ravel(); print('dyes',len(d)); assert len(d)<9
    for k in range(len(d)):
        me=di==k; v=H['col'][me].mean(1); free=(a.sum(2)<=6); S=np.pad(np.cumsum(np.cumsum(free,0),1),((1,0),(1,0)))
        for w,h in((20,200),(200,20),(16,136),(136,16),(12,104),(104,12),(8,72),(72,8)):
            q=S[h:,w:]-S[:-h,w:]-S[h:,:-w]+S[:-h,:-w]; ok=np.argwhere(q==w*h)
            if len(ok): y,x=ok[0]; break
        else: raise SystemExit('no room for the hair')
        lo,hi=v.min(),max(v.max(),v.min()+1e-3); l=max(w,h); m=4; s=np.clip((np.arange(l)+.5-m)/(l-2*m),0,1); g=np.maximum(srgb(np.clip((lo+(hi-lo)*s)[:,None]*H['dye'][me].mean(0),0,1))*255+.5,3); tall=h>w
        a[y:y+h,x:x+w]=np.repeat(g[:,None],w,1) if tall else np.repeat(g[None],h,0); al=m+(v-lo)/(hi-lo)*(l-2*m); X=np.full(len(v),x+w/2) if tall else x+al; Y=y+al if tall else np.full(len(v),y+h/2); H['UV'][me]=np.c_[X/W_,1-Y/H_]
    return Image.fromarray(a.astype('u1'))
def cut(D,mask): i=np.repeat(mask,3); return dict(P=D['P'][i],N=D['N'][i],UV=D['UV'][i],w=[q for q,k in zip(D['w'],i) if k])
def glue(*L): L=[l for l in L if l is not None and len(l['P'])]; return dict(P=np.concatenate([l['P'] for l in L]),N=np.concatenate([l['N'] for l in L]),UV=np.concatenate([l['UV'] for l in L]),w=sum([list(l['w']) for l in L],[]))
def main(D): # the bone that carries each triangle most
    r=[]
    for i in range(0,len(D['w']),3):
        q={}
        for w in D['w'][i:i+3]:
            for n,x in w.items(): q[n]=q.get(n,0)+x
        r.append(max(q,key=q.get))
    return np.array(r)
ROWS={}
def write(label,D,B,shape,detail,picture=None,ratio=1.,**more):
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.context.scene.unit_settings.scale_length=1
    key=np.c_[np.round(D['P'],4),np.round(D['UV'],5),np.round(D['N'],1)]; bn=sorted({n for w in D['w'] for n in w}); wi=np.array([[w.get(n,0) for n in bn] for w in D['w']]); key=np.c_[key,np.round(wi,2)]; _,first,inv=np.unique(key,axis=0,return_index=True,return_inverse=True); F=inv.ravel().reshape(-1,3); ok=(F[:,0]!=F[:,1])&(F[:,1]!=F[:,2])&(F[:,0]!=F[:,2]); P=D['P'][first]; cr=np.linalg.norm(np.cross(P[F[:,1]]-P[F[:,0]],P[F[:,2]]-P[F[:,0]]),axis=1); ok&=cr>1e-5; F=F[ok]; N=D['N'].reshape(-1,3,3)[ok]; UV=D['UV'].reshape(-1,3,2)[ok]
    me=bpy.data.meshes.new(label); me.from_pydata(P.tolist(),[],F.tolist()); me.uv_layers.new(name='UVMap').data.foreach_set('uv',UV.ravel()); me.polygons.foreach_set('use_smooth',[True]*len(F)); me.normals_split_custom_set(N.reshape(-1,3).tolist()); o=bpy.data.objects.new(label,me); sc=bpy.context.scene; sc.collection.objects.link(o)
    for j,n in enumerate(bn):
        g=o.vertex_groups.new(name=n); W=wi[first,j]
        for i in np.flatnonzero(W>0): g.add([int(i)],float(W[i]),'REPLACE')
    bpy.context.view_layer.objects.active=o; o.select_set(True)
    if ratio<1: # fewer triangles; joined first, so that it thins as one skin
        me.normals_split_custom_set([(0,0,0)]*len(me.loops)); q=o.modifiers.new('d','DECIMATE'); q.ratio=ratio; q.use_collapse_triangulate=True; bpy.ops.object.modifier_apply(modifier='d')
    bpy.ops.object.vertex_group_limit_total(group_select_mode='ALL',limit=4); bpy.ops.object.vertex_group_normalize_all(group_select_mode='ALL',lock_active=False); me=o.data
    if picture: m=bpy.data.materials.new(label); m.use_nodes=True; x=m.node_tree.nodes.new('ShaderNodeTexImage'); x.image=bpy.data.images.load(f'{OUT}/{picture}'); m.node_tree.links.new(x.outputs[0],m.node_tree.nodes['Principled BSDF'].inputs['Base Color']); me.materials.append(m)
    used={o.vertex_groups[g.group].name for v in me.vertices for g in v.groups if g.weight>1e-4}; keep=set()
    for n in used:
        while n and n!='Root': keep.add(n); n=B[n][0]
    a=bpy.data.armatures.new(label+'Rig'); r=bpy.data.objects.new(label+'Rig',a); sc.collection.objects.link(r); bpy.context.view_layer.objects.active=r; bpy.ops.object.mode_set(mode='EDIT'); e=a.edit_bones.new('Root'); e.head,e.tail=(0,0,0),(0,0,1)
    for n,(p,h) in B.items():
        if n in keep: e=a.edit_bones.new(n); e.head,e.tail=tuple(h),tuple(h+np.array((0,0,1.))); e.parent=a.edit_bones[p if p else 'Root']
    bpy.ops.object.mode_set(mode='OBJECT')
    for g in [g for g in o.vertex_groups if g.name not in keep and g.name!='Root']: o.vertex_groups.remove(g)
    o.parent=r; o.modifiers.new('Skin','ARMATURE').object=r; bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); r.select_set(True)
    bpy.ops.export_scene.fbx(filepath=f'{OUT}/{label}.fbx',use_selection=True,object_types={'MESH','ARMATURE'},mesh_smooth_type='FACE',bake_space_transform=True,add_leaf_bones=False,path_mode='COPY',embed_textures=True,bake_anim=False,global_scale=.01)
    me.calc_loop_triangles(); V=np.array([v.co for v in me.vertices]); T=np.array([t.vertices for t in me.loop_triangles]); ar=np.linalg.norm(np.cross(V[T[:,1]]-V[T[:,0]],V[T[:,2]]-V[T[:,0]]),axis=1)/2; kp=V[np.unique(T[ar>1e-5])]; lo,hi=kp.min(0),kp.max(0); c=(lo+hi)/2; s=hi-lo; assert len(T)<=20000,(label,len(T)); assert all(sum(1 for g in v.groups if g.weight>0)<=4 for v in me.vertices)
    ROWS[label]=dict(size=[round(float(s[i]),3) for i in(0,2,1)],centre=[round(float(-c[0]),3),round(float(c[2]),3),round(float(c[1]),3)],triangles=len(T),bones=len(keep)+1,shape=shape,detail=detail,picture=bool(picture),**more); print('%-30s %6d triangles %3d bones %s'%(label,len(T),len(keep)+1,shape),flush=True); return label
def pair(label,D,B,shape,picture=None,far=True,ratio=1.,light=LIGHT,**m):
    a=[write(label,D,B,shape,'Near',picture,ratio,**m)]
    if far: a.append(write(label+'_Mid',D,B,shape,'Mid',None,ratio*light,**m))
    return a
IN={L:{L+q for q in('Hips','Chest','Tail','FlapR','FlapL','HemR','HemL')} for L in 'BC'}; GONE={'CHeadR','CHeadL','CShutR','CShutL'}
def people(K,s):
    T={}; shared={}
    for w in WHO[s]:
        B,R=read(K,s,w); pic=f'Amaria_{K}{s}_{w}.png'; im=Image.open(f'{GAME}{K}_{s}_{w}.png').convert('RGB'); im=strip(im,R['hair']); im=im.resize((512,512),Image.LANCZOS) if s<3 else im; im.save(f'{OUT}/{pic}'); sex=w[0].upper(); L=[]; n=f'Amaria_{K}{s}_'; once=lambda k,f: shared.setdefault(k,None) or shared.__setitem__(k,f()) or shared[k]
        b,h=R['body'],R['hair']; mb,mh=main(b),main(h); isin=lambda m,f: np.array([f(x) for x in m])
        if K=='Seen':
            st=isin(mb,lambda x:x.startswith('Pull')); L+=once(('body',sex),lambda:pair(n+f'Body{sex}',cut(b,~st),B,''))
            if st.any(): L+=once(('strands',sex),lambda:pair(n+f'Strands{sex}',cut(b,st),B,'Strands',far=False))
            L+=pair(n+f'Hair_{w}',h,B,'Hair',pic,far=False); c=R['skin']; k=f'{w}' if s==1 else sex; sk=f'Amaria_{K}{s}_Skin{k}.png'
            if ('skin',k) not in shared: Image.open(f'{GAME}{K}_{s}_{w}_skin.png').convert('RGB').resize((256,256) if s<3 else (512,512),Image.LANCZOS).save(f'{OUT}/{sk}')
            L+=once(('skin',k),lambda:pair(n+f'Skin{k}',c,B,'Skin',sk,far=False,clear=round(1-float(c['clear']),3) if c['clear'] is not None else 0))
        elif K=='Known' and s>2:
            f=lambda q:(lambda x: 'Child' if s==4 and(x.startswith('Seed') or x in GONE) else 'C' if x in IN['C'] else 'B' if x in IN['B'] or x in('BHeadR','BHeadL') else ''); g=f(0); sb,sh=np.array([g(x) for x in mb]),np.array([g(x) for x in mh])
            L+=pair(n+w,glue(cut(b,sb==''),cut(h,sh=='')),B,'',pic); L+=pair(n+f'B_{w}',glue(cut(b,sb=='B'),cut(h,sh=='B')),B,'B',far=False)
            if s==4: assert not (sh=='C').any(); L+=once(('C',sex),lambda:pair(n+f'C{sex}',cut(b,sb=='C'),B,'C',far=False)); L+=pair(n+f'Child_{w}',glue(cut(b,sb=='Child'),cut(h,sh=='Child')),B,'Child',far=False)
        elif K=='Back':
            her=lambda x: x.startswith('Her'); lost=lambda x: x in('HerHead','HerNeck') or x.startswith('HerHand'); sb,sh=isin(mb,her),isin(mh,her)
            L+=pair(n+w,glue(cut(b,~sb),cut(h,~sh)),B,'',pic)
            if s<4: L+=pair(n+f'Coat_{w}',glue(cut(b,sb),cut(h,sh)),B,'Coat',far=False)
            else: lb=isin(mb,lost); L+=once(('coat',sex),lambda:pair(n+f'Coat{sex}',cut(b,sb&~lb),B,'Coat')); L+=pair(n+f'Lost_{w}',glue(cut(b,lb),cut(h,sh)),B,'Lost',far=False)
        else: L+=pair(n+w,glue(b,h),B,'',pic)
        T[w]=dict(meshes=L,picture=pic)
    return T
def islands(D):
    k=np.round(D['P'],3); _,i=np.unique(k,axis=0,return_inverse=True); i=i.ravel().reshape(-1,3); p=np.arange(i.max()+1)
    def f(x):
        while p[x]!=x: p[x]=p[p[x]]; x=p[x]
        return x
    for a,b,c in i: a,b,c=f(a),f(b),f(c); p[b]=a; p[c]=a
    return np.array([f(a) for a in i[:,0]])
def held(s):
    T={}
    for w in SEEDS[s]:
        B,R=read('Held',s,w); D=R['body']; n=f'Amaria_Held{s}_'; pic=None
        if s==1 and w=='a': Image.open(GAME+'Held_People.png').convert('RGB').save(f'{OUT}/Amaria_Held_People.png'); pic='Amaria_Held_People.png'
        if s<3: L=pair(n+w,D,B,'',pic)
        else:
            I=islands(D); C=D['P'].reshape(-1,3,3).mean(1); u=np.unique(I); cc=np.array([C[I==i].mean(0) for i in u]); nn=np.array([(I==i).sum() for i in u]); m0=np.median(cc,0); h=D['P'][:,2].max(); q=np.sqrt(((cc[:,0]-m0[0])/(.40*h))**2+((cc[:,1]-m0[1])/(.47*h))**2+((cc[:,2]-m0[2]*.9)/(.53*h))**2); o=np.argsort(q); half=u[o][np.cumsum(nn[o])<=nn.sum()/2]; inner=np.isin(I,half); r=min(1,18500/max(inner.sum(),(~inner).sum()))
            L=pair(n+w,cut(D,inner),B,'',ratio=r)+pair(n+f'Edge_{w}',cut(D,~inner),B,'Edge',ratio=r)
            if s==4:
                if 'two' not in T: _,R1=read('Held',1,'a'); E=R1['body']; E['w']=[{'Root':1.}]*len(E['P']); T['two']=pair(n+'Two',E,B,'Two',far=False)
                L=L+T['two']
        T[w]=dict(meshes=L,picture='Amaria_Held_People.png')
    T.pop('two',None); return T
for a in sys.argv[2:]:
    ROWS.clear(); K,s=a.split('_'); s=int(s); T=held(s) if K=='Held' else people(K,s); json.dump(dict(meshes=ROWS,people=T),open(f'{OUT}/{a}.json','w'),indent=1); print(a,len(ROWS),'meshes',sum(r['triangles'] for r in ROWS.values()),'triangles',sum(r['picture'] for r in ROWS.values()),'pictures')
