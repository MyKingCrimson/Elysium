"""The scene of view.py before any water: OUT.npz with the lit picture (linear) and every pixel's distance; water.py lays the game's own water over it.
python3 raw.py OUT.npz X Z YAW DEPTH [scale]   (env as view.py)"""
import sys,os
import numpy as np
OUT=sys.argv[1]; src=open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'view.py')).read(); a,b=src.split("surf.waterize_all(places,cols,far,55); ")
sys.argv[1]='/tmp/raw.jpg'; exec(compile(a,'view.py','exec'))
cam=cam_; look=at+F*14+S_*3+V(0,0,-.2); pitch=float(os.environ.get('PITCH',0)); look=look+V(0,0,math.tan(math.radians(pitch))*26)
sc=bpy.context.scene; W,H=int(1600*SCA),int(1000*SCA); w=sc.world.node_tree; w.nodes['Background'].inputs[1].default_value=.9; e=[n for n in w.nodes if n.type=='VALTORGB'][0].color_ramp.elements; e[0].color=(.35,.42,.42,1); e[1].color=(.8,.9,.88,1); l=bpy.data.lights['s']; l.energy=2.4; l.angle=.1; bpy.data.objects['s'].rotation_euler=[math.radians(q) for q in (36,0,24+YAW)]
sc.render.film_transparent=True
def shot(p): 
    places.shoot(p,tuple(cam),tuple(look),18,(W,H),14); return np.asarray(Image.open(p).convert('RGBA'),float)/255
from PIL import Image
im=shot('/tmp/raw_%d.png'%os.getpid())
for m in bpy.data.materials:                                                          # the distance as a colour: three digits of it
    if not m.node_tree: continue
    nt=m.node_tree; N=nt.nodes; L=nt.links; o=[n for n in N if n.type=='OUTPUT_MATERIAL']
    if not o: continue
    cd=N.new('ShaderNodeCameraData'); d=N.new('ShaderNodeMath'); d.operation='DIVIDE'; d.inputs[1].default_value=256.; L.new(cd.outputs['View Distance'],d.inputs[0]); em=N.new('ShaderNodeEmission'); L.new(d.outputs[0],em.inputs[0]); L.new(em.outputs[0],o[0].inputs['Surface'])
vt=sc.view_settings; old=(vt.view_transform,sc.render.image_settings.color_depth); z=shot('/tmp/rawz_%d.png'%os.getpid())
g=z[...,0]; lin=np.where(g<=.04045,g/12.92,((g+.055)/1.055)**2.4)*256
np.savez_compressed(OUT,im=im,z=lin,cam=np.array(cam),look=np.array(look),depth=-cam[2],region=s['region'],f=18/36); print(OUT,im.shape,'view',vt.view_transform,'z',np.percentile(lin[im[...,3]>.5],[1,50,99]))
