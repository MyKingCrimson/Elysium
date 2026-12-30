"""true sizes: the five in outline at one scale, with the 200-stud ship"""
from dread import *
import lotan,kishar,shaqum,nuru,labbu
heaven('#77797a','#77797a',amb=1.); g=(0,-90,0)
def one(n,fn,x,z):
    M=Mesh(); fn(M); M.build(n); bpy.data.objects[n].location=(x,0,z)
one('l',lambda M:lotan.build(M,lotan.SWIM,g,(1,-.05,.05),30),0,86); one('k',kishar.build and (lambda M:kishar.build(M,g)),-72,17); one('shq',lambda M:shaqum.build(M,shaqum.SW,(1,-.06,-.02)),10,3)
one('n',lambda M:nuru.build(M,(-4,0,6),0,0,nuru.SA,nuru.SLA,g),58,-40); one('b',lambda M:labbu.build(M,g),-42,-42)
for x,z in ((112,68),(-125,2),(118,14),(20,-86),(2,-30)): longship((x,-20,z),180)
m=material(); nt=m.node_tree; e=nt.nodes.new('ShaderNodeEmission'); e.inputs[0].default_value=(.006,.006,.007,1); nt.links.new(e.outputs[0],[n for n in nt.nodes if n.type=='OUTPUT_MATERIAL'][0].inputs[0])
for o in bpy.data.objects:
    if o.type=='MESH':
        for k in o.material_slots: k.material=m
view('/tmp/m/d_size.png',(0,-900,5),(0,0,5),116,(1800,1420),12)
