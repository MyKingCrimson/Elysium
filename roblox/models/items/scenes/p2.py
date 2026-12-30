import sys; sys.path.insert(0,'/tmp/mg'); from lib import *; import sea_props as K; from painted import facet,block
WH=sys.argv[1]; Q=len(sys.argv)>2; R=np.random.default_rng(3); put=lambda n,at,yaw=0,s=1,**k: show(K.ITEMS[n](),at,yaw,scale=s,name=n+str(len(TRIS)),power=k.pop('power',2.4),**k)
def T(at,yaw,p): a=math.radians(yaw); return (at[0]+p[0]*math.cos(a)-p[1]*math.sin(a),at[1]+p[0]*math.sin(a)+p[1]*math.cos(a),at[2]+p[2])
import bmesh
RK=('Paint#4d525f~r0.85~e0.35~d0.6~t1','Paint#5b5d66~r0.85~e0.35~d0.6~t1','Paint#454b5c~r0.85~e0.35~d0.6~t1')
A='#ffb04a'
if WH=='a':  # the landing
    bm=bmesh.new(); n=34; vs=[[bm.verts.new((-34+2.1*i+R.uniform(-.5,.5),-22+1.7*j,R.uniform(-.2,.16)-.1)) for j in range(n)] for i in range(n)]
    for i in range(n-1):
        for j in range(n-1): bm.faces.new((vs[i][j],vs[i+1][j],vs[i+1][j+1])); bm.faces.new((vs[i][j],vs[i+1][j+1],vs[i][j+1]))
    show([P._piece(bm,'Paint#5a5b62~r0.7~e0.25~t1~q1')])
    show([facet(RK[i%3],(-31+6.2*i+R.uniform(-1,1),19+R.uniform(-2,3),R.uniform(1,5)),(5,4,R.uniform(5,11)),900+i,12,(R.uniform(-12,12),R.uniform(-12,12),R.uniform(0,360)),.7) for i in range(11) if i not in(6,7)])
    show([facet(RK[i%3],(R.uniform(-22,24),R.uniform(-13,10),0),tuple(R.uniform(.1,.4)*np.array([1,.9,.6])),300+i,8,(0,0,R.uniform(0,360)),.6) for i in range(110)])
    show([block((K.DRIFT,K.TAR,K.PALE)[i%3],(-3.4+1.36*i,-15.4+R.uniform(-.4,.4),.12),(.64,5.4+R.uniform(-.5,.5),.12),(0,0,R.uniform(-1.5,1.5)),chip=.07,seed=60+i) for i in range(9)])  # planks down to the boats
    r=(-10.5,2.5,0); put('OilRack',r,14)
    for i,(x,y,z) in enumerate(K.HOOKS):
        if i in(1,4,7,10,11): continue
        put('OilFlask',T(r,14,(x,y-.06,z-1.42)),14+R.uniform(-25,25),.95)
    light(T(r,14,(0,-2.2,3)),A,150,.5)
    def post(x,y,h=6.6):
        show([K.beam(K.TAR,(x,y,-.2),(x+.1,y,h),.2,chip=.06,seed=3),K.beam(K.TAR,(x-.2,y,h-.35),(x+1.7,y,h-.05),.13),K.beam(K.DRIFT,(x+.1,y,h-1.6),(x+1.0,y,h-.3),.09)])
        put('HangingLamp',(x+1.45,y,h-2.35),20,power=6); light((x+1.45,y-.5,h-2.6),A,330,.2); halo((x+1.45,y,h-1.6),A,2.6,.42)
    post(-15.6,-1.6); post(6.4,1.0)
    put('ShipLantern',(-3.9,-4.4,2.42),10,power=6); put('SeaCrate',(-3.9,-4.4,0),12); light((-3.9,-6.2,3.6),A,420,.3); halo((-3.9,-4.4,3.8),A,3.2,.4)
    put('SeaBarrel',(-6.3,-3.4,0),40); put('SeaSack',(-1.8,-3.7,0),-30); put('SeaBarrel',(-15.0,3.4,0),10); put('SeaCrate',(-17.6,3.2,0),-8)
    put('BellFrame',(-3.2,4.6,0),-6); put('OverdueBoard',(3.0,4.6,0),-8); light((3.4,.6,7.4),A,420,.4)
    s=(12.5,2.2,0); put('WreckStall',s,-12)
    for x in(-3.2,2.6): p=T(s,-12,(x,-1.6,4.55)); put('HangingLamp',p,10,power=6); light((p[0],p[1]-.4,p[2]-.3),A,300,.2); halo((p[0],p[1],p[2]+.8),A,2.3,.4)
    p=T(s,-12,(-1.5,-1.6,3.08)); put('BrassScales',p,-5); 
    for i,x in enumerate((.3,1.0,3.6)): put('OilFlask',T(s,-12,(x,-1.7+.2*(i%2),3.08)),30*i,.9)
    show([facet(K.STONE,T(s,-12,(-3.6+.45*i,-1.6,3.25)),(.28,.24,.2),40+i,9) for i in range(3)]); put('SeaSack',T(s,-12,(-5.6,-2.8,0)),40); put('SeaBarrel',T(s,-12,(5.9,-1.6,0)),0)
    put('NetFrame',(20.4,-6.0,0),-42); put('FishRack',(-18.4,-6.4,0),40); light((18,-10,5),A,420,.6); light((-15.5,-9.5,5),A,380,.6)
    b=(-9.2,-7.4,0); put('HullBench',b,18); put('ShoreFire',(2.2,-9.4,.2),0,power=5); light((2.2,-10.2,4.6),'#ff8a34',1300,.4); halo((2.2,-9.4,3.6),'#ff7a28',3.4,.4)
    def flame(at,h):
        for t in(0,75):
            for k,c_,pw in((1,'E0480F',1.6),(.68,'FF9A34',3),(.36,'FFE6A8',7)):
                b_=bmesh.new(); a=math.radians(t+20); f=b_.faces.new([b_.verts.new((x*k*math.cos(a),x*k*math.sin(a)-(1-k)*.12,z*k*h)) for x,z in((-.62,0),(-.6,.5),(-.4,.35),(-.22,1.0),(.02,.7),(.14,1.35),(.3,.8),(.5,.95),(.55,.35),(.6,0))]); bmesh.ops.triangulate(b_,faces=[f]); show(S.solid(forge._object('T',b_,'Glow#'+c_)),at,power=pw)
    flame((2.2,-9.4,2.7),1.9)
    person((-7.6,-1.2,0),160,'#3f5a74',arm=70,arm2=8,tool=''); person(T(s,-12,(.6,.9,0)),-12,'#7a4a32',arm=30,arm2=25,tool=''); person((7.4,-3.6,0),-28,'#6a5a3a',arm=50,arm2=42,tool='')
    light((-10,-18,18),'#86a6e0',9000,4); light((14,-18,18),'#86a6e0',6000,4); light((20,14,18),'#5f86d8',6500,3); light((-14,14,18),'#5f86d8',5000,3)
    camera((.8,-35,8.6),(0.6,0,3.7),33); world('#30486a',.5)
