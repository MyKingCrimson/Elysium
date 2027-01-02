"""python3 step_sheet.py LUAU OUT.jpg W H : the salt drake near the ground at six moments of one round of its feet, the camera going along with it"""
from strobe import *
luau,out,W,H=A[1],A[2],int(A[3]),int(A[4]); name='saltdrake'; l=living.LONG[name]
x=np.linspace(-400,400,20); road=np.r_[np.c_[x,x*0+8,x*0],np.c_[x[::-1],x*0+8,x*0+300]]
rec=living.record(luau,[dict(kind=name,road=road,seconds=16,fps=60,seed=3,ground=2)])[0]
a=Animal(name); d=np.load(f'/tmp/ga/{name}.npz'); studio(); bpy.context.scene.render.film_transparent=False; bpy.context.scene.render.use_persistent_data=True; load(name); o=bpy.data.objects[name]
bpy.ops.mesh.primitive_plane_add(size=900,location=(0,0,2)); g=bpy.context.object; m=bpy.data.materials.new('g'); m.use_nodes=True; m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(.3,.27,.21,1); g.data.materials.append(m)
f0=600; way=np.cumsum(rec['speed'])/60; f1=f0+int(np.searchsorted(way[f0:]-way[f0],5/.6)); S=Image.new('RGB',(W*3,H*2))
for i in range(6):
    f=f0+round((f1-f0)*i/6); put(o,a,d,rec['turns'][f],rec['at'][f],rec['rot'][f]); c=Q@rec['at'][f]; h=unit((Q@rec['rot'][f]@V(1,0,0))*V(1,1,0)); s=V(-h[1],h[0],0); c=c-h*3-V(0,0,1.5)
    shoot(f'/tmp/ga/_s{os.getpid()}.png',tuple(c+unit(h*.5-s+V(0,0,.28))*l*.95),tuple(c),42,(W,H),8); S.paste(Image.open(f'/tmp/ga/_s{os.getpid()}.png').convert('RGB'),(W*(i%3),H*(i//3)))
S.save(out,quality=92)
