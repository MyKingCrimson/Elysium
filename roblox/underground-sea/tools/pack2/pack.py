"""Pack the ten islands for Studio: every mesh = one surface, named Piece__surface; small plain colours of a piece share one palette picture.
python3 pack.py parts  -> /tmp/pk2/parts.blend + parts.json ; python3 pack.py files -> import files"""
import bpy,json,os,glob,sys,re,numpy as np,math
sys.path[:0]=['/tmp/k']; M='/mnt/project-files/underground-sea/models/'; OUT='/tmp/pk2/import'
src=open('/tmp/k/geo.py').read(); ns={}
for l in src.split('\n'):
    if l.startswith('TILE='): a,b=l.split('; PLAIN'); exec(a,{},ns); exec('PLAIN'+b,{},ns)
TILE,PLAIN=ns['TILE'],ns['PLAIN']; NEON=dict(glow=(255,190,120),lamp=(255,190,120),green=(120,215,130),flame=(255,120,40),magma=(255,105,30),ember=(150,52,20),worm=(52,128,118),wormdim=(18,52,48))
PAL=[k for k in PLAIN if k not in NEON]
def cell(k): i=PAL.index(k); return ((i%8)+.5)/8,1-((i//8)+.5)/8
R=json.load(open(M+'pieces.json')); EIGHT='bell-column breathing-water upright giants-tools low-roof lamp-field pale-banks drift-line'.split()
PLC={i:json.load(open(f'{M}{i}/placement.json')) for i in EIGHT}
HAVE=set()
for f_ in('res_files_0','res_files_1','res_props'): HAVE|={v['piece'] for v in json.load(open(f'/tmp/pk/{f_}.json')).values()}
def clean():
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
def load(f):
    old=set(bpy.data.objects); import io,contextlib
    with contextlib.redirect_stdout(io.StringIO()): bpy.ops.import_scene.gltf(filepath=f)
    o=[x for x in bpy.data.objects if x not in old and x.type=='MESH']; assert len(o)==1,f; o=o[0]; me=o.data.copy(); me.transform(o.matrix_world)
    for x in [x for x in bpy.data.objects if x not in old]: bpy.data.objects.remove(x)
    return me
def split(name,me):
    """-> [(mesh name, surface, vertices, faces, uv, smooth normals)]"""
    n=len(me.polygons); me.calc_loop_triangles(); mats=[re.sub(r'\.\d+$','',m.name) for m in me.materials]; G={}
    uv=me.uv_layers[0].data; P=np.array([v.co[:] for v in me.vertices]); ln=np.array([c.vector[:] for c in me.corner_normals])
    for t in me.loop_triangles:
        k=mats[t.material_index]; g='palette2' if k in PAL else k; G.setdefault(g,[]).append((t,k))
    o=[]
    for g,L in G.items():
        V={};F=[];vs=[];uvs=[];ns_=[]
        for t,k in L:
            f=[]
            for li,vi in zip(t.loops,t.vertices):
                u=cell(k) if g=='palette2' else tuple(uv[li].uv); key=(vi,round(u[0],4),round(u[1],4),*np.round(ln[li],2))
                if key not in V: V[key]=len(vs); vs.append(P[vi]); uvs.append(u); ns_.append(ln[li])
                f.append(V[key])
            a,b,c=(vs[i] for i in f)
            if np.linalg.norm(np.cross(b-a,c-a))<1e-5: continue                         # the importer drops collapsed triangles: so do we, or sizes differ
            F.append(f)
        use=sorted({i for f in F for i in f}); mp={i:j for j,i in enumerate(use)}; vs=np.array(vs)[use]; uvs=np.array(uvs)[use]; ns_=np.array(ns_)[use]; F=[[mp[i] for i in f] for f in F]
        o.append((f'{name}__{g}',g,vs,F,uvs,ns_))
    return o
def obj(nm,vs,F,uvs,ns_=None,mat=None):
    me=bpy.data.meshes.new(nm); me.from_pydata([tuple(p) for p in vs],[],F); u=me.uv_layers.new(name='UVMap'); L=np.array([i for f in F for i in f]); u.data.foreach_set('uv',np.asarray(uvs,'f')[L].ravel()); me.update()
    if ns_ is not None: me.polygons.foreach_set('use_smooth',[True]*len(F)); me.normals_split_custom_set_from_vertices([tuple(v) for v in ns_])
    if mat: me.materials.append(mat)
    o=bpy.data.objects.new(nm,me); bpy.context.collection.objects.link(o); return o
def marks(f):
    """three small blocks tell the installer how the importer turned the file"""
    for n,p in (('O',(0,0,0)),('X',(40,0,0)),('Y',(0,40,0))):
        q=np.array([(x,y,z) for x in(-1,1) for y in(-1,1) for z in(-1,1)],float)+p; F=[(0,1,3),(0,3,2),(4,6,7),(4,7,5),(0,4,5),(0,5,1),(2,3,7),(2,7,6),(0,2,6),(0,6,4),(1,5,7),(1,7,3)]; obj(f'Mark{n}__{f}',q,[list(a) for a in F],np.zeros((8,2)))
def write(f,mats=False):
    os.makedirs(OUT,exist_ok=True); [x.select_set(True) for x in bpy.data.objects]; bpy.ops.export_scene.gltf(filepath=f'{OUT}/{f}.glb',export_materials='EXPORT' if mats else 'NONE',export_yup=True,export_normals=True,export_tangents=False); clean(); return os.path.getsize(f'{OUT}/{f}.glb')/1e6
if __name__=='__main__':
    clean(); [bpy.data.meshes.remove(m) for m in list(bpy.data.meshes)]; T={}; info=json.load(open('/tmp/pk2/parts.json')) if os.path.exists('/tmp/pk2/parts.json') else {}
    want=sys.argv[1]
    use={p['piece'] for d in PLC.values() for p in d['pieces'] if not p.get('real')}
    LIB=[(k,f'{M}pieces/{k}.glb') for k in sorted(use-HAVE)]; OWN={i:[(f'{i}/{os.path.basename(f)[:-4]}',f) for f in sorted(glob.glob(f'{M}{i}/*.glb'))] for i in sorted(PLC)}
    # pieces of one island travel with it, shared ones in the first files
    home={}
    for k,_ in LIB: w=[i for i,d in PLC.items() if any(p['piece']==k for p in d['pieces'])]; home[k]=w[0] if len(w)==1 else 'shared'
    FILES=[]
    def group(tag,items,cap=84,tri=130000):
        cur=[];nm=0;tr=0
        for k,f in items:
            r=R.get(k.split('/')[-1],{}) if '/' not in k else None; a=5 if r is None else len(r['materials']); b=4000 if r is None else r['triangles']
            if cur and (nm+a>cap or tr+b>tri): FILES.append((tag,cur)); cur=[];nm=tr=0
            cur.append((k,f)); nm+=a; tr+=b
        if cur: FILES.append((tag,cur))
    LIB+=[('roof/'+os.path.basename(f)[:-4],f) for f in sorted(glob.glob(M+'roof/*.glb'))]
    group('East',[x for x in LIB]+[y for i in OWN for y in OWN[i]],cap=150,tri=150000)
    cnt={}; names=[]
    for tag,items in FILES: cnt[tag]=cnt.get(tag,0)+1; names.append((f'Below_{tag}{cnt[tag]}',items))
    if want=='list': [print(n,len(i)) for n,i in names]; sys.exit()
    res={}
    for q,(n,items) in enumerate(names):
        if q%int(sys.argv[2])!=int(sys.argv[3]): continue
        parts=0
        for k,f in items:
            for nm,g,vs,F,uvs,ns_ in split(k.replace('/','.'),load(f)):
                if len(F)==0: continue
                assert len(F)<20000,nm; obj(nm,vs,F,uvs,ns_); lo,hi=vs.min(0),vs.max(0); c=(lo+hi)/2; s=hi-lo; parts+=1
                res[nm]=dict(file=n,piece=k,surface=g,tris=len(F),centre=[round(float(x),3) for x in(c[0],c[2],-c[1])],size=[round(float(x),3) for x in(s[0],s[2],s[1])])
        marks(n); mb=write(n); print(n,len(items),'pieces',parts,'meshes',round(mb,1),'MB',flush=True)
    json.dump(res,open(f'/tmp/pk2/res_{want}_{sys.argv[3]}.json','w'))
