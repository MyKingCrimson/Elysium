# renders a group of faces: python full.py <group>  (faces0..3, peoples0..3, extras0..1)
import sys,os,math,json,re
sys.path.insert(0,'/tmp/f2')
import shots as S, shots2 as S2, bpy
from shots import R,kit,styles
M=json.load(open('/tmp/f2/meta.json')); Q=json.load(open('/tmp/f2/parts.json')); OUT='/tmp/f2/full'
HAIR=dict(Human=('SidePart','brown'),Dwarf=('SidePart','auburn'),Vampire=('LongWaves','raven'),Werewolf=('SidePart','ash'),HighElf=('LongWaves','blond'),WoodElf=('HighTail','white'),Tiefling=('SidePart','black'),Orc=('HighTail','black'),Aesir=('LongLocs','ash'),Vanir=('ChinBob','moss'))
def channel(p,ch,skin):
    dk=lambda h,k:'#'+''.join('%02x'%round(int(h[i:i+2],16)*k) for i in(1,3,5)); lt=lambda h:'#'+''.join('%02x'%round(int(h[i:i+2],16)*.4+255*.6) for i in(1,3,5))
    d=Q['parts'][p]['dye']; b=Q['brows'][p]
    return {'skin':skin,'skinDark':dk(skin,.78),'hair':b,'hairTip':lt(b),'part':d,'partDark':dk(d,.78)}.get(ch) or Q['fixed'].get(ch,'#ffffff')
def setup(people,skin,hair,png,body=True):
    sc=R.scene(); sc.cycles.samples=14; parts=[S.head(skin,png)]
    for n,ch,sz,of in Q['parts'][people]['meshes']:
        if 'Tusks' in n: continue
        parts.append(R.race_part(n,channel(people,ch,skin),sz,of))
    if people=='Orc':
        for s in(-1,1): parts.append(S2.tube([(s*.165,-.545,-.36),(s*.182,-.60,-.34),(s*.208,-.632,-.27),(s*.212,-.625,-.175)],.041,.006,'#efe4cc'))
    m=R.material('Shirt',R.lin('#4a4038'),.8); parts.append(R.box((2,1,2),(0,0,-1.6),m))
    for s in(-1,1): parts.append(R.box((1,1,2),(s*1.5,0,-1.6),m)); parts.append(R.box((1,1,2),(s*.5,0,-3.6),m))
    if hair:
        h=styles.build(hair[0])
        for c in kit.CHANNELS:
            if h.v[c]:
                ob=R.to_object(h,c); ob.data.materials.append(R.material(c,R.lin(R.TIES['Tie']) if c=='Tie' else R.lin(R.DYES.get(hair[1],R.DYES['brown'])),.45 if c=='Tie' else .6,True,.6 if c=='Tie' else 0)); parts.append(ob)
    root=bpy.data.objects.new('r',None); sc.collection.objects.link(root)
    for p in parts: p.parent=root
    cam=bpy.data.cameras.new('c'); co=bpy.data.objects.new('c',cam); sc.collection.objects.link(co); sc.camera=co; sc.render.image_settings.file_format='PNG'
    return sc,cam,co,parts[0],root
def near(sc,cam,co,out,scale=1.6,size=420,up=.02):
    cam.type='ORTHO'; cam.ortho_scale=scale; sc.render.resolution_x=sc.render.resolution_y=size; sc.cycles.use_denoising=True; sc.cycles.samples=14
    d=math.radians(5); co.location=(0,-12*math.cos(d),up+12*math.sin(d)); co.rotation_euler=(math.pi/2-d,0,0); sc.render.filepath=out; bpy.ops.render.render(write_still=True)
def far(sc,cam,co,out):
    cam.type='PERSP'; w,hh=100,100; cam.sensor_fit='VERTICAL'; sc.render.resolution_x,sc.render.resolution_y=w,hh; cam.angle=2*math.atan(hh/2/38.56/20); co.location=(0,-20,-.3); co.rotation_euler=(math.pi/2,0,0); sc.cycles.samples=64; sc.cycles.use_denoising=False; sc.render.filepath=out; bpy.ops.render.render(write_still=True)
def group(prefix,i,n): return [k for k in M if k.startswith(prefix)][i::n]
os.makedirs(OUT,exist_ok=True); g=sys.argv[1]; i=int(g[-1])
if g.startswith('faces'):
    first=True
    for k in group('all_',i,4):
        png=f'/tmp/f2/new/{k}.png'
        if first: sc,cam,co,hd,_=setup('Human',M[k]['skin'],HAIR['Human'],png); first=False; tex=[n for n in hd.data.materials[0].node_tree.nodes if n.type=='TEX_IMAGE' and n.image and n.image.filepath.endswith('.png')][-1]
        tex.image=bpy.data.images.load(png); near(sc,cam,co,f'{OUT}/{k}.png'); far(sc,cam,co,f'{OUT}/{k}_far.png')
elif g.startswith('changed'):
    from changed import L
    for k in L[i::4]:
        p=M[k]['people']; a=setup(p,M[k]['skin'],HAIR[p],f'/tmp/f2/new/{k}.png'); near(a[0],a[1],a[2],f'{OUT}/{k}.png' if k[0]!='p' else f'{OUT}/{k}_c.png',1.6,420,.02); far(a[0],a[1],a[2],f'{OUT}/{k}_far.png')
else:
    pre,n=('p_',4) if g.startswith('peoples') else ('x_',4)
    for k in group(pre,i,n):
        p=M[k]['people']; hair=HAIR[p]
        if k=='p_Human_2': hair=('LongWaves','black')
        big=p in('Tiefling','Aesir','Werewolf','Orc','Vanir'); a=setup(p,M[k]['skin'],hair,f'/tmp/f2/new/{k}.png'); near(a[0],a[1],a[2],f'{OUT}/{k}.png',2.0 if pre=='p_' else 1.6,480,.14 if pre=='p_' else .02)
