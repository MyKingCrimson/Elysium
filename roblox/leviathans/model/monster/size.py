"""true sizes: the five in outline at one scale, with the 200-stud ship"""
from dread import *
import lotan,kishar,shaqum,nuru,labbu
heaven('#77797a','#77797a',amb=1.); g=(0,-90,0)
def one(n,fn,x,z):
    M=Mesh(); fn(M); M.build(n); bpy.data.objects[n].location=(x,0,z)
one('l',lambda M:lotan.build(M,lotan.SWIM,g,(1,-.05,.05),30),19,87); one('k',lambda M:kishar.build(M,g),-66,-1)
def sh(M): shaqum.build(M,shaqum.SW,(1,-.06,-.02))
one('shq',sh,54,50.5); bpy.data.objects['shq'].rotation_euler=(.62,0,0)
one('n',lambda M:nuru.build(M,(-4,0,6),0,0,nuru.SA,nuru.SLA,g),62,-44); one('b',lambda M:labbu.build(M,g),-26,-44)
for x,z in ((124,82),(-126,-22),(126,26),(112,-86),(-100,-66)): longship((x,-20,z),180)
m=material(); nt=m.node_tree; e=nt.nodes.new('ShaderNodeEmission'); e.inputs[0].default_value=(.006,.006,.007,1); nt.links.new(e.outputs[0],[n for n in nt.nodes if n.type=='OUTPUT_MATERIAL'][0].inputs[0])
for o in bpy.data.objects:
    if o.type=='MESH':
        for k in o.material_slots: k.material=m
view('/tmp/m/d_size.png',(0,-900,5),(0,0,5),116,(1800,1420),12)
from mathutils import Vector
bpy.context.view_layer.update()
with open('/tmp/m/ext.txt','w') as f:                                                       # true extents in studs, and where each stands in the picture
    for n in ('l','k','shq','n','b'):
        o=bpy.data.objects[n]; c=[o.matrix_world@v.co for v in o.data.vertices]; r=[(min(q[i] for q in c),max(q[i] for q in c)) for i in range(3)]; f.write(n+' size '+' '.join('%d'%((b-a)*30) for a,b in r)+'  x %.0f %.0f z %.0f %.0f\n'%(*r[0],*r[2]))
