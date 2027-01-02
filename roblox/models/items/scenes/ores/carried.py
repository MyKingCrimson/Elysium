# lumps, bars and stones on a dark bench: carried.py out samples
import sys; ARGS=sys.argv[:]; from row import *; A=ARGS
bpy.ops.import_scene.fbx(filepath='/tmp/or/OreGoods.fbx'); G_={o.name.split('_',1)[1].split('.')[0]:o for o in bpy.context.selected_objects if o.type=='MESH'}; M_=mat('OreGoods')
L='Coal Copper Iron Lead Silver ColdIron Gold Amethyst Sapphire Obsidian Emerald Ruby Platinum Diamond Mithral Adamante GlacialObsidian'.split(); B='Copper Iron Lead Silver Steel ColdIron Gold Electrum CrimsonSteel Platinum Mithral Adamante Adamantine GlacialObsidian'.split(); C='Amethyst Sapphire Emerald Ruby Diamond'.split()
for r,(names,kind,step,y) in enumerate(((L,'Lump',1.55,2.2),(B,'Bar',1.32,-.2),(C,'Cut',1.25,-.2))):
    for i,n in enumerate(names):
        o=G_[kind+n]; o.data.materials.clear(); o.data.materials.append(M_); o.matrix_world=Matrix.Rotation(math.radians({'Lump':18,'Bar':24,'Cut':0}[kind]),4,'Z')@o.matrix_world; bpy.context.view_layer.update(); c=[o.matrix_world@v.co for v in o.data.vertices]; z=min(v.z for v in c); x={'Lump':.9,'Bar':.9,'Cut':20.4}[kind]+i*step; o.matrix_world=Matrix.Translation((x,y,.02-z))@o.matrix_world
bpy.ops.mesh.primitive_plane_add(size=200,location=(13,0,0)); bpy.context.object.data.materials.append(rock('4a4038',.8))
area((4,-8,11),(13,0,0),'ffd9ae',1500,5); area((24,3,8),(13,0,0),'86a4ff',700,5); area((13,-14,5),(13,0,0),'ffe8cc',420,14)
cam=bpy.data.objects.new('c',bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera=cam; cam.data.type='ORTHO'; cam.data.ortho_scale=27; aim=Vector((13.3,1.0,.35)); cam.location=aim+Vector((0,-22,17)); cam.rotation_euler=(aim-cam.location).to_track_quat('-Z','Y').to_euler()
finish(A[1],(1800,330),int(A[2]))
