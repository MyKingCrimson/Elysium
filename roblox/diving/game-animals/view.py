"""python3 view.py SCALE NAME.. : the baked model beside the picture it came from -> /tmp/ga/NAME_cmp.jpg"""
import sys,os; A=sys.argv[:]; sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'../sea-animals')); sys.argv=['v','1','bare']
from sea import *
from PIL import Image
def load(name,R=np.eye(3),at=(0,0,0),P=None,N=None):
    d=np.load(f'/tmp/ga/{name}.npz'); P=(d['P'] if P is None else P).reshape(-1,3); N,UV,b=(d['N'] if N is None else N).reshape(-1,3),d['UV'].reshape(-1,2),np.repeat(d['both'],3); P=np.r_[P,P[b].reshape(-1,3,3)[:,::-1].reshape(-1,3)-.012*N[b].reshape(-1,3,3)[:,::-1].reshape(-1,3)]@R.T+V(*at); N=np.r_[N,-N[b].reshape(-1,3,3)[:,::-1].reshape(-1,3)]@R.T; UV=np.r_[UV,UV[b].reshape(-1,3,2)[:,::-1].reshape(-1,2)]; n=len(P)
    me=bpy.data.meshes.new(name); me.vertices.add(n); me.vertices.foreach_set('co',P.astype('f').ravel()); me.loops.add(n); me.loops.foreach_set('vertex_index',np.arange(n,dtype='i')); me.polygons.add(n//3); me.polygons.foreach_set('loop_start',np.arange(0,n,3,dtype='i')); me.update(); u=me.uv_layers.new(name='UVMap'); UV=np.c_[UV[:,0],1-UV[:,1]]; u.data.foreach_set('uv',UV.astype('f').ravel()); me.polygons.foreach_set('use_smooth',np.ones(n//3,bool)); me.normals_split_custom_set_from_vertices(N.astype('f'))
    m=bpy.data.materials.new(name); m.use_nodes=True; nt=m.node_tree; bs=nt.nodes['Principled BSDF']; t=nt.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(f'/tmp/ga/{name}.png'); g=nt.nodes.new('ShaderNodeTexImage'); g.image=bpy.data.images.load(f'/tmp/ga/{name}_glow.png'); g.image.colorspace_settings.name='Non-Color'; L=nt.links; L.new(t.outputs[0],bs.inputs['Base Color']); L.new(t.outputs[0],bs.inputs['Emission Color']); L.new(g.outputs[0],bs.inputs['Emission Strength']); bs.inputs['Roughness'].default_value=.8; bs.inputs['Specular IOR Level'].default_value=.2; me.materials.append(m); o=bpy.data.objects.new(name,me); bpy.context.collection.objects.link(o); return n//3
if __name__=='__main__':
    sc=float(A[1])
    for name in A[2:]:
        import importlib; m=importlib.import_module(name); out=[]
        for k in (0,1):
            studio(); bpy.context.scene.render.film_transparent=False
            if k: t=load(name)
            else: M=Mesh(); m.build(M); t=M.tris; M.build(name)
            B=np.array([o.matrix_world@v.co for o in bpy.data.objects if o.type=='MESH' for v in list(o.data.vertices)[::53]]); c=(B.min(0)+B.max(0))/2; d=unit(V(.45,-1,.32)); r=np.ptp(B,axis=0); shoot(f'/tmp/ga/v{k}.png',tuple(c+d*max(r[0],1.3*r[1],2*r[2])*2.1),tuple(c),58,(int(1600*sc),int(900*sc)),12); out.append((Image.open(f'/tmp/ga/v{k}.png').convert('RGB'),t))
        W,H=out[0][0].size; J=Image.new('RGB',(W*2,H)); [J.paste(i,(W*k,0)) for k,(i,_) in enumerate(out)]; J.save(f'/tmp/ga/{name}_cmp.jpg',quality=92); print(name,'picture',out[0][1],'game',out[1][1],flush=True)
