# close-ups of the corrected pilot: python shots2.py <case>
import sys,os,math
sys.path.insert(0,'/tmp/f2'); sys.path.insert(0,'/tmp/hairwt/roblox/models/items')
from pathlib import Path
import shots as S, bpy
from shots import R,kit,styles
L,D='#f1d3b8','#4e321f'
# id: people, face png, skin, hair, dye, helm, armour
C={}
for f,h,d in(('Steady','SidePart','brown'),('Keen','ChinBob','black'),('Gentle','LongWaves','auburn'),('Hollow','LongLocs','raven')):
    C[f'{f}_fair']=('Human',f'h_{f}_fair',L,h,d,None); C[f'{f}_deep']=('Human',f'h_{f}_deep',D,h,d,None)
C['Orc']=('Orc','o_Stern','#7f8c62','LongLocs','black',None); C['Werewolf']=('Werewolf','w_Keen','#b07a52','SidePart','ash',None)
C['Crowned']=('Human','h_Crowned_deep','#7c5233','HighTail','black',None); C['HighElf']=('HighElf','e_Hooded','#eadfd6','LongWaves','blond',None)
for f,sk in(('Steady_fair',L),('Gentle_deep',D)): C['fringe_'+f]=('Human','h_'+f,sk,'LongBangs','chestnut',None)
C['fringe_Keen_fair']=('Human','h_Keen_fair',L,'Hime','raven',None); C['fringe_Orc']=('Orc','o_Stern','#7f8c62','LongBangs','black',None)
C['helm_Steady_fair']=('Human','h_Steady_fair',L,None,'black','HareHelm'); C['helm_Hollow_deep']=('Human','h_Hollow_deep',D,None,'black','RangerHood')
C['helm_Gentle_deep']=('Human','h_Gentle_deep',D,None,'black','InquisitorHelm'); C['helm_Orc']=('Orc','o_Stern','#7f8c62',None,'black','BoarHelm'); C['helm_Werewolf']=('Werewolf','w_Keen','#b07a52',None,'black','HareHelm')
def tube(P,r0,r1,col):
    cu=bpy.data.curves.new('t','CURVE'); cu.dimensions='3D'; cu.bevel_depth=1; cu.bevel_resolution=6; cu.use_fill_caps=True; sp=cu.splines.new('NURBS'); sp.points.add(len(P)-1); sp.use_endpoint_u=True; sp.order_u=4; sp.resolution_u=16
    for i,(p,q) in enumerate(zip(sp.points,P)): p.co=(*q,1); p.radius=r0+(r1-r0)*(i/(len(P)-1))**1.4
    o=bpy.data.objects.new('t',cu); bpy.context.collection.objects.link(o); o.data.materials.append(R.material('tusk',R.lin(col),.45)); return o
def helm(name):
    import armour_forged,armour_hide,armour_lore,armour_fantasy,armour_head,forge
    mod=next(m for m in(armour_forged,armour_hide,armour_lore,armour_fantasy,armour_head) if name in m.ITEMS)
    ob=forge.finish(name,mod.ITEMS[name]()); maps=forge.bake(ob,Path('/tmp/f2/helmtex'),256); me=forge.split_meshes(ob); forge.baked_material(me,maps,mannequin_tint(name))
    for o in me: o.scale=(1.2,1.2,1.2)
    return me
def mannequin_tint(n): return (0.5,0.53,0.57)
def shot(id):
    race,png,skin,hs,dye,hm=C[id]; sc=R.scene(); sc.cycles.samples=int(os.environ.get('SPP',sc.cycles.samples)); h=styles.build(hs) if hs else None
    parts=[S.head(skin,f'/tmp/f2/new/{png}.png')]
    if race=='Orc':
        if not hm: parts+=[R.race_part("Orc_Ears_Orc_Skin",skin,(1.6912,.3071,.1376),(0,.001,.0265))]
        for s in(-1,1): parts.append(tube([(s*.165,-.545,-.36),(s*.182,-.60,-.34),(s*.208,-.632,-.27),(s*.212,-.625,-.175)],.041,.006,'#efe4cc'))
    if race=='HighElf': parts+=[R.race_part(n,skin if 'Dark' not in n else '#b8a596',a,b) for n,_,a,b in R.PEOPLES['HighElf'][2]]
    if race=='Werewolf' and not hm: parts+=[R.race_part(n,'#8a7460' if c=='fur' else c,a,b) for n,c,a,b in S.W['ears']]
    if hm: parts+=helm(hm)
    m=R.material('Shirt',R.lin('#4a4038'),.8); parts.append(R.box((2,1,2),(0,0,-1.6),m))
    for s in(-1,1): parts.append(R.box((1,1,2),(s*1.5,0,-1.6),m))
    if h:
        for c in kit.CHANNELS:
            if h.v[c]:
                ob=R.to_object(h,c); ob.data.materials.append(R.material(c,R.lin(R.TIES['Tie']) if c=='Tie' else R.lin(R.DYES[dye]),.45 if c=='Tie' else .6,True,.6 if c=='Tie' else 0)); parts.append(ob)
    root=bpy.data.objects.new('r',None); sc.collection.objects.link(root)
    for p in parts: p.parent=root
    cam=bpy.data.cameras.new('c'); co=bpy.data.objects.new('c',cam); sc.collection.objects.link(co); sc.camera=co; sc.render.image_settings.file_format='PNG'
    cam.type='ORTHO'; cam.ortho_scale=1.62; sc.render.resolution_x=sc.render.resolution_y=600
    d=math.radians(5); co.location=(0,-12*math.cos(d),(.1 if race=='Werewolf' or hm else .02)+12*math.sin(d)); co.rotation_euler=(math.pi/2-d,0,0)
    views=[('front',0)]+([('three',32)] if id in('Orc','Werewolf','Hollow_fair','Steady_fair','Gentle_deep') else [])
    for n,rot in views:
        root.rotation_euler=(0,0,math.radians(rot)); sc.render.filepath=f'/tmp/f2/out2/{id}_{n}.png'; bpy.ops.render.render(write_still=True)
for _n in filter(None,os.environ.get('HELMS','').split(',')): C['try_'+_n]=('Human','h_Keen_fair',L,None,'black',_n)
if __name__=='__main__': shot(sys.argv[1]) if len(sys.argv)>1 else print('\n'.join(C))
