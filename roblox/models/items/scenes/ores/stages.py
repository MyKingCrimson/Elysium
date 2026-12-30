# the five stages of a few veins, one row each: stages.py out samples names
import sys; ARGS=sys.argv[:]; import row; from row import *; A=ARGS
def tilt(o,out,deg):
    c=[o.matrix_world@v.co for v in o.data.vertices]; z=min(v.z for v in c); m=sum(c,Vector())/len(c); piv=Vector((m.x,m.y,z)); o.matrix_world=Matrix.Translation(piv)@Matrix.Rotation(math.radians(deg),4,Vector((0,0,1)).cross(out).normalized())@Matrix.Translation(-piv)@o.matrix_world
def stage(n,at,k):
    mode=['whole','crack','crack','whole','broken'][k]; ob=put(n,(0,0,0),14,mode,1,[.3,.45,2.6,4,1][k]); bpy.context.view_layer.update(); mid=lambda o:sum(((o.matrix_world@v.co) for v in o.data.vertices),Vector())/len(o.data.vertices)
    for o in ob:
        p=o.name.split('.')[0].partition('_')[2]
        if p=='Crack' and k==1: o.data.materials.clear(); m=bpy.data.materials.new('k'); m.use_nodes=True; m.node_tree.nodes['Principled BSDF'].inputs[0].default_value=(.008,.007,.006,1); o.data.materials.append(m)
        if k==3 and p in 'ABC' and p:
            c=mid(o); out=Vector((c.x,min(c.y,0)-.3,0)).normalized()
            if p=='A':
                w=[(o.matrix_world@v.co) for v in o.data.vertices]; r=max(o.dimensions[:2])/2; o.matrix_world=Matrix.Translation(Vector((c.x+1.6,-r-3.4,r*.85)))@Matrix.Rotation(math.radians(-22),4,'Z')@Matrix.Rotation(math.radians(97),4,'Y')@Matrix.Translation(-c)@o.matrix_world
            else: tilt(o,out,5)
    if k==4:  # two of the three pieces in flight
        for o in put(n,(0,0,0),14,'whole',1,1):
            p=o.name.split('.')[0].partition('_')[2]
            if p not in('B','C'): bpy.data.objects.remove(o); continue
            bpy.context.view_layer.update(); c=mid(o); d=-1 if p=='B' else 1; t=.4*max(o.dimensions); o.matrix_world=Matrix.Translation(Vector((d*(1.2+.5*t),-1,c.z+2.0+.25*t))+Vector((c.x,0,0)))@Matrix.Rotation(math.radians(48*d),4,'Y')@Matrix.Translation(-c)@o.matrix_world; ob.append(o)
    for o in ob: o.matrix_world=Matrix.Translation(at)@o.matrix_world
    if k: lamp((at[0]-.2,at[1]-1.4,1.2),GC[n],[0,120,500,900,1100][k],.5)
if __name__=='__main__':
    out,sm=A[1],int(A[2]); n=A[3]; step=float(A[4]); H=float(A[5])
    for k in range(5): stage(n,(4.2+step*(k+.5),0,0),k)
    man(2.3,-1.5,30); wide=4.2+step*5; hall(0,wide,10)
    area((wide*.2,-16,H+13),(wide*.5,0,H*.35),'ffd9ae',wide*170,9); area((wide*.9,-6,H+9),(wide*.5,2,H*.4),'86a4ff',wide*100,8)
    cam=bpy.data.objects.new('c',bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera=cam; cam.data.type='ORTHO'; cam.data.ortho_scale=wide; aim=Vector((wide/2,0,H*.5-.1)); cam.location=aim+Vector((0,-70,11)); cam.rotation_euler=(aim-cam.location).to_track_quat('-Z','Y').to_euler()
    finish(out,(1800,int(1800*(H+2.6)/wide)),sm)
