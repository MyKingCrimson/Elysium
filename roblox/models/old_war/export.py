import json,os,shutil,sys;sys.argv=['look.py','x','near','1','1','x'];exec(open('look.py').read().split("if __name__")[0])
D='/mnt/project-files/world-surfaces/woods-v2/old-war-shapes/game/';os.makedirs(D,exist_ok=True);plain={}
ARMS=('Sword','Spear','Arrow','Helmet','Shield','Banner');PLANT=('Red','Rust','White','Blossom','Tail','VineH','VineW','Ivy','Root','ThrowerRoots','ThrowerVines','GateVines','TempleVines','TempleRoots')
FILES={'war-1-arms-and-banners':[n for n in O if n.startswith(ARMS)],'war-3-plants':[n for n in O if n.startswith(PLANT)]};FILES['war-2-ruins-and-wagons']=[n for n in O if not any(n in v for v in FILES.values())]
DIST=dict(small=(40,85,130),big=(60,130,300),huge=(90,200,None));HANG=('BannerCaught','Blossom','Tail','VineHang','IvyHang');sh={};N=0
for f in sorted(FILES):
    for o in list(bpy.data.objects):bpy.data.objects.remove(o)
    for n in FILES[f]:
        q=O[n];c=DIST[q['size']];sh[n]=dict(file=f,change=c[:2],gone=c[2],**({'hangs':True} if n.startswith(HANG) else {}),parts=[],solid=q['solid'])
        for l,t in(('near',''),('mid','_Mid'),('far','_Far')):
            for k,m in q[l].items():
                nm=f'{n}_{k}{t}';me=mesh(nm,k,m);me.materials.clear();plain.setdefault(k,bpy.data.materials.new('P_'+k));me.materials.append(plain[k]);o=bpy.data.objects.new(nm,me);bpy.context.scene.collection.objects.link(o);N+=1
                sh[n]['parts'].append(dict(name=nm,surface=k,level=l,triangles=len(m['F']),size=[round(float(v),3) for v in np.ptp(m['V'],0)],middle=[round(float(v),3) for v in (m['V'].max(0)+m['V'].min(0))/2]))
    bpy.ops.object.select_all(action='DESELECT');[o.select_set(True) for o in bpy.data.objects]
    bpy.ops.export_scene.fbx(filepath=f+'.fbx',use_selection=True,path_mode='STRIP',embed_textures=False,axis_forward='-Z',axis_up='Y',apply_scale_options='FBX_SCALE_ALL',mesh_smooth_type='OFF',add_leaf_bones=False,bake_anim=False);shutil.copyfile(f+'.fbx',D+f+'.fbx')
json.dump(dict(about="1 unit = 1 stud; foot (or tie point where 'hangs') at 0,0,0, front toward +z. Part's position = place * turn * middle. solid = invisible blocks: at, size, rows of the turn (CFrame.fromMatrix's three rows). change = studs at which near turns to middle and middle to far; gone = studs after which it is not shown",shapes=sh),open('list.json','w'),separators=(',',':'));shutil.copyfile('list.json',D+'list.json')
for p in('war-atlas.png','war-cloth.png'):shutil.copyfile(p,D+p)
t=lambda l:sum(p['triangles'] for s in sh.values() for p in s['parts'] if p['level']==l);print('shapes',len(sh),'parts',N,'triangles',[t(l) for l in('near','mid','far')],'heaviest',max((p['triangles'],p['name']) for s in sh.values() for p in s['parts']))
# read back
bad=0;seen=0
for f in FILES:
    for o in list(bpy.data.objects):bpy.data.objects.remove(o)
    bpy.ops.import_scene.fbx(filepath=f+'.fbx')
    for o in bpy.data.objects:
        n=o.name.split('_')[0];p=[p for p in sh[n]['parts'] if p['name']==o.name][0];V=np.array([(o.matrix_world@v.co)[:] for v in o.data.vertices])[:,[0,2,1]]*[1,1,-1];e=max(abs(np.ptp(V,0)-p['size']).max(),abs((V.max(0)+V.min(0))/2-p['middle']).max());seen+=1;bad+=e>.01
        nn=np.array([c.vector[:] for c in o.data.corner_normals]).reshape(-1,3,3).sum(1);w=np.einsum('ij,ij->i',nn,np.array([q.normal[:] for q in o.data.polygons]));bad+=(w<0).mean()>.01
print('read back',seen,'wrong',bad)
