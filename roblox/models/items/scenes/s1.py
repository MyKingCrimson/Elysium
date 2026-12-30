import sys; sys.path.insert(0,'/tmp/mg'); from lib import *
R=np.random.default_rng(8); Q=len(sys.argv)>1 and sys.argv[1]=='q'
ROCKS=[f.replace('~t1','~t1') for f in(M.ROCK_DARK,'Paint#5a6078~r0.95~e0.35~d0.6~t1','Paint#6b6470~r0.95~e0.35~d0.6~t1')]
def wall(pts,size,zs,seed):
    r=np.random.default_rng(seed); ps=[]
    for (x,y) in pts:
        for z in zs: ps.append(facet(ROCKS[r.integers(3)],(x+r.uniform(-1.5,1.5),y+r.uniform(-1.5,1.5),z+r.uniform(-1.5,1.5)),(size*r.uniform(.8,1.2),size*r.uniform(.7,1),size*r.uniform(.8,1.25)),int(r.integers(1,9999)),12,(r.uniform(-20,20),r.uniform(-20,20),r.uniform(0,360)),.75))
    show(ps)
from painted import facet
# hall: back wall at y 26, side walls, ceiling
wall([(x,27+2*math.sin(x)) for x in range(-36,40,8)],6.5,(1,10,19,28),1)
wall([(-27+(y>10)*-2,y) for y in range(-16,26,8)],6,(1,9,17,25),2); wall([(29,y) for y in range(-14,26,8)],6,(1,9,17,25),3)
wall([(x,y) for x in range(-30,34,10) for y in range(0,30,10)],7.5,(33,),4)
wall([(-20,-13),(21,-15)],4.5,(0,7,15),5)
# hanging stone
show([facet(ROCKS[0],(x,y,25-l/2),(1.5,1.4,l/2+3),i,10,(0,0,40*i),2.4) for i,(x,y,l) in enumerate([(-21,12,9),(-17,20,8),(13,12,9),(18,18,12),(6,21,6)])])
# floor
import bmesh
bm=bmesh.new(); n=44; vs=[[bm.verts.new((-44+2*i+R.uniform(-.5,.5),-30+1.5*j+R.uniform(-.4,.4),R.uniform(-.28,.22)-.1)) for j in range(n)] for i in range(n)]
for i in range(n-1):
    for j in range(n-1): bm.faces.new((vs[i][j],vs[i+1][j],vs[i+1][j+1])); bm.faces.new((vs[i][j],vs[i+1][j+1],vs[i][j+1]))
show([P._piece(bm,'Paint#625d62~r0.75~e0.2~t1~q1')])
show([facet(ROCKS[i%3],(R.uniform(-22,22),R.uniform(-14,18),0),tuple(R.uniform(.2,.75)*np.array([1,.9,.7])),200+i,8,(0,0,R.uniform(0,360)),.6) for i in range(60)])
# gravel, ore dust and boards
def dup(objs,places):
    for at,sc_,rz in places:
        o0=objs[R.integers(len(objs))]; o=o0.copy(); sc.collection.objects.link(o); o.matrix_world=Matrix.Translation(at)@Euler((R.uniform(0,6),R.uniform(0,6),rz)).to_matrix().to_4x4()@Matrix.Scale(sc_,4)
peb=[show([facet(f,(0,0,0),(1,.85,.7),700+i,8)],(0,-60,0))[0] for i,f in enumerate(('Paint#77727a~r0.9~e0.4','Paint#5b5a68~r0.9~e0.4','Paint#84786c~r0.9~e0.4','Paint#4a4852~r0.6~e0.4'))]
for o in peb: o.matrix_world=Matrix.Translation((0,-90,0))
def patch(x,y,s,n): return [((R.normal(x,s),R.normal(y,s*.6),.02),R.uniform(.05,.17),R.uniform(0,6)) for _ in range(n)]
dup(peb,sum([patch(*q) for q in((-12,-6,2.6,130),(16,2,3.4,130),(-2,8,5,170),(4,-10,4,110),(-6,-13,3,70),(9,-4,4,110))],[]))
for c,x,y,s,n in(('#4aa0ff',-2,7.5,4,55),('#ffb23c',15,1.5,2.4,55),('#e07a40',-10.8,-7,2,40)):
    b=[show([facet('PaintTint~r0.25~e1~d0',(0,0,0),(1,.8,.6),720+i,7)],(0,-90,0),tint=c)[0] for i in range(2)]; dup(b,[((a_[0],a_[1],.05),q*.75,z) for a_,q,z in patch(x,y,s,n)])
