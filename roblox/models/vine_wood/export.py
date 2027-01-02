import json,os,shutil,sys,pickle;sys.argv=['look.py','x','near','1','1','x'];exec(open('look.py').read().split("if __name__=='__main__'")[0]);S=pickle.load(open('solid.pkl','rb'))
for n_ in O:
    for q_ in O[n_].values():
        if 'bush' in q_:q_['leaves_plane3' if 'Grape' in n_ else 'leaves_green3']=q_.pop('bush')
D='/mnt/project-files/world-surfaces/woods-v2/vine-shapes/game/';os.makedirs(D,exist_ok=True);plain={};N=0;sh={};LV=(('near',''),('mid','_Mid'),('far','_Far'))
SMALL=('Grape','Berry','VineBlossom','Straw','Amber','RedM')
FILES={'vine-1-fruit-and-plants':[n for n in O if n.startswith(SMALL)],'vine-2-vines-and-houses':[n for n in O if not n.startswith(SMALL)]}
DIST=dict(GrapeBush=(45,110,200),BerryBush=(40,100,160),GrapeCluster=(28,65,130),VineBow=(50,120,300),Grapes=(30,60,90),Berry=(25,55,90),VineBlossom=(25,55,90),Straw=(25,50,90),Amber=(30,60,110),RedM=(40,85,200),TreeHouse=(80,180,None),Old=(90,200,None),Broken=(70,160,450),Ladder=(60,140,350),Hanging=(70,160,450),Vine=(60,130,400))
def dist(n):return (60,150,500) if n.endswith('Vines') else next(v for k,v in DIST.items() if n.startswith(k))
PIC=dict(leaves_plane3='leaves_plane3',leaves_green3='leaves_green3',Paint='vine-atlas',Glow='vine-atlas',Monstera='vine-monstera',boards='vine-wood',weave='weave',leaf_wine='leaf_wine',leaves_plane='leaves_plane',stone='stone',f_moss='f_moss')
both=lambda n,k:k in('leaves_plane3','leaves_green3','Monstera','leaf_wine','leaves_plane','weave','f_moss') or (k=='Paint' and n.startswith(('Berry','VineBlossom','Straw','Amber','RedM','Old','Broken'))) or k=='Glow'
for f in FILES:
    for o in list(bpy.data.objects):bpy.data.objects.remove(o)
    for n in FILES[f]:
        c=dist(n);hang=n.startswith(('Grapes','GrapeCl','BerryRed','BerryBlue','VineHang','VineBundle','VineBow','VineBlossom'));sh[n]=dict(file=f,change=c[:2],gone=c[2],**({'leaves_gone':260} if n.startswith('Vine') and 'Blossom' not in n else {}),**({'hangs':True} if hang else {}),parts=[],solid=S.get(n,[]))
        for l,t in LV:
            for k,m in O[n][l].items():
                if 'Bush' in n: # skins turned to the side their light comes from
                    P=m['V'][m['F']];w=np.einsum('ij,ij->i',np.cross(P[:,1]-P[:,0],P[:,2]-P[:,0]),m['N'][m['F']].sum(1))<0;m['F'][w]=m['F'][w][:,::-1]
                nm=f'{n}_{k}{t}';me=mesh(nm,k,m);me.materials.clear();plain.setdefault(k,bpy.data.materials.new('P_'+k));me.materials.append(plain[k]);o=bpy.data.objects.new(nm,me);bpy.context.scene.collection.objects.link(o);N+=1
                sh[n]['parts'].append(dict(name=nm,surface=k,picture=PIC[k],both_sides=both(n,k),level=l,triangles=len(m['F']),size=[round(float(v),3) for v in np.ptp(m['V'],0)],middle=[round(float(v),3) for v in (m['V'].max(0)+m['V'].min(0))/2]))
    bpy.ops.object.select_all(action='DESELECT');[o.select_set(True) for o in bpy.data.objects]
    bpy.ops.export_scene.fbx(filepath=f+'.fbx',use_selection=True,path_mode='STRIP',embed_textures=False,axis_forward='-Z',axis_up='Y',apply_scale_options='FBX_SCALE_ALL',mesh_smooth_type='OFF',add_leaf_bones=False,bake_anim=False);shutil.copyfile(f+'.fbx',D+f+'.fbx')