else:  # the keeper's room
    show([block((K.DRIFT,K.TAR,K.DRIFT,K.PALE)[i%4],(-14+1.7*i,0,-.1),(.82,11,.12),(0,0,0),chip=.06,seed=100+i) for i in range(18)])
    show([block((K.TAR,K.DRIFT,K.TAR,K.TAR)[(j*3+i)%4],(-10+9.6*i+(j%2)*3,8.4,.75+1.42*j),(4.76,.25,.68),chip=.07,seed=130+9*j+i) for j in range(8) for i in range(-1,4)])
    show([block(K.TAR,(x,7.9,5.5),(.42,.42,5.8),chip=.1,seed=int(x+40)) for x in(-12.6,-4.4,5.6,13.6)]+[block(K.TAR,(0,y,10.4),(17,.4,.45),chip=.1,seed=int(y+80)) for y in(-2,7.6)]+[block(K.DRIFT,(x,2,11.1),(.4,9,.35),chip=.08,seed=int(x+70)) for x in(-10,-3.4,3.2,10)])
    bpy.ops.mesh.primitive_plane_add(size=1,location=(.6,8.05,5.8),rotation=(math.radians(90),0,0)); g=bpy.context.object; g.scale=(6.4,3.0,1); g.data.materials.append(glowmat('#2b4668',.6))
    show([block(K.TAR,(.6,7.95,5.8),(.13,.16,1.5)),block(K.TAR,(.6,7.95,5.8),(3.2,.16,.12))]+[block(K.DRIFT,(.6,7.9,z),(3.6,.3,.22),chip=.05,seed=int(z*9)) for z in(4.2,7.4)]+[block(K.DRIFT,(x,7.9,5.8),(.22,.28,1.7),chip=.05,seed=int(x*9+99)) for x in(-2.8,4.0)])
    put('IronStove',(-9.0,4.2,0),16,power=4); light((-9.3,1.6,1.4),'#ff8a34',700,.4); halo((-9.3,2.8,1.3),'#ff7a28',2.4,.35)
    put('KeeperCot',(9.6,3.4,0),-14); put('ChartTable',(.8,1.2,0),6); put('Lectern',(-5.4,-1.2,0),22); light((-4.4,-1.8,5.0),'#ffc268',120,.12)
    put('HullBench',(1.2,-3.2,0),3); put('SeaBarrel',(-12.4,1.4,0),0); put('SeaCrate',(-13.0,-2.2,0),20); put('SeaSack',(-10.4,-2.2,0),-20); put('OilFlask',(-12.9,-2.3,2.45),20); put('OilFlask',(3.1,1.9,2.9),-20,.9)
    put('ShipLantern',(12.2,-2.6,2.42),15,power=5); put('SeaCrate',(12.2,-2.6,0),-15); light((11.2,-4.0,3.8),A,300,.3); halo((12.2,-2.6,3.7),A,2.4,.35)
    put('HangingLamp',(1.0,.4,7.4),20,power=6); show([K.cord(K.ROPE,(1.0,.4,9.4),(1.0,.4,10.4),.05)]); light((1.0,-.4,7.0),A,900,.25); halo((1.0,.4,8.2),A,2.6,.4)
    person((-1.4,4.0,0),14,'#3f5a74',arm=52,arm2=38,tool='',lean=9)
    light((0,-18,11),'#8f9fd0',2200,4); light((1,6.4,6),'#7fa8e8',260,1)
    camera((.6,-23,7.2),(.4,2,4.7),32); world('#2c3850',.3)
shell(70)
print('SUM',sum(TRIS.values()),len(TRIS)); render('/tmp/mg/p'+WH,*((960,540,20) if Q else (1600,900,24)))
from post import finish
finish('/tmp/mg/p'+WH,'/tmp/mg/p'+WH+'.jpg',(.03,.05,.085),34 if WH=='a' else 24,95,.42 if WH=='a' else .2,1.15,dust=90,dustc=(1,.75,.5),floor=.35 if WH=='a' else 0,contrast=1.12,sat=1.05,vign=.5,sparks=[(.53,.70,0,-1,40,(2,.9,.3),.25,.22)] if WH=='a' else [])
