# six ores in a dark mine, one lamp: dark.py out quick|full
import sys; ARGS=sys.argv[:]; sys.path.insert(0,'/tmp/mg'); sys.argv=['','x','0','whole','x']; import v1; from row import put,prop,GC; import v1
from lib import *; import lib; from painted import facet
Q=ARGS[2]=='quick'; R=np.random.default_rng(11); v1.EM[0]=1.0
RK=(M.ROCK_DARK,'Paint#5a6078~r0.95~e0.35~d0.6~t1','Paint#6b6470~r0.95~e0.35~d0.6~t1')
ps=[]
for i in range(15):  # the far wall bends round the hall
    a=math.radians(200-220*i/14); x,y=33*math.cos(a),4+27*math.sin(a)
    for z in(2,12,22,31): ps.append(facet(RK[R.integers(3)],(x+R.uniform(-1.5,1.5),y+R.uniform(-1.5,1.5)-max(0,z-18)*.45*math.sin(a),z),(6.4*R.uniform(.85,1.2),5.4,6.4*R.uniform(.85,1.2)),int(R.integers(1,9999)),12,(R.uniform(-20,20),R.uniform(-20,20),R.uniform(0,360)),.75))
show(ps)
import bmesh
bm=bmesh.new(); n=46; vs=[[bm.verts.new((-46+2*i+R.uniform(-.5,.5),-34+1.6*j,R.uniform(-.25,.2)-.1)) for j in range(n)] for i in range(n)]
for i in range(n-1):
    for j in range(n-1): bm.faces.new((vs[i][j],vs[i+1][j],vs[i+1][j+1])); bm.faces.new((vs[i][j],vs[i+1][j+1],vs[i][j+1]))
show([P._piece(bm,'Paint#4f4c52~r0.7~e0.2~t1~q1')]); show([facet(RK[i%3],(R.uniform(-26,26),R.uniform(-15,14),0),tuple(R.uniform(.12,.5)*np.array([1,.9,.7])),200+i,8,(0,0,R.uniform(0,360)),.6) for i in range(150)])
for nme,at,yaw,e in(('Copper',(-8.6,-6.4,0),20,160),('Gold',(-15.5,4.2,0),22,700),('Emerald',(-5.2,10.5,0),8,1100),('Diamond',(6.6,14.0,0),0,1500),('Mithral',(18.6,9.4,0),-14,1500),('Ruby',(18.4,-1.6,0),-30,900)):
    put(nme,at,yaw,'whole',1,3); t=math.radians(yaw); d=Vector((math.sin(t),-math.cos(t),0)); light(Vector(at)+d*2.0+Vector((0,0,.9)),'#'+GC[nme],e*.5,.5); light(Vector(at)+d*6+Vector((0,0,3.4)),'#'+GC[nme],e*.9,1.2); halo(Vector(at)+Vector((0,-1,1.6)),'#'+GC[nme],5 if nme!='Copper' else 2,.07 if nme!='Copper' else .02)
prop('MineFrame',(-18.6,-9.5,0),8); prop('MineLantern',(-15.5,-9.6,8.0),12,1.25); show([P.block('Glow#FFC06A',(-15.5,-9.6,8.0),(.2,.2,.32),chip=.02)],power=9); light((-15.5,-10.3,7.8),'#ffae5a',5200,.25); halo((-15.5,-9.7,8.0),'#ffae5a',4,.4)
prop('MineCart',(11.4,-6.6,.35),-32)
for d in(-1.5,1.5):
    a=math.radians(-32); show([P.block('Paint#6a6c74~r0.4~m0.5~e0.6',(11.4+d*math.cos(a),-6.6+d*math.sin(a),.2),(.14,9,.16),(0,0,-32),chip=.02)])
person((1.6,-5.0,0),195,'#8a4a34',arm=18,arm2=6); light((-9,-20,9),'#ffb870',1500,1.0)
shell(80); camera((-1.5,-37,7.2),(-.6,4,6.4),29.5); world('#2c3a66',.20)
w,h=(900,430) if Q else (1800,860); render('/tmp/mg/dk',w,h,20 if Q else 40)
from post import finish
finish('/tmp/mg/dk',ARGS[1],(.018,.024,.045),38,110,.28,1.3,dust=200,floor=.25,contrast=1.1,sat=1.08,vign=.5)