json.dump(dict(about="1 unit = 1 stud; origin as in the style thread's file (foot, tie point, or for tree houses, their vines and ladders the middle of the trunk at deck height). Part's position = place * turn * middle. solid = invisible blocks: kind block / rail / climb (an invisible TrussPart), at, size, rows of the turn (CFrame.fromMatrix's three rows). change = studs at which near turns to middle and middle to far; leaves_gone = studs after which only the rope is shown; gone = studs after which nothing is shown. both_sides = DoubleSided on",shapes=sh),open('list.json','w'),separators=(',',':'));shutil.copyfile('list.json',D+'list.json')
pl=json.load(open('places.json'))
def grow(n):
    s=sh[n];z=[round(float(v),2) for v in np.ptp(np.concatenate([m['V'] for m in O[n]['near'].values()]),0)];R=dict(GrapeCl=('fruit','rule',[1,3],[3,8],'the thick vines from tree to tree, trunks and ruins','on vines: hook bow, stem, wall'),GrapeBu=('bush','rule',[1,2],[8,20],'at trunks, ruins and thickets','game leaves with a mesh of fruit'),BerryBu=('bush','rule',[1,2],[8,20],'at trunks, ruins and paths','game leaves with a mesh of fruit'),Grapes=('fruit','rule',[2,5],[1.5,4],'the skin of grape bushes and the ropes of vines','on vines: places in ../grapes-on-vines.json; never in the open air'),Berry=('fruit','rule',[3,7],[.8,2],'the skin of berry bushes, now and then a vine','BerryRed four times as often as the others, one colour per bush'),VineBlossom=('flower','rule',[1,3],[2,6],'the ropes of vines, beside grapes',''),Straw=('small plant','rule',[3,6],[1.2,3],'ground, half shade, edge of the path',''),Amber=('mushroom','rule',[3,5],[.6,1.8],'ground, foot of trunks and stones','one big one with smaller ones round it, turn freely'),RedM=('leaf plant','rule',[2,4],[3,6],'ground, both sides of the path and round trunks','mix the four, scale 0.7 to 1.3'),VineHang=('hanging vine','rule',[2,6],[2,7],'from branches, bows and decks','choose the one whose length fits, then scale by at most 0.8 to 1.2; free end 6 or more above a path'),VineBundle=('hanging vine','rule',[1,1],[20,40],'from thick branches',''),VineBow=('bow between trees','rule',[1,3],[10,30],'from trunk to trunk','23, 35 and 47 long; lowest point 9 or more above a path'),VineWrap=('wrapped round a trunk','rule',[1,2],[0,0],'trunk','made for a trunk of about 7 wide at the foot: scale to the trunk'),VineCreep=('creeping vine','rule',[1,3],[4,10],'ground, foot of trunks, over stones',''))
    for k,v in R.items():
        if n.startswith(k):return dict(kind=v[0],laid=v[1],group=v[2],apart=v[3],on=v[4],note=v[5],CollisionFidelity='Box',size=z)
    return dict(kind='building',laid='piece',group=[1,1],apart=[0,0],on='see ../places.json',note='stands on the blocks under solid in list.json',CollisionFidelity='Box',size=z)
json.dump(dict(about='laid: rule = laid near the player by rule, same place every time; piece = stored as a real piece in the file. group = how many stand together, apart = studs between them, on = where it grows. Amounts per 100 x 100: ../vine-zones.json. CollisionFidelity Box and CanCollide off everywhere: what is walked on, climbed or bumped into is carried by the invisible blocks in list.json.',shapes={n:grow(n) for n in O}),open(D+'grow.json','w'),indent=1)
for p in('vine-atlas.png','vine-monstera.png','vine-wood.png','weave.png','leaf_wine.png'):shutil.copyfile(p,D+p)
t=lambda l:sum(p['triangles'] for s in sh.values() for p in s['parts'] if p['level']==l);print('shapes',len(sh),'parts',N,{f:len(v) for f,v in FILES.items()},'triangles',[t(l) for l,_ in LV])
bad=0;seen=0
for f in FILES:
    for o in list(bpy.data.objects):bpy.data.objects.remove(o)
    bpy.ops.import_scene.fbx(filepath=f+'.fbx')
    for o in bpy.data.objects:
        nm=o.name;n=nm.split('_')[0];p=[p for p in sh[n]['parts'] if p['name']==nm][0];V=np.array([(o.matrix_world@v.co)[:] for v in o.data.vertices])[:,[0,2,1]]*[1,1,-1];e=max(abs(np.ptp(V,0)-p['size']).max(),abs((V.max(0)+V.min(0))/2-p['middle']).max());seen+=1;nn=np.array([c.vector[:] for c in o.data.corner_normals]).reshape(-1,3,3).sum(1);w=np.einsum('ij,ij->i',nn,np.array([q.normal[:] for q in o.data.polygons]));x=(w<0).mean();b=e>.01 or len(o.data.polygons)!=p['triangles'] or x>.02;bad+=b
        if b:print(nm,round(float(e),3),len(o.data.polygons),p['triangles'],round(float(x),3))
print('read back',seen,'wrong',bad)
