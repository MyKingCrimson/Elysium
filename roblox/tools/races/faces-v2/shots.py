import sys,os,math,json
sys.path.insert(0,'/tmp/hairwt/roblox/models/hair')
from pathlib import Path
import bpy, numpy as np
import render as R, kit, styles
from PIL import Image
F=Path('/tmp/hairwt/roblox/assets/races/faces')
def tint(p,h):
    im=Image.open(p).convert('RGBA')
    if h:
        a=np.array(im).astype(float); a[...,:3]*=np.array([int(h[i:i+2],16)/255 for i in(1,3,5)]); im=Image.fromarray(a.astype('uint8'))
    return im
def old(race,face,brow,iris,mark,out,thick=False,special=None):
    share={'Hollow':'Stern','Crowned':'Proud'}.get(face,face)
    im=Image.new('RGBA',(1024,1024))
    eye='Iris_'+(special or 'round')
    seq=[(f'{race}_Shade',None),(f'{race}_MarksUnder',mark),(f'Face_{share}_Brows'+('Thick' if thick else ''),brow),(f'Face_{face}_Whites',None),(f'Face_{face}_{eye}',iris),(f'Face_{face}_Shine',None),(f'Face_{share}_Mouth','#8a3a34'),(f'{race}_MarksOver',None)]
    for n,t in seq:
        p=F/(n+'.png')
        if p.exists(): im.alpha_composite(tint(p,t))
        else: print('missing',n)
    im.save(out)
W={'ears':[("Werewolf_Ears_Wolf_Hair","fur",(1.0741,.5498,.094),(.0009,.7126,.05)),("Werewolf_Ears_Wolf_Inner","#c98a7a",(.914,.3289,.018),(-.002,.6746,0)),("Werewolf_Ears_Wolf_HairTip","#4a3a2e",(.9095,.2063,.04),(-.0107,.6106,-.01))]}
CASES={
 'h_Steady':('Human','Steady','#a87650','SidePart','brown','#4f3220','#a06a3a'),
 'h_Keen':('Human','Keen','#e2b48f','ChinBob','black','#241d1c','#7a9a5c'),
 'h_Gentle':('Human','Gentle','#4e321f','LongWaves','auburn','#7a3a20','#b07a40'),
 'h_Hollow':('Human','Hollow','#f1d3b8','LongLocs','raven','#2f2a3a','#e08a3a'),
 'h_Crowned':('Human','Crowned','#7c5233','HighTail','black','#241d1c','#a06a3a'),
 'o_Stern':('Orc','Stern','#7f8c62','LongLocs','black','#241d1c','#d09028'),
 'w_Keen':('Werewolf','Keen','#b07a52','SidePart','ash','#4a3a2e','#e8b030'),
 'e_Hooded':('HighElf','Hooded','#eadfd6','LongWaves','blond','#b8995a','#9a74d0'),
}
def head(skin,png):
    ob=R.head_object(skin,'NoSuchFace','#000000')
    m=ob.data.materials[0]; nt=m.node_tree
    t=nt.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(png); t.extension='CLIP'
    mix=nt.nodes.new('ShaderNodeMix'); mix.data_type='RGBA'
    nt.links.new(t.outputs['Alpha'],mix.inputs['Factor']); mix.inputs[6].default_value=(*R.lin(skin),1)
    nt.links.new(t.outputs['Color'],mix.inputs[7]); nt.links.new(mix.outputs[2],nt.nodes['Principled BSDF'].inputs['Base Color'])
    return ob
def shot(id,which,out):
    race,face,skin,hs,dye,brow,iris=CASES[id]
    png=f'/tmp/f2/new/{id}.png' if which=='new' else f'/tmp/f2/old_{id}.png'
    if which=='old': old(race,face,brow,iris,'#a08a74' if race=='Werewolf' else '#ffffff',png,race in('Orc','Werewolf'),{'Hollow':'hollow','Crowned':'crown'}.get(face))
    sc=R.scene(); h=styles.build(hs); parts=[head(skin,png)]
    if race=='Orc':
        parts+=[R.race_part("Orc_Ears_Orc_Skin",skin,(1.6912,.3071,.1376),(0,.001,.0265))]
        parts+=[R.race_part(*TUSK)]
    if race=='HighElf': parts+=[R.race_part(n,skin if 'Dark' not in n else '#b8a596',a,b) for n,_,a,b in R.PEOPLES['HighElf'][2]]
    if race=='Werewolf': parts+=[R.race_part(n,'#8a7460' if c=='fur' else c,a,b) for n,c,a,b in W['ears']]
    shirt=R.material('Shirt',R.lin('#4a4038'),.8)
    parts.append(R.box((2,1,2),(0,0,-1.6),shirt))
    for s in(-1,1): parts.append(R.box((1,1,2),(s*1.5,0,-1.6),shirt)); parts.append(R.box((1,1,2),(s*.5,0,-3.6),shirt))
    for c in kit.CHANNELS:
        if h.v[c]:
            ob=R.to_object(h,c); ob.data.materials.append(R.material(c,R.lin(R.TIES['Tie']) if c=='Tie' else R.lin(R.DYES[dye]),.45 if c=='Tie' else .6,True,.6 if c=='Tie' else 0)); parts.append(ob)
    root=bpy.data.objects.new('r',None); sc.collection.objects.link(root)
    for p in parts: p.parent=root
    cam=bpy.data.cameras.new('c'); co=bpy.data.objects.new('c',cam); sc.collection.objects.link(co); sc.camera=co
    sc.render.image_settings.file_format='PNG'
    for name,rot,size in(('front',0,520),('three',32,520),('far',0,0)):
        root.rotation_euler=(0,0,math.radians(rot))
        if name=='far':
            # 20 studs away in a 1080p game window, field of view 70: 38.6 pixels to a stud
            cam.type='PERSP'; w,hh=130,190; cam.sensor_fit='VERTICAL'; sc.render.resolution_x,sc.render.resolution_y=w,hh
            cam.angle=2*math.atan(hh/2/38.56/20); co.location=(0,-20,-1.6); co.rotation_euler=(math.pi/2,0,0); sc.cycles.samples=64; sc.cycles.use_denoising=False
        else:
            cam.type='ORTHO'; cam.ortho_scale=2.25 if race!='HighElf' else 2.45
            sc.render.resolution_x=sc.render.resolution_y=size
            d=math.radians(5); co.location=(0,-12*math.cos(d),.06+12*math.sin(d)); co.rotation_euler=(math.pi/2-d,0,0)
        sc.render.filepath=f'{out}/{id}_{which}_{name}.png'; bpy.ops.render.render(write_still=True)
import re
lua=open('/tmp/hairwt/roblox/src/shared/RaceLookData.lua').read()
m=re.search(r'name = "(Orc_Tusks_Curved_\w+)".*?size = \{([^}]*)\}, offset = \{([^}]*)\}',lua)
TUSK=(m[1],'#efe4cc',tuple(map(float,m[2].split(','))),tuple(map(float,m[3].split(','))))
if __name__=='__main__':
    os.makedirs('/tmp/f2/out',exist_ok=True); shot(sys.argv[1],sys.argv[2],'/tmp/f2/out')
