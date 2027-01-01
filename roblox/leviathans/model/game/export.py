"""The goddess as files for Studio: python3 export.py OUT  -> SeaGoddess_*.fbx + SeaGoddess.json (sizes, places, bones: build_body.py puts them into the installer)
Bones at rest, model at the scale of GoddessScene (a quarter of the film). Same way as the drake (roblox/tools/drake/body.py): bone Root at the origin carries no skin."""
import bpy,sys,json,numpy as np
from pathlib import Path
from PIL import Image
OUT=Path(sys.argv[1]);OUT.mkdir(parents=True,exist_ok=True);H='/tmp/L/game/';S=.25;CS=1.35
TURN=lambda p:np.stack([-p[:,0],p[:,2],p[:,1]],1)   # Roblox axes -> Blender as Studio reads it
PIECES={'Goddess':('goddess',(2.15*S,)*3),'CoilL':('coilA',(98/104*CS*S,98/104*CS*S,.98*CS*S)),'CoilM':('coilA',(78/104*CS*S,78/104*CS*S,.98*CS*S)),'CoilS':('coilB',(CS*S,CS*S,.98*CS*S)),'Eye':('eye',(S,)*3)}
SHINE={'goddess':.0,'coilA':.55,'coilB':.55,'eye':.45}  # how much of the skin's own light is painted into the colour: light masks show nothing in our place
bpy.ops.wm.read_factory_settings(use_empty=True);bpy.context.scene.unit_settings.scale_length=1;stuff={};listing={}
def paint(k):
    if k in stuff:return stuff[k]
    c=np.array(Image.open(f'{H}{k}_c.png').convert('RGB')).astype(float)/255;g=np.array(Image.open(f'{H}{k}_g.png').convert('L').resize(c.shape[1::-1])).astype(float)[...,None]/255
    c=c*(.55+.45*np.clip(g*1.6,0,1)) if k=='eye' else c  # only the iris is pale
    c=np.clip(c+g*SHINE[k]*np.array([.56,.80,.84]),0,1);Image.fromarray((c*255).astype('u1')).save(OUT/f'SeaGoddess_{k}_Color.png');Image.open(f'{H}{k}_n.png').save(OUT/f'SeaGoddess_{k}_Normal.png')
    l=c.mean(2);Image.fromarray((255*np.clip(.86-.30*l,.5,.9)).astype('u1')).resize((512,512) if k!='eye' else (256,256)).save(OUT/f'SeaGoddess_{k}_Roughness.png')
    m=bpy.data.materials.new('SeaGoddess_'+k);m.use_nodes=True;n,w=m.node_tree.nodes,m.node_tree.links;b=n['Principled BSDF']
    for ch,sock in(('Color','Base Color'),('Roughness','Roughness'),('Normal','Normal')):
        x=n.new('ShaderNodeTexImage');x.image=bpy.data.images.load(str(OUT/f'SeaGoddess_{k}_{ch}.png'))
        if ch!='Color':x.image.colorspace_settings.name='Non-Color'
        if ch=='Normal':q=n.new('ShaderNodeNormalMap');w.new(x.outputs[0],q.inputs['Color']);w.new(q.outputs[0],b.inputs[sock])
        else:w.new(x.outputs[0],b.inputs[sock])
    stuff[k]=m;return m
