# the smithy and the mine's gear as baked game models: smith.py out samples smithy|mine
import sys; ARGS=sys.argv[:]; from row import *; A=ARGS; which=A[3]
def setpiece(n,at,yaw=0,scale=1,tint=None): return prop(n,at,yaw,scale,tint)
def tongue(at,h,r,c,e,seed):
    R=random.Random(seed); import bmesh; bm=bmesh.new(); bmesh.ops.create_cone(bm,segments=7,radius1=r,radius2=.02,depth=h,cap_ends=True)
    for v in bm.verts: v.co+=Vector((R.uniform(-.1,.1)+.12*math.sin(v.co.z*3+seed),R.uniform(-.06,.06),h/2))
    me=bpy.data.meshes.new('t'); bm.to_mesh(me); o=bpy.data.objects.new('t',me); o.location=at; sc.collection.objects.link(o); o.data.materials.append(glow(c,e))
def plank_wall(x0,x1,y,col='4a3c32'):
    x=x0; R=random.Random(4)
    while x<x1: w=R.uniform(1.3,2.1); cube((x+w/2,y+R.uniform(-.06,.06),7),(w/2-.03,.25,8),col if R.random()<.5 else '3e332c'); x+=w
if which=='smithy':
    setpiece('Furnace',(4.6,1.6,0),12); setpiece('Crucible',(9.6,-3.6,0),-10); setpiece('SmithAnvil',(15.2,-1.2,0),40); setpiece('QuenchTrough',(19.4,-.6,0),0); w=cube((19.4,-.6,1.2),(.78,1.75,.03),'16242e',rr=.05)
    setpiece('ToolRack',(14.4,4.6,0),4); setpiece('JewellerBench',(25.4,.4,0),14); lamp((23.7,1.2,3.95),'ffd9a0',60,.12); cube((23.68,.98,3.95),(.09,.09,.16),'ffd27a')
    setpiece('Workbench',(33.0,.6,0),-10); setpiece('SupplyStall',(41.8,1.4,0),-8); setpiece('LootBag',(29.2,-3.6,-.12),20,1,'c79e6a'); man(37.6,-3.6,150,1,False)
    c,s_=math.cos(math.radians(12)),math.sin(math.radians(12)); F=lambda x,y,z:(4.6+x*c-y*s_,1.6+x*s_+y*c,z)
    for i,(x,h,r,cc,e) in enumerate(((-.7,1.7,.36,'D84408',.9),(.6,1.9,.36,'D84408',.9),(-.15,2.5,.46,'FF6A10',1.1),(.3,1.4,.3,'FF9A20',1.6),(-.35,1.2,.26,'FFB840',2))): tongue(F(x,-1.35-.1*i,1.2),h,r,cc,e,i)
    lamp(F(0,-2.4,2.0),'ff8a3a',1500,.6); lamp(F(0,-5,2.4),'ff8a3a',900,1.2); lamp((9.9,-4.6,2.0),'ffae48',160,.3)
    wide=46.4; H=12.6; hall(0,wide,9,'5c544c'); plank_wall(-6,54,7.6)
    area((30,-14,16),(28,0,2),'ffd9ae',5200,8); area((44,-10,15),(38,1,2),'c8d4ff',3600,8); area((10,4,18),(12,2,3),'86a4ff',1300,6)
else:
    yaw=-24; setpiece('MineFrame',(9,1.5,0),0); setpiece('MineCart',(9.2,-2.6,.35),yaw)
    for d in(-1.5,1.5):
        a=math.radians(yaw); cube((9.2+d*math.cos(a),-2.6+d*math.sin(a),.2),(.14,7,.16),'6a6c74',(0,0,yaw),.4)
    setpiece('MineCrate',(17.6,1.2,0),17,1.06); setpiece('MineCrate',(17.8,1.0,2.52),-12,.82); setpiece('MineCrate',(20.6,.2,0),-20,.9); setpiece('LootBag',(20.2,-3.2,-.15),12,1.25,'c79e6a')
    setpiece('MineLantern',(9.3,.6,8.2),10,1.1); cube((9.3,.6,8.2),(.17,.17,.28),'ffb45a'); lamp((9.3,-.2,8.0),'ffae5a',900,.2)
    setpiece('MineTorch',(24.6,6.6,6.0),0,1.3); [tongue((24.6,6.5,6.9),h,r,cc,e,i) for i,(h,r,cc,e) in enumerate(((1.5,.3,'D84408',.9),(1.0,.2,'FF9A20',1.6)))]; lamp((24.6,5.4,7.6),'ff9a4a',1100,.3)
    for n,x,z,y in(('CopperWall',31.5,5.0,8.0),('IronWall',42.5,5.0,8.0)): put(n,(x,y,z),0,'whole',1,.35); lamp((x,y-2.5,z-.4),GC[n],160,.5)
    man(26.4,-2.4,-150); wide=48; H=12.6; hall(0,wide,9.2)
    w=rough(27,30,9,.32,0); w.rotation_euler=(math.radians(90),0,0); w.location=(38,8.1,9); w.data.materials.append(rock('55555e'))
    area((34,-14,15),(35,6,4),'ffd9ae',3000,8); area((6,-12,15),(9,0,3),'86a4ff',1600,8); area((16,-14,12),(17,0,2),'ffd9ae',900,6)
cam=bpy.data.objects.new('c',bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera=cam; cam.data.type='ORTHO'; cam.data.ortho_scale=wide; aim=Vector((wide/2,0,H*.47)); cam.location=aim+Vector((0,-70,15)); cam.rotation_euler=(aim-cam.location).to_track_quat('-Z','Y').to_euler()
finish(A[1],(1800,int(1800*(H+3.4)/wide)),int(A[2]))