show([P.block((M.WOOD,M.WOOD_DARK)[i%2],(6.4+i*1.02,-7.5+.5*i+R.uniform(-.3,.3),.08+R.uniform(0,.06)),(.47,3.0+R.uniform(-.4,.4),.1),(0,R.uniform(-2,2),-28+R.uniform(-3,3)),chip=.08,seed=i+31) for i in range(6)])
# rails and timbers
W,WD=M.WOOD,M.WOOD_DARK
show([P.block(WD,(-5.2,-20+2.6*i,.12),(2.3,.38,.15),(0,0,R.uniform(-4,4)),chip=.08,seed=i+1) for i in range(12)]+[P.block('Paint#7a7d88~r0.35~m0.5~e0.7',(-5.2+s*1.5,-5,.42),(.12,17,.16),chip=.02) for s in(-1,1)])
def frame(x,y,s=1.0,yaw=0): show([P.block(W,(-6,0,5.5),(.62,.62,6),(0,3,0),chip=.12,seed=3),P.block(W,(6,0,5.5),(.62,.62,6),(0,-3,0),chip=.12,seed=5),P.block(WD,(0,0,11.4),(7.2,.7,.68),(0,1,0),chip=.14,seed=7),P.block(W,(-4.4,0,9.7),(.34,.34,1.9),(0,45,0),chip=.05),P.block(W,(4.4,0,9.7),(.34,.34,1.9),(0,-45,0),chip=.05)]+[P.block(M.BAND,(6*a,0,1.4),(.72,.72,.18),chip=.03) for a in(-1,1)],(x,y,0),yaw,scale=s)
frame(-19,7,1.25,58); frame(20,15,1.2,-46)
# the rarest, out of the back wall
show(M.glass_rare_rock(),(-3.5,15,0),0,scale=1.25); show(M.glass_rare(),(-3.5,15,0),0,None,'#8fe0ff',2.6,1.25,'rare')
light((-2.5,11.2,1.4),'#4fb2ff',1100,.7); light((7.5,10.5,11),'#8cc4ff',2100,1.0); light((-10,5,20),'#c4dcff',5200,1.0); light((2,7,3.0),'#5ec0ff',900,.8); halo((-1,14,4),'#4aa4ff',9,.17); halo((5,16,12),'#3f86ff',13,.10)
# gold, over a player's head
show(M.gold_good_rock(),(17.5,6,0),-30); show(M.gold_good_ore(),(17.5,6,0),-30,'#ffb62e','#ffb040',1.7,1,'gold')
light((15.0,1.6,3.2),'#ffc27a',560,.5); halo((16.5,4.5,3),'#ff9a2c',4,.08)
# copper, modest
show(M.rock_split(),(-11.8,-4.2,0),30); show(M.ore_metal(),(-11.8,-4.2,0),30,'#d9763c',name='copper')
person((7.4,5.5,0),24,'#a4553a',arm=14,arm2=6); lantern((-14.6,-3.4,8.2),900); lantern((20.2,-3.2,8.8),420); show([P.block(WD,(-15.7,-3.2,5),(.3,.3,5),chip=.05),P.block(WD,(-15.1,-3.3,9.2),(1.0,.18,.18),chip=.03),P.block(WD,(21.2,-3,5),(.3,.3,5),chip=.05),P.block(WD,(20.6,-3.1,9.8),(1.0,.18,.18),chip=.03)])
camera((1.0,-26,4.2),(0.6,10,8.2),23); world('#33406a',.25)
bpy.ops.mesh.primitive_uv_sphere_add(radius=75); bpy.context.object.data.materials.append(P.material('Paint#30303a~e0'))
l=bpy.data.lights.new('a','AREA'); l.color=lin('#7f97d8'); l.energy=2300; l.size=14; o=bpy.data.objects.new('a',l); o.location=(0,-12,26); o.rotation_euler=(math.radians(-22),0,0); sc.collection.objects.link(o)
render('/tmp/mg/s1',*( (960,540,20) if Q else (1600,900,26)))
