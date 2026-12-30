# the five stages of a few veins, one row each: stages.py out samples names
import sys; ARGS=sys.argv[:]; import row,v1,json; from row import *; A=ARGS
def tilt(o,out,deg):
    c=[o.matrix_world@v.co for v in o.data.vertices]; z=min(v.z for v in c); m=sum(c,Vector())/len(c); piv=Vector((m.x,m.y,z)); o.matrix_world=Matrix.Translation(piv)@Matrix.Rotation(math.radians(deg),4,Vector((0,0,1)).cross(out).normalized())@Matrix.Translation(-piv)@o.matrix_world
def stage(n,at,k):
    v1.EM[0]=[1.2,1.5,2.4,3.4,2.6][k]; mode=['whole','crack','crack','whole','broken'][k]; ob=put(n,(0,0,0),14,mode,1,[1.6,2,5,7,6][k]); bpy.context.view_layer.update(); mid=lambda o:sum(((o.matrix_world@v.co) for v in o.data.vertices),Vector())/len(o.data.vertices)
    for o in ob:
        p=o.name.split('.')[0].partition('_')[2]
        if p=='Crack' and k==1: o.data.materials.clear(); m=bpy.data.materials.new('k'); m.use_nodes=True; m.node_tree.nodes['Principled BSDF'].inputs[0].default_value=(.008,.007,.006,1); o.data.materials.append(m)
        if k==3 and p in 'ABC' and p:
            c=mid(o); out=Vector((c.x,min(c.y,0)-.3,0)).normalized()
            if p=='A':
                w=[(o.matrix_world@v.co) for v in o.data.vertices]; r=max(o.dimensions[:2])/2; o.matrix_world=Matrix.Translation(Vector((c.x+1.6,-r-3.4,r*.85)))@Matrix.Rotation(math.radians(-22),4,'Z')@Matrix.Rotation(math.radians(97),4,'Y')@Matrix.Translation(-c)@o.matrix_world
            else: tilt(o,out,5)
    if k==4:
        v1.EM[0]=2.2; fly={'A':(.35,3.4,28),'B':(-1.5,2.0,-52),'C':(1.5,1.6,58)}
        for o in put(n,(0,0,0),14,'whole',1,1):
            p=o.name.split('.')[0].partition('_')[2]
            if p not in fly: bpy.data.objects.remove(o); continue
            bpy.context.view_layer.update(); c=mid(o); dx,up,rr=fly[p]; t=.16*TOP; o.matrix_world=Matrix.Translation(Vector((c.x+dx*(1+t),-1.2,c.z*.8+up*(.55+.5*t))))@Matrix.Rotation(math.radians(rr),4,'Y')@Matrix.Translation(-c)@o.matrix_world; ob.append(o)
        R=random.Random(3); g=bpy.data.materials.new('sp'); g.use_nodes=True; q=g.node_tree.nodes['Principled BSDF']; q.inputs[0].default_value=(*lin(GC[n]),1); q.inputs['Emission Color'].default_value=(*lin(GC[n]),1); q.inputs['Emission Strength'].default_value=.8; q.inputs['Roughness'].default_value=.1
        for i in range(12):
            a=R.uniform(-.2,3.3); d=R.uniform(.25,.62)*step; bpy.ops.mesh.primitive_cone_add(vertices=4,radius1=.05*TOP**.5,depth=.3*TOP**.5,location=(d*math.cos(a),-2,.28*TOP+d*.75*math.sin(a)),rotation=(R.uniform(0,3),R.uniform(0,3),0)); o=bpy.context.object; o.data.materials.append(g); bpy.context.view_layer.update(); ob.append(o)
    for o in ob: o.matrix_world=Matrix.Translation(at)@o.matrix_world
    lamp((at[0]-.2,at[1]-1.4,1.2),GC[n],[90,140,600,1000,2600][k],.5)
if __name__=='__main__':
    out,sm=A[1],int(A[2]); n=A[3]; step=float(A[4]); H=float(A[5])
    TOP=H-1.2
    for k in range(5): stage(n,(4.2+step*(k+.5),0,0),k)
    man(2.3,-1.5,30); wide=4.2+step*5+.16*step; hall(0,wide,10)
    area((wide*.2,-16,H+13),(wide*.5,0,H*.35),'ffd9ae',wide*170,9); area((wide*.9,-6,H+9),(wide*.5,2,H*.4),'86a4ff',wide*100,8)
    cam=bpy.data.objects.new('c',bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera=cam; cam.data.type='ORTHO'; cam.data.ortho_scale=wide; aim=Vector((wide/2,0,H*.5-.1)); cam.location=aim+Vector((0,-70,11)); cam.rotation_euler=(aim-cam.location).to_track_quat('-Z','Y').to_euler()
    finish(out,(1800,int(1800*(H+2.6)/wide)),sm)

    from bpy_extras.object_utils import world_to_camera_view as wv
    p=wv(sc,cam,Vector((4.2+step*4.5,-2.6,.30*TOP))); json.dump({'x':p.x,'y':1-p.y,'step':step/wide,'hex':GC[n]},open(out+'.json','w'))
    import subprocess; subprocess.run([sys.executable,'/tmp/mg/star.py',out],check=True)
