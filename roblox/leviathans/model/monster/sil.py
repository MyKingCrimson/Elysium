"""the five heads in plain black, side by side: each must be known by its outline alone"""
from lk import *
import lotan,kishar,shaqum,nuru,labbu
heaven('#ffffff','#ffffff',amb=1.); g=(0,-90,0); out=[]
def put_(i,fn,k,o):
    M=Mesh(); fn(M); M.build(f'h{i}'); ob=bpy.data.objects[f'h{i}']; ob.scale=(k,)*3; ob.location=(i*24+o[0],0,o[1])
put_(0,lambda M:lotan.head(M,Xf(),26,g),.95,(-2,0)); put_(1,lambda M:kishar.head(M,Xf(),19,g),1.35,(-1,0)); put_(2,lambda M:shaqum.head(M,Xf()),.75,(-3,-1)); 
def nu(M): X=Xf((-3,2,17),rot(0,0)); Q,c,r,rr=nuru.shell(M,X); nuru.head(M,Xf(X((9.5,0,-10.2)),X.R@rot(0,8),2.2),g)
put_(3,nu,.42,(0,-6)); put_(4,lambda M:labbu.build(M,g),.36,(0,-4))
m=material(); nt=m.node_tree; e=nt.nodes.new('ShaderNodeEmission'); e.inputs[0].default_value=(.004,.004,.005,1); nt.links.new(e.outputs[0],[n for n in nt.nodes if n.type=='OUTPUT_MATERIAL'][0].inputs[0])
view('/tmp/m/sil.png',(48,-300,2),(48,0,1),82,(1800,420),12)
