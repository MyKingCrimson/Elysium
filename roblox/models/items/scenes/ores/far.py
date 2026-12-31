# far.py out stage light names : each vein as a player sees it at 25 studs (70 degree view, 1080 lines), light = hall or mine
import sys; QQ=sys.argv[:]; sys.argv=['st.py']; sys.path.insert(0,'/tmp/ck2'); from st import *
out,stage,light,n=QQ[1],int(QQ[2]),QQ[3],QQ[4]
ob=vein(n,stage); lo,hi=box(ob)
hall((lo[0]+hi[0])/2-14,(lo[0]+hi[0])/2+14,12); mx=(lo[0]+hi[0])/2
if light=='mine': lamp((mx+4.5,-10,6.5),'ffb45e',3400,.5)
else: area((mx-6,-16,18),(mx,0,2),'ffd9ae',2600,9); area((mx+9,-6,14),(mx,2,3),'86a4ff',1500,8)
if n in HOT and stage>1: lamp((mx,-2.6,3),GC[n],120*HOT[n]*(stage-1)*.6,.5)
cam=bpy.data.objects.new('c',bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera=cam; cam.data.angle=2*math.atan(18/2/25); cam.location=(mx,-25,6); aim=Vector((mx,0,3.6)); cam.rotation_euler=(aim-cam.location).to_track_quat('-Z','Y').to_euler()
sc.cycles.transparent_max_bounces=12; finish(out,(555,440),24)