for name,(k,sc) in PIECES.items():
    z=np.load(f'{H}{k}.npz',allow_pickle=True);sc=np.array(sc);v=TURN(z['v']*sc);nn=TURN(z['n']/sc);nn/=np.linalg.norm(nn,axis=1,keepdims=True);f=z['f'];uv=z['uv']
    if name=='Eye':  # nobody sees its back; without it the size also tells whether the importer turned it
        f=f[z['v'][f][:,:,2].mean(1)>-6];keep=np.unique(f);f=np.searchsorted(keep,f);v,nn,uv=v[keep],nn[keep],uv[keep]
    seen=v[:,[0,2,1]]*[-1,1,1]
    full='SeaGoddess_'+name
    me=bpy.data.meshes.new(full);me.from_pydata(v.tolist(),[],f.tolist());me.uv_layers.new(name='UVMap').data.foreach_set('uv',(uv[f.ravel()]).astype('f4').ravel());me.polygons.foreach_set('use_smooth',[True]*len(f));assert len(me.polygons)==len(f)
    me.normals_split_custom_set_from_vertices(nn.tolist())
    if name!='CoilM':me.materials.append(paint(k))  # it wears CoilL's pictures, so they are uploaded once
    o=bpy.data.objects.new(full,me);bpy.context.scene.collection.objects.link(o);pick=[o];count=0
    if name!='Eye':
        a=bpy.data.armatures.new(full+'Rig');r=bpy.data.objects.new(full+'Rig',a);bpy.context.scene.collection.objects.link(r);bpy.context.view_layer.objects.active=r;bpy.ops.object.mode_set(mode='EDIT')
        root=a.edit_bones.new('Root');root.head,root.tail=(0,0,0),(0,0,.4);at=TURN(z['bones']*sc);made=[]
        for i,n in enumerate(z['names']):
            e=a.edit_bones.new(str(n));e.head,e.tail=tuple(at[i]),tuple(at[i]+(0,0,.4));p=z['parent'][i];e.parent=root if name!='Goddess' or p<0 else made[p];made.append(e)
        bpy.ops.object.mode_set(mode='OBJECT');j,w=z['j'],z['w'].copy();w[w<.02]=0;w/=w.sum(1,keepdims=True)
        for i,n in enumerate(z['names']):
            g=o.vertex_groups.new(name=str(n));rows,cols=np.nonzero((j==i)&(w>0))
            for x,y in zip(rows,cols):g.add([int(x)],float(w[x,y]),'ADD')
        o.parent=r;o.modifiers.new('Skin','ARMATURE').object=r;pick.append(r);count=len(z['names'])+1
    bpy.ops.object.select_all(action='DESELECT');[x.select_set(True) for x in pick]
    bpy.ops.export_scene.fbx(filepath=str(OUT/f'{full}.fbx'),use_selection=True,object_types={'MESH','ARMATURE'},mesh_smooth_type='FACE',bake_space_transform=True,add_leaf_bones=False,path_mode='COPY',embed_textures=True,bake_anim=False,global_scale=.01)
    lo,hi=seen.min(0),seen.max(0);assert len(f)<=20000 and count<=256 and (hi-lo).max()<2048
    listing[name]=dict(mesh=full,size=[round(float(x),4) for x in hi-lo],centre=[round(float(x),4) for x in (lo+hi)/2],triangles=len(f),points=len(seen),bones=count,**({'skin':'CoilL'} if name=='CoilM' else {}));print(name,listing[name])
# one soft round light, white, clear at its rim: the installer reads its picture's id from this card, the scene lays it behind her head and round the light she gives
Image.open(H+'glow_c.png').save(OUT/'SeaGoddess_glow_Color.png');m=bpy.data.materials.new('SeaGoddess_glow');m.use_nodes=True;x=m.node_tree.nodes.new('ShaderNodeTexImage');x.image=bpy.data.images.load(str(OUT/'SeaGoddess_glow_Color.png'));q=m.node_tree.nodes['Principled BSDF'];m.node_tree.links.new(x.outputs[0],q.inputs['Base Color']);m.node_tree.links.new(x.outputs[1],q.inputs['Alpha'])
me=bpy.data.meshes.new('SeaGoddess_Glow');me.from_pydata([(-2,-.2,-2),(2,-.2,-2),(2,-.2,2),(-2,-.2,2),(-2,.2,-2),(2,.2,-2),(2,.2,2),(-2,.2,2)],[],[(0,1,2,3),(5,4,7,6)]);me.uv_layers.new(name='UVMap').data.foreach_set('uv',[0,0,1,0,1,1,0,1]*2);me.materials.append(m);o=bpy.data.objects.new('SeaGoddess_Glow',me);bpy.context.scene.collection.objects.link(o);bpy.ops.object.select_all(action='DESELECT');o.select_set(True)
bpy.ops.export_scene.fbx(filepath=str(OUT/'SeaGoddess_Glow.fbx'),use_selection=True,object_types={'MESH'},mesh_smooth_type='FACE',bake_space_transform=True,path_mode='COPY',embed_textures=True,bake_anim=False,global_scale=.01)
json.dump({'about':'Studs, Roblox axes. Every bone rests unturned.','meshes':listing},open(OUT/'SeaGoddess.json','w'),indent=1)
